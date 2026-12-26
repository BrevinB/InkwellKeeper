// Renders a motion reel (an HTML page with a pure `seek(t)`) to a 1080x1920 mp4.
//   node render.mjs <page.html> <assets dir> <out.mp4> [--audio track.m4a] [--stills 0,1.5,3 <dir>] [--spec spec.json] [--workers 3]
// The page sets window.DURATION, window.seek(t), window.ready (a promise) and optionally
// window.SFX = [{t, kind: "tick" | "pop" | "hit"}]. No dependencies: Chrome over CDP + ffmpeg.
import { spawn } from "node:child_process";
import { readFileSync, mkdtempSync, rmSync, writeFileSync, mkdirSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { pathToFileURL } from "node:url";

const [page, assets, out, ...rest] = process.argv.slice(2);
const opt = (n) => { const i = rest.indexOf("--" + n); return i < 0 ? null : rest[i + 1]; };
const FPS = 30, WORKERS = Number(opt("workers") ?? 3);
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const work = mkdtempSync(join(tmpdir(), "iwk-motion-"));
const browsers = [];
// One Chrome per worker: a browser only paints its front tab, so captures in other tabs hang.
const launch = () => { const c = spawn(CHROME, ["--headless=new", "--remote-debugging-port=0", `--user-data-dir=${join(work, "profile" + browsers.length)}`,
  "--allow-file-access-from-files", "--hide-scrollbars", "--no-first-run", "--force-color-profile=srgb",
  "--disable-background-timer-throttling", "--disable-renderer-backgrounding", "about:blank"], { stdio: ["ignore", "ignore", "pipe"] }); browsers.push(c); return c; };

const run = (cmd, args) => new Promise((ok, no) => {
  const p = spawn(cmd, args, { stdio: ["ignore", "ignore", "pipe"] }); let err = "";
  p.stderr.on("data", (d) => (err += d)); p.on("close", (c) => (c ? no(new Error(`${cmd}: ${err.slice(-600)}`)) : ok()));
});

async function connect(url) {
  const ws = new WebSocket(url); await new Promise((ok, no) => { ws.onopen = ok; ws.onerror = no; });
  let id = 0; const wait = new Map();
  ws.onmessage = (e) => { const m = JSON.parse(e.data); const w = wait.get(m.id); if (w) { wait.delete(m.id); m.error ? w[1](new Error(m.error.message)) : w[0](m.result); } };
  return (method, params = {}) => new Promise((ok, no) => { const n = ++id, timer = setTimeout(() => { wait.delete(n); no(new Error(`${method} timed out`)); }, 30000);
    wait.set(n, [(v) => { clearTimeout(timer); ok(v); }, (e) => { clearTimeout(timer); no(e); }]); ws.send(JSON.stringify({ id: n, method, params })); });
}

try {
  const url = `${pathToFileURL(resolve(page))}?assets=${encodeURIComponent(pathToFileURL(resolve(assets)).href)}`;
  const openTab = async () => {
    const chrome = launch();
    const wsUrl = await new Promise((ok, no) => {
    let buf = ""; const timer = setTimeout(() => no(new Error("Chrome did not start")), 20000);
    chrome.stderr.on("data", (d) => { buf += d; const m = buf.match(/ws:\/\/\S+/); if (m) { clearTimeout(timer); ok(m[0]); } });
  });
  const port = new URL(wsUrl).port;
    const t = await (await fetch(`http://127.0.0.1:${port}/json/new?about:blank`, { method: "PUT" })).json();
    const cdp = await connect(t.webSocketDebuggerUrl);
    await cdp("Emulation.setDeviceMetricsOverride", { width: 1080, height: 1920, deviceScaleFactor: 1, mobile: false });
    await cdp("Page.enable");
    if (opt("spec")) await cdp("Page.addScriptToEvaluateOnNewDocument", { source: `window.SPEC = ${readFileSync(opt("spec"), "utf8")};` }); await cdp("Page.navigate", { url });
    const js = async (expression) => {
      const r = await cdp("Runtime.evaluate", { expression, awaitPromise: true, returnByValue: true });
      if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description ?? r.exceptionDetails.text);
      return r.result.value;
    };
    for (let i = 0; !(await js("!!window.ready && !!window.seek")); i++) {
      if (i > 100) throw new Error("page never set window.ready/seek"); await new Promise((r) => setTimeout(r, 100));
    }
    await js("window.ready.then(() => document.fonts.ready).then(() => 1)");
    return { js, async shot(t, file) {
      await js(`window.seek(${t})`);
      const { data } = await cdp("Page.captureScreenshot", { format: "jpeg", quality: 95 });
      writeFileSync(file, Buffer.from(data, "base64"));
    } };
  };

  const stills = opt("stills");
  if (stills) {
    const dir = rest[rest.indexOf("--stills") + 2]; mkdirSync(dir, { recursive: true });
    const tab = await openTab();
    for (const [i, t] of stills.split(",").entries()) await tab.shot(Number(t), join(dir, `${String(i).padStart(2, "0")}.jpg`));
  } else {
    const tabs = await Promise.all(Array.from({ length: WORKERS }, openTab));
    const duration = Number(opt("duration") ?? (await tabs[0].js("window.DURATION"))), sfx = (await tabs[0].js("window.SFX")) ?? [];
    const total = Math.round(duration * FPS); let next = 0;
    await Promise.all(tabs.map(async (tab) => { while (next < total) { const n = next++; await tab.shot(n / FPS, join(work, `f${String(n).padStart(5, "0")}.jpg`)); } }));
    const audio = opt("audio"), args = ["-y", "-loglevel", "error", "-framerate", String(FPS), "-i", join(work, "f%05d.jpg")];
    const mix = [], filters = [];
    if (audio) { args.push("-i", audio); filters.push(`[1:a]volume=0.8,afade=t=in:d=0.15,afade=t=out:st=${duration - 1}:d=1[m]`); mix.push("[m]"); }
    const tone = { tick: ["0.35*sin(2*PI*1300*t)*exp(-60*t)", 0.12], pop: ["0.4*sin(2*PI*(420+1800*t)*t)*exp(-35*t)", 0.16], hit: ["0.7*sin(2*PI*(60+70*exp(-20*t))*t)*exp(-7*t)", 0.6] };
    sfx.forEach((s, i) => { const [e, d] = tone[s.kind]; filters.push(`aevalsrc='${e}':d=${d}:s=44100,adelay=${Math.round(s.t * 1000)}:all=1[s${i}]`); mix.push(`[s${i}]`); });
    if (mix.length) { filters.push(`${mix.join("")}amix=inputs=${mix.length}:normalize=0:duration=longest,alimiter=limit=0.9,aformat=channel_layouts=stereo[a]`); args.push("-filter_complex", filters.join(";"), "-map", "0:v", "-map", "[a]", "-c:a", "aac", "-b:a", "192k"); }
    const part = join(work, "out.mp4");
    await run("ffmpeg", [...args, "-t", String(duration), "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-vf", "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-movflags", "+faststart", part]);
    await run("cp", [part, out]);
    console.log(`${out}  ${duration}s  ${total} frames`);
  }
} finally {
  await Promise.all(browsers.map((c) => new Promise((r) => { if (c.exitCode !== null) return r(); c.on("close", r); c.kill(); })));
  rmSync(work, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
}
process.exit(process.exitCode ?? 0);
