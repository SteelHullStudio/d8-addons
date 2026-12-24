// d8-tour page: the welcome, the story of each stop, the controls, the stop picker and the last screen.
// Lua sends { action, ... } messages; buttons and keys answer through the resource's NUI callbacks.
(() => {
  'use strict';

  const RES = (typeof window.GetParentResourceName === 'function' && window.GetParentResourceName()) || 'd8-tour';
  const $ = (id) => document.getElementById(id);
  const stage = $('stage');

  const state = {
    stops: [],
    current: 0,          // the stop on screen (1-based), 0 before the first
    total: 0,
    paused: false,
    panel: null,         // 'welcome' | 'picker' | 'outro' | null
    gone: new Set(),     // stops the server skipped
    progress: null,      // { seconds, done, last, raf }
  };

  function post(name, data) {
    return fetch(`https://${RES}/${name}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify(data || {}),
    }).catch(() => {});
  }

  const pad = (n) => String(n).padStart(2, '0');

  // ------------------------------------------------------------------ panels
  function showPanel(name) {
    for (const id of ['welcome', 'picker', 'outro']) $(id).classList.toggle('show', id === name);
    state.panel = name;
    stage.classList.toggle('dim', !!name);
    if (name === 'picker') renderGrid();
  }

  function setText(id, text) { $(id).textContent = text == null ? '' : String(text); }

  function toast(text, ms) {
    const t = $('toast');
    t.textContent = text;
    t.classList.add('show');
    clearTimeout(toast.timer);
    toast.timer = setTimeout(() => t.classList.remove('show'), ms || 2600);
  }

  // ------------------------------------------------------------------ the stop picker
  function renderGrid() {
    const grid = $('grid');
    grid.textContent = '';
    state.stops.forEach((s, idx) => {
      const i = idx + 1;
      const card = document.createElement('button');
      card.className = 'stopCard' + (i === state.current ? ' current' : '') + (state.gone.has(i) ? ' gone' : '');
      const n = document.createElement('div');
      n.className = 'n';
      n.textContent = pad(i);
      const t = document.createElement('div');
      t.className = 't';
      t.textContent = s.title || '';
      const r = document.createElement('div');
      r.className = 'r';
      r.textContent = s.tag || '';
      card.append(n, t, r);
      card.addEventListener('click', () => { showPanel(null); post('pick', { i }); });
      grid.appendChild(card);
    });
  }

  // ------------------------------------------------------------------ progress of a view (stands still while paused)
  function stopProgress() {
    if (state.progress && state.progress.raf) cancelAnimationFrame(state.progress.raf);
    state.progress = null;
  }

  function startProgress(seconds) {
    stopProgress();
    const p = { seconds: Math.max(0.1, Number(seconds) || 6), done: 0, last: performance.now(), raf: 0 };
    state.progress = p;
    const fill = $('progressFill');
    const tick = (now) => {
      if (state.progress !== p) return;
      if (!state.paused) p.done += (now - p.last) / 1000;
      p.last = now;
      fill.style.width = Math.min(100, (p.done / p.seconds) * 100).toFixed(2) + '%';
      if (p.done < p.seconds) p.raf = requestAnimationFrame(tick);
    };
    p.raf = requestAnimationFrame(tick);
  }

  function renderViews(n, total) {
    const v = $('views');
    v.textContent = '';
    if (!(total > 1)) return;
    for (let k = 1; k <= total; k++) {
      const dot = document.createElement('i');
      if (k < n) dot.className = 'on';
      if (k === n) dot.className = 'now';
      v.appendChild(dot);
    }
  }

  function setPaused(on) {
    state.paused = !!on;
    stage.classList.toggle('paused', state.paused);
    $('btnPause').title = state.paused ? 'Play (Space)' : 'Pause (Space)';
    post('pause', { on: state.paused });
  }

  // ------------------------------------------------------------------ messages from Lua
  const handlers = {
    welcome(d) {
      state.stops = Array.isArray(d.stops) ? d.stops : [];
      state.total = state.stops.length;
      state.current = 0;
      state.gone.clear();
      const intro = d.intro || {};
      const outro = d.outro || {};
      setText('wKicker', intro.kicker || 'Day8');
      setText('wTitle', intro.title || 'Welcome to Day8');
      setText('wText', intro.text || '');
      setText('wKeys', intro.keys || '');
      setText('oKicker', outro.kicker || '');
      setText('oTitle', outro.title || '');
      setText('oText', outro.text || '');
      setText('oUrl', outro.url || '');
      const lines = $('oLines');
      lines.textContent = '';
      for (const line of Array.isArray(outro.lines) ? outro.lines : []) {
        const l = document.createElement('div');
        l.className = 'l';
        l.textContent = line.label || '';
        const c = document.createElement('code');
        c.textContent = line.code || '';
        lines.append(l, c);
      }
      $('wStart').disabled = state.total === 0;
      stage.classList.remove('off', 'paused', 'cine');
      state.paused = false;
      $('card').classList.remove('show');
      $('controls').classList.remove('show');
      $('fade').classList.remove('black');
      showPanel('welcome');
      setTimeout(() => $('wStart').focus(), 50);
    },

    // the screen goes black and names the next stop (or, at the first stop of a chapter, the chapter)
    leave(d) {
      handlers.spot({ on: false });
      $('fade').style.transitionDuration = (Number(d.fade) > 0 ? Number(d.fade) : 0.6) + 's';
      stage.classList.toggle('chapter', !!d.chapter);
      showPanel(null);
      stopProgress();
      $('card').classList.remove('show');
      $('btnNext').classList.remove('nudge');
      stage.classList.add('cine');
      setText('fadeKicker', d.chapter ? `${pad(d.i)} / ${pad(d.total)}` : `Stop ${pad(d.i)} / ${pad(d.total)}`);
      setText('fadeTitle', d.chapter || d.title || '');
      setText('fadeTag', d.chapter ? (d.chapterText || '') : (d.tag || ''));
      $('fadeCard').classList.add('on');
      $('fade').classList.add('black');
      $('controls').classList.add('show');
    },

    stop(d) {
      state.current = Number(d.i) || 0;
      state.total = Number(d.total) || state.total;
      setText('stopNo', `${pad(state.current)} / ${pad(state.total)}`);
      setText('stopTag', d.tag || '');
      setText('stopTitle', d.title || '');
      setText('stopText', d.text || '');
      stage.classList.toggle('nobars', d.bars === false);
      $('progressFill').style.width = '0%';
      renderViews(0, 0);
    },

    reveal() {
      $('fadeCard').classList.remove('on');
      $('fade').classList.remove('black');
      setTimeout(() => $('card').classList.add('show'), 250);
    },

    // a beat of the opening: the card tells the next part of the story
    beat(d) {
      setText('stopTag', d.kicker || '');
      if (d.title) setText('stopTitle', d.title);
      setText('stopText', d.text || '');
      renderViews(Number(d.n) || 1, Number(d.total) || 1);
      startProgress(d.seconds);
    },

    view(d) {
      renderViews(Number(d.n) || 1, Number(d.total) || 1);
      startProgress(d.seconds);
    },

    // the subject is another resource's screen: dim the rest around it, put the story where the subject is not.
    // place: center (a hole in the middle), lift (a hole low in the middle), frame (a full-screen page: no dim, the
    // story becomes a caption in the bottom bar)
    spot(d) {
      const on = !!d.on;
      const place = d.place || 'center';
      stage.classList.toggle('spot', on);
      stage.classList.toggle('spotFrame', on && place === 'frame');
      if (!on) return;
      const safe = d.safe || {};
      const bottom = (Number(safe.bottom) >= 0 ? Number(safe.bottom) : 0.12) * 100;
      const top = (Number(safe.top) >= 0 ? Number(safe.top) : 0.12) * 100;
      const st = $('spot').style;
      st.setProperty('--dim', String(Math.max(0, Math.min(1, Number(d.dim) >= 0 ? Number(d.dim) : 0.55))));
      st.setProperty('--hy', (place === 'lift' ? 100 - bottom - 7 : (top + 100 - bottom) / 2) + '%');
      // the ellipse around the subject's box (hole: its width and height in parts of the screen), its corners at 80%
      const hole = d.hole || {};
      const hw = Number(hole.w) > 0 ? Number(hole.w) : (place === 'lift' ? 0.5 : 0.42);
      const hh = Number(hole.h) > 0 ? Number(hole.h) : (place === 'lift' ? 0.16 : 0.7);
      st.setProperty('--hw', (hw * 50 * Math.SQRT2 / 0.8).toFixed(2) + 'vw');
      st.setProperty('--hh', (hh * 50 * Math.SQRT2 / 0.8).toFixed(2) + 'vh');
    },

    stopDone() { $('btnNext').classList.add('nudge'); },

    skipped(d) {
      if (d.i) state.gone.add(Number(d.i));
      toast('This stop is not available right now, on to the next one');
    },

    menu() { showPanel('picker'); },

    outro() {
      stopProgress();
      $('card').classList.remove('show');
      $('fadeCard').classList.remove('on');
      $('fade').classList.remove('black');
      state.current = state.total + 1;
      showPanel('outro');
      setTimeout(() => $('oAgain').focus(), 50);
    },

    exitHint() {
      const h = $('hint');
      h.textContent = 'Press Esc for the game menu (Quit is there). The tour takes the cursor back in a moment.';
      h.classList.add('show');
    },

    exitHintDone() { $('hint').classList.remove('show'); },

    end() {
      stopProgress();
      showPanel(null);
      stage.classList.add('off');
      stage.classList.remove('cine', 'paused', 'dim', 'spot', 'spotFrame', 'nobars', 'chapter');
      $('card').classList.remove('show');
      $('controls').classList.remove('show');
      $('fade').classList.remove('black');
      $('hint').classList.remove('show');
    },
  };

  window.addEventListener('message', (e) => {
    const d = e.data || {};
    const fn = handlers[d.action];
    if (fn) fn(d);
  });

  // ------------------------------------------------------------------ buttons
  const next = () => { showPanel(null); post('next'); };
  const prev = () => { if (state.current > 1) { showPanel(null); post('prev'); } };
  const openPicker = () => showPanel(state.panel === 'picker' ? (state.current === 0 ? 'welcome' : null) : 'picker');
  const leaveServer = () => { showPanel(null); post('exit'); };

  $('wStart').addEventListener('click', () => { showPanel(null); post('start'); });
  $('wPick').addEventListener('click', () => showPanel('picker'));
  $('pClose').addEventListener('click', () => showPanel(state.current === 0 ? 'welcome' : (state.current > state.total ? 'outro' : null)));
  $('pOutro').addEventListener('click', () => { showPanel(null); post('outro'); });
  $('pExit').addEventListener('click', leaveServer);
  $('oAgain').addEventListener('click', () => { showPanel(null); post('start'); });
  $('oPick').addEventListener('click', () => showPanel('picker'));
  $('btnPrev').addEventListener('click', prev);
  $('btnNext').addEventListener('click', next);
  $('btnPause').addEventListener('click', () => setPaused(!state.paused));
  $('btnMenu').addEventListener('click', openPicker);
  $('btnExit').addEventListener('click', leaveServer);

  // ------------------------------------------------------------------ keys
  window.addEventListener('keydown', (e) => {
    if (stage.classList.contains('off')) return;
    switch (e.code) {
      case 'Space':
        e.preventDefault();
        if (state.panel === 'welcome') { showPanel(null); post('start'); } else if (!state.panel) setPaused(!state.paused);
        break;
      case 'Enter':
        if (state.panel === 'welcome') { e.preventDefault(); showPanel(null); post('start'); }
        break;
      case 'ArrowRight':
        if (!state.panel || state.panel === 'outro') next();
        break;
      case 'ArrowLeft':
        if (!state.panel) prev();
        break;
      case 'KeyM':
      case 'Tab':
        e.preventDefault();
        openPicker();
        break;
      case 'Escape':
        e.preventDefault();
        if (state.panel === 'picker') $('pClose').click();
        else if (!state.panel) showPanel('picker');
        break;
      default:
        break;
    }
  });
})();
