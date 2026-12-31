(function () {
  'use strict';

  const RESOURCE = (typeof GetParentResourceName === 'function')
    ? GetParentResourceName()
    : 'd8-custom-hud-v1';

  const IS_BROWSER_PREVIEW = (typeof window !== 'undefined' && window.location &&
    window.location.search && window.location.search.indexOf('preview=1') !== -1);

  const HEALTH_CIRC = 2 * Math.PI * 54;   // 339.29
  const STAMINA_CIRC = 2 * Math.PI * 44;  // 276.46
  const STEALTH_CIRC = 2 * Math.PI * 18;  // 113.10
  const COMPASS_STEP_PX = 24;             // 15 degrees per mark -> 24px per 15deg
  const COMPASS_DEG_PER_MARK = 15;
  const COMPASS_PX_PER_DEG = COMPASS_STEP_PX / COMPASS_DEG_PER_MARK;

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
        accent: '#d98a2b',
        accentBright: '#f4b459',
        accentDim: '#7a4d19',
        border: '#8a5c28',
        panel: '#121110',
        panelAlt: '#1c1916',
        text: '#f2ece1',
        muted: '#a39887',
        health: '#c9322b',
        stamina: '#2b85d9',
        food: '#d6932e',
        water: '#3daee0',
        stealth: '#7ec868',
        xp: '#e6b83a',
        warning: '#ff4036',
      },
      vitalsStyle: 'ring',
      foodWaterStyle: 'compact',
      scale: 1.0,
      opacity: 0.92,
      clockFormat: 24,
      temperatureUnit: 'C',
      lowVitalThreshold: 0.25,
      widgets: {
        Vitals: true,
        Stealth: true,
        StageBadges: true,
        Compass: true,
        DayTime: true,
        Location: true,
        ActiveWeapon: true,
        XpBar: true,
        Buffs: true,
        Toolbelt: false,
        Hitmarker: true,
        ActionTimer: true,
        Coords: false,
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
    const key = raw.toLowerCase();
    if (BIOME_LABELS[key]) return BIOME_LABELS[key];
    return raw.replace(/_/g, ' ').replace(/\b\w/g, (c) => c.toUpperCase());
  }

  function formatTime(hour, minute, format) {
    const h = clamp(Math.floor(hour || 0), 0, 23);
    const m = clamp(Math.floor(minute || 0), 0, 59);
    const mm = m < 10 ? '0' + m : '' + m;
    if (format === 12) {
      const ampm = h >= 12 ? 'PM' : 'AM';
      const h12 = (h % 12) || 12;
      return h12 + ':' + mm + ' ' + ampm;
    }
    const hh = h < 10 ? '0' + h : '' + h;
    return hh + ':' + mm;
  }

  function formatTemp(tempF, unit) {
    if (typeof tempF !== 'number' || isNaN(tempF)) return '--';
    if (unit === 'F') return Math.round(tempF) + '°F';
    return Math.round((tempF - 32) * (5 / 9)) + '°C';
  }

  function formatDuration(sec) {
    if (typeof sec !== 'number' || isNaN(sec) || sec <= 0) return '';
    const s = Math.ceil(sec);
    if (s >= 3600) {
      const h = Math.floor(s / 3600);
      const m = Math.floor((s % 3600) / 60);
      return h + 'h' + (m > 0 ? m + 'm' : '');
    }
    if (s >= 60) {
      const m = Math.floor(s / 60);
      const r = s % 60;
      return m + ':' + (r < 10 ? '0' + r : r);
    }
    return s + 's';
  }

  // Build 3 full revolutions (-360..+720) so compass scrolls smoothly around 0/360 without jumping.
  function initCompassStrip() {
    const strip = el('compass-strip');
    if (!strip) return;
    const labels = {
      0: { txt: 'N', cls: 'cardinal' },
      45: { txt: 'NE', cls: 'inter' },
      90: { txt: 'E', cls: 'cardinal' },
      135: { txt: 'SE', cls: 'inter' },
      180: { txt: 'S', cls: 'cardinal' },
      225: { txt: 'SW', cls: 'inter' },
      270: { txt: 'W', cls: 'cardinal' },
      315: { txt: 'NW', cls: 'inter' },
    };
    const frag = document.createDocumentFragment();
    for (let deg = -360; deg <= 720; deg += COMPASS_DEG_PER_MARK) {
      const norm = ((deg % 360) + 360) % 360;
      const info = labels[norm];
      const span = document.createElement('span');
      span.className = 'compass-mark ' + (info ? info.cls : 'tick');
      if (info) span.textContent = info.txt;
      frag.appendChild(span);
    }
    strip.innerHTML = '';
    strip.appendChild(frag);
  }

  function updateCompass(heading) {
    const strip = el('compass-strip');
    if (!strip) return;
    const h = ((Number(heading) || 0) % 360 + 360) % 360;
    const frameHalf = 195; // 390 / 2
    const indexOffset = (h + 360) / COMPASS_DEG_PER_MARK;
    const px = frameHalf - (indexOffset * COMPASS_STEP_PX) - (COMPASS_STEP_PX / 2);
    strip.style.transform = 'translate3d(' + px.toFixed(1) + 'px, 0, 0)';
  }

  function applyTheme(cfg) {
    const root = document.documentElement.style;
    const pal = cfg.palette || {};
    const map = {
      '--hud-accent': pal.accent,
      '--hud-accent-bright': pal.accentBright,
      '--hud-accent-dim': pal.accentDim,
      '--hud-border': pal.border,
      '--hud-panel': pal.panel,
      '--hud-panel-alt': pal.panelAlt,
      '--hud-text': pal.text,
      '--hud-muted': pal.muted,
      '--hud-health': pal.health,
      '--hud-stamina': pal.stamina,
      '--hud-food': pal.food,
      '--hud-water': pal.water,
      '--hud-stealth': pal.stealth,
      '--hud-xp': pal.xp,
      '--hud-warning': pal.warning,
    };
    Object.keys(map).forEach((k) => {
      if (map[k]) root.setProperty(k, map[k]);
    });
    root.setProperty('--hud-scale', String(clamp(Number(cfg.scale) || 1.0, 0.75, 1.40)));
    root.setProperty('--hud-opacity', String(clamp(Number(cfg.opacity) || 0.92, 0.40, 1.0)));

    const hud = el('hud');
    if (!hud) return;
    hud.dataset.vitals = cfg.vitalsStyle || 'ring';
    hud.dataset.fw = cfg.foodWaterStyle || 'compact';

    const w = cfg.widgets || {};
    const isRing = (cfg.vitalsStyle || 'ring') === 'ring';
    const isSideBars = isRing && (cfg.foodWaterStyle === 'bars');

    el('vitals-wrap').classList.toggle('hidden', !w.Vitals);
    el('vitals-ring-box').classList.toggle('hidden', !isRing);
    el('vitals-bars-box').classList.toggle('hidden', isRing);
    el('fw-compact').classList.toggle('hidden', isSideBars);
    el('fw-sidebars').classList.toggle('hidden', !isSideBars);
    el('stealth-badge').classList.toggle('hidden', !w.Stealth);
    el('stage-strip').classList.toggle('hidden', !w.StageBadges);
    el('buffs-wrap').classList.toggle('hidden', !w.Buffs);
    el('compass-wrap').classList.toggle('hidden', !w.Compass && !w.DayTime);
    el('compass-wrap').querySelector('.compass-frame').classList.toggle('hidden', !w.Compass);
    el('daytime-row').classList.toggle('hidden', !w.DayTime);
    el('coords-row').classList.toggle('hidden', !w.Coords);
    el('location-wrap').classList.toggle('hidden', !w.Location);
    el('xp-wrap').classList.toggle('hidden', !w.XpBar);
    el('toolbelt-wrap').classList.toggle('hidden', !w.Toolbelt);
    if (!w.ActiveWeapon) el('weapon-wrap').classList.add('hidden');
  }

  function renderStats(s) {
    if (!s) return;
    state.stats = s;
    const low = state.config.lowVitalThreshold || 0.25;

    const hp = Math.max(0, Math.round(s.health || 0));
    const maxHp = Math.max(1, Math.round(s.maxHealth || 100));
    const hpRatio = clamp(hp / maxHp, 0, 1);

    const st = Math.max(0, Math.round(s.stamina || 0));
    const maxSt = Math.max(1, Math.round(s.maxStamina || 100));
    const stRatio = clamp(st / maxSt, 0, 1);

    const food = Math.max(0, Math.round(s.food || 0));
    const maxFood = Math.max(1, Math.round(s.maxFood || 100));
    const foodRatio = clamp(food / maxFood, 0, 1);

    const water = Math.max(0, Math.round(s.water || 0));
    const maxWater = Math.max(1, Math.round(s.maxWater || 100));
    const waterRatio = clamp(water / maxWater, 0, 1);

    const stealth = clamp(Math.round(s.stealth || 0), 0, 100);
    const level = Math.max(1, Math.round(s.level || 1));

    // Ring mode
    el('health-ring').style.strokeDashoffset = (HEALTH_CIRC * (1 - hpRatio)).toFixed(2);
    el('stamina-ring').style.strokeDashoffset = (STAMINA_CIRC * (1 - stRatio)).toFixed(2);
    el('ring-hp-val').textContent = hp + '/' + maxHp;
    el('ring-st-val').textContent = st + '/' + maxSt;
    el('ring-hp-row').classList.toggle('low-vital', hpRatio <= low);
    el('ring-st-row').classList.toggle('low-vital', stRatio <= low);

    el('food-compact-val').textContent = String(food);
    el('water-compact-val').textContent = String(water);
    el('food-pill').classList.toggle('low-vital', foodRatio <= low);
    el('water-pill').classList.toggle('low-vital', waterRatio <= low);
    el('level-ring-val').textContent = String(level);

    // Side vertical bars
    el('food-vbar-fill').style.height = (foodRatio * 100).toFixed(1) + '%';
    el('water-vbar-fill').style.height = (waterRatio * 100).toFixed(1) + '%';
    el('food-vbar-val').textContent = String(food);
    el('water-vbar-val').textContent = String(water);
    el('food-vbar-card').classList.toggle('low-vital', foodRatio <= low);
    el('water-vbar-card').classList.toggle('low-vital', waterRatio <= low);

    // Horizontal bars mode
    el('level-bars-val').textContent = String(level);
    el('bar-hp-fill').style.width = (hpRatio * 100).toFixed(1) + '%';
    el('bar-st-fill').style.width = (stRatio * 100).toFixed(1) + '%';
    el('bar-food-fill').style.width = (foodRatio * 100).toFixed(1) + '%';
    el('bar-water-fill').style.width = (waterRatio * 100).toFixed(1) + '%';
    el('bar-hp-val').textContent = hp + '/' + maxHp;
    el('bar-st-val').textContent = st + '/' + maxSt;
    el('bar-food-val').textContent = String(food);
    el('bar-water-val').textContent = String(water);
    el('bar-hp-row').classList.toggle('low-vital', hpRatio <= low);
    el('bar-st-row').classList.toggle('low-vital', stRatio <= low);
    el('bar-food-row').classList.toggle('low-vital', foodRatio <= low);
    el('bar-water-row').classList.toggle('low-vital', waterRatio <= low);

    // Stealth
    el('stealth-ring').style.strokeDashoffset = (STEALTH_CIRC * (1 - stealth / 100)).toFixed(2);
    el('stealth-val').textContent = String(stealth);

    // Stage & Kills
    el('loot-stage-val').textContent = String(Math.max(1, Math.round(s.lootStage || 1)));
    el('kills-val').textContent = String(Math.max(0, Math.round(s.zombieKills || 0)));

    // XP Bar
    const xp = Math.max(0, Math.round(s.xp || 0));
    const xpNext = Math.max(1, Math.round(s.xpToNextLevel || 1000));
    const xpPct = clamp((xp / xpNext) * 100, 0, 100);
    el('xp-fill').style.width = xpPct.toFixed(1) + '%';
    el('xp-level').textContent = 'LV ' + level;
    el('xp-text').textContent = xp + ' / ' + xpNext + ' XP';

    // Temperature + Blood Moon indicator
    el('temp-label').textContent = formatTemp(s.temperature, state.config.temperatureUnit);
    el('day-label').classList.toggle('bloodmoon', (s.bloodMoonProgress || 0) > 0);
  }

  function renderLocation(loc) {
    if (!loc) return;
    state.location = loc;
    updateCompass(loc.heading);

    if (typeof loc.day === 'number') {
      el('day-label').textContent = 'DAY ' + Math.max(1, Math.floor(loc.day));
    }
    if (typeof loc.hour === 'number') {
      el('time-label').textContent = formatTime(loc.hour, loc.minute, state.config.clockFormat);
    }

    const poiEl = el('location-poi');
    if (loc.poi) {
      poiEl.textContent = loc.poi;
      poiEl.classList.remove('hidden');
    } else {
      poiEl.classList.add('hidden');
    }
    el('location-biome').textContent = formatBiome(loc.biome) || 'Wilderness';

    if (loc.pos) {
      const x = Math.round(loc.pos.x || 0);
      const y = Math.round(loc.pos.y || 0);
      const z = Math.round(loc.pos.z || 0);
      const ew = x >= 0 ? x + ' E' : Math.abs(x) + ' W';
      const ns = z >= 0 ? z + ' N' : Math.abs(z) + ' S';
      el('coords-row').textContent = ew + ' · ' + ns + ' · ' + (y >= 0 ? '+' : '') + y + 'm';
    }
  }

  function requestIcons(names, onLoaded) {
    if (IS_BROWSER_PREVIEW || typeof fetch !== 'function') return;
    const needed = [];
    for (let i = 0; i < names.length; i++) {
      const n = names[i];
      if (n && !state.iconCache[n] && !state.iconPending[n]) {
        state.iconPending[n] = true;
        needed.push(n);
      }
    }
    if (needed.length === 0) return;

    fetch('https://' + RESOURCE + '/__day8_icons', {
      method: 'POST',
      body: JSON.stringify({ icons: needed }),
    })
      .then((r) => r.json())
      .then((data) => {
        if (data && data.icons) {
          Object.keys(data.icons).forEach((k) => {
            delete state.iconPending[k];
            if (data.icons[k]) state.iconCache[k] = data.icons[k];
          });
          if (typeof onLoaded === 'function') onLoaded();
        }
      })
      .catch(() => {
        needed.forEach((k) => { delete state.iconPending[k]; });
      });
  }

  function renderActiveItem(item) {
    state.activeItem = item || null;
    const wrap = el('weapon-wrap');
    if (!state.config.widgets.ActiveWeapon || !item || !item.name) {
      wrap.classList.add('hidden');
      return;
    }
    wrap.classList.remove('hidden');

    el('weapon-name').textContent = item.label || item.name;
    const qEl = el('weapon-quality');
    if (item.quality && item.quality > 0) {
      qEl.textContent = 'Q' + item.quality;
      qEl.classList.remove('hidden');
    } else {
      qEl.classList.add('hidden');
    }

    const iconName = item.icon || item.name;
    const imgEl = el('weapon-icon');
    const fbEl = el('weapon-icon-fallback');
    if (state.iconCache[iconName]) {
      imgEl.src = state.iconCache[iconName];
      imgEl.classList.remove('hidden');
      fbEl.classList.add('hidden');
    } else {
      imgEl.classList.add('hidden');
      fbEl.textContent = (item.kind || 'ITEM').slice(0, 4).toUpperCase();
      fbEl.classList.remove('hidden');
      requestIcons([iconName], () => {
        if (state.activeItem) renderActiveItem(state.activeItem);
      });
    }

    const ammoRow = el('weapon-ammo-row');
    const durTrack = el('weapon-dur-track');
    const durFill = el('weapon-dur-fill');

    if (item.kind === 'gun') {
      const loaded = Math.max(0, Math.round(item.loadedAmmo || 0));
      const cap = Math.max(1, Math.round(item.magazineSize || 1));
      const reserve = Math.max(0, Math.round(item.reserveAmmo || 0));
      el('weapon-loaded').textContent = String(loaded);
      el('weapon-loaded').classList.toggle('low', loaded === 0 || (loaded / cap) <= 0.25);
      el('weapon-reserve').textContent = String(reserve);
      ammoRow.classList.remove('hidden');
    } else if (item.count && item.count > 1) {
      el('weapon-loaded').textContent = 'x' + item.count;
      el('weapon-loaded').classList.remove('low');
      el('weapon-reserve').textContent = '';
      ammoRow.classList.remove('hidden');
    } else {
      ammoRow.classList.add('hidden');
    }

    if (typeof item.durability === 'number' && typeof item.maxDurability === 'number' && item.maxDurability > 0) {
      const pct = clamp((item.durability / item.maxDurability) * 100, 0, 100);
      durFill.style.width = pct.toFixed(1) + '%';
      durTrack.classList.remove('hidden');
    } else {
      durTrack.classList.add('hidden');
    }
  }

  function renderToolbelt(tb) {
    state.toolbelt = tb || null;
    const wrap = el('toolbelt-wrap');
    if (!state.config.widgets.Toolbelt || !tb) {
      wrap.classList.add('hidden');
      return;
    }
    wrap.classList.remove('hidden');
    const size = clamp(Number(tb.size) || 10, 1, 10);
    const activeSlot = Number(tb.selected || tb.held || 0);
    const slots = tb.slots || {};
    const iconsToFetch = [];

    wrap.innerHTML = '';
    for (let i = 1; i <= size; i++) {
      const slot = slots[String(i)] || slots[i];
      const div = document.createElement('div');
      div.className = 'tb-slot' + (i === activeSlot ? ' active' : '');

      const num = document.createElement('span');
      num.className = 'tb-num';
      num.textContent = i === 10 ? '0' : String(i);
      div.appendChild(num);

      if (slot && slot.name) {
        const iconName = slot.icon || slot.name;
        if (state.iconCache[iconName]) {
          const img = document.createElement('img');
          img.className = 'tb-img';
          img.src = state.iconCache[iconName];
          img.alt = slot.label || slot.name;
          div.appendChild(img);
        } else {
          iconsToFetch.push(iconName);
        }
        if (slot.count && slot.count > 1) {
          const cnt = document.createElement('span');
          cnt.className = 'tb-count';
          cnt.textContent = String(slot.count);
          div.appendChild(cnt);
        }
        if (typeof slot.uses === 'number') {
          const d = document.createElement('div');
          d.className = 'tb-dur';
          const f = document.createElement('div');
          f.className = 'tb-dur-fill';
          f.style.width = clamp(slot.uses * 100, 0, 100).toFixed(1) + '%';
          d.appendChild(f);
          div.appendChild(d);
        }
      }
      wrap.appendChild(div);
    }

    if (iconsToFetch.length > 0) {
      requestIcons(iconsToFetch, () => {
        if (state.toolbelt) renderToolbelt(state.toolbelt);
      });
    }
  }

  function renderBuffs() {
    const wrap = el('buffs-wrap');
    if (!wrap || !state.config.widgets.Buffs) return;
    const elapsed = (Date.now() - state.buffsReceivedAt) / 1000;
    wrap.innerHTML = '';
    const list = state.buffs || [];
    for (let i = 0; i < Math.min(list.length, 6); i++) {
      const b = list[i];
      if (!b || (!b.label && !b.name)) continue;
      const pill = document.createElement('div');
      const kind = b.kind || 'other';
      pill.className = 'buff-pill kind-' + kind;

      const label = document.createElement('span');
      label.textContent = b.label || b.name;
      pill.appendChild(label);

      if (typeof b.secondsLeft === 'number' && b.secondsLeft > 0) {
        const rem = Math.max(0, b.secondsLeft - elapsed);
        if (rem > 0) {
          const t = document.createElement('span');
          t.className = 'buff-time';
          t.textContent = formatDuration(rem);
          pill.appendChild(t);
        }
      }
      wrap.appendChild(pill);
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
    state.hitTimer = setTimeout(() => {
      hm.classList.remove('show');
    }, killed ? 220 : 150);
  }

  function renderActionTimer(timer) {
    const box = el('action-timer');
    if (!box) return;
    if (!state.config.widgets.ActionTimer || !timer || !timer.active) {
      box.classList.add('hidden');
      return;
    }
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
    } else if (t === 'visibility') {
      setVisible(data.visible === true);
    } else if (t === 'day8:stats' && data.stats) {
      renderStats(data.stats);
    } else if (t === 'day8:location' && data.location) {
      renderLocation(data.location);
    } else if (t === 'activeItem') {
      renderActiveItem(data.item || null);
    } else if (t === 'toolbelt') {
      renderToolbelt(data.toolbelt || null);
    } else if (t === 'buffs') {
      state.buffs = Array.isArray(data.buffs) ? data.buffs : [];
      state.buffsReceivedAt = Date.now();
      renderBuffs();
    } else if (t === 'hitmarker') {
      triggerHitmarker(data.headshot === true, data.killed === true);
    } else if (t === 'actionTimer') {
      renderActionTimer(data.timer || null);
    } else if (t === 'spotlight') {
      // Showcase framing hook (d8-tour)
      const hud = el('hud');
      if (hud) hud.classList.toggle('spotlight', Boolean(data.opts));
    }
  }

  // Smooth local 1s countdown for active buff timers (no Lua messages needed).
  setInterval(() => {
    if (state.visible && state.buffs.length > 0) {
      renderBuffs();
    }
  }, 1000);

  // Built-in preview mode (?preview=1) for verifying all 6 themes in a browser.
  function startPreview() {
    document.body.classList.add('preview-bg');
    const presets = {
      amber: { label: 'Amber', accent: '#d98a2b', accentBright: '#f4b459', accentDim: '#7a4d19', border: '#8a5c28', panel: '#121110', panelAlt: '#1c1916', text: '#f2ece1', muted: '#a39887', health: '#c9322b', stamina: '#2b85d9', food: '#d6932e', water: '#3daee0', stealth: '#7ec868', xp: '#e6b83a', warning: '#ff4036' },
      steel: { label: 'Steel', accent: '#8fa3b8', accentBright: '#c2d2e3', accentDim: '#455260', border: '#5b6a7a', panel: '#101317', panelAlt: '#191e24', text: '#ecf1f6', muted: '#8f9aa6', health: '#c93b3b', stamina: '#3f8fd6', food: '#c49a45', water: '#4cb4dc', stealth: '#78c488', xp: '#b5c7d9', warning: '#ff4a40' },
      blood_red: { label: 'Blood Red', accent: '#c82829', accentBright: '#f05152', accentDim: '#6e1718', border: '#8c2426', panel: '#140e0e', panelAlt: '#1f1515', text: '#f4eaea', muted: '#a88e8e', health: '#e02f2f', stamina: '#3b82d6', food: '#d98938', water: '#42a8dc', stealth: '#80c276', xp: '#e04c4c', warning: '#ff2e2e' },
      verdigris: { label: 'Verdigris', accent: '#2fa88f', accentBright: '#5cd6bd', accentDim: '#1a5c4e', border: '#2b7868', panel: '#0d1514', panelAlt: '#14211f', text: '#e7f3f0', muted: '#87a69f', health: '#cc3b3b', stamina: '#34a8d9', food: '#d49a3a', water: '#3fc4d6', stealth: '#5fd4a5', xp: '#45c9ad', warning: '#ff4a3d' },
      ice_blue: { label: 'Ice Blue', accent: '#3c99e6', accentBright: '#78c2ff', accentDim: '#1f517a', border: '#2d6ea3', panel: '#0d131a', panelAlt: '#141d28', text: '#e9f2fa', muted: '#89a1b8', health: '#d13b45', stamina: '#47b5ff', food: '#d99e3d', water: '#4dc8f5', stealth: '#6ed19c', xp: '#5eb3f7', warning: '#ff4a45' },
      violet: { label: 'Violet', accent: '#934cd9', accentBright: '#bd82fa', accentDim: '#4f2775', border: '#6e38a3', panel: '#130f18', panelAlt: '#1d1626', text: '#f1ebf7', muted: '#a191b3', health: '#d93855', stamina: '#478ef0', food: '#d9973e', water: '#4bb8e8', stealth: '#76cc8f', xp: '#b06ef2', warning: '#ff4258' },
    };

    const params = new URLSearchParams(window.location.search || '');
    const initialTheme = presets[params.get('theme')] ? params.get('theme') : 'amber';
    const hideBar = params.get('notoolbar') === '1';
    const wantToolbelt = params.get('toolbelt') === '1';
    const wantLayout = params.get('vitals');
    const wantFw = params.get('fw');
    const bgUrl = params.get('bg');
    if (bgUrl) {
      document.body.style.background = 'url("' + bgUrl.replace(/"/g, '') + '") center/cover no-repeat fixed';
    }
    if (wantLayout === 'bars' || wantLayout === 'ring') state.config.vitalsStyle = wantLayout;
    if (wantFw === 'bars' || wantFw === 'compact') state.config.foodWaterStyle = wantFw;
    if (wantToolbelt) state.config.widgets.Toolbelt = true;

    const bar = el('preview-bar');
    if (!hideBar) bar.classList.remove('hidden');

    const applyPreset = (id) => {
      state.config.palette = presets[id];
      applyTheme(state.config);
      Array.from(bar.querySelectorAll('[data-preset]')).forEach((b) => {
        b.classList.toggle('active', b.dataset.preset === id);
      });
    };

    Object.keys(presets).forEach((id) => {
      const btn = document.createElement('button');
      btn.className = 'preview-btn' + (id === initialTheme ? ' active' : '');
      btn.dataset.preset = id;
      btn.textContent = presets[id].label;
      btn.onclick = () => applyPreset(id);
      bar.appendChild(btn);
    });

    const toggleLayout = document.createElement('button');
    toggleLayout.className = 'preview-btn';
    toggleLayout.textContent = 'Ring / Bars';
    toggleLayout.onclick = () => {
      state.config.vitalsStyle = state.config.vitalsStyle === 'ring' ? 'bars' : 'ring';
      applyTheme(state.config);
    };
    bar.appendChild(toggleLayout);

    const toggleFw = document.createElement('button');
    toggleFw.className = 'preview-btn';
    toggleFw.textContent = 'Side Bars';
    toggleFw.onclick = () => {
      state.config.foodWaterStyle = state.config.foodWaterStyle === 'compact' ? 'bars' : 'compact';
      applyTheme(state.config);
    };
    bar.appendChild(toggleFw);

    const toggleTb = document.createElement('button');
    toggleTb.className = 'preview-btn';
    toggleTb.textContent = 'Toolbelt';
    toggleTb.onclick = () => {
      state.config.widgets.Toolbelt = !state.config.widgets.Toolbelt;
      applyTheme(state.config);
      renderToolbelt(state.toolbelt);
    };
    bar.appendChild(toggleTb);

    state.config.palette = presets[initialTheme];
    applyTheme(state.config);
    setVisible(true);
    renderStats({
      health: 82, maxHealth: 100, stamina: 91, maxStamina: 100,
      food: 94, maxFood: 100, water: 88, maxWater: 100,
      temperature: 58, stealth: 54, level: 12, xp: 6420, xpToNextLevel: 10000,
      lootStage: 24, zombieKills: 47, bloodMoonProgress: 0,
    });
    renderLocation({
      pos: { x: 1138, y: 61, z: 814 }, heading: 180,
      biome: 'pine_forest', poi: 'Navezgane General', day: 7, hour: 19, minute: 42,
    });
    renderActiveItem({
      name: 'gunHandgunT1Pistol', label: 'Pistol', kind: 'gun', quality: 3,
      loadedAmmo: 15, magazineSize: 15, reserveAmmo: 120, durability: 260, maxDurability: 300,
    });
    state.buffs = [
      { name: 'buffCoffee', label: 'Coffee', kind: 'other', secondsLeft: 145 },
      { name: 'buffInjuryBleeding', label: 'Bleeding', kind: 'injury', secondsLeft: 18 },
    ];
    state.buffsReceivedAt = Date.now();
    renderBuffs();
    state.toolbelt = {
      size: 10, selected: 1,
      slots: {
        '1': { name: 'gunHandgunT1Pistol', label: 'Pistol', count: 1, uses: 0.86 },
        '2': { name: 'meleeToolAxeT1IronFireaxe', label: 'Fireaxe', count: 1, uses: 0.72 },
        '3': { name: 'medicalFirstAidBandage', label: 'Bandage', count: 5 },
        '4': { name: 'drinkJarPureMineralWater', label: 'Water', count: 3 },
      },
    };
    if (wantToolbelt) renderToolbelt(state.toolbelt);
  }

  // Export testable helpers when loaded under Node tests.
  if (typeof module !== 'undefined' && module.exports) {
    module.exports = {
      formatTime,
      formatTemp,
      formatDuration,
      formatBiome,
      handleMessage,
      state,
    };
  }

  if (typeof window !== 'undefined' && typeof document !== 'undefined') {
    initCompassStrip();
    window.addEventListener('message', (e) => handleMessage(e.data));

    if (IS_BROWSER_PREVIEW) {
      startPreview();
    } else if (typeof fetch === 'function') {
      fetch('https://' + RESOURCE + '/ready', {
        method: 'POST',
        body: '{}',
      }).catch(() => {});
    }
  }
})();
