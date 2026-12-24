// Draws the icons of the Christmas Decorations from Day8's own figures of light, so that an icon shows what you get.
//   node tools/christmas/icons/decorations.js <day8-core checkout> [git ref]      needs ImageMagick (magick)
'use strict';
const { execFileSync } = require('child_process');
const fs = require('fs'), path = require('path'), os = require('os');
const core = process.argv[2], ref = process.argv[3] || 'origin/main';
if (!core) { console.error('usage: decorations.js <day8-core checkout> [git ref]'); process.exit(1); }
const out = path.join(__dirname, '../../../resources/d8-christmas/icons');
const figure = (n) => JSON.parse(execFileSync('git', ['-C', core, 'show', `${ref}:src/Day8Core/Assets/Lights/${n}.json`], { encoding: 'utf8' }));

const BIG = 640;            // drawn large, then made 160 x 160

function curve(pts, closed) {
  const p = pts.map((q) => [q[0], q[1]]), n = p.length, res = [];
  if (n < 3) return p;
  const at = (i) => closed ? p[(i + n) % n] : p[Math.max(0, Math.min(n - 1, i))];
  for (let i = 0; i < (closed ? n : n - 1); i++) for (let k = 0; k < 8; k++) {
    const t = k / 8, a = at(i - 1), b = at(i), c = at(i + 1), d = at(i + 2);
    res.push([0, 1].map((x) => 0.5 * (2 * b[x] + (c[x] - a[x]) * t + (2 * a[x] - 5 * b[x] + 4 * c[x] - d[x]) * t * t + (3 * b[x] - a[x] - 3 * c[x] + d[x]) * t * t * t)));
  }
  res.push(closed ? p[0] : p[n - 1]);
  return res;
}
function along(pts, step) {
  const res = [];
  let left = 0;
  for (let i = 1; i < pts.length; i++) {
    const [ax, ay] = pts[i - 1], [bx, by] = pts[i], len = Math.hypot(bx - ax, by - ay);
    let d = left;
    for (; d <= len; d += step) res.push([ax + (bx - ax) * d / (len || 1), ay + (by - ay) * d / (len || 1)]);
    left = d - len;
  }
  return res;
}

// parts: { fig, box: [x0, y0, x1, y1] in the icon (0-1, from the top left) }
function draw(name, parts, extra = []) {
  const lines = [], dots = [];
  for (const { fig, box } of parts) {
    const all = fig.strokes.flatMap((s) => s.points);
    const x0 = Math.min(...all.map((p) => p[0])), x1 = Math.max(...all.map((p) => p[0]));
    const y0 = Math.min(...all.map((p) => p[1])), y1 = Math.max(...all.map((p) => p[1]));
    const bw = (box[2] - box[0]) * BIG, bh = (box[3] - box[1]) * BIG, scale = Math.min(bw / (x1 - x0), bh / (y1 - y0));
    const ox = box[0] * BIG + (bw - (x1 - x0) * scale) / 2, oy = box[1] * BIG + (bh - (y1 - y0) * scale) / 2;
    const put = ([x, y]) => [ox + (x - x0) * scale, oy + (y1 - y) * scale];
    for (const s of fig.strokes) {
      const colour = fig.colors[(s.color || 1) - 1] || fig.colors[0];
      let pts = s.smooth ? curve(s.points, s.closed) : s.points.map((p) => [p[0], p[1]]);
      if (s.closed && !s.smooth) pts.push(pts[0]);
      if (s.kind === 'bulbs') {
        const every = Math.max(s.spacing || 0.1, 26 / scale);
        for (const p of along(pts, every)) dots.push([...put(p), Math.max(8, (s.width || 0.05) * scale * 0.6), colour]);
      } else lines.push([pts.map(put), s.kind === 'wire' ? 4 : Math.max(11, (s.width || 0.04) * scale * 1.1), s.kind === 'wire' ? '#5d6670' : colour, s.kind === 'wire']);
    }
  }
  for (const e of extra) (e.r ? dots : lines).push(e.r ? [e.x, e.y, e.r, e.c] : [e.pts, e.w, e.c, e.plain]);
  const layer = (grow, light, wires) => {
    const cmd = [];
    for (const [pts, w, c, plain] of lines) {
      if (plain && !wires) continue;
      cmd.push('fill none', `stroke ${light && !plain ? '#ffffff' : c}`, `stroke-width ${plain ? w : w * grow}`, 'stroke-linecap round', 'stroke-linejoin round',
        'polyline ' + pts.map((p) => p.map((v) => v.toFixed(1)).join(',')).join(' '));
    }
    for (const [x, y, r, c] of dots) cmd.push('stroke none', `fill ${light ? '#ffffff' : c}`, `circle ${x.toFixed(1)},${y.toFixed(1)} ${(x + r * grow).toFixed(1)},${y.toFixed(1)}`);
    return cmd.join('\n');
  };
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'deco-'));
  const f = (n, t) => { fs.writeFileSync(path.join(tmp, n), t); return '@' + path.join(tmp, n); };
  const blank = ['-size', `${BIG}x${BIG}`, 'xc:none'];
  try {
    execFileSync('magick', [
      '(', ...blank, '-draw', f('glow', layer(2.6, false, false)), '-blur', '0x20', '-channel', 'A', '-evaluate', 'multiply', '0.75', '+channel', ')',
      '(', ...blank, '-draw', f('body', layer(1.25, false, true)), ')',
      '(', ...blank, '-draw', f('core', layer(0.42, true, false)), '-blur', '0x2', '-channel', 'A', '-evaluate', 'multiply', '0.8', '+channel', ')',
      '-background', 'none', '-layers', 'flatten', '-resize', '160x160', '-strip', '-define', 'png:exclude-chunks=date,time', 'PNG32:' + path.join(out, name + '.png'),
    ], { stdio: ['ignore', 'inherit', 'inherit'] });
  } finally { fs.rmSync(tmp, { recursive: true, force: true }); }
  console.log(name);
}

const FULL = [0.09, 0.09, 0.91, 0.91];
for (const [block, fig] of Object.entries({ Star: 'star', Comet: 'comet', Snowflake: 'snowflake', Bell: 'bell', Sleigh: 'sleigh', Tree: 'tree', Snowman: 'snowman', Present: 'present', Icicles: 'icicles' }))
  draw('d8xmasDeco' + block, [{ fig: figure(fig), box: FULL }]);

// A string that hangs between two hooks.
const COLOURS = ['#ffd99a', '#ff3b2a', '#2fd45a', '#4aa8ff'];
function garland(y, sag) {
  const pts = [];
  for (let i = 0; i <= 30; i++) { const t = i / 30; pts.push([70 + 500 * t, y + sag * 4 * t * (1 - t)]); }
  const e = [{ pts, w: 7, c: '#5d6670', plain: true }];
  for (let i = 1; i < 8; i++) { const t = i / 8; e.push({ x: 70 + 500 * t, y: y + sag * 4 * t * (1 - t) + 20, r: 19, c: COLOURS[i % 4] }); }
  for (const x of [70, 570]) e.push({ pts: [[x, y - 70], [x, y + 4]], w: 26, c: '#8b949e', plain: true });
  return e;
}
draw('d8xmasDecoHook', [], garland(230, 190));
draw('d8xmasDecoration', [{ fig: figure('star'), box: [0.06, 0.3, 0.5, 0.92] }, { fig: figure('tree'), box: [0.46, 0.22, 0.96, 0.95] }], garland(90, 60));
