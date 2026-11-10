"""Drives Focus Lock through every screen on a virtual display and checks the behaviour.

    xvfb-run -a -s "-screen 0 1600x1000x24" python3 tests/ui_flow.py [--shots DIR]

It runs the real app with the Windows-only pieces (window list, Spotify, the Chrome
extension) replaced by fakes, so it works on Linux. With --shots it also saves a
screenshot of each screen (needs ImageMagick's `import`). Exits 1 if any check fails.
"""
import datetime
import json
import os
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import urllib.request

repo = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
out = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else None
if out:
    os.makedirs(out, exist_ok=True)

# The app reads these when it is imported: give it a throw-away data folder.
appdata = tempfile.mkdtemp(prefix="focuslock-test-")
os.environ["APPDATA"] = os.environ["LOCALAPPDATA"] = appdata
os.makedirs(os.path.join(appdata, "FocusLock"), exist_ok=True)
today = datetime.date.today()
days = {}
for i, mins in enumerate([40, 55, 0, 30, 25, 70, 90, 12]):
    days[(today - datetime.timedelta(days=i + 1)).isoformat()] = mins * 60
days[today.isoformat()] = 47 * 60
json.dump({"days": days}, open(os.path.join(appdata, "FocusLock", "stats.json"), "w"))
# v3-style settings: ticked apps were merged into "extra"
json.dump({"minutes": "25", "mode": "full", "locktab": True, "exact": True,
           "extra": "notepad.exe, code.exe"},
          open(os.path.join(appdata, "FocusLock", "settings.json"), "w"))

sys.path.insert(0, repo)
import focus_lock as fl  # noqa: E402

fl.list_app_windows = lambda exclude_pids=(), include_minimized=False: [
    (1, 11, "chrome.exe", "Calculus notes - Google Chrome"),
    (2, 12, "spotify.exe", "Spotify Premium"),
    (3, 13, "notepad.exe", "todo.txt - Notepad"),
    (4, 14, "discord.exe", "#general - Discord"),
]

spot = {"title": "Khruangbin - Maria También", "running": True}
sent = []
fl.find_spotify_window = lambda: (4242, spot["title"]) if spot["running"] else (None, "")
fl.spotify_send = lambda hwnd, action, use_keys=False: sent.append((action, use_keys))
fl.launch_spotify = lambda: sent.append(("launch", None)) or True

ext = {"incognito": False, "lock": False, "run": True}
log = []


def fake_extension():
    while ext["run"]:
        try:
            s = json.load(urllib.request.urlopen("http://127.0.0.1:9334/state", timeout=1))
            body = {"session": s["session"] if s["active"] and ext["lock"] else "",
                    "locked": bool(s["active"] and ext["lock"]), "paused": s["paused"],
                    "url": "https://example.com/notes", "incognito": ext["incognito"],
                    "id": "abcdefghijklmnop", "version": fl.EXT_VERSION}
            req = urllib.request.Request("http://127.0.0.1:9334/status",
                                         data=json.dumps(body).encode(),
                                         headers={"Content-Type": "application/json"})
            urllib.request.urlopen(req, timeout=1)
            log.append(s)
        except Exception as e:
            log.append(repr(e))
        time.sleep(0.4)


threading.Thread(target=fake_extension, daemon=True).start()
app = fl.FocusLock()
steps = []


failures = []


def shot(name):
    app.update()
    if out and shutil.which("import"):
        subprocess.run(["import", "-window", "root", os.path.join(out, name + ".png")],
                       check=False)


def step(delay, fn):
    steps.append((delay, fn))


def check(cond, msg):
    print(("PASS " if cond else "FAIL ") + msg, flush=True)
    if not cond:
        failures.append(msg)


step(1.5, lambda: shot("01_setup_full"))
step(0.2, lambda: (app.mode_var.set("study"), app.on_mode_change()))
step(1.8, lambda: shot("02_setup_study_incognito_off"))
step(0.1, lambda: check(app.selected_exes() == ["code.exe", "notepad.exe"],
                        "v3 'extra' apps migrated into the ticked list: %s" % app.selected_exes()))
step(0.1, lambda: check(app.extra_var.get() == "", "extra box cleared after migration"))
step(0.1, app.start)
step(0.5, lambda: shot("03_start_refused_incognito"))
step(0.1, lambda: check(app.phase == "setup", "start refused while Incognito not allowed"))
step(0.1, lambda: ext.update(incognito=True))
step(1.5, lambda: shot("04_setup_connected"))
step(0.1, lambda: app.show_page("chrome"))
step(1.3, lambda: shot("04b_page_chrome"))
step(0.1, lambda: app.show_page("apps"))
step(0.5, lambda: shot("04c_page_apps"))
step(0.1, lambda: check(app.app_list.checked() == ["code.exe", "notepad.exe"],
                        "apps page shows the ticked apps"))
# untick notepad on the page (click its row): must not stay allowed
step(0.1, lambda: [w for w in app.app_list.rows.winfo_children()][3].event_generate("<Button-1>"))
step(0.3, lambda: check(app.selected_exes() == ["code.exe"],
                        "un-ticking on the apps page updates the allowed set: %s" % app.selected_exes()))
step(0.1, lambda: app.show_page("settings"))
step(0.1, lambda: app.goal_var.set(180))
step(0.5, lambda: shot("04d_page_settings"))


def add_shortcut():
    home = os.path.join(appdata, "home")
    os.makedirs(os.path.join(home, "Desktop"))
    old, os.environ["HOME"] = os.environ.get("HOME"), home
    try:
        app._add_shortcut()
    finally:
        os.environ["HOME"] = old or ""
    path = os.path.join(home, "Desktop", "Focus Lock.command")
    text = open(path).read() if os.path.isfile(path) else ""
    check(os.access(path, os.X_OK) and "focus_lock.py" in text and sys.executable in text,
          "Settings > Add to Desktop writes a runnable launcher")
    check(not app.shortcut_btn.enabled, "the shortcut button shows it is done")


step(0.1, add_shortcut)
step(0.1, lambda: app.show_page("home"))
step(0.3, lambda: check(json.load(open(fl.SETTINGS_FILE))["goal_minutes"] == 180
                        and json.load(open(fl.SETTINGS_FILE))["apps"] == ["code.exe"],
                        "page changes are saved when leaving the page"))
step(0.1, lambda: app._ring_dragged(0.5))
step(0.1, lambda: check(app.minutes_var.get() == "30", "dragging the dial to 6 o'clock sets 30 min"))
step(0.1, lambda: app._ring_scrolled(1))
step(0.1, lambda: check(app.minutes_var.get() == "35", "scrolling up adds 5 min: %s" % app.minutes_var.get()))
step(0.1, lambda: app.minutes_var.set("25"))
step(0.4, lambda: shot("04e_home_study"))
step(0.1, lambda: app.breaks_var.set(2))
step(0.1, app.start)
step(0.6, lambda: shot("05_starting"))
step(0.1, lambda: check(app.phase == "starting", "UI stays responsive while waiting for Chrome"))
step(0.1, lambda: ext.update(lock=True))
step(1.5, lambda: shot("06_study_bar"))
step(0.1, lambda: check(app.phase == "focus", "tab lock confirmed -> focus"))
step(0.1, lambda: check(app.spotify_card is not None and app.spotify.song == "Maria También"
                        and app.spotify.artist == "Khruangbin" and app.spotify.playing,
                        "spotify card shows song + artist"))
step(0.1, lambda: (sent.clear(), setattr(app.spotify, "played", 40.0), app.spotify.command("prev")))
step(0.6, lambda: check(sent == [("prev", False), ("prev", False)],
                        "back mid-song = 2 presses (restart, then previous): %s" % sent))
step(0.1, lambda: (sent.clear(), spot.update(title="Tame Impala - Let It Happen"), app.spotify.poll(),
                   app.spotify.command("prev")))
step(0.6, lambda: check(sent == [("prev", False)], "back right after a song change = 1 press: %s" % sent))
step(0.1, lambda: (sent.clear(), app.spotify.command("toggle")))
step(0.2, lambda: (spot.update(title="Spotify Premium"), app.spotify.poll()))
step(1.6, lambda: (app.spotify.poll(), check(not app.spotify.use_keys and sent == [("toggle", False)],
                   "pause worked via window message, no fallback: %s" % sent)))
step(0.4, lambda: shot("06b_study_bar_paused"))
step(0.1, lambda: (sent.clear(), spot.update(title="Tame Impala - Let It Happen"), app.spotify.poll(),
                   app.spotify.command("next")))
step(1.7, lambda: app.spotify.poll())
step(0.4, lambda: check(app.spotify.use_keys and sent == [("next", False), ("next", True)],
                        "Spotify ignored the message -> retried with a media key: %s" % sent))
step(0.1, lambda: (setattr(app.spotify, "use_keys", False), spot.update(title="Khruangbin - Maria También")))
step(0.1, lambda: check("notepad.exe" not in app.allowed and "code.exe" in app.allowed,
                        "un-ticked app not allowed: %s" % sorted(app.allowed)))
step(0.1, lambda: check(json.load(open(fl.SETTINGS_FILE))["extra"] == "",
                        "ticked apps not saved into extra"))
step(0.1, app.on_break_click)
step(0.3, lambda: shot("07_break_armed"))
step(0.1, app.on_break_click)
step(1.2, lambda: shot("08_break_bar"))
step(0.1, lambda: check(app.phase == "break" and app.tabsrv.paused and app.breaks_left == 1,
                        "break: paused for extension, 1 break left"))
step(0.1, lambda: check(any(isinstance(x, dict) and x.get("paused") for x in log[-3:]),
                        "extension sees paused=true"))
step(0.1, lambda: setattr(app, "break_end", time.monotonic() + 0.5))
step(1.5, lambda: check(app.phase == "focus" and not app.tabsrv.paused,
                        "break ran out -> re-locked automatically"))
step(0.1, app.show_quit_prompt)
step(0.5, lambda: shot("09_study_quit_prompt"))
step(0.1, lambda: app.quit_entry.insert(0, fl.QUIT_PHRASE))
step(0.1, app.check_quit_phrase)
step(1.0, lambda: shot("10_finished_early"))
step(0.1, lambda: check(not app.tabsrv.active, "session ended -> extension unlocks"))
step(0.1, app.show_setup)
step(0.6, lambda: shot("15_home_rest_button"))
step(0.1, app.start_rest)
step(0.2, lambda: (setattr(app, "rest_run", app.rest_run - 1950), setattr(app, "rest_seg", app.rest_seg - 1950)))
step(0.6, lambda: shot("16_rest_running"))
step(0.1, lambda: check(app.phase == "rest" and app.state() == "withdrawn" and app.rest_win is not None,
                        "rest: app hidden, overlay shown"))
step(0.1, lambda: check(abs(app.rest_now() - 1950.5) < 3, "rest: counts up (%.1f s)" % app.rest_now()))
step(0.1, app.toggle_rest)
step(0.1, lambda: check(app.stats.rest_today() >= 1950, "rest: time saved to today's rest (%.0f s)" % app.stats.rest_today()))
step(0.1, lambda: setattr(app, "rest_paused_at", app.rest_paused_at - 151))
step(0.6, lambda: shot("17_rest_paused"))
step(0.1, lambda: (setattr(app, "_frozen", app.rest_now())))
step(1.2, lambda: check(abs(app.rest_now() - app._frozen) < 0.01, "rest: paused stopwatch doesn't move"))
step(0.1, app.toggle_rest)
step(0.6, lambda: check(app.rest_run is not None, "rest: resumes"))
step(0.1, lambda: app._rest_moved(100, 200))
step(0.1, app.stop_rest)
step(0.6, lambda: shot("18_home_after_rest"))
step(0.1, lambda: check(app.phase == "setup" and app.state() == "normal" and app.rest_win is None,
                        "rest stopped -> back to home screen"))
step(0.1, lambda: check(json.load(open(fl.SETTINGS_FILE)).get("rest_pos") == [100, 200],
                        "overlay position remembered"))
step(0.1, app.show_setup)
step(0.5, lambda: (app.mode_var.set("full"), app.on_mode_change(), app.minutes_var.set("45")))
step(0.3, app.start)
# Xvfb has no window manager, so "-fullscreen" does nothing: fill the screen ourselves.
step(0.3, lambda: app.geometry("%dx%d+0+0" % (app.winfo_screenwidth(), app.winfo_screenheight())))
step(2.0, lambda: shot("11_full_lock"))
step(0.1, lambda: spot.update(running=False))
step(1.5, lambda: shot("11b_full_lock_spotify_closed"))
step(0.1, lambda: spot.update(running=True))
step(0.1, app.show_quit_prompt)
step(0.5, lambda: shot("12_full_lock_quit"))
step(0.1, app.cancel_quit_prompt)
step(0.1, app.on_break_click)
step(0.1, app.on_break_click)
step(1.0, lambda: shot("13_break_from_full"))
step(0.1, app.resume_focus)
step(0.5, lambda: setattr(app, "end_time", time.monotonic() + 0.3))
step(1.5, lambda: shot("14_finished_complete"))
step(0.1, lambda: check(app.phase == "done", "timer ran out -> done"))
step(0.1, lambda: (ext.update(run=False), app.shutdown(), app.destroy()))


def run(i=0):
    if i >= len(steps):
        return
    delay, fn = steps[i]

    def go():
        try:
            fn()
        except Exception:
            import traceback
            traceback.print_exc()
            failures.append("step %d raised" % i)
        run(i + 1)
    app.after(int(delay * 1000), go)


run()
app.mainloop()
shutil.rmtree(appdata, ignore_errors=True)
print("%d failed" % len(failures) if failures else "all checks passed")
sys.exit(1 if failures else 0)
