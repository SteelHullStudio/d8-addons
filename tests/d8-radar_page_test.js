// node tests/d8-radar_page_test.js: how often the radar page draws, against a stand-in DOM and clock
'use strict';
const fs = require('fs'), path = require('path'), assert = require('assert');
let frames = [], draws = 0, listener = null;
let clears = 0;
const ctx = new Proxy({}, { get: (t, k) => (k === 'clearRect' ? () => { clears++; } : k in t ? t[k] : () => {}), set: (t, k, v) => { t[k] = v; return true; } });
const el = () => ({ classList: { add() {}, remove() {}, toggle() {}, contains: () => false }, style: {}, dataset: {}, checked: false,
  addEventListener() {}, querySelectorAll: () => [], querySelector: () => el(), setAttribute() {}, appendChild() {},
  getContext: () => { draws++; return ctx; }, width: 236, height: 236, textContent: '' });
global.document = { getElementById: () => el(), querySelector: () => el(), querySelectorAll: () => [], createElement: () => el(), addEventListener() {} };
global.window = { addEventListener: (n, f) => { if (n === 'message') listener = f; } };
global.requestAnimationFrame = (f) => { frames.push(f); return frames.length; };
global.cancelAnimationFrame = () => {};
global.fetch = () => Promise.resolve({ json: () => ({}) });
global.GetParentResourceName = () => 'd8-radar';
global.performance = { now: () => 0 };
window.D8RadarColors = require('../resources/d8-radar/html/colors.js');
window.Day8Blocks = require('../resources/d8-radar/html/blocks.js');
eval(fs.readFileSync(path.join(__dirname, '../resources/d8-radar/html/app.js'), 'utf8'));

// a drawing starts with clearRect on the radar canvas: count those
let angle = () => (window.D8_RADAR ? window.D8_RADAR.state.sweepAngle : 0);
function run(seconds, hz, sweep, tickEveryMs) {
  listener({ data: { type: 'radarPrefs', prefs: { visible: false } } });
  frames = []; clears = 0;
  listener({ data: { type: 'radarPrefs', prefs: { visible: true, sweep, rotate: true, size: 236 } } });
  let now = 0, nextTick = 0; const startAngle = angle(); const before = clears;
  while (now < seconds * 1000) {
    now += 1000 / hz;
    if (tickEveryMs && now >= nextTick) { listener({ data: { type: 'radarTick', x: 1, y: 2, z: 3, heading: 4 } }); nextTick += tickEveryMs; }
    const f = frames; frames = [];
    for (const fn of f) fn(now);
  }
  return { perSecond: (clears - before) / seconds, turned: ((angle() - startAngle) + Math.PI * 2 * 100) % (Math.PI * 2) };
}
const still = run(5, 60, false, 0);
assert(still.perSecond <= 0.4, `no sweep, no data: the radar stays still (${still.perSecond} drawings a second)`);
const ticks = run(5, 60, false, 200);
assert(Math.abs(ticks.perSecond - 5) <= 0.5, `no sweep: one drawing per tick (${ticks.perSecond} a second)`);
const sweep = run(5, 60, true, 200);
assert(Math.abs(sweep.perSecond - 30) <= 1.5, `sweep: 30 drawings a second, ticks add none (${sweep.perSecond})`);
const expect = (5 * 1.8) % (Math.PI * 2);
assert(!window.D8_RADAR || Math.abs(sweep.turned - expect) < 0.15, `the sweep turns as fast as before: ${sweep.turned.toFixed(2)} vs ${expect.toFixed(2)} rad`);
console.log('d8-radar page: all passed');
