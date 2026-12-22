#!/usr/bin/env node
// The d8-concrete block textures, made from noise (nothing is read from any picture):
//   node tools/concrete-textures/make.js [out dir] [--preview file.png]
// Writes wet_concrete_{d,n,s}.png and drying_concrete_{d,n,s}.png (512x512) into the out dir
// (default resources/d8-concrete/textures). The same seed gives the same files, byte for byte.
//
// Maps, as Day8Core's RegisterBlockTexture puts them into the game's block texture arrays:
//   _d  colour, RGB (sRGB)
//   _n  normal, RGBA: x in red and in alpha, y in green (up), z in blue, so it reads the same whether the shader
//       takes x from red or from alpha
//   _s  specular, RGBA: specular level in RGB, gloss (smoothness) in alpha
// Every noise is periodic over the 512 pixels, so the textures tile without a seam.
// All three states share one grain: wet is dark and glossy with standing puddles, drying is mid grey with damp
// patches and little gloss, cured (only in the preview: in the game cured concrete shows the block's own texture)
// is light and dull. The surface is levelled fresh concrete: fine grain, a few pits and shallow trowel marks. On wet
// concrete a film of water fills the grain, so its normal map comes from the film (trowel marks, pits, broad
// unevenness): it shines as one sheet with soft breaks; puddles are flat.
'use strict';
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');

const SIZE = 512;
const SEED = 8128;

// ---------- periodic noise ----------
function hash(x, y, s) {
  let h = Math.imul(x, 374761393) ^ Math.imul(y, 668265263) ^ Math.imul(s, 1442695041);
  h = Math.imul(h ^ (h >>> 13), 1274126177);
  h ^= h >>> 16;
  return (h >>> 0) / 4294967296;
}
const fade = (t) => t * t * t * (t * (t * 6 - 15) + 10);
const mod = (a, n) => ((a % n) + n) % n;

// value noise with `cells` lattice cells across the texture (cellsY down it, default the same), wrapping at the edge
function vnoise(px, py, cells, s, cellsY = cells) {
  const u = (px / SIZE) * cells, v = (py / SIZE) * cellsY;
  const x0 = Math.floor(u), y0 = Math.floor(v);
  const fx = fade(u - x0), fy = fade(v - y0);
  const xa = mod(x0, cells), xb = mod(x0 + 1, cells), ya = mod(y0, cellsY), yb = mod(y0 + 1, cellsY);
  const a = hash(xa, ya, s), b = hash(xb, ya, s), c = hash(xa, yb, s), d = hash(xb, yb, s);
  return a + (b - a) * fx + (c - a) * fy + (a - b - c + d) * fx * fy;
}
function fbm(px, py, cells, octaves, s) {
  let sum = 0, amp = 1, norm = 0;
  for (let o = 0; o < octaves; o++) {
    sum += amp * vnoise(px, py, cells << o, s + o * 101);
    norm += amp; amp *= 0.5;
  }
  return sum / norm;
}
// cellular: distance to the nearest of one random point per cell (in cells), with that point's random value
function cells2(px, py, cells, s) {
  const u = (px / SIZE) * cells, v = (py / SIZE) * cells;
  const cx = Math.floor(u), cy = Math.floor(v);
  let best = 9, val = 0;
  for (let j = -1; j <= 1; j++) for (let i = -1; i <= 1; i++) {
    const gx = cx + i, gy = cy + j, wx = mod(gx, cells), wy = mod(gy, cells);
    const dx = gx + hash(wx, wy, s) - u, dy = gy + hash(wx, wy, s + 7) - v;
    const d = Math.sqrt(dx * dx + dy * dy);
    if (d < best) { best = d; val = hash(wx, wy, s + 13); }
  }
  return [best, val];
}
const smooth = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); };
const clamp8 = (x) => Math.max(0, Math.min(255, Math.round(x)));

// ---------- the shared grain ----------
function grain(seed) {
  const N = SIZE * SIZE;
  const height = new Float32Array(N), film = new Float32Array(N), tone = new Float32Array(N), pore = new Float32Array(N);
  const puddle = new Float32Array(N), damp = new Float32Array(N);
  for (let y = 0; y < SIZE; y++) for (let x = 0; x < SIZE; x++) {
    const i = y * SIZE + x;
    const mottle = fbm(x, y, 4, 5, seed);            // large cloudy variation of the trowelled surface
    const fine = fbm(x, y, 128, 2, seed + 1000);     // fine sand grain
    // shallow trowel marks: long streaks across, gently curved by a broad noise (a periodic shift keeps the tiling)
    const bend = (fbm(x, y, 2, 3, seed + 6000) - 0.5) * 60;
    const trowel = vnoise(x, mod(y + bend, SIZE), 3, seed + 7000, 16);
    const [ad, av] = cells2(x, y, 24, seed + 2000);  // aggregate stones just under the surface
    const stone = av > 0.55 ? smooth(0.42, 0.18, ad) : 0;
    const [pd, pv] = cells2(x, y, 48, seed + 3000);  // air pores
    const p = pv > 0.93 ? smooth(0.12 + 0.1 * (pv - 0.93), 0.03, pd) : 0;   // a few pits
    tone[i] = (mottle - 0.5) * 0.22 + (fine - 0.5) * 0.18 + stone * (av - 0.775) * 0.5;
    pore[i] = p;
    // levelled: the grain and the trowel marks give the relief, the stones just under the surface barely show
    height[i] = 0.12 * mottle + 0.4 * fine + 0.08 * stone + 0.1 * trowel - 0.7 * p;
    // under a film of water the sand grain is filled in: what still breaks the sheen are the trowel marks and pits
    film[i] = 0.2 * mottle + 0.03 * fine + 0.015 * stone + 0.06 * trowel - 0.7 * p;
    // puddles sit in the low parts of a broad noise; damp patches are broader and softer
    puddle[i] = smooth(0.7, 0.74, fbm(x, y, 3, 4, seed + 4000) + 0.12 * (0.5 - mottle));
    damp[i] = smooth(0.48, 0.66, fbm(x, y, 4, 4, seed + 5000));
  }
  return { height, film, tone, pore, puddle, damp };
}

// ---------- one state ----------
const STATES = {
  //       colour (sRGB) of the dry part,  how much the patches darken, normal strength, specular level, gloss
  wet: { base: [60, 61, 63], patch: 'puddle', patchDark: 0.68, bump: 0.7, relief: 'film', flatten: 0.92, spec: [70, 125], gloss: [185, 238] },
  drying: { base: [132, 131, 127], patch: 'damp', patchDark: 0.82, bump: 0.205, flatten: 0, spec: [38, 55], gloss: [64, 110] },
  cured: { base: [170, 168, 162], patch: null, patchDark: 1, bump: 0.205, flatten: 0, spec: [26, 26], gloss: [28, 28] },
};

function makeState(g, name) {
  const st = STATES[name];
  const N = SIZE * SIZE;
  const d = Buffer.alloc(N * 3), n = Buffer.alloc(N * 4), s = Buffer.alloc(N * 4);
  const H = g[st.relief || 'height'];
  for (let y = 0; y < SIZE; y++) for (let x = 0; x < SIZE; x++) {
    const i = y * SIZE + x;
    const m = st.patch ? g[st.patch][i] : 0;
    // colour: the grain's tone, pores darker, the patch darker (and a little cooler when it is water)
    const k = (1 + g.tone[i]) * (1 - 0.45 * g.pore[i]) * (1 - (1 - st.patchDark) * m);
    d[i * 3] = clamp8(st.base[0] * k * (1 - 0.04 * m));
    d[i * 3 + 1] = clamp8(st.base[1] * k);
    d[i * 3 + 2] = clamp8(st.base[2] * k * (1 + 0.03 * m));
    // normal from the height, wrapping at the edges; standing water is flat
    const l = H[y * SIZE + mod(x - 1, SIZE)], r = H[y * SIZE + mod(x + 1, SIZE)];
    const u = H[mod(y - 1, SIZE) * SIZE + x], b = H[mod(y + 1, SIZE) * SIZE + x];
    const flat = 1 - st.flatten * m;
    let nx = -(r - l) * st.bump * 8 * flat, ny = (b - u) * st.bump * 8 * flat, nz = 1;
    const len = Math.sqrt(nx * nx + ny * ny + nz * nz); nx /= len; ny /= len; nz /= len;
    const ex = clamp8((nx * 0.5 + 0.5) * 255);
    n[i * 4] = ex; n[i * 4 + 1] = clamp8((ny * 0.5 + 0.5) * 255); n[i * 4 + 2] = clamp8((nz * 0.5 + 0.5) * 255); n[i * 4 + 3] = ex;
    // specular: level and gloss rise in the patch; pores hold no shine
    const lv = (st.spec[0] + (st.spec[1] - st.spec[0]) * m) * (1 - 0.5 * g.pore[i]);
    const gl = (st.gloss[0] + (st.gloss[1] - st.gloss[0]) * m) * (1 - 0.4 * g.pore[i]);
    s[i * 4] = s[i * 4 + 1] = s[i * 4 + 2] = clamp8(lv);
    s[i * 4 + 3] = clamp8(gl);
  }
  return { d, n, s };
}

// ---------- PNG ----------
const CRC = (() => { const t = new Int32Array(256); for (let i = 0; i < 256; i++) { let c = i; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; t[i] = c; } return t; })();
function crc32(buf) { let c = -1; for (let i = 0; i < buf.length; i++) c = CRC[(c ^ buf[i]) & 255] ^ (c >>> 8); return (c ^ -1) >>> 0; }
function chunk(type, data) {
  const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
  const td = Buffer.concat([Buffer.from(type), data]);
  const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(td));
  return Buffer.concat([len, td, crc]);
}
function png(w, h, channels, pixels) {
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4); ihdr[8] = 8; ihdr[9] = channels === 4 ? 6 : 2;
  const raw = Buffer.alloc((w * channels + 1) * h);
  for (let y = 0; y < h; y++) { raw[y * (w * channels + 1)] = 0; pixels.copy(raw, y * (w * channels + 1) + 1, y * w * channels, (y + 1) * w * channels); }
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr),
    chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]);
}

// ---------- preview: colour above, lit below (a low sun from the upper left), wet | drying | cured ----------
const toLin = (c) => { c /= 255; return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4); };
const toSrgb = (c) => clamp8(255 * (c <= 0.0031308 ? 12.92 * c : 1.055 * Math.pow(c, 1 / 2.4) - 0.055));
function preview(maps) {
  const T = 256, W = T * 3 + 8, Hh = T * 2 + 4, out = Buffer.alloc(W * Hh * 3, 255);
  let L = [-0.45, 0.55, 0.7]; const ll = Math.hypot(...L); L = L.map((v) => v / ll);
  // the shine: the bright sky reflected near the mirror direction, as a wet slab catches it when you look along it
  const Hv = [-0.06, 0.09, 1]; const hl = Math.hypot(...Hv); const Hn = Hv.map((v) => v / hl);
  maps.forEach((m, col) => {
    for (let y = 0; y < T; y++) for (let x = 0; x < T; x++) {
      const i = (y * 2) * SIZE + x * 2; // 2x2 pixels averaged
      const at = (buf, ch, k) => (buf[i * ch + k] + buf[(i + 1) * ch + k] + buf[(i + SIZE) * ch + k] + buf[(i + SIZE + 1) * ch + k]) / 4;
      const c = [at(m.d, 3, 0), at(m.d, 3, 1), at(m.d, 3, 2)];
      const ox = col * (T + 4);
      let o = (y * W + ox + x) * 3; out[o] = clamp8(c[0]); out[o + 1] = clamp8(c[1]); out[o + 2] = clamp8(c[2]);
      const nx = at(m.n, 4, 0) / 127.5 - 1, ny = at(m.n, 4, 1) / 127.5 - 1, nz = at(m.n, 4, 2) / 127.5 - 1;
      const ndl = Math.max(0, nx * L[0] + ny * L[1] + nz * L[2]), ndh = Math.max(0, nx * Hn[0] + ny * Hn[1] + nz * Hn[2]);
      const gloss = at(m.s, 4, 3) / 255, lvl = at(m.s, 4, 0) / 255;
      const ex = 4 + gloss * gloss * 400;
      const spec = lvl * 0.35 * Math.pow(ndh, ex) * (ex + 8) / 8 / 6;
      o = ((y + T + 4) * W + ox + x) * 3;
      for (let k = 0; k < 3; k++) out[o + k] = toSrgb(toLin(c[k]) * (0.18 + 0.95 * ndl) + spec);
    }
  });
  return png(W, Hh, 3, out);
}

function main() {
  const args = process.argv.slice(2);
  const pi = args.indexOf('--preview');
  const previewFile = pi >= 0 ? args.splice(pi, 2)[1] : null;
  const outDir = args[0] || path.join(__dirname, '..', '..', 'resources', 'd8-concrete', 'textures');
  const g = grain(SEED);
  const maps = { wet: makeState(g, 'wet'), drying: makeState(g, 'drying'), cured: makeState(g, 'cured') };
  fs.mkdirSync(outDir, { recursive: true });
  for (const name of ['wet', 'drying']) {
    const m = maps[name];
    fs.writeFileSync(path.join(outDir, `${name}_concrete_d.png`), png(SIZE, SIZE, 3, m.d));
    fs.writeFileSync(path.join(outDir, `${name}_concrete_n.png`), png(SIZE, SIZE, 4, m.n));
    fs.writeFileSync(path.join(outDir, `${name}_concrete_s.png`), png(SIZE, SIZE, 4, m.s));
  }
  if (previewFile) fs.writeFileSync(previewFile, preview([maps.wet, maps.drying, maps.cured]));
  console.log('concrete textures written to ' + outDir + (previewFile ? ', preview ' + previewFile : ''));
}

module.exports = { SIZE, SEED, grain, makeState, png };
if (require.main === module) main();
