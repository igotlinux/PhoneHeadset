// Usage: node record.mjs <scene> <framesDir> [maxSeconds] [slow]
import { spawn } from "node:child_process";
import { existsSync, mkdirSync, rmSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { tmpdir } from "node:os";

const [, , scene, outDir, maxSec = "18", slowArg = "4"] = process.argv;
const K = Number(slowArg);

const CHROME = process.env.CHROME_PATH || [
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
  "/Applications/Chromium.app/Contents/MacOS/Chromium",
  "/usr/bin/google-chrome",
  "/usr/bin/chromium",
  "/usr/bin/chromium-browser",
].find((p) => existsSync(p));
if (!CHROME) throw new Error("Chrome not found; set CHROME_PATH");

const PORT = Number(process.env.CDP_PORT || 9335);
const SERVER_PORT = Number(process.env.STAGE_PORT || 8767);
const WIDTH = Number(process.env.STAGE_WIDTH || 1600);
const HEIGHT = Number(process.env.STAGE_HEIGHT || 1000);

rmSync(outDir, { recursive: true, force: true });
mkdirSync(outDir, { recursive: true });
const profile = join(tmpdir(), "phoneheadset-teaser-" + scene);
rmSync(profile, { recursive: true, force: true });

const chrome = spawn(CHROME, [
  "--headless=new",
  `--remote-debugging-port=${PORT}`,
  `--window-size=${WIDTH},${HEIGHT}`,
  "--hide-scrollbars",
  "--force-device-scale-factor=1",
  `--user-data-dir=${profile}`,
  "--autoplay-policy=no-user-gesture-required",
  "--force-color-profile=srgb",
  "--lang=en-US",
  "about:blank",
], { stdio: "ignore" });

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let target;
for (let i = 0; i < 50 && !target; i++) {
  await sleep(200);
  try {
    const pages = await (await fetch(`http://127.0.0.1:${PORT}/json`)).json();
    target = pages.find((t) => t.type === "page");
  } catch {}
}
if (!target) {
  chrome.kill();
  throw new Error("Could not connect to Chrome CDP");
}

const ws = new WebSocket(target.webSocketDebuggerUrl);
let id = 0;
const pending = new Map();
const waiters = [];
ws.addEventListener("message", (ev) => {
  const m = JSON.parse(ev.data);
  if (m.id && pending.has(m.id)) {
    pending.get(m.id)(m);
    pending.delete(m.id);
  }
  if (m.method === "Runtime.exceptionThrown") {
    console.log("[exception]", m.params.exceptionDetails.exception?.description || m.params.exceptionDetails.text);
  }
  if (m.method === "Runtime.consoleAPICalled" && m.params.type === "error") {
    console.log("[console]", m.params.args.map((a) => a.value ?? a.description).join(" "));
  }
  for (const w of waiters.slice()) {
    if (w.method === m.method) {
      waiters.splice(waiters.indexOf(w), 1);
      w.res(m.params);
    }
  }
});
const send = (method, params = {}) =>
  new Promise((res) => {
    const i = ++id;
    pending.set(i, (m) => res(m.result ?? m));
    ws.send(JSON.stringify({ id: i, method, params }));
  });
const once = (method) => new Promise((res) => waiters.push({ method, res }));
const evalJs = async (expression) =>
  (await send("Runtime.evaluate", { expression, awaitPromise: true, returnByValue: true }))?.result?.value;
await new Promise((r) => ws.addEventListener("open", r));

const TIME_SCALE = `(() => {
  if (window.__slowed) return;
  window.__slowed = true;
  const K = ${K};
  const st = window.setTimeout, si = window.setInterval;
  window.setTimeout = (f, d = 0, ...a) => st(f, d * K, ...a);
  window.setInterval = (f, d = 0, ...a) => si(f, d * K, ...a);
  const pn = performance.now.bind(performance), t0 = pn();
  performance.now = () => t0 + (pn() - t0) / K;
  const raf = window.requestAnimationFrame.bind(window);
  window.requestAnimationFrame = (cb) => raf((ts) => cb(t0 + (ts - t0) / K));
  const RD = Date, real0 = RD.now(), d0 = new RD(2027, 0, 2, 14, 30, 0, 0).getTime();
  const now = () => d0 + (RD.now() - real0) / K;
  class D extends RD {
    constructor(...a) { a.length ? super(...a) : super(now()); }
    static now() { return now(); }
  }
  window.Date = D;
})();`;

await send("Page.enable");
await send("Runtime.enable");
await send("Animation.enable");
await send("Page.addScriptToEvaluateOnNewDocument", { source: TIME_SCALE });
await send("Emulation.setDeviceMetricsOverride", {
  width: WIDTH,
  height: HEIGHT,
  deviceScaleFactor: 1,
  mobile: false,
});

const loaded = once("Page.loadEventFired");
await send("Page.navigate", { url: `http://127.0.0.1:${SERVER_PORT}/stage.html?scene=${scene}` });
await loaded;
await sleep(900);

await send("Animation.setPlaybackRate", { playbackRate: 1 / K });
await send("Runtime.evaluate", { expression: "TEASER.run()" });

const start = Date.now();
const times = [];
let n = 0;
while ((Date.now() - start) / K < Number(maxSec) * 1000) {
  const f = await send("Page.captureScreenshot", { format: "jpeg", quality: 93 });
  const t = (Date.now() - start) / K;
  writeFileSync(join(outDir, `f${String(n).padStart(4, "0")}.jpg`), Buffer.from(f.data, "base64"));
  times.push(t);
  n++;
  if (n % 12 === 0 && (await evalJs("TEASER.done"))) break;
}

writeFileSync(join(outDir, "timing.txt"), times.map((t) => t.toFixed(1)).join("\n"));
const logs = await evalJs('LOG.join("\\n")');
if (logs) console.log(logs);
console.log(
  `${scene}: ${n} frames, ${(times.at(-1) / 1000).toFixed(2)}s scene time, ${(n / (times.at(-1) / 1000)).toFixed(1)} fps effective`,
);
ws.close();
chrome.kill();
process.exit(0);
