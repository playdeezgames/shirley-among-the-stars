// OpenGame art from build/opengame at 1920x1080, driving headless Chrome over the DevTools protocol. The
// gallery shots replay the scenes of tools/shots.js; the banner is drawn with the page's own shapes and font.
// Run through tools/make_art.sh. Uploads nothing.
import { spawn } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const PORT = 8123, CDP = 8691;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const profile = mkdtempSync(join(tmpdir(), "shirley-shots-"));
const server = spawn("python3", ["-m", "http.server", "-d", "build/opengame", String(PORT)], { stdio: "ignore" });
const chrome = spawn("google-chrome", ["--headless", `--user-data-dir=${profile}`, "--disable-gpu", "--hide-scrollbars",
  `--remote-debugging-port=${CDP}`, "about:blank"], { stdio: "ignore" });
let ws, nextId = 1;
const pending = new Map();
const send = (method, params = {}) => new Promise((resolve, reject) => {
  pending.set(nextId, { resolve, reject });
  ws.send(JSON.stringify({ id: nextId++, method, params }));
});
const run = async (expression) => {
  const r = await send("Runtime.evaluate", { expression, awaitPromise: true, returnByValue: true });
  if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description ?? r.exceptionDetails.text);
  return r.result.value;
};
const shot = async (name) => {
  const { data } = await send("Page.captureScreenshot", { format: "png" });
  writeFileSync(`assets/opengame/${name}.png`, Buffer.from(data, "base64"));
  console.log(`assets/opengame/${name}.png`);
};
try {
  for (let i = 0; i < 50 && !ws; i++) {
    try {
      const page = (await (await fetch(`http://127.0.0.1:${CDP}/json`)).json()).find((p) => p.type === "page");
      if (page) ws = new WebSocket(page.webSocketDebuggerUrl);
    } catch {}
    if (!ws) await sleep(200);
  }
  if (ws.readyState !== WebSocket.OPEN) await new Promise((r) => ws.addEventListener("open", r));
  ws.addEventListener("message", (e) => {
    const m = JSON.parse(e.data), p = pending.get(m.id);
    if (!p) return;
    pending.delete(m.id);
    m.error ? p.reject(new Error(m.error.message)) : p.resolve(m.result);
  });
  await send("Page.enable");
  await send("Emulation.setDeviceMetricsOverride", { width: 1920, height: 1080, deviceScaleFactor: 1, mobile: false });
  const scenes = readFileSync("tools/shots.js", "utf8");
  for (const [n, name] of [[1, "shot-1-title"], [2, "shot-2-correction"], [3, "shot-3-call-them"], [4, "shot-4-purge"]]) {
    await send("Page.navigate", { url: `http://127.0.0.1:${PORT}/?${n}#${n}` });
    await sleep(1200);
    await run(scenes);
    await sleep(100);
    await shot(name);
  }
  // The banner: the page's canvas borrowed for one 240 by 135 picture at 8x.
  const png = await run(`(() => {
    cv.width = 1920; cv.height = 1080;
    ctx.setTransform(8, 0, 0, 8, 0, 0);
    ctx.imageSmoothingEnabled = false;
    rect(0, 0, 240, 135, "#0d0b1a");
    let h = 7;
    const next = () => (h = (h * 48271) % 2147483647);
    for (let i = 0; i < 110; i++) rect(next() % 240, next() % 135, 1, 1, next() % 3 ? "#6a6480" : "#c8c0e0");
    drawBitmapText(120, 38, "SHIRLEY", 0xe07b28, 5, true);
    drawBitmapText(120, 56, "among the stars", 0xd9a92b, 2, true);
    const people = (list, k, y) => { // k: size; y: the floor
      ctx.save(); ctx.scale(k, k);
      for (const [x, f] of list) f(x / k, y / k - 12);
      ctx.restore();
    };
    rect(0, 118, 240, 17, "#8c7d68"); rect(0, 118, 240, 1, "#e07b28");
    ctx.save(); ctx.translate(120, 87); ctx.scale(1.35, 1.35); face(0, 0, 1, 0); ctx.restore();
    const crew = (b, s, hr, hc, g, dir) => (x, y) => figure(x, y, b, s, hr, hc, g, dir, 0);
    people([[6, crew(0, 0, 2, 1, false, 3)], [38, crew(4, 2, 3, 0, false, 3)], [70, crew(1, 1, 1, 2, true, 3)],
            [142, crew(5, 3, 4, 3, false, 2)], [174, crew(2, 0, 0, 0, true, 2)], [206, crew(3, 2, 2, 4, false, 2)]], 2.4, 128);
    people([[106, (x, y) => alien(x, y, 0, 0)]], 2.4, 133);
    return cv.toDataURL("image/png").split(",")[1];
  })()`);
  writeFileSync("assets/opengame/banner.png", Buffer.from(png, "base64"));
  console.log("assets/opengame/banner.png");
} finally {
  ws?.close();
  const gone = new Promise((r) => chrome.once("exit", r));
  chrome.kill();
  await gone;
  rmSync(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
  server.kill();
}
