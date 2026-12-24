// d8-farming tray page: paints only when the server sends a new state
const RES = (typeof GetParentResourceName === 'function') ? GetParentResourceName() : 'd8-farming';
const $ = (id) => document.getElementById(id);
let words = {}, pullArmed = false, ripe = false;

function post(action, payload) {
  fetch(`https://${RES}/${action}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(payload || {}) }).catch(() => {});
}
function el(tag, cls, text) { const e = document.createElement(tag); if (cls) e.className = cls; if (text != null) e.textContent = text; return e; }

function paint(d) {
  words = d.words || {};
  ripe = !!d.ripe;
  document.querySelectorAll('[data-w]').forEach((e) => { if (words[e.dataset.w]) e.textContent = words[e.dataset.w]; });
  $('crop').textContent = d.crop || '';
  $('stage').textContent = d.stage || '';
  $('growbar').style.width = (d.growth || 0) + '%';
  $('growtext').textContent = `${words.growth || 'Grown'} ${d.growth || 0}%`;
  $('note').textContent = d.note || '';
  const needs = $('needs');
  needs.replaceChildren();
  (d.needs || []).forEach((n) => {
    const card = el('div', 'need ' + (n.tone || ''));
    const top = el('div', 'top');
    top.append(el('h2', null, words[n.id] || n.id), el('b', null, n.word || ''));
    const bar = el('div', 'bar'); const fill = el('i'); fill.style.width = (n.level || 0) + '%'; bar.append(fill);
    card.append(top, bar, el('p', null, n.tip || ''));
    needs.append(card);
  });
  const box = (id, v) => { const b = $(id); b.className = 'box ' + ((v && v.tone) || ''); b.querySelector('b').textContent = (v && v.word) || ''; b.querySelector('p').textContent = (v && v.tip) || ''; };
  box('quality', d.quality && { word: d.quality.word, tip: d.quality.tip, tone: d.dead ? 'bad' : 'ok' });
  box('pump', d.pump);
  const can = d.canAct !== false, alive = !d.dead;
  document.querySelectorAll('[data-act]').forEach((b) => {
    const a = b.dataset.act;
    b.disabled = !can || (a !== 'pull' && !alive) || (a === 'cure' && !d.sick && !d.weak) || (a !== 'pull' && d.ripe);
    if (a === 'pull') b.textContent = words.doPull || 'Pull up';
  });
  $('locked').textContent = can ? '' : (words.notYours || '');
  pullArmed = false;
  $('tray').classList.remove('hidden');
}

document.querySelectorAll('[data-act]').forEach((b) => b.addEventListener('click', () => {
  if (b.dataset.act === 'pull' && !pullArmed) { pullArmed = true; b.textContent = (ripe ? words.pullRipe : words.pullSure) || 'Sure?'; return; }
  post('act', { action: b.dataset.act });
}));
function close() { $('tray').classList.add('hidden'); post('close'); }
$('close').addEventListener('click', close);
document.addEventListener('keydown', (e) => { if (e.key === 'Escape' && !$('tray').classList.contains('hidden')) close(); });

window.addEventListener('message', (e) => {
  const m = e.data || {};
  if (m.type === 'show' && m.data) paint(m.data);
  else if (m.type === 'hide') $('tray').classList.add('hidden');
});

// index.html?preview shows a sample tray in a normal browser
if (location.search.includes('preview')) {
  paint({ crop: 'Corn', stage: 'Growing', growth: 46, sick: true, weak: true, canAct: true, note: 'Ripe in about 1 day and 3 hours.',
    words: {}, needs: [
      { id: 'water', level: 22, tone: 'warn', word: 'Thirsty', tip: 'Give it a jar of murky water or a jar of boiled water.' },
      { id: 'food', level: 70, tone: 'ok', word: 'Fed', tip: 'It has enough food.' },
      { id: 'light', level: 100, tone: 'ok', word: 'Bright', tip: 'Spotlight 2 m above: good light.' },
      { id: 'warmth', level: 100, tone: 'ok', word: 'Comfortable', tip: '22 °C. Corn grows best between 12 and 32 °C.' },
      { id: 'health', level: 64, tone: 'bad', word: 'Leaf rot', tip: 'Treat it with aloe cream or herbal antibiotics.' } ],
    quality: { word: 'Good', tip: 'Harvest now: 2 corn.' }, pump: { word: 'No pump', tone: '', tip: 'A dew collector within 6 m with power waters this tray.' } });
}
