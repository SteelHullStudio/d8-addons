(function () {
  'use strict';

  const RESOURCE = (typeof GetParentResourceName === 'function')
    ? GetParentResourceName()
    : 'd8-custom-hud-v2';

  const IS_BROWSER_PREVIEW = (typeof window !== 'undefined' && window.location &&
    window.location.search && window.location.search.indexOf('preview=1') !== -1);

  const XP_CIRC = 2 * Math.PI * 27; // 169.65
  const STEP_PX = 26;
  const DEG_PER_MARK = 15;

  const BIOME_LABELS = {
    pine_forest: 'Pine Forest',
    forest: 'Forest',
    burnt_forest: 'Burnt Forest',
    desert: 'Desert',
    snow: 'Snow',
    wasteland: 'Wasteland',
    water: 'Water',
  };

  const state = {
    visible: false,
    config: {
      palette: {
        accent: '#38bdf8', accentBright: '#7dd3fc', accentDim: '#164e63',
        border: '#2c5b75', panel: '#0c131a', panelAlt: '#15202b',
        text: '#f0f7fc', muted: '#8ca6bd', health: '#f43f5e', stamina: '#38bdf8',
        food: '#f59e0b', water: '#22d3ee', stealth: '#34d399', xp: '#7dd3fc', warning: '#fb7185',
      },
      dockPosition: 'center',
      cornerRadius: 12,
      glassGlow: true,
      scale: 1.0,
      opacity: 0.90,
      clockFormat: 24,
      temperatureUnit: 'C',
      lowVitalThreshold: 0.25,
      widgets: {
        Vitals: true, Stealth: true, StageBadges: true, Compass: true,
        DayTime: true, Location: true, ActiveWeapon: true, XpBar: true,
        Buffs: true, Toolbelt: false, Hitmarker: true, ActionTimer: true, Coords: false,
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

  function formatBiome(raw) {
    if (!raw || typeof raw !== 'string') return '';
    const k = raw.toLowerCase();
    return BIOME_LABELS[k] || raw.replace(/_/g, ' ').replace(/\b\w/g, (c) => c.toUpperCase());
  }

  function formatTime(hour, minute, fmt) {
    const h = clamp(Math.floor(hour || 0), 0, 23);
    const m = clamp(Math.floor(minute || 0), 0, 59);
    const mm = m < 10 ? '0' + m : '' + m;
    if (fmt === 12) return ((h % 12) || 12) + ':' + mm + ' ' + (h >= 12 ? 'PM' : 'AM');
    return (h < 10 ? '0' + h : '' + h) + ':' + mm;
  }

  function formatTemp(tempF, unit) {
    if (typeof tempF !== 'number' || isNaN(tempF)) return '--';
    return unit === 'F' ? Math.round(tempF) + '°F' : Math.round((tempF - 32) * (5 / 9)) + '°C';
  }

  function formatDuration(sec) {
    if (typeof sec !== 'number' || isNaN(sec) || sec <= 0) return '';
    const s = Math.ceil(sec);
    if (s >= 60) {
      const m = Math.floor(s / 60);
      const r = s % 60;
      return m + ':' + (r < 10 ? '0' + r : r);
    }
    return s + 's';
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
      span.textContent = info ? info.t : String(norm);
      frag.appendChild(span);
    }
    strip.innerHTML = '';
    strip.appendChild(frag);
  }

  function updateCompass(heading) {
    const strip = el('compass-strip');
    if (!strip) return;
    const h = ((Number(heading) || 0) % 360 + 360) % 360;
    const px = 210 - (((h + 360) / DEG_PER_MARK) * STEP_PX) - (STEP_PX / 2);
    strip.style.transform = 'translate3d(' + px.toFixed(1) + 'px, 0, 0)';
    el('compass-deg').textContent = Math.round(h) + '°';
  }

  function applyTheme(cfg) {
    const root = document.documentElement.style;
    const pal = cfg.palette || {};
    const map = {
      '--v2-accent': pal.accent, '--v2-accent-bright': pal.accentBright, '--v2-accent-dim': pal.accentDim,
      '--v2-border': pal.border, '--v2-panel': pal.panel, '--v2-panel-alt': pal.panelAlt,
      '--v2-text': pal.text, '--v2-muted': pal.muted, '--v2-health': pal.health,
      '--v2-stamina': pal.stamina, '--v2-food': pal.food, '--v2-water': pal.water,
      '--v2-stealth': pal.stealth, '--v2-xp': pal.xp, '--v2-warning': pal.warning,
    };
    Object.keys(map).forEach((k) => { if (map[k]) root.setProperty(k, map[k]); });
    root.setProperty('--v2-radius', clamp(Number(cfg.cornerRadius ?? 12), 0, 20) + 'px');
    root.setProperty('--v2-scale', String(clamp(Number(cfg.scale) || 1.0, 0.75, 1.40)));
    root.setProperty('--v2-opacity', String(clamp(Number(cfg.opacity) || 0.90, 0.40, 1.00)));

    const hud = el('hud');
    if (!hud) return;
    hud.dataset.dock = cfg.dockPosition === 'left' ? 'left' : 'center';
    hud.classList.toggle('glow', cfg.glassGlow !== false);

    const w = cfg.widgets || {};
    el('vitals-dock').classList.toggle('hidden', !w.Vitals);
    el('stealth-pill').classList.toggle('hidden', !w.Stealth);
    el('compass-wrap').classList.toggle('hidden', !w.Compass && !w.DayTime);
    el('compass-wrap').querySelector('.compass-pill').classList.toggle('hidden', !w.Compass);
    el('meta-chip').classList.toggle('hidden', !w.DayTime);
    el('coords-row').classList.toggle('hidden', !w.Coords);
    el('coords-sep').classList.toggle('hidden', !w.Coords);
    el('location-card').classList.toggle('hidden', !w.Location && !w.StageBadges);
    el('stage-row').classList.toggle('hidden', !w.StageBadges);
    el('buffs-wrap').classList.toggle('hidden', !w.Buffs);
    el('toolbelt-wrap').classList.toggle('hidden', !w.Toolbelt);
    el('xp-halo-ring').style.opacity = w.XpBar ? '1' : '0';
    if (!w.ActiveWeapon) el('weapon-wrap').classList.add('hidden');
  }

  function renderStats(s) {
    if (!s) return;
    state.stats = s;
    const low = state.config.lowVitalThreshold || 0.25;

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

    el('hp-fill').style.width = (hpR * 100).toFixed(1) + '%';
    el('hp-val').textContent = hp + ' / ' + maxHp;
    el('hp-block').classList.toggle('low-vital', hpR <= low);

    el('st-fill').style.width = (stR * 100).toFixed(1) + '%';
    el('st-val').textContent = st + ' / ' + maxSt;
    el('st-block').classList.toggle('low-vital', stR <= low);

    el('food-fill').style.width = (foodR * 100).toFixed(1) + '%';
    el('food-val').textContent = String(food);
    el('food-block').classList.toggle('low-vital', foodR <= low);

    el('water-fill').style.width = (waterR * 100).toFixed(1) + '%';
    el('water-val').textContent = String(water);
    el('water-block').classList.toggle('low-vital', waterR <= low);

    const stealth = clamp(Math.round(s.stealth || 0), 0, 100);
    el('stealth-fill').style.width = stealth + '%';
    el('stealth-val').textContent = String(stealth);

    const level = Math.max(1, Math.round(s.level || 1));
    el('level-val').textContent = String(level);
    const xpR = clamp((s.xp || 0) / Math.max(1, s.xpToNextLevel || 1000), 0, 1);
    el('xp-halo-ring').style.strokeDashoffset = (XP_CIRC * (1 - xpR)).toFixed(2);

    el('loot-stage-val').textContent = String(Math.max(1, Math.round(s.lootStage || 1)));
    el('kills-val').textContent = String(Math.max(0, Math.round(s.zombieKills || 0)));
    el('temp-label').textContent = formatTemp(s.temperature, state.config.temperatureUnit);
    el('day-label').classList.toggle('bloodmoon', (s.bloodMoonProgress || 0) > 0);
  }

  function renderLocation(loc) {
    if (!loc) return;
    state.location = loc;
    updateCompass(loc.heading);
    if (typeof loc.day === 'number') el('day-label').textContent = 'DAY ' + Math.max(1, Math.floor(loc.day));
    if (typeof loc.hour === 'number') el('time-label').textContent = formatTime(loc.hour, loc.minute, state.config.clockFormat);
    const poiEl = el('location-poi');
    if (loc.poi) { poiEl.textContent = loc.poi + ' ·'; poiEl.classList.remove('hidden'); }
    else { poiEl.classList.add('hidden'); }
    el('location-biome').textContent = formatBiome(loc.biome) || 'Wilderness';
    if (loc.pos) {
      const x = Math.round(loc.pos.x || 0), z = Math.round(loc.pos.z || 0);
      el('coords-row').textContent = (x >= 0 ? x + 'E' : Math.abs(x) + 'W') + ' · ' + (z >= 0 ? z + 'N' : Math.abs(z) + 'S');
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
    el('weapon-name').textContent = item.label || item.name;
    const qEl = el('weapon-quality');
    if (item.quality && item.quality > 0) { qEl.textContent = 'Q' + item.quality; qEl.classList.remove('hidden'); }
    else qEl.classList.add('hidden');

    const iconName = item.icon || item.name;
    const imgEl = el('weapon-icon'), fbEl = el('weapon-icon-fallback');
    if (state.iconCache[iconName]) {
      imgEl.src = state.iconCache[iconName]; imgEl.classList.remove('hidden'); fbEl.classList.add('hidden');
    } else {
      imgEl.classList.add('hidden'); fbEl.textContent = (item.kind || 'ITEM').slice(0, 4).toUpperCase(); fbEl.classList.remove('hidden');
      requestIcons([iconName], () => { if (state.activeItem) renderActiveItem(state.activeItem); });
    }

    const ammoRow = el('weapon-ammo-row');
    if (item.kind === 'gun') {
      const loaded = Math.max(0, Math.round(item.loadedAmmo || 0));
      const cap = Math.max(1, Math.round(item.magazineSize || 1));
      el('weapon-loaded').textContent = String(loaded);
      el('weapon-loaded').classList.toggle('low', loaded === 0 || (loaded / cap) <= 0.25);
      el('weapon-reserve').textContent = String(Math.max(0, Math.round(item.reserveAmmo || 0)));
      ammoRow.classList.remove('hidden');
    } else if (item.count && item.count > 1) {
      el('weapon-loaded').textContent = 'x' + item.count;
      el('weapon-loaded').classList.remove('low');
      el('weapon-reserve').textContent = '';
      ammoRow.classList.remove('hidden');
    } else ammoRow.classList.add('hidden');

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
      const chip = document.createElement('div');
      chip.className = 'buff-chip kind-' + (b.kind || 'other');
      const dot = document.createElement('span'); dot.className = 'buff-chip-dot'; chip.appendChild(dot);
      const lbl = document.createElement('span'); lbl.textContent = b.label || b.name; chip.appendChild(lbl);
      if (typeof b.secondsLeft === 'number' && b.secondsLeft > 0) {
        const rem = Math.max(0, b.secondsLeft - elapsed);
        if (rem > 0) {
          const t = document.createElement('span'); t.className = 'buff-chip-time'; t.textContent = formatDuration(rem); chip.appendChild(t);
        }
      }
      wrap.appendChild(chip);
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
    el('action-timer-label').textContent = timer.label || 'Action';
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
      arctic: { label: 'Arctic', accent: '#38bdf8', accentBright: '#7dd3fc', accentDim: '#164e63', border: '#2c5b75', panel: '#0c131a', panelAlt: '#15202b', text: '#f0f7fc', muted: '#8ca6bd', health: '#f43f5e', stamina: '#38bdf8', food: '#f59e0b', water: '#22d3ee', stealth: '#34d399', xp: '#7dd3fc', warning: '#fb7185' },
      emerald: { label: 'Emerald', accent: '#10b981', accentBright: '#6ee7b7', accentDim: '#064e3b', border: '#1f6e54', panel: '#0a1411', panelAlt: '#12221d', text: '#ecfdf5', muted: '#88b3a2', health: '#ef4444', stamina: '#2dd4bf', food: '#eab308', water: '#38bdf8', stealth: '#34d399', xp: '#6ee7b7', warning: '#f87171' },
      ember: { label: 'Ember', accent: '#f97316', accentBright: '#fdba74', accentDim: '#7c2d12', border: '#9a4520', panel: '#140f0c', panelAlt: '#211813', text: '#fff7ed', muted: '#b89b88', health: '#ef4444', stamina: '#38bdf8', food: '#fb923c', water: '#38bdf8', stealth: '#86efac', xp: '#fbbf24', warning: '#ff4d4f' },
      cobalt: { label: 'Cobalt', accent: '#3b82f6', accentBright: '#93c5fd', accentDim: '#1e3a8a', border: '#2d56a8', panel: '#0b101d', panelAlt: '#131b30', text: '#eff6ff', muted: '#91a4cc', health: '#f43f5e', stamina: '#60a5fa', food: '#f59e0b', water: '#38bdf8', stealth: '#4ade80', xp: '#93c5fd', warning: '#fb7185' },
      rose: { label: 'Rose', accent: '#f43f5e', accentBright: '#fda4af', accentDim: '#881337', border: '#9f2848', panel: '#150d10', panelAlt: '#22151a', text: '#fff1f2', muted: '#ba929c', health: '#fb7185', stamina: '#60a5fa', food: '#f59e0b', water: '#38bdf8', stealth: '#6ee7b7', xp: '#fda4af', warning: '#ff2d55' },
      monochrome: { label: 'Monochrome', accent: '#d4d4d8', accentBright: '#ffffff', accentDim: '#3f3f46', border: '#52525b', panel: '#0d0d0f', panelAlt: '#18181b', text: '#fafafa', muted: '#a1a1aa', health: '#e11d48', stamina: '#e4e4e7', food: '#d4a359', water: '#7dd3fc', stealth: '#a3e635', xp: '#ffffff', warning: '#fb7185' },
    };
    const params = new URLSearchParams(window.location.search || '');
    const initial = presets[params.get('theme')] ? params.get('theme') : 'arctic';
    if (params.get('dock') === 'left') state.config.dockPosition = 'left';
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
    renderStats({ health: 86, maxHealth: 100, stamina: 78, maxStamina: 100, food: 92, maxFood: 100, water: 84, maxWater: 100, temperature: 62, stealth: 36, level: 18, xp: 7100, xpToNextLevel: 10000, lootStage: 34, zombieKills: 89, bloodMoonProgress: 0 });
    renderLocation({ pos: { x: 640, y: 63, z: -210 }, heading: 315, biome: 'snow', poi: 'Frost Ridge Outpost', day: 12, hour: 15, minute: 20 });
    renderActiveItem({ name: 'gunRifleT2LeverActionRifle', label: 'Lever-Action', kind: 'gun', quality: 4, loadedAmmo: 5, magazineSize: 5, reserveAmmo: 64, durability: 410, maxDurability: 500 });
    state.buffs = [
      { name: 'buffWellFed', label: 'Well Fed', kind: 'other', secondsLeft: 320 },
      { name: 'buffInjuryAbrasion', label: 'Abrasion', kind: 'injury', secondsLeft: 45 },
    ];
    state.buffsReceivedAt = Date.now();
    renderBuffs();
    state.toolbelt = { size: 10, selected: 1, slots: { '1': { name: 'gun', count: 1, uses: 0.82 }, '2': { name: 'axe', count: 1, uses: 0.65 }, '3': { name: 'med', count: 4 }, '4': { name: 'water', count: 2 } } };
    if (state.config.widgets.Toolbelt) renderToolbelt(state.toolbelt);
  }

  if (typeof module !== 'undefined' && module.exports) {
    module.exports = { formatTime, formatTemp, formatDuration, formatBiome, handleMessage, state };
  }

  if (typeof window !== 'undefined' && typeof document !== 'undefined') {
    initCompassStrip();
    window.addEventListener('message', (e) => handleMessage(e.data));
    if (IS_BROWSER_PREVIEW) startPreview();
    else if (typeof fetch === 'function') fetch('https://' + RESOURCE + '/ready', { method: 'POST', body: '{}' }).catch(() => {});
  }
})();
