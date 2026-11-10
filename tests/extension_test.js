// Runs the Chrome extension's background.js against a mocked chrome API: locking, breaks,
// reopening a closed tab or window, the Incognito check and self-update.
// usage: node tests/extension_test.js <background.js>   (tests/run.sh extracts it for you)
const fs = require("fs");
const vm = require("vm");
const src = fs.readFileSync(process.argv[2], "utf8");

function ev() {
  const ls = [];
  return { addListener: (f) => ls.push(f), fire: (...a) => Promise.all(ls.map((f) => f(...a))) };
}

let nextId = 100;
const W = new Map();   // windowId -> {id, state, focused}
const T = new Map();   // tabId -> {id, windowId, url, active}
const calls = [];
let incognito = true;
let reloaded = 0;
const app = { active: false, paused: false, exact: true, session: "", locked_url: "", ext_version: "1.2" };
const reports = [];

function mkWin() { const id = nextId++; W.set(id, { id, state: "normal", focused: false }); return id; }
function mkTab(windowId, url, active) {
  const id = nextId++;
  if (active) for (const t of T.values()) if (t.windowId === windowId) t.active = false;
  T.set(id, { id, windowId, url, active: !!active });
  return id;
}

const chrome = {
  runtime: { id: "extid", getManifest: () => ({ version: "1.2" }), reload: () => { reloaded++; },
             getPlatformInfo: () => {}, onStartup: ev(), onInstalled: ev() },
  storage: {
    session: { get: async () => ({}), set: async () => {} },
    local: { _d: {}, get: async function (k) { return { [k]: this._d[k] }; }, set: async function (o) { Object.assign(this._d, o); } },
  },
  extension: { isAllowedIncognitoAccess: async () => incognito },
  action: { setBadgeText: (o) => { chrome._badge = o.text; }, setBadgeBackgroundColor: () => {}, onClicked: ev() },
  alarms: { create: () => {}, onAlarm: ev() },
  webNavigation: { onBeforeNavigate: ev() },
  windows: {
    WINDOW_ID_NONE: -1,
    getAll: async () => [...W.values()],
    get: async (id) => { if (!W.has(id)) throw new Error("no window"); return W.get(id); },
    update: async (id, p) => { calls.push(["windows.update", id, p]); const w = W.get(id); if (!w) throw new Error("no window"); Object.assign(w, p); return w; },
    create: async (p) => {
      calls.push(["windows.create", p]);
      const wid = mkWin(); const tid = mkTab(wid, p.url, true);
      await chrome.tabs.onCreated.fire({ ...T.get(tid) });
      return { id: wid, tabs: [{ ...T.get(tid) }] };
    },
    onFocusChanged: ev(),
  },
  tabs: {
    query: async (q) => [...T.values()].filter((t) => !q.active || t.active).map((t) => ({ ...t })),
    get: async (id) => { if (!T.has(id)) throw new Error("no tab"); return { ...T.get(id) }; },
    update: async (id, p) => {
      const t = T.get(id); if (!t) throw new Error("no tab");
      if (p.active) for (const o of T.values()) if (o.windowId === t.windowId) o.active = false;
      Object.assign(t, p); calls.push(["tabs.update", id, p]); return { ...t };
    },
    create: async (p) => {
      calls.push(["tabs.create", p]);
      if (!W.size) throw new Error("No current window");
      const tid = mkTab(p.windowId || [...W.keys()][0], p.url, p.active);
      await chrome.tabs.onCreated.fire({ ...T.get(tid) });
      return { ...T.get(tid) };
    },
    remove: async (id) => { calls.push(["tabs.remove", id]); T.delete(id); },
    reload: async () => {},
    onCreated: ev(), onRemoved: ev(), onActivated: ev(), onAttached: ev(), onReplaced: ev(), onUpdated: ev(),
  },
};

async function fetchMock(url, opts) {
  if (url.endsWith("/state")) return { json: async () => ({ ...app }) };
  reports.push(JSON.parse(opts.body));
  return { json: async () => ({ ok: true }) };
}

const ctx = vm.createContext({
  chrome, fetch: fetchMock, URL, console, Date, Promise,
  setTimeout: (f, ms) => { if (ms === 300) f(); },  // loop() delay never fires; reopen's guard clears now
});
vm.runInContext(src, ctx);
const poll = () => vm.runInContext("poll()", ctx);
const st = () => vm.runInContext("state", ctx);

let fails = 0;
function ok(c, msg) { console.log((c ? "PASS " : "FAIL ") + msg); if (!c) fails++; }
const tick = () => new Promise((r) => setImmediate(r));

(async () => {
  await tick(); await tick();
  const w1 = mkWin();
  const other = mkTab(w1, "https://news.example.org/", false);
  const study = mkTab(w1, "https://example.com/notes", true);

  // idle heartbeat
  await poll();
  const hello = reports[reports.length - 1];
  ok(hello && hello.session === "" && hello.version === "1.2" && hello.incognito === true && hello.id === "extid",
     "idle heartbeat carries version, id and incognito flag");

  // Incognito not allowed -> refuse to lock
  incognito = false;
  Object.assign(app, { active: true, session: "s1" });
  await poll();
  const err = reports[reports.length - 1];
  ok(!st() && err.code === "incognito" && !err.locked, "refuses to lock when not allowed in Incognito");
  incognito = true;

  await poll();
  ok(st() && st().tabId === study && reports[reports.length - 1].locked, "locks the active tab");

  // a new tab while locked is closed
  const sneaky = mkTab(w1, "https://youtube.com/", true);
  await chrome.tabs.onCreated.fire({ ...T.get(sneaky) });
  await tick();
  ok(!T.has(sneaky), "new tab closed while locked");

  // ---- break ----
  Object.assign(app, { active: false, paused: true });   // what the app now sends during a break
  await poll();
  ok(st().paused && chrome._badge === "BRK", "pause: state.paused + BRK badge");
  const fun = mkTab(w1, "https://youtube.com/", true);
  await chrome.tabs.onCreated.fire({ ...T.get(fun) });
  await chrome.tabs.onActivated.fire({ tabId: fun, windowId: w1 });
  T.get(study).url = "https://wikipedia.org/";
  await chrome.tabs.onUpdated.fire(study, { url: "https://wikipedia.org/" });
  await poll();
  ok(T.has(fun) && T.get(fun).active, "during break: new tabs allowed and can be switched to");
  ok(T.get(study).url === "https://wikipedia.org/", "during break: study tab may navigate anywhere");

  // ---- resume ----
  calls.length = 0;
  Object.assign(app, { active: true, paused: false });
  await poll();
  ok(!st().paused && chrome._badge === "ON", "resume: enforcing again");
  ok(T.get(study).active && T.get(study).url === "https://example.com/notes",
     "resume: back on the study tab at the study page");
  ok(calls.some((c) => c[0] === "windows.update" && c[2].focused), "resume: study window focused");
  ok(T.has(fun), "resume: tabs opened during the break are kept (not killed)");
  await poll();   // verify() must not close them either
  ok(T.has(fun) && T.has(other), "verify keeps known tabs");

  // ---- Mac: close Chrome's last window while Chrome keeps running ----
  calls.length = 0;
  for (const t of [...T.values()]) T.delete(t.id);
  W.clear();
  await chrome.tabs.onRemoved.fire(study, { windowId: w1, isWindowClosing: true });
  await tick();
  ok(calls.some((c) => c[0] === "windows.create"), "last window closed -> new window opened");
  const s = st();
  ok(T.has(s.tabId) && T.get(s.tabId).url === "https://example.com/notes" && W.has(s.windowId),
     "study tab re-adopted in the new window");

  // tab closed while other windows are open -> reopen in existing window, no extra window
  calls.length = 0;
  const keep = mkWin();
  mkTab(keep, "https://example.com/other", false);
  const before = st().tabId;
  T.delete(before);
  await chrome.tabs.onRemoved.fire(before, { windowId: s.windowId, isWindowClosing: false });
  await tick();
  ok(T.has(st().tabId) && !calls.some((c) => c[0] === "windows.create"), "closed tab reopened in an existing window");

  // ---- end of session ----
  app.active = false;
  await poll();
  ok(st() === null && chrome._badge === "", "session end unlocks");

  // ---- self-update when the app wrote newer files ----
  app.ext_version = "1.3";
  await poll();
  ok(reloaded === 1, "idle + newer files on disk -> chrome.runtime.reload()");
  await poll();
  ok(reloaded === 1, "reload throttled (no loop)");

  console.log(fails ? fails + " FAILED" : "ALL PASSED");
  process.exit(fails ? 1 : 0);
})();
