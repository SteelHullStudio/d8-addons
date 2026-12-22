// d8-concrete textures: made by tools/concrete-textures/make.js, 512x512, tiling without a seam, and wet, drying and
// cured told apart by brightness and gloss. Run from the repo root: node tests/d8-concrete_textures_test.js
'use strict';
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');

const root = path.join(__dirname, '..');
const M = require(path.join(root, 'tools', 'concrete-textures', 'make.js'));
const dir = path.join(root, 'resources', 'd8-concrete', 'textures');
let pass = 0, fail = 0;
const check = (ok, what) => { if (ok) pass++; else { fail++; console.log('FAIL ' + what); } };

function readPng(file) {
  const b = fs.readFileSync(file);
  let p = 8, w, h, type, idat = [];
  while (p < b.length) {
    const len = b.readUInt32BE(p), t = b.toString('latin1', p + 4, p + 8), d = b.subarray(p + 8, p + 8 + len);
    if (t === 'IHDR') { w = d.readUInt32BE(0); h = d.readUInt32BE(4); type = d[9]; if (d[8] !== 8) throw new Error('not 8 bit'); }
    if (t === 'IDAT') idat.push(d);
    p += 12 + len;
  }
  const ch = type === 6 ? 4 : 3, raw = zlib.inflateSync(Buffer.concat(idat)), px = Buffer.alloc(w * h * ch);
  for (let y = 0; y < h; y++) {
    if (raw[y * (w * ch + 1)] !== 0) throw new Error('filter type other than none');
    raw.copy(px, y * w * ch, y * (w * ch + 1) + 1, (y + 1) * (w * ch + 1));
  }
  return { w, h, type, ch, px, bytes: b };
}

const g = M.grain(M.SEED);
const made = { wet: M.makeState(g, 'wet'), drying: M.makeState(g, 'drying'), cured: M.makeState(g, 'cured') };
const files = {};
for (const st of ['wet', 'drying']) {
  for (const [map, ch] of [['d', 3], ['n', 4], ['s', 4]]) {
    const f = path.join(dir, `${st}_concrete_${map}.png`);
    check(fs.existsSync(f), `${f} exists`);
    if (!fs.existsSync(f)) continue;
    const img = readPng(f);
    files[st + map] = img;
    check(img.w === 512 && img.h === 512, `${st} ${map}: 512x512 (is ${img.w}x${img.h})`);
    check(img.ch === ch, `${st} ${map}: ${ch} channels`);
    // the file is exactly what the script makes from its seed (so it is ours, and anyone can make it again)
    check(img.bytes.equals(M.png(512, 512, ch, made[st][map])), `${st} ${map}: same bytes as make.js gives`);
  }
}

// tiling: the step across the edge is no bigger than the steps inside the picture
function seam(img) {
  const { w, h, ch, px } = img;
  const v = (x, y) => { let s = 0; for (let k = 0; k < Math.min(3, ch); k++) s += px[(y * w + x) * ch + k]; return s; };
  let inside = 0, n = 0, edgeX = 0, edgeY = 0;
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w - 1; x++) { inside += Math.abs(v(x, y) - v(x + 1, y)); n++; }
    edgeX += Math.abs(v(w - 1, y) - v(0, y));
  }
  for (let x = 0; x < w; x++) edgeY += Math.abs(v(x, h - 1) - v(x, 0));
  inside /= n; edgeX /= h; edgeY /= w;
  return Math.max(edgeX, edgeY) / inside;
}
for (const [k, img] of Object.entries(files)) {
  const r = seam(img);
  check(r < 1.3, `${k}: tiles without a seam (edge step ${r.toFixed(2)}x the inside step)`);
}

// a picture that does not tile is caught: the same check on a gradient fails
{
  const px = Buffer.alloc(64 * 64 * 3);
  for (let y = 0; y < 64; y++) for (let x = 0; x < 64; x++) px.fill(x * 4, (y * 64 + x) * 3, (y * 64 + x) * 3 + 3);
  check(seam({ w: 64, h: 64, ch: 3, px }) > 10, 'the seam check catches a gradient');
}

// the three states apart: brightness of the colour, gloss of the specular alpha
const mean = (buf, ch, k) => { let s = 0; for (let i = k; i < buf.length; i += ch) s += buf[i]; return s / (buf.length / ch); };
const lum = (st) => (mean(made[st].d, 3, 0) + mean(made[st].d, 3, 1) + mean(made[st].d, 3, 2)) / 3;
const gloss = (st) => mean(made[st].s, 4, 3);
check(lum('drying') - lum('wet') > 40, `drying lighter than wet (${lum('wet').toFixed(0)} / ${lum('drying').toFixed(0)})`);
check(lum('cured') - lum('drying') > 25, `cured lighter than drying (${lum('drying').toFixed(0)} / ${lum('cured').toFixed(0)})`);
check(gloss('wet') - gloss('drying') > 60, `wet glossier than drying (${gloss('wet').toFixed(0)} / ${gloss('drying').toFixed(0)})`);
check(gloss('drying') > gloss('cured'), `drying glossier than cured (${gloss('drying').toFixed(0)} / ${gloss('cured').toFixed(0)})`);
// wet has standing water: some of it is flat and very glossy; drying has none
const share = (st, f) => { let c = 0; const s = made[st].s; for (let i = 3; i < s.length; i += 4) if (f(s[i])) c++; return c / (s.length / 4); };
const pud = share('wet', (a) => a > 220);
check(pud > 0.05 && pud < 0.35, `wet: puddles cover ${(pud * 100).toFixed(0)} % (5..35)`);
check(share('drying', (a) => a > 220) === 0, 'drying: no standing water');

// relief of levelled fresh concrete (the first set looked like rough plaster: mean tilt 0.20 wet, 0.27 drying): wet
// at most about a third of that, drying about half; wet shines as a sheet (little change from pixel to pixel);
// puddles flat
function relief(st) {
  const n = made[st].n, s = made[st].s, S = 512;
  let tilt = 0, step = 0, pt = 0, pc = 0;
  for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) {
    const i = (y * S + x) * 4, j = (y * S + (x + 1) % S) * 4;
    const t = Math.hypot(n[i] / 127.5 - 1, n[i + 1] / 127.5 - 1);
    tilt += t; step += (Math.abs(n[i] - n[j]) + Math.abs(n[i + 1] - n[j + 1])) / 127.5;
    if (s[i + 3] > 220) { pt += t; pc++; }
  }
  return { tilt: tilt / S / S, step: step / S / S, puddle: pc ? pt / pc : 0 };
}
const rw = relief('wet'), rd = relief('drying');
check(rw.tilt < 0.07, `wet: relief at most about a third of the first set (mean tilt ${rw.tilt.toFixed(3)}, was 0.200)`);
check(rd.tilt > 0.1 && rd.tilt < 0.16, `drying: relief about half of the first set (mean tilt ${rd.tilt.toFixed(3)}, was 0.273)`);
check(rw.step < 0.5 * rd.step && rw.step < 0.06, `wet: a sheet, no sparks (normal step ${rw.step.toFixed(3)}, drying ${rd.step.toFixed(3)}, first set 0.154)`);
check(rw.puddle < 0.015, `wet: puddles are flat (mean tilt ${rw.puddle.toFixed(4)})`);

// normal maps: x in red and alpha alike, pointing out of the surface (blue high)
for (const st of ['wet', 'drying']) {
  const n = made[st].n;
  let same = true, out = 0;
  for (let i = 0; i < n.length; i += 4) { if (n[i] !== n[i + 3]) same = false; out += n[i + 2]; }
  check(same, `${st} normal: red and alpha hold the same x`);
  check(out / (n.length / 4) > 230, `${st} normal: points out of the surface`);
}

// the resource uses exactly these files
const cfg = fs.readFileSync(path.join(root, 'resources', 'd8-concrete', 'config.default.lua'), 'utf8');
for (const st of ['wet', 'drying']) for (const map of ['d', 'n', 's']) {
  check(cfg.includes(`'textures/${st}_concrete_${map}.png'`), `config.default.lua names textures/${st}_concrete_${map}.png`);
}
check(!/wet_concrete_|drying_concrete_/.test(fs.readFileSync(path.join(root, '.gitignore'), 'utf8')), 'the textures are not git-ignored');

console.log(`${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
