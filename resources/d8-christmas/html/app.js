// d8-christmas: the greeting and the admin page. Draws only when something changes; nothing moves by itself for longer
// than a greeting takes.
(() => {
  'use strict';
  const $ = (q) => document.querySelector(q);
  const resource = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'd8-christmas';
  const post = (name, data) => fetch(`https://${resource}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data || {}) }).catch(() => {});

  const COLOURS = ['#f2c14e', '#c8323a', '#4c9a66', '#5f9fc4', '#f3efe4'];

  // A string of lights along the top edge: the cable hangs in four bows, the bulbs hang on it.
  function garland(svg) {
    const NS = 'http://www.w3.org/2000/svg';
    const make = (tag, at) => { const e = document.createElementNS(NS, tag); for (const k in at) e.setAttribute(k, at[k]); return e; };
    const bows = 4, width = 640 / bows, sag = 22;
    let d = 'M0 2';
    for (let i = 0; i < bows; i++) d += ` Q${(i + .5) * width} ${2 + sag * 2} ${(i + 1) * width} 2`;
    svg.append(make('path', { d }));
    let n = 0;
    for (let i = 0; i < bows; i++) for (let k = 1; k < 7; k++) {
      const t = k / 7, x = (i + t) * width, y = 2 + sag * 4 * t * (1 - t), c = COLOURS[n++ % COLOURS.length];
      svg.append(make('rect', { class: 'cap', x: x - 2.4, y: y - 1, width: 4.8, height: 5 }));
      svg.append(make('ellipse', { cx: x, cy: y + 10, rx: 12, ry: 12, fill: c, opacity: .16 }));
      svg.append(make('ellipse', { cx: x, cy: y + 9.5, rx: 4.2, ry: 6.4, fill: c }));
    }
  }
  document.querySelectorAll('.garland').forEach(garland);

  // ---------------------------------------------------------------- greeting
  const welcome = $('#welcome');
  let timer = 0;
  function greet(m) {
    clearTimeout(timer);
    welcome.classList.remove('leave');
    if (Number.isFinite(+m.top) && m.top !== null) welcome.style.setProperty('--top', `${Math.max(0, Math.min(70, +m.top))}vh`);
    welcome.querySelector('h1').textContent = m.title || '';
    welcome.querySelector('p').textContent = m.text || '';
    welcome.classList.remove('hidden');
    timer = setTimeout(() => {
      welcome.classList.add('leave');
      timer = setTimeout(() => welcome.classList.add('hidden'), 650);
    }, Math.max(3, Math.min(30, +m.seconds || 9)) * 1000);
  }

  // ---------------------------------------------------------------- admin page
  const page = $('#page'), list = $('#parts');
  const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  const date = (t) => { const [m, d] = String(t || '').split('-').map(Number); return m && d ? `${d} ${MONTHS[m - 1]}` : '?'; };

  function row(p) {
    const li = document.createElement('li');
    if (p.missing) li.className = 'missing';
    const words = document.createElement('div');
    const title = document.createElement('b');
    title.textContent = p.title;
    const text = document.createElement('small');
    text.textContent = p.text;
    words.append(title, text);
    if (p.missing) {
      const why = document.createElement('small');
      why.className = 'why';
      why.textContent = `Off: ${p.missing}.`;
      words.append(why);
    } else if (p.fixed) {
      const how = document.createElement('small');
      how.className = 'how';
      how.textContent = 'Set in config.lua, counts from the next start of the server.';
      words.append(how);
    }
    const tryIt = document.createElement('button');
    tryIt.type = 'button';
    tryIt.className = 'try';
    tryIt.textContent = p.try || '';
    if (!p.try) tryIt.style.visibility = 'hidden';
    tryIt.onclick = () => { hide(); post('try', { id: p.id }); };
    const sw = document.createElement('button');
    sw.type = 'button';
    sw.className = 'switch';
    sw.setAttribute('role', 'switch');
    sw.setAttribute('aria-label', p.title);
    sw.setAttribute('aria-checked', String(!!p.on && !p.missing));
    sw.disabled = !!p.missing || !!p.fixed;
    sw.onclick = () => {
      const on = sw.getAttribute('aria-checked') !== 'true';
      sw.setAttribute('aria-checked', String(on));
      post('set', { what: p.id, value: on ? 'on' : 'off' });
    };
    li.append(words, tryIt, sw);
    return li;
  }

  function show(s) {
    const parts = Array.isArray(s.parts) ? s.parts : [];
    const top = list.scrollTop;
    list.replaceChildren(...parts.map(row));
    $('#status').textContent = s.active
      ? `It is Christmas on this server. ${s.presents} ${s.presents === 1 ? 'present lies' : 'presents lie'} waiting.`
      : `Not now: ${s.days} days until Christmas.`;
    $('#dates').textContent = `${date(s.from)} to ${date(s.to)}, every year. Server clock: ${date(s.today)}, ${s.clock}.`;
    document.querySelectorAll('#force button').forEach((b) => b.setAttribute('aria-pressed', String(b.dataset.v === s.force)));
    page.classList.remove('hidden');
    list.scrollTop = top;
  }
  function hide() { page.classList.add('hidden'); }
  function close() { hide(); post('close'); }

  document.querySelectorAll('#force button').forEach((b) => { b.onclick = () => post('set', { what: 'force', value: b.dataset.v }); });
  $('#close').onclick = close;
  addEventListener('keydown', (e) => { if (e.key === 'Escape' && !page.classList.contains('hidden')) close(); });

  addEventListener('message', (e) => {
    const m = e.data || {};
    if (m.type === 'welcome') greet(m);
    else if (m.type === 'page' && m.state) show(m.state);
    else if (m.type === 'close') hide();
  });
})();
