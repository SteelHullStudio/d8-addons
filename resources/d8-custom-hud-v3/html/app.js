(function () {
  'use strict';

  const RESOURCE = (typeof GetParentResourceName === 'function')
    ? GetParentResourceName()
    : 'd8-custom-hud-v3';

  const IS_BROWSER_PREVIEW = (typeof window !== 'undefined' && window.location &&
    window.location.search && window.location.search.indexOf('preview=1') !== -1);

  const STEP_PX = 24;
  const DEG_PER_MARK = 15;
  const BIOME_LABELS = {
    pine_forest: 'PINE FOREST', forest: 'FOREST', burnt_forest: 'BURNT FOREST',
    desert: 'DESERT', snow: 'SNOW SECTOR', wasteland: 'WASTELAND', water: 'WATER',
  };

  const state = {
    visible: false,
    config: {
      palette: {
        accent: '#4ade80', accentBright: '#86efac', accentDim: '#14532d',
        border: '#276b3f', panel: '#09110b', panelAlt: '#111d14',
        text: '#e6f7eb', muted: '#7da689', health: '#4ade80', stamina: '#38bdf8',
        food: '#eab308', water: '#22d3ee', stealth: '#a3e635', xp: '#4ade80', warning: '#ef4444',
      },
      scanlines: true,
      segments: 12,
      showBulletPips: true,
      scale: 1.0,
      opacity: 0.94,
      clockFormat: 24,
      temperatureUnit: 'C',
      lowVitalThreshold: 0.25,
      widgets: {
        Vitals: true, Stealth: true, StageBadges: true, Compass: true,
        DayTime: true, Location: true, ActiveWeapon: true, XpBar: true,
        Buffs: true, Toolbelt: false, Hitmarker: true, ActionTimer: true, Coords: true,
      },
    },
    stats: null,
    location: null,
    activeItem: null,
    toolbelt: null,
    buffs: [],
    buffsReceivedAt: 0,
    iconCache: Object.create(null),
    iconPending: Object.create(null),
    hitTimer: null,
  };

  const el = (id) => document.getElementById(id);

  function clamp(n, lo, hi) {
    if (typeof n !== 'number' || isNaN(n)) return lo;
    return n < lo ? lo : (n > hi ? hi : n);
  }

  function pad2(n) {
    const v = Math.max(0, Math.floor(n || 0));
    return v < 10 ? '0' + v : String(v);
  }

  function cardinalOf(deg) {
    const dirs = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
    const idx = Math.round((((deg % 360) + 360) % 360) / 45) % 8;
    return dirs[idx];
  }

  function formatBiome(raw) {
    if (!raw || typeof raw !== 'string') return 'WILDERNESS';
    const k = raw.toLowerCase();
    return BIOME_LABELS[k] || raw.replace(/_/g, ' ').toUpperCase();
  }

  function formatTime(hour, minute, fmt) {
    const h = clamp(Math.floor(hour || 0), 0, 23);
    const m = clamp(Math.floor(minute || 0), 0, 59);
    if (fmt === 12) return ((h % 12) || 12) + ':' + pad2(m) + ' ' + (h >= 12 ? 'PM' : 'AM');
    return pad2(h) + ':' + pad2(m);
  }

  function formatTemp(tempF, unit) {
    if (typeof tempF !== 'number' || isNaN(tempF)) return '--';
    return unit === 'F' ? Math.round(tempF) + '°F' : Math.round((tempF - 32) * (5 / 9)) + '°C';
  }

  function formatDuration(sec) {
    if (typeof sec !== 'number' || isNaN(sec) || sec <= 0) return '';
    const s = Math.ceil(sec);
    return pad2(Math.floor(s / 60)) + ':' + pad2(s % 60);
  }

  function renderSegmentedBar(containerId, ratio, count) {
    const box = el(containerId);
    if (!box) return;
    const total = clamp(Math.floor(count || 12), 4, 24);
    const lit = Math.round(clamp(ratio, 0, 1) * total);
    if (box.childElementCount !== total) {
      box.innerHTML = '';
      for (let i = 0; i < total; i++) {
        const seg = document.createElement('span');
        seg.className = 'seg';
        box.appendChild(seg);
      }
    }
    const kids = box.children || [];
    for (let i = 0; i < kids.length; i++) {
      kids[i].classList.toggle('on', i < lit);
    }
  }

  function initCompassStrip() {
    const strip = el('compass-strip');
    if (!strip) return;
    const labels = {
      0: { t: 'N', c: 'cardinal' }, 45: { t: 'NE', c: 'inter' },
      90: { t: 'E', c: 'cardinal' }, 135: { t: 'SE', c: 'inter' },
      180: { t: 'S', c: 'cardinal' }, 225: { t: 'SW', c: 'inter' },
      270: { t: 'W', c: 'cardinal' }, 315: { t: 'NW', c: 'inter' },
    };
    const frag = document.createDocumentFragment();
    for (let deg = -360; deg <= 720; deg += DEG_PER_MARK) {
      const norm = ((deg % 360) + 360) % 360;
      const info = labels[norm];
      const span = document.createElement('span');
      span.className = 'compass-mark ' + (info ? info.c : '');
      span.textContent = info ? info.t : '·';
      frag.appendChild(span);
    }
    strip.innerHTML = '';
    strip.appendChild(frag);
  }

  function updateCompass(heading) {
    const strip = el('compass-strip');
    if (!strip) return;
    const h = ((Number(heading) || 0) % 360 + 360) % 360;
    const half = 182; // (440 - 76) / 2
    const px = half - (((h + 360) / DEG_PER_MARK) * STEP_PX) - (STEP_PX / 2);
    strip.style.transform = 'translate3d(' + px.toFixed(1) + 'px, 0, 0)';
    el('bearing-box').textContent = Math.round(h) + '° ' + cardinalOf(h);
  }

  function applyTheme(cfg) {
    const root = document.documentElement.style;
    const pal = cfg.palette || {};
    const map = {
      '--v3-accent': pal.accent, '--v3-accent-bright': pal.accentBright, '--v3-accent-dim': pal.accentDim,
      '--v3-border': pal.border, '--v3-panel': pal.panel, '--v3-panel-alt': pal.panelAlt,
      '--v3-text': pal.text, '--v3-muted': pal.muted, '--v3-health': pal.health,
      '--v3-stamina': pal.stamina, '--v3-food': pal.food, '--v3-water': pal.water,
      '--v3-stealth': pal.stealth, '--v3-xp': pal.xp, '--v3-warning': pal.warning,
    };
    Object.keys(map).forEach((k) => { if (map[k]) root.setProperty(k, map[k]); });
    root.setProperty('--v3-scale', String(clamp(Number(cfg.scale) || 1.0, 0.75, 1.40)));
    root.setProperty('--v3-opacity', String(clamp(Number(cfg.opacity) || 0.94, 0.40, 1.00)));

    const hud = el('hud');
    if (!hud) return;
    hud.classList.toggle('scanlines', cfg.scanlines !== false);

    const w = cfg.widgets || {};
    el('vitals-wrap').classList.toggle('hidden', !w.Vitals);
    el('stealth-tag').classList.toggle('hidden', !w.Stealth);
    el('compass-wrap').classList.toggle('hidden', !w.Compass && !w.DayTime);
    el('compass-wrap').querySelector('.bearing-plate').classList.toggle('hidden', !w.Compass);
    el('ops-meta').classList.toggle('hidden', !w.DayTime);
    el('coords-row').classList.toggle('hidden', !w.Coords);
    el('coords-sep').classList.toggle('hidden', !w.Coords);
    el('sector-wrap').classList.toggle('hidden', !w.Location && !w.StageBadges);
    el('stage-row').classList.toggle('hidden', !w.StageBadges);
    el('buffs-wrap').classList.toggle('hidden', !w.Buffs);
    el('xp-wrap').classList.toggle('hidden', !w.XpBar);
    el('toolbelt-wrap').classList.toggle('hidden', !w.Toolbelt);
    if (!w.ActiveWeapon) el('weapon-wrap').classList.add('hidden');
  }

  function renderStats(s) {
    if (!s) return;
    state.stats = s;
    const low = state.config.lowVitalThreshold || 0.25;
    const segs = state.config.segments || 12;

    const hp = Math.max(0, Math.round(s.health || 0));
    const maxHp = Math.max(1, Math.round(s.maxHealth || 100));
    const hpR = clamp(hp / maxHp, 0, 1);

    const st = Math.max(0, Math.round(s.stamina || 0));
    const maxSt = Math.max(1, Math.round(s.maxStamina || 100));
    const stR = clamp(st / maxSt, 0, 1);

    const food = Math.max(0, Math.round(s.food || 0));
    const foodR = clamp(food / Math.max(1, Math.round(s.maxFood || 100)), 0, 1);

    const water = Math.max(0, Math.round(s.water || 0));
    const waterR = clamp(water / Math.max(1, Math.round(s.maxWater || 100)), 0, 1);

    el('hp-val').textContent = hp + '/' + maxHp;
    renderSegmentedBar('hp-segs', hpR, segs);
    el('hp-row').classList.toggle('low-vital', hpR <= low);

    el('st-val').textContent = st + '/' + maxSt;
    renderSegmentedBar('st-segs', stR, segs);
    el('st-row').classList.toggle('low-vital', stR <= low);

    el('food-val').textContent = String(food);
    renderSegmentedBar('food-segs', foodR, 8);
    el('food-row').classList.toggle('low-vital', foodR <= low);

    el('water-val').textContent = String(water);
    renderSegmentedBar('water-segs', waterR, 8);
    el('water-row').classList.toggle('low-vital', waterR <= low);

    const stealth = clamp(Math.round(s.stealth || 0), 0, 100);
    const stTag = el('stealth-tag');
    const stState = stealth >= 70 ? 'ALERT' : (stealth >= 35 ? 'CAUTION' : 'SAFE');
    stTag.textContent = stState + ' ' + pad2(stealth) + '%';
    stTag.classList.toggle('caution', stealth >= 35 && stealth < 70);
    stTag.classList.toggle('danger', stealth >= 70);

    const lv = pad2(Math.max(1, Math.round(s.level || 1)));
    el('level-val').textContent = lv;
    el('level-top-val').textContent = lv;
    el('xp-level').textContent = 'OP LV.' + lv;

    el('loot-stage-val').textContent = pad2(Math.max(1, Math.round(s.lootStage || 1)));
    el('kills-val').textContent = pad2(Math.max(0, Math.round(s.zombieKills || 0)));

    const xp = Math.max(0, Math.round(s.xp || 0));
    const xpNext = Math.max(1, Math.round(s.xpToNextLevel || 1000));
    renderSegmentedBar('xp-segs', clamp(xp / xpNext, 0, 1), 20);
    el('xp-text').textContent = xp + ' / ' + xpNext + ' XP';

    el('temp-label').textContent = formatTemp(s.temperature, state.config.temperatureUnit);
    el('day-label').classList.toggle('bloodmoon', (s.bloodMoonProgress || 0) > 0);
  }

  function renderLocation(loc) {
    if (!loc) return;
    state.location = loc;
    updateCompass(loc.heading);
    if (typeof loc.day === 'number') el('day-label').textContent = 'DAY ' + pad2(Math.max(1, Math.floor(loc.day)));
    if (typeof loc.hour === 'number') el('time-label').textContent = formatTime(loc.hour, loc.minute, state.config.clockFormat);
    const poiEl = el('location-poi');
    if (loc.poi) { poiEl.textContent = loc.poi; poiEl.classList.remove('hidden'); }
    else poiEl.classList.add('hidden');
    el('location-biome').textContent = formatBiome(loc.biome);
    if (loc.pos) {
      const x = Math.round(loc.pos.x || 0), y = Math.round(loc.pos.y || 0), z = Math.round(loc.pos.z || 0);
      el('coords-row').textContent = (x >= 0 ? x + 'E' : Math.abs(x) + 'W') + ' ' + (z >= 0 ? z + 'N' : Math.abs(z) + 'S') + ' ' + (y >= 0 ? '+' : '') + y + 'M';
    }
  }

  function requestIcons(names, onLoaded) {
    if (IS_BROWSER_PREVIEW || typeof fetch !== 'function') return;
    const needed = names.filter((n) => n && !state.iconCache[n] && !state.iconPending[n]);
    if (!needed.length) return;
    needed.forEach((n) => { state.iconPending[n] = true; });
    fetch('https://' + RESOURCE + '/__day8_icons', { method: 'POST', body: JSON.stringify({ icons: needed }) })
      .then((r) => r.json())
      .then((d) => {
        if (d && d.icons) {
          Object.keys(d.icons).forEach((k) => { delete state.iconPending[k]; if (d.icons[k]) state.iconCache[k] = d.icons[k]; });
          if (typeof onLoaded === 'function') onLoaded();
        }
      })
      .catch(() => needed.forEach((k) => { delete state.iconPending[k]; }));
  }

  function renderActiveItem(item) {
    state.activeItem = item || null;
    const wrap = el('weapon-wrap');
    if (!state.config.widgets.ActiveWeapon || !item || !item.name) { wrap.classList.add('hidden'); return; }
    wrap.classList.remove('hidden');
    el('weapon-name').textContent = (item.label || item.name).toUpperCase();
    const qEl = el('weapon-quality');
    if (item.quality && item.quality > 0) { qEl.textContent = 'Q' + item.quality; qEl.classList.remove('hidden'); }
    else qEl.classList.add('hidden');

    const iconName = item.icon || item.name;
    const imgEl = el('weapon-icon'), fbEl = el('weapon-icon-fallback');
    if (state.iconCache[iconName]) {
      imgEl.src = state.iconCache[iconName]; imgEl.classList.remove('hidden'); fbEl.classList.add('hidden');
    } else {
      imgEl.classList.add('hidden'); fbEl.textContent = (item.kind || 'WPN').slice(0, 4).toUpperCase(); fbEl.classList.remove('hidden');
      requestIcons([iconName], () => { if (state.activeItem) renderActiveItem(state.activeItem); });
    }

    const ammoRow = el('weapon-ammo-row');
    const pipsEl = el('bullet-pips');
    if (item.kind === 'gun') {
      const loaded = Math.max(0, Math.round(item.loadedAmmo || 0));
      const cap = Math.max(1, Math.round(item.magazineSize || 1));
      el('weapon-loaded').textContent = String(loaded);
      el('weapon-loaded').classList.toggle('low', loaded === 0 || (loaded / cap) <= 0.25);
      el('weapon-reserve').textContent = String(Math.max(0, Math.round(item.reserveAmmo || 0)));
      ammoRow.classList.remove('hidden');

      if (state.config.showBulletPips !== false) {
        const pipCount = Math.min(cap, 20);
        const litPips = Math.round((loaded / cap) * pipCount);
        pipsEl.innerHTML = '';
        for (let i = 0; i < pipCount; i++) {
          const p = document.createElement('span');
          p.className = 'pip' + (i < litPips ? ' live' : '');
          pipsEl.appendChild(p);
        }
        pipsEl.classList.remove('hidden');
      } else {
        pipsEl.classList.add('hidden');
      }
    } else if (item.count && item.count > 1) {
      el('weapon-loaded').textContent = 'x' + item.count;
      el('weapon-loaded').classList.remove('low');
      el('weapon-reserve').textContent = '';
      ammoRow.classList.remove('hidden');
      pipsEl.classList.add('hidden');
    } else {
      ammoRow.classList.add('hidden');
      pipsEl.classList.add('hidden');
    }

    const durTrack = el('weapon-dur-track');
    if (typeof item.durability === 'number' && typeof item.maxDurability === 'number' && item.maxDurability > 0) {
      el('weapon-dur-fill').style.width = clamp((item.durability / item.maxDurability) * 100, 0, 100).toFixed(1) + '%';
      durTrack.classList.remove('hidden');
    } else durTrack.classList.add('hidden');
  }

  function renderToolbelt(tb) {
    state.toolbelt = tb || null;
    const wrap = el('toolbelt-wrap');
    if (!state.config.widgets.Toolbelt || !tb) { wrap.classList.add('hidden'); return; }
    wrap.classList.remove('hidden');
    const size = clamp(Number(tb.size) || 10, 1, 10);
    const activeSlot = Number(tb.selected || tb.held || 0);
    const slots = tb.slots || {};
    const fetchList = [];
    wrap.innerHTML = '';
    for (let i = 1; i <= size; i++) {
      const slot = slots[String(i)] || slots[i];
      const div = document.createElement('div');
      div.className = 'tb-slot' + (i === activeSlot ? ' active' : '');
      const num = document.createElement('span');
      num.className = 'tb-num'; num.textContent = i === 10 ? '0' : String(i);
      div.appendChild(num);
      if (slot && slot.name) {
        const iconName = slot.icon || slot.name;
        if (state.iconCache[iconName]) {
          const img = document.createElement('img'); img.className = 'tb-img'; img.src = state.iconCache[iconName]; div.appendChild(img);
        } else fetchList.push(iconName);
        if (slot.count && slot.count > 1) {
          const cnt = document.createElement('span'); cnt.className = 'tb-count'; cnt.textContent = String(slot.count); div.appendChild(cnt);
        }
        if (typeof slot.uses === 'number') {
          const d = document.createElement('div'); d.className = 'tb-dur';
          const f = document.createElement('div'); f.className = 'tb-dur-fill'; f.style.width = clamp(slot.uses * 100, 0, 100).toFixed(1) + '%';
          d.appendChild(f); div.appendChild(d);
        }
      }
      wrap.appendChild(div);
    }
    if (fetchList.length) requestIcons(fetchList, () => { if (state.toolbelt) renderToolbelt(state.toolbelt); });
  }

  function renderBuffs() {
    const wrap = el('buffs-wrap');
    if (!wrap || !state.config.widgets.Buffs) return;
    const elapsed = (Date.now() - state.buffsReceivedAt) / 1000;
    wrap.innerHTML = '';
    for (let i = 0; i < Math.min(state.buffs.length, 5); i++) {
      const b = state.buffs[i];
      if (!b || (!b.label && !b.name)) continue;
      const kind = b.kind || 'other';
      const prefix = (kind === 'injury' || kind === 'illness') ? '!' : '+';
      const tag = document.createElement('div');
      tag.className = 'buff-tag kind-' + kind;
      let txt = '[' + prefix + (b.label || b.name);
      if (typeof b.secondsLeft === 'number' && b.secondsLeft > 0) {
        const rem = Math.max(0, b.secondsLeft - elapsed);
        if (rem > 0) txt += ' ' + formatDuration(rem);
      }
      tag.textContent = txt + ']';
      wrap.appendChild(tag);
    }
  }

  function triggerHitmarker(headshot, killed) {
    if (!state.config.widgets.Hitmarker) return;
    const hm = el('hitmarker');
    if (!hm) return;
    hm.classList.remove('headshot', 'killed', 'show');
    if (killed) hm.classList.add('killed');
    else if (headshot) hm.classList.add('headshot');
    void hm.offsetWidth;
    hm.classList.add('show');
    if (state.hitTimer) clearTimeout(state.hitTimer);
    state.hitTimer = setTimeout(() => hm.classList.remove('show'), killed ? 220 : 150);
  }

  function renderActionTimer(timer) {
    const box = el('action-timer');
    if (!box) return;
    if (!state.config.widgets.ActionTimer || !timer || !timer.active) { box.classList.add('hidden'); return; }
    const pct = clamp((Number(timer.progress) || 0) * 100, 0, 100);
    el('action-timer-label').textContent = (timer.label || 'EXECUTING').toUpperCase();
    el('action-timer-pct').textContent = Math.round(pct) + '%';
    el('action-timer-fill').style.width = pct.toFixed(1) + '%';
    box.classList.remove('hidden');
  }

  function setVisible(v) {
    state.visible = v === true;
    const hud = el('hud');
    if (hud) hud.classList.toggle('hidden', !state.visible);
  }

  function handleMessage(data) {
    if (!data || typeof data !== 'object') return;
    const t = data.type;
    if (t === 'config' && data.config) {
      state.config = Object.assign({}, state.config, data.config);
      applyTheme(state.config);
      if (state.stats) renderStats(state.stats);
      if (state.location) renderLocation(state.location);
      if (state.activeItem) renderActiveItem(state.activeItem);
      if (state.toolbelt) renderToolbelt(state.toolbelt);
      renderBuffs();
    } else if (t === 'visibility') setVisible(data.visible === true);
    else if (t === 'day8:stats' && data.stats) renderStats(data.stats);
    else if (t === 'day8:location' && data.location) renderLocation(data.location);
    else if (t === 'activeItem') renderActiveItem(data.item || null);
    else if (t === 'toolbelt') renderToolbelt(data.toolbelt || null);
    else if (t === 'buffs') { state.buffs = Array.isArray(data.buffs) ? data.buffs : []; state.buffsReceivedAt = Date.now(); renderBuffs(); }
    else if (t === 'hitmarker') triggerHitmarker(data.headshot === true, data.killed === true);
    else if (t === 'actionTimer') renderActionTimer(data.timer || null);
  }

  setInterval(() => { if (state.visible && state.buffs.length > 0) renderBuffs(); }, 1000);

  function startPreview() {
    const presets = {
      phosphor: { label: 'Phosphor', accent: '#4ade80', accentBright: '#86efac', accentDim: '#14532d', border: '#276b3f', panel: '#09110b', panelAlt: '#111d14', text: '#e6f7eb', muted: '#7da689', health: '#4ade80', stamina: '#38bdf8', food: '#eab308', water: '#22d3ee', stealth: '#a3e635', xp: '#4ade80', warning: '#ef4444' },
      amber_ops: { label: 'Amber Ops', accent: '#f59e0b', accentBright: '#fcd34d', accentDim: '#78350f', border: '#925416', panel: '#110d08', panelAlt: '#1c150c', text: '#fef3c7', muted: '#b09468', health: '#ef4444', stamina: '#f59e0b', food: '#fb923c', water: '#38bdf8', stealth: '#a3e635', xp: '#fcd34d', warning: '#ff3b30' },
      hazard: { label: 'Hazard', accent: '#eab308', accentBright: '#fef08a', accentDim: '#713f12', border: '#8a6b14', panel: '#10100d', panelAlt: '#1b1a14', text: '#f7f6eb', muted: '#9e9b82', health: '#dc2626', stamina: '#eab308', food: '#f97316', water: '#38bdf8', stealth: '#84cc16', xp: '#facc15', warning: '#ff2d20' },
      crimson_ops: { label: 'Crimson Ops', accent: '#ef4444', accentBright: '#fca5a5', accentDim: '#7f1d1d', border: '#992626', panel: '#120a0a', panelAlt: '#1e1111', text: '#fae8e8', muted: '#a67e7e', health: '#ef4444', stamina: '#60a5fa', food: '#f59e0b', water: '#38bdf8', stealth: '#86efac', xp: '#f87171', warning: '#ff1f1f' },
      cobalt_tac: { label: 'Cobalt Tac', accent: '#38bdf8', accentBright: '#bae6fd', accentDim: '#0c4a6e', border: '#1d668f', panel: '#081016', panelAlt: '#101c26', text: '#e6f4fc', muted: '#7ba1ba', health: '#f43f5e', stamina: '#38bdf8', food: '#f59e0b', water: '#22d3ee', stealth: '#4ade80', xp: '#7dd3fc', warning: '#fb7185' },
      sandstorm: { label: 'Sandstorm', accent: '#d6b078', accentBright: '#f0d7ae', accentDim: '#6b5333', border: '#876b43', panel: '#12100c', panelAlt: '#1e1a14', text: '#f5efe6', muted: '#a69884', health: '#d9483b', stamina: '#6ba8d9', food: '#d69c47', water: '#52b8d9', stealth: '#8ec97a', xp: '#e6c58a', warning: '#ff453a' },
    };
    const params = new URLSearchParams(window.location.search || '');
    const initial = presets[params.get('theme')] ? params.get('theme') : 'phosphor';
    if (params.get('toolbelt') === '1') state.config.widgets.Toolbelt = true;
    state.config.palette = presets[initial];
    if (params.get('notoolbar') !== '1') {
      const bar = el('preview-bar');
      bar.classList.remove('hidden');
      Object.keys(presets).forEach((id) => {
        const b = document.createElement('button');
        b.className = 'preview-btn' + (id === initial ? ' active' : '');
        b.textContent = presets[id].label;
        b.onclick = () => { state.config.palette = presets[id]; applyTheme(state.config); };
        bar.appendChild(b);
      });
    }
    applyTheme(state.config);
    setVisible(true);
    renderStats({ health: 84, maxHealth: 100, stamina: 72, maxStamina: 100, food: 78, maxFood: 100, water: 64, maxWater: 100, temperature: 55, stealth: 48, level: 21, xp: 6850, xpToNextLevel: 10000, lootStage: 42, zombieKills: 134, bloodMoonProgress: 0 });
    renderLocation({ pos: { x: -412, y: 58, z: 924 }, heading: 90, biome: 'wasteland', poi: 'Bunker Alpha-04', day: 21, hour: 21, minute: 15 });
    renderActiveItem({ name: 'gunMGT2TacticalAR', label: 'Tactical AR', kind: 'gun', quality: 5, loadedAmmo: 22, magazineSize: 30, reserveAmmo: 180, durability: 540, maxDurability: 600 });
    state.buffs = [
      { name: 'buffFortBites', label: 'Fort Bites', kind: 'other', secondsLeft: 210 },
      { name: 'buffInfection', label: 'Infection', kind: 'illness', secondsLeft: 85 },
    ];
    state.buffsReceivedAt = Date.now();
    renderBuffs();
    state.toolbelt = { size: 10, selected: 1, slots: { '1': { name: 'gun', count: 1, uses: 0.90 }, '2': { name: 'knife', count: 1, uses: 0.78 }, '3': { name: 'med', count: 3 }, '4': { name: 'grenade', count: 6 } } };
    if (state.config.widgets.Toolbelt) renderToolbelt(state.toolbelt);
  }

  if (typeof module !== 'undefined' && module.exports) {
    module.exports = { formatTime, formatTemp, formatDuration, formatBiome, cardinalOf, handleMessage, state };
  }

  if (typeof window !== 'undefined' && typeof document !== 'undefined') {
    initCompassStrip();
    window.addEventListener('message', (e) => handleMessage(e.data));
    if (IS_BROWSER_PREVIEW) startPreview();
    else if (typeof fetch === 'function') fetch('https://' + RESOURCE + '/ready', { method: 'POST', body: '{}' }).catch(() => {});
  }
})();
