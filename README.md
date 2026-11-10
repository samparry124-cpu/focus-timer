# Focus Lock

A study timer for Windows and macOS that is hard to escape. Pick a time, press Start, and
the only way out is the timer. It is a single Python file with nothing else to install.

![Home screen](docs/home.png)

## What it does

- **Full lock** – a black screen with a clock-style timer on every monitor. Nothing else is
  usable until it ends.
- **Study mode** – only the apps you allow stay usable; everything else is minimised (hidden
  on a Mac) the moment it appears. A small timer bar stays on top.
- **Chrome tab lock** – in Study mode, Chrome can be pinned to the page you are studying: no
  new tabs or windows, no switching tabs, and closing the tab just reopens it.
- **Breaks** – choose 0–3 breaks before you start. A break freezes the timer and unlocks
  everything, then the lock comes back by itself.
- **Today, goal and streak** – today's focus against your daily goal, the last 7 days, and
  how many days in a row you have studied.
- **Rest stopwatch** – a small always-on-top stopwatch that counts your time off, so you can
  see how long a "quick break" really was.
- **Spotify controls** – the current song with back / play-pause / skip, next to the timer.

| Full lock | Study mode bar |
|---|---|
| ![Full lock](docs/lock.png) | ![Study mode bar](docs/study-bar.png) |

## Run it

You need **Python 3.8 or newer from [python.org](https://www.python.org/downloads/)**, then
download [`focus_lock.py`](focus_lock.py) (open it on GitHub and choose *Download raw file*).

**Windows**

```
python focus_lock.py
```

**macOS** (use the python.org installer – the `python3` that comes with macOS is too old)

```
python3 ~/Downloads/focus_lock.py --check     # once: tries every Mac feature, prints PASS/FAIL
python3 ~/Downloads/focus_lock.py
```

The first time, macOS asks whether Terminal may control Spotify – click **OK**.

**A Desktop icon:** in the app, open **Settings → Add to Desktop**. After that you can start
Focus Lock with a double-click. (Keep `focus_lock.py` where it is; the icon points at it.)

## Using it

- **Set the time** by dragging round the dial like a kitchen timer, scrolling, using the
  arrow keys, picking a preset or typing a number. Press **Start focus** (or Enter).
- **Study mode** has two set-up pages, opened from the list on the home screen:
  **Chrome tab** and **Allowed apps**.
- **Settings** holds your daily goal, Spotify controls, sounds and the Desktop shortcut.

### Setting up the Chrome tab lock (once)

1. Choose **Study mode**, open **Chrome tab** and click **Install extension**.
2. In the Chrome page that opens, switch on **Developer mode** and click **Load unpacked**,
   then choose the folder Focus Lock opened for you (the app shows the exact steps).
3. Click **Details** on Focus Lock and switch on **Allow in Incognito** – otherwise a private
   window would be a way around the lock.

The Chrome tab page shows whether the extension is connected. Then open the page you want
to study in Chrome and press Start.

## Ways out

Focus Lock is strict, but it is built so you can never be trapped:

- Click **End early** and type the phrase it shows you.
- Windows: **Ctrl+Alt+Del → Task Manager**. macOS: **Cmd+Option+Esc → Force Quit**. The lock
  steps aside while either is open, so you can end `python`.
- If the app is closed or crashes, everything unlocks by itself (Chrome within about
  10 seconds).

## Your data

Settings and focus history stay on your computer (**Settings → Your data → Open folder**):
`%APPDATA%\FocusLock` on Windows, `~/Library/Application Support/FocusLock` on a Mac.

## Tests

```
PYTHON=python3.12 tests/run.sh                # needs tkinter, node and xvfb-run (Linux)
PYTHON=python3.12 tests/run.sh --shots out    # also saves a screenshot of every screen
```

`tests/extension_test.js` runs the Chrome extension against a fake Chrome;
`tests/ui_flow.py` drives the real app through every screen on a virtual display.
