// Shared helpers for motion reels. Everything is a pure function of time.
const ASSETS = new URLSearchParams(location.search).get("assets");
const art = (n) => `${ASSETS}/${n}.png`;
const $ = (id) => document.getElementById(id);
const clamp = (v, a = 0, b = 1) => Math.max(a, Math.min(b, v));
const lerp = (a, b, p) => a + (b - a) * p;
const prog = (t, a, b) => clamp((t - a) / (b - a));
const outCubic = (p) => 1 - (1 - p) ** 3;
const inOut = (p) => (p < 0.5 ? 4 * p ** 3 : 1 - (-2 * p + 2) ** 3 / 2);
const spring = (t, start, k = 9, w = 13) => (t <= start ? 0 : 1 - Math.exp(-k * (t - start)) * Math.cos(w * (t - start)));
const loadImages = (names) => Promise.all(names.map((n) => new Promise((ok, no) => {
  const i = new Image(); i.onload = () => i.decode().then(() => ok(i)); i.onerror = () => no(new Error("missing asset " + n)); i.src = art(n);
})));

// ---- Ink Well Keeper look: the in-app LorcanaBackground gradient, gold sparkles, ink ribbon ----
const INK = { amber: "#f5b301", amethyst: "#9b51e0", emerald: "#2eb872", ruby: "#e5383b", sapphire: "#2d8cff", steel: "#a9b4c0", gold: "#ffd700" };
const rand = (n) => { const v = Math.sin(n * 127.1 + 11.7) * 43758.5453; return v - Math.floor(v); };
function sparkle(c, x, y, r, alpha) {
  c.globalAlpha = alpha; c.fillStyle = "#ffd700"; c.beginPath();
  for (let k = 0; k < 8; k++) { const a = (k * Math.PI) / 4, d = k % 2 ? r * 0.16 : r; c.lineTo(x + Math.cos(a) * d, y + Math.sin(a) * d); }
  c.closePath(); c.fill(); c.globalAlpha = 1;
}
/** Paints the brand backdrop. o: {ink, y (ribbon height), amp, width, sparkles, clear (skip the gradient), draw (0-1, how far the ribbon is drawn)} */
function brandBackdrop(canvas, t, o = {}) {
  const c = canvas.getContext("2d"), W = canvas.width, H = canvas.height;
  const { ink = INK.amethyst, y = H * 0.84, amp = 90, width = 16, sparkles = 46, clear = false, draw = 1 } = o;
  c.clearRect(0, 0, W, H);
  if (!clear) {
    const g = c.createLinearGradient(0, 0, W, H); g.addColorStop(0, "#0d1a33"); g.addColorStop(0.5, "#24103a"); g.addColorStop(1, "#0d1a33");
    c.fillStyle = g; c.fillRect(0, 0, W, H);
    const r = c.createRadialGradient(W / 2, H * 0.48, 0, W / 2, H * 0.48, 900); r.addColorStop(0, "#8033cc66"); r.addColorStop(1, "#8033cc00");
    c.fillStyle = r; c.fillRect(0, 0, W, H);
  }
  if (draw > 0) {
    const at = (x, off) => y + off + Math.sin(x / 210 + t * 1.5) * amp + Math.sin(x / 95 - t * 1.1) * amp * 0.28;
    const strand = (off, w, color, blur, alpha) => {
      c.save(); c.globalAlpha = alpha; c.strokeStyle = color; c.lineWidth = w; c.lineCap = "round"; c.shadowColor = ink; c.shadowBlur = blur; c.beginPath();
      for (let x = -40; x <= (W + 80) * draw - 40; x += 12) c.lineTo(x, at(x, off)); c.stroke(); c.restore();
    };
    strand(0, width * 2.6, ink, 90, 0.35); strand(0, width, ink, 40, 1); strand(-width * 0.18, width * 0.28, "#ffffff", 0, 0.55); strand(width * 2.2, width * 0.3, "#ffd700", 14, 0.8);
  }
  for (let i = 0; i < sparkles; i++) {
    const drift = (rand(i + 90) * H - t * (12 + 26 * rand(i + 5)) + H * 10) % H, tw = 0.5 + 0.5 * Math.sin(t * (1.5 + 2.5 * rand(i + 40)) + i);
    sparkle(c, rand(i) * W, drift, i % 3 ? 4 + 5 * rand(i + 7) : 14 + 14 * rand(i + 7), (i % 3 ? 0.55 : 0.9) * (0.2 + 0.8 * tw));
  }
}
/** Gold sparkles bursting from (x, y), v seconds after they start. */
function sparkleBurst(canvas, v, x, y, n = 34) {
  if (v < 0 || v > 1.1) return; const c = canvas.getContext("2d"), p = outCubic(v / 1.1);
  for (let i = 0; i < n; i++) { const a = rand(i + 3) * 6.283, d = (260 + 620 * rand(i + 21)) * p; sparkle(c, x + Math.cos(a) * d, y + Math.sin(a) * d, 12 + 24 * rand(i + 33), (1 - v / 1.1)); }
}
