// 100% Real SwiftUI macOS UI (top-right) + Realistic Android 15 Phone (left)
window.LOG = [];
const log = (msg) => window.LOG.push(`[${(performance.now() / 1000).toFixed(2)}s] ${msg}`);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const $ = (id) => document.getElementById(id);

const params = new URLSearchParams(window.location.search);
const scene = params.get("scene") || "hero";

// Preload all real SwiftUI PNGs + wallpaper
const REAL_IMAGES = [
  "./wallpaper.jpg",
  "./real-ui/panel-contacts.png",
  "./real-ui/panel-contacts-maya.png",
  "./real-ui/panel-keypad-empty.png",
  "./real-ui/panel-keypad-filled.png",
  "./real-ui/panel-settings-on.png",
  "./real-ui/panel-settings-syncing.png",
  "./real-ui/panel-settings-synced.png",
  "./real-ui/panel-settings-off.png",
  "./real-ui/hud-incoming.png",
  "./real-ui/hud-active-01.png",
  "./real-ui/hud-active-02.png",
  "./real-ui/hud-active-03.png",
  "./real-ui/hud-active-04.png",
  "./real-ui/hud-active-05.png",
];
const preloadPromises = REAL_IMAGES.map(
  (src) =>
    new Promise((resolve) => {
      const img = new Image();
      img.onload = resolve;
      img.onerror = resolve;
      img.src = src;
    }),
);

// Cursor state
const cursorEl = $("cursor");
const rippleEl = $("ripple");
let cx = 920;
let cy = 460;

function setCursor(x, y) {
  cx = x;
  cy = y;
  cursorEl.style.transform = `translate(${x.toFixed(1)}px, ${y.toFixed(1)}px)`;
}

function easeInOutCubic(t) {
  return t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2;
}

async function moveCursor(tx, ty, ms = 660) {
  const sx = cx;
  const sy = cy;
  const start = performance.now();
  return new Promise((resolve) => {
    function step() {
      const now = performance.now();
      const p = Math.max(0, Math.min(1, (now - start) / ms));
      const e = easeInOutCubic(p);
      setCursor(sx + (tx - sx) * e, sy + (ty - sy) * e);
      if (p < 1) requestAnimationFrame(step);
      else resolve();
    }
    requestAnimationFrame(step);
  });
}

function clickRipple() {
  rippleEl.style.left = `${cx - 14}px`;
  rippleEl.style.top = `${cy - 14}px`;
  rippleEl.animate(
    [
      { transform: "scale(0.35)", opacity: 0.9 },
      { transform: "scale(1.55)", opacity: 0 },
    ],
    { duration: 340, easing: "cubic-bezier(0.16, 1, 0.3, 1)" },
  );
}

async function clickIn(el, fx, fy, moveMs = 660) {
  const r = el.getBoundingClientRect();
  await moveCursor(r.left + r.width * fx, r.top + r.height * fy, moveMs);
  await sleep(120);
  clickRipple();
  await sleep(110);
}

async function clickCenter(el, moveMs = 620) {
  return clickIn(el, 0.5, 0.5, moveMs);
}

// Mac UI state helpers
function setPanel(file, visible = true) {
  if (file) $("panelImg").src = `./real-ui/${file}`;
  $("realPanel").classList.toggle("visible", visible);
  $("statusItem").classList.toggle("open", visible);
}

function setHud(file, visible = true) {
  if (file) $("hudImg").src = `./real-ui/${file}`;
  $("realHud").classList.toggle("visible", visible);
}

function setStatus(mode) {
  const el = $("statusItem");
  const label = $("statusLabel");
  const mic = $("micIndicator");
  el.classList.remove("ringing", "incall", "off");
  mic.classList.remove("on");
  if (mode === "ringing") {
    el.classList.add("ringing");
    label.textContent = "Ringing";
  } else if (mode === "incall") {
    el.classList.add("incall");
    label.textContent = "In Call";
    mic.classList.add("on");
  } else if (mode === "off") {
    el.classList.add("off");
    label.textContent = "";
  } else {
    label.textContent = "";
  }
}

// Android 15 screen helpers
function setAndroidView(viewName) {
  $("aLockView").classList.toggle("hidden", viewName !== "lock");
  $("aCallView").classList.toggle("hidden", viewName !== "call");
  $("aSettingsView").classList.toggle("hidden", viewName !== "settings");
}

function setAndroidIncoming() {
  setAndroidView("call");
  $("aCallView").classList.add("ringing");
  $("aCallKicker").textContent = "Incoming call";
  $("aCallSub").textContent = "Mobile +1 (415) 555-0183";
  $("aIncomingControls").style.display = "flex";
  $("aActiveControls").style.display = "none";
}

function setAndroidCalling() {
  setAndroidView("call");
  $("aCallView").classList.remove("ringing");
  $("aCallKicker").textContent = "Calling…";
  $("aCallSub").textContent = "Mobile +1 (415) 555-0183";
  $("aIncomingControls").style.display = "none";
  $("aActiveControls").style.display = "flex";
}

function setAndroidActive(sec) {
  setAndroidView("call");
  $("aCallView").classList.remove("ringing");
  $("aCallKicker").textContent = `00:0${sec}`;
  $("aCallSub").textContent = "Mobile +1 (415) 555-0183";
  $("aIncomingControls").style.display = "none";
  $("aActiveControls").style.display = "flex";
}

function setAndroidSettingsState(connected) {
  setAndroidView("settings");
  $("aSetGroupTitle").textContent = connected ? "Active call device" : "Saved devices";
  $("aSetIcon").classList.toggle("off", !connected);
  $("aSetSub").textContent = connected ? "Active · Phone calls & contacts" : "Disconnected";
  $("aBtSb").style.opacity = connected ? "1" : "0.4";
}

const SCENES = {
  // SCENE 1: Android rings -> Real top-right Mac Incoming HUD -> Answer -> Active Call (synced on both) -> End -> Top-right Popover
  async hero() {
    log("hero: start");
    setCursor(980, 440);
    setStatus("connected");
    setAndroidView("lock");
    setPanel(null, false);
    setHud("hud-incoming.png", false);
    await sleep(800);

    // Incoming cellular call arrives on Android + real SwiftUI HUD pops up top-right on Mac
    log("hero: incoming call");
    setAndroidIncoming();
    await sleep(220);
    setStatus("ringing");
    setHud("hud-incoming.png", true);
    await sleep(1050);

    // Click Answer on real top-right SwiftUI HUD -> both Mac and Android switch to active call (Bluetooth: PhoneHeadset)
    log("hero: click Answer");
    await clickIn($("realHud"), 0.916, 0.535, 740);
    setStatus("incall");
    setHud("hud-active-01.png", true);
    setAndroidActive(1);
    await moveCursor(1020, 320, 500);

    for (const sec of [2, 3, 4]) {
      await sleep(950);
      setHud(`hud-active-0${sec}.png`, true);
      setAndroidActive(sec);
    }
    await sleep(420);

    // Click End on real top-right SwiftUI HUD -> both Mac and Android hang up cleanly
    log("hero: click End");
    await clickIn($("realHud"), 0.865, 0.535, 680);
    setHud(null, false);
    setStatus("connected");
    setAndroidView("lock");
    await sleep(360);

    // Click top-right menu-bar icon -> opens real SwiftUI Contacts popover directly below it
    log("hero: open top-right popover");
    await clickCenter($("statusItem"), 620);
    setPanel("panel-contacts.png", true);
    await moveCursor(980, 420, 480);
    await sleep(1550);
    log("hero: complete");
  },

  // SCENE 2: Top-right Contacts search -> Keypad paste -> Call -> Android dials & connects + Top-right Active HUD
  async dialer() {
    log("dialer: start");
    setCursor(960, 420);
    setStatus("connected");
    setAndroidView("lock");
    setPanel("panel-contacts.png", true);
    setHud(null, false);
    await sleep(850);

    log("dialer: search Maya");
    await clickIn($("realPanel"), 0.34, 0.228, 600);
    setPanel("panel-contacts-maya.png", true);
    await sleep(1050);

    log("dialer: switch to Keypad");
    await clickIn($("realPanel"), 0.614, 0.143, 580);
    setPanel("panel-keypad-empty.png", true);
    await sleep(550);

    log("dialer: paste number");
    await clickIn($("realPanel"), 0.102, 0.232, 580);
    setPanel("panel-keypad-filled.png", true);
    await sleep(900);

    log("dialer: click Call");
    await clickIn($("realPanel"), 0.50, 0.776, 620);
    setPanel(null, false);
    setAndroidCalling();
    await sleep(450);
    setStatus("incall");
    setHud("hud-active-01.png", true);
    setAndroidActive(1);
    await moveCursor(980, 320, 500);
    for (const sec of [2, 3]) {
      await sleep(950);
      setHud(`hud-active-0${sec}.png`, true);
      setAndroidActive(sec);
    }
    await sleep(600);
    log("dialer: complete");
  },

  // SCENE 3: Top-right v2.0.4 Settings -> PBAP Sync Contacts toast -> Toggle Headset Mode OFF (Android shows Disconnected)
  async settings() {
    log("settings: start");
    setCursor(940, 440);
    setStatus("connected");
    setAndroidSettingsState(true);
    setPanel("panel-settings-on.png", true);
    setHud(null, false);
    await sleep(900);

    log("settings: sync contacts");
    await clickIn($("realPanel"), 0.718, 0.586, 620);
    setPanel("panel-settings-syncing.png", true);
    await sleep(900);
    setPanel("panel-settings-synced.png", true);
    await sleep(1550);

    log("settings: toggle BT off");
    await clickIn($("realPanel"), 0.880, 0.286, 640);
    setPanel("panel-settings-off.png", true);
    setStatus("off");
    setAndroidSettingsState(false);
    await moveCursor(940, 440, 500);
    await sleep(1450);
    log("settings: complete");
  },
};

// Render clean Frame 0 before TEASER.run()
if (scene === "dialer") {
  setAndroidView("lock");
  setPanel("panel-contacts.png", true);
} else if (scene === "settings") {
  setAndroidSettingsState(true);
  setPanel("panel-settings-on.png", true);
} else {
  setAndroidView("lock");
}

window.TEASER = {
  done: false,
  run() {
    Promise.all(preloadPromises)
      .then(() => (SCENES[scene] || SCENES.hero)())
      .catch((err) => log(`ERROR: ${err?.message || err}`))
      .finally(() => {
        window.TEASER.done = true;
      });
  },
};
