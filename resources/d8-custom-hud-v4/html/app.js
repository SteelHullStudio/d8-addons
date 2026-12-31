(() => {
  'use strict';

  const RES_NAME = (typeof GetParentResourceName === 'function')
    ? GetParentResourceName()
    : 'd8-custom-hud-v4';

  const $ = (id) => document.getElementById(id);

  const DEFAULT_Q = {
    0: '#808080',
    1: '#f0f2f5',
    2: '#2ee64a',
    3: '#2b7fff',
    4: '#d938ff',
    5: '#ff7b1c',
    6: '#ff2a3c',
  };

  const state = {
    visible: false,
    config: {
      palette: {},
      qualityColors: DEFAULT_Q,
      animations: true,
      speedUnit: 'kmh',
      scale: 1,
      opacity: 0.94,
      clockFormat: 24,
      temperatureUnit: 'C',
      lowVitalThreshold: 0.25,
      widgets: {
        Vitals: true, Toolbelt: true, Compass: true, DayTime: true,
        Location: true, PlayerPanel: true, Buffs: true, Telemetry: true,
        ActiveWeapon: true, VehicleHud: true, TargetBar: true, Hitmarker: true,
        ActionTimer: true, InteractionPrompt: true, Notifications: true,
        PickupFeed: true, CustomChat: true, Voice: true, XpBar: true,
        Stealth: true, Coords: false,
      },
    },
    lastHealth: null,
    lastWeaponKey: '',
    elevation: 0,
    buffs: [],
    buffReceivedAt: 0,
    promptId: null,
    promptHoldMs: 0,
    promptHoldRaf: 0,
    targetHideTimer: 0,
    chatIdleTimer: 0,
    chatOpen: false,
    inVehicle: false,
    icons: new Map(),
    pendingIcons: new Set(),
    iconFlushTimer: 0,
    toolbeltData: null,
    activeItemData: null,
  };

  function clamp(v, lo, hi) {
    const n = Number(v);
    if (!Number.isFinite(n)) return lo;
    return Math.max(lo, Math.min(hi, n));
  }

  function escapeHtml(s) {
    return String(s == null ? '' : s)
      .replace(/&/g, '&amp;').replace(/</g, '&lt;')
      .replace(/>/g, '&gt;').replace(/"/g, '&quot;');
  }

  function formatDuration(sec) {
    const s = Math.max(0, Math.floor(Number(sec) || 0));
    if (s >= 3600) {
      const h = Math.floor(s / 3600);
      const m = Math.floor((s % 3600) / 60);
      return `${h}h ${m}m`;
    }
    if (s >= 60) {
      const m = Math.floor(s / 60);
      const r = s % 60;
      return `${m}m ${r}s`;
    }
    return `${s}s`;
  }

  function formatMinutes(min) {
    const m = Math.max(0, Math.floor(Number(min) || 0));
    if (m >= 60) return `${Math.floor(m / 60)}h ${m % 60}m`;
    return `${m}m`;
  }

  function cleanBiomeName(raw) {
    if (!raw) return 'Wilderness';
    return String(raw).replace(/_/g, ' ').replace(/\b\w/g, (c) => c.toUpperCase());
  }

  function cleanEntityName(raw) {
    if (!raw) return 'Target';
    return String(raw)
      .replace(/^zombie/i, '')
      .replace(/^animal/i, '')
      .replace(/([a-z])([A-Z])/g, '$1 $2')
      .replace(/_/g, ' ')
      .trim() || String(raw);
  }

  // ==================== ICON CACHE VIA __day8_icons ====================
  function requestIcon(name) {
    if (!name || state.icons.has(name) || state.pendingIcons.has(name)) return;
    state.pendingIcons.add(name);
    if (!state.iconFlushTimer) {
      state.iconFlushTimer = setTimeout(flushIcons, 30);
    }
  }

  function flushIcons() {
    state.iconFlushTimer = 0;
    if (state.pendingIcons.size === 0) return;
    const list = Array.from(state.pendingIcons);
    state.pendingIcons.clear();
    fetch(`https://${RES_NAME}/__day8_icons`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ icons: list }),
    })
      .then((r) => (r.ok ? r.json() : null))
      .then((data) => {
        if (!data || typeof data !== 'object') return;
        const map = data.icons || data;
        let changed = false;
        for (const k of Object.keys(map)) {
          if (typeof map[k] === 'string' && map[k].length > 0) {
            state.icons.set(k, map[k]);
            changed = true;
          }
        }
        if (changed) {
          if (state.toolbeltData) renderToolbelt(state.toolbeltData);
          if (state.activeItemData) renderActiveItem(state.activeItemData);
          if (state.buffs.length) renderBuffs();
        }
      })
      .catch(() => {});
  }

  // ==================== COMPASS STRIP SETUP ====================
  const PX_PER_DEG = 2.6;
  const CARDINALS = { 0: 'N', 45: 'NE', 90: 'E', 135: 'SE', 180: 'S', 225: 'SW', 270: 'W', 315: 'NW' };
  let compassBuilt = false;

  function buildCompass() {
    if (compassBuilt) return;
    compassBuilt = true;
    const strip = $('compass-strip');
    const frag = document.createDocumentFragment();
    for (let deg = -180; deg <= 540; deg += 15) {
      const norm = ((deg % 360) + 360) % 360;
      const tick = document.createElement('div');
      const isCard = norm % 45 === 0;
      tick.className = 'c-tick' + (isCard ? ' cardinal' : '') + (norm === 0 ? ' north' : '');
      tick.style.left = `${(deg + 180) * PX_PER_DEG}px`;
      const lbl = CARDINALS[norm] || String(norm);
      tick.innerHTML = `<span class="c-tick-lbl">${lbl}</span><span class="c-tick-line"></span>`;
      frag.appendChild(tick);
    }
    strip.appendChild(frag);
  }

  function updateCompass(heading) {
    buildCompass();
    const h = ((Number(heading) || 0) % 360 + 360) % 360;
    const viewW = 310;
    const x = (viewW * 0.5) - ((h + 180) * PX_PER_DEG);
    $('compass-strip').style.transform = `translate3d(${x.toFixed(1)}px, 0, 0)`;
  }

  // ==================== CONFIG & THEME APPLICATION ====================
  function applyConfig(cfg) {
    if (!cfg || typeof cfg !== 'object') return;
    const prevWidgets = state.config.widgets;
    const prevQuality = state.config.qualityColors;
    state.config = Object.assign({}, state.config, cfg);
    state.config.widgets = Object.assign({}, prevWidgets, cfg.widgets || {});
    state.config.qualityColors = Object.assign({}, DEFAULT_Q, prevQuality, cfg.qualityColors || {});

    const root = document.documentElement.style;
    const p = state.config.palette || {};
    const vars = {
      '--accent': p.accent,
      '--accent-bright': p.accentBright,
      '--accent-dim': p.accentDim,
      '--border': p.border,
      '--panel': p.panel,
      '--panel-alt': p.panelAlt,
      '--text': p.text,
      '--muted': p.muted,
      '--health': p.health,
      '--stamina': p.stamina,
      '--food': p.food,
      '--water': p.water,
      '--stealth': p.stealth,
      '--xp': p.xp,
      '--warning': p.warning,
    };
    for (const [k, v] of Object.entries(vars)) {
      if (v) root.setProperty(k, v);
    }
    root.setProperty('--hud-scale', String(clamp(state.config.scale, 0.75, 1.4)));
    root.setProperty('--panel-alpha', String(clamp(state.config.opacity, 0.4, 1)));
    document.body.classList.toggle('no-anim', state.config.animations === false);

    const w = state.config.widgets;
    $('player-panel').classList.toggle('hidden', !w.PlayerPanel);
    $('xp-wrap').classList.toggle('hidden', !w.XpBar);
    $('buffs-wrap').classList.toggle('hidden', !w.Buffs);
    $('compass-cluster').classList.toggle('hidden', !w.Compass && !w.DayTime);
    $('compass-mid').classList.toggle('hidden', !w.Compass);
    $('day-wing').classList.toggle('hidden', !w.DayTime);
    $('time-wing').classList.toggle('hidden', !w.DayTime);
    $('cycle-wrap').classList.toggle('hidden', !w.DayTime && !w.Coords);
    $('coords-line').classList.toggle('hidden', !w.Coords);
    $('location-box').classList.toggle('hidden', !w.Location);
    $('vitals-bridge').classList.toggle('hidden', !w.Vitals);
    $('toolbelt-wrap').classList.toggle('hidden', !w.Toolbelt);
    $('telemetry-wrap').classList.toggle('hidden', !w.Telemetry);
    $('chat-wrap').classList.toggle('hidden', !w.CustomChat);
    $('veh-unit').textContent = state.config.speedUnit === 'mph' ? 'mph' : 'kmh';

    if (state.toolbeltData) renderToolbelt(state.toolbeltData);
  }

  function applyVisibility(vis) {
    state.visible = vis === true;
    const hud = $('hud');
    if (state.visible) {
      hud.classList.remove('hidden', 'fade-out');
    } else {
      hud.classList.add('hidden');
    }
  }

  // ==================== STATS & VITALS ====================
  const ARC_LEN = 98;

  function renderStats(s) {
    if (!s || typeof s !== 'object') return;
    const lowThr = clamp(state.config.lowVitalThreshold, 0.05, 0.5);

    const hp = Math.max(0, Math.round(Number(s.health) || 0));
    const maxHp = Math.max(1, Math.round(Number(s.maxHealth) || 100));
    const hpFrac = clamp(hp / maxHp, 0, 1);

    if (state.lastHealth !== null && hp < state.lastHealth - 2 && state.config.animations !== false) {
      const vig = $('damage-vignette');
      vig.classList.add('hit');
      clearTimeout(vig._t);
      vig._t = setTimeout(() => vig.classList.remove('hit'), 260);
    }
    state.lastHealth = hp;

    $('fill-health').style.transform = `scaleX(${hpFrac.toFixed(4)})`;
    $('val-health').textContent = `${hp}/${maxHp}`;
    $('bar-health-wrap').classList.toggle('low', hpFrac <= lowThr);

    const st = Math.max(0, Math.round(Number(s.stamina) || 0));
    const maxSt = Math.max(1, Math.round(Number(s.maxStamina) || 100));
    const stFrac = clamp(st / maxSt, 0, 1);
    $('fill-stamina').style.transform = `scaleX(${stFrac.toFixed(4)})`;
    $('val-stamina').textContent = `${st}/${maxSt}`;
    $('bar-stamina-wrap').classList.toggle('low', stFrac <= lowThr);

    const fd = Math.max(0, Math.round(Number(s.food) || 0));
    const maxFd = Math.max(1, Math.round(Number(s.maxFood) || 100));
    const fdFrac = clamp(fd / maxFd, 0, 1);
    $('arc-food').style.strokeDashoffset = (ARC_LEN * (1 - fdFrac)).toFixed(2);
    $('val-food').textContent = `${fd}/${maxFd}`;
    $('arc-food-box').classList.toggle('low', fdFrac <= lowThr);

    const wt = Math.max(0, Math.round(Number(s.water) || 0));
    const maxWt = Math.max(1, Math.round(Number(s.maxWater) || 100));
    const wtFrac = clamp(wt / maxWt, 0, 1);
    $('arc-water').style.strokeDashoffset = (ARC_LEN * (1 - wtFrac)).toFixed(2);
    $('val-water').textContent = `${wt}/${maxWt}`;
    $('arc-water-box').classList.toggle('low', wtFrac <= lowThr);

    const lv = Math.max(1, Math.round(Number(s.level) || 1));
    $('val-level').textContent = String(lv);
    $('val-hex-badge').textContent = String(lv);

    const xp = Math.max(0, Number(s.xp) || 0);
    const xpNext = Math.max(1, Number(s.xpToNextLevel) || 1000);
    const xpFrac = clamp(xp / (xp + xpNext), 0, 1);
    $('xp-fill').style.transform = `scaleX(${xpFrac.toFixed(4)})`;
    $('val-xp-pct').textContent = `${Math.round(xpFrac * 100)}%`;

    $('val-lootstage').textContent = String(Math.round(Number(s.lootStage) || 1));
    const bagUsed = Math.round(Number(s.bagUsedSlots) || 0);
    const bagSize = Math.max(1, Math.round(Number(s.bagSize) || 45));
    $('val-bag').textContent = `${bagUsed}/${bagSize}`;

    const tempF = Number(s.temperature);
    if (Number.isFinite(tempF)) {
      const isF = state.config.temperatureUnit === 'F';
      const val = isF ? tempF : ((tempF - 32) * 5 / 9);
      $('val-temp').textContent = `${val.toFixed(1)}°${isF ? 'F' : 'C'}`;
    }

    const carryCap = Math.max(1, Math.round(Number(s.carryCapacity) || bagSize));
    const encPct = Math.round((bagUsed / carryCap) * 100);
    $('val-carry').textContent = `${encPct}%`;
    $('chip-carry').classList.toggle('warn', bagUsed > carryCap);

    // Bottom-left telemetry
    $('val-kills').textContent = String(Math.round(Number(s.zombieKills) || 0));
    $('val-life').textContent = formatMinutes(s.currentLife);
    $('val-crafted').textContent = String(Math.round(Number(s.itemsCrafted) || 0));
    const dist = Number(s.travelled) || 0;
    $('val-travel').textContent = `${dist.toFixed(1)}km`;

    if (Number.isFinite(Number(s.elevation))) {
      state.elevation = Math.round(Number(s.elevation));
      $('veh-elev').textContent = `${state.elevation >= 0 ? '+' : ''}${state.elevation}M`;
    }

    // Stealth bar (visible when crouched / stealth > 0 and < 100)
    const stealth = Number(s.stealth);
    const showStealth = state.config.widgets.Stealth && Number.isFinite(stealth) && stealth > 0 && stealth < 99;
    $('stealth-wrap').classList.toggle('hidden', !showStealth);
    if (showStealth) {
      $('stealth-fill').style.transform = `scaleX(${clamp(stealth / 100, 0, 1).toFixed(3)})`;
      $('val-stealth').textContent = String(Math.round(stealth));
    }

    // Blood moon indicator
    const bm = Number(s.bloodMoonProgress) || 0;
    $('day-wing').classList.toggle('bloodmoon', bm > 0);
    $('cycle-orb').classList.toggle('bloodmoon', bm > 0);
  }

  // ==================== LOCATION & DAY/NIGHT CYCLE ====================
  function renderLocation(loc) {
    if (!loc || typeof loc !== 'object') return;
    if (loc.heading != null) updateCompass(loc.heading);

    if (loc.day != null) $('val-day').textContent = String(Math.round(Number(loc.day)));

    if (loc.hour != null && loc.minute != null) {
      const h = ((Math.floor(Number(loc.hour)) % 24) + 24) % 24;
      const m = ((Math.floor(Number(loc.minute)) % 60) + 60) % 60;
      const mm = String(m).padStart(2, '0');
      if (state.config.clockFormat === 12) {
        const ampm = h >= 12 ? 'PM' : 'AM';
        const h12 = (h % 12) || 12;
        $('val-time').textContent = `${h12}:${mm} ${ampm}`;
      } else {
        $('val-time').textContent = `${String(h).padStart(2, '0')}:${mm}`;
      }

      // Position sun/moon orb along 310px day-cycle track
      const frac = clamp((h + m / 60) / 24, 0, 1);
      const px = 11 + frac * (310 - 22);
      const orb = $('cycle-orb');
      orb.style.transform = `translate3d(${px.toFixed(1)}px, 0, 0)`;
      const isNight = h < 4 || h >= 22;
      orb.classList.toggle('night', isNight);
      $('cycle-sun').classList.toggle('hidden', isNight);
      $('cycle-moon').classList.toggle('hidden', !isNight);
    }

    if (loc.biome != null) $('val-biome').textContent = cleanBiomeName(loc.biome);
    const poiEl = $('val-poi');
    if (loc.poi) {
      poiEl.textContent = String(loc.poi);
      poiEl.classList.remove('hidden');
    } else {
      poiEl.classList.add('hidden');
    }

    if (loc.pos && state.config.widgets.Coords) {
      const x = Math.round(Number(loc.pos.x) || 0);
      const y = Math.round(Number(loc.pos.y) || 0);
      const z = Math.round(Number(loc.pos.z) || 0);
      $('coords-line').textContent = `${Math.abs(x)} ${x >= 0 ? 'E' : 'W'}  ·  ${Math.abs(z)} ${z >= 0 ? 'N' : 'S'}  ·  ${y}m`;
    }
  }

  // ==================== 10-SLOT QUALITY-GLOW TOOLBELT ====================
  function renderToolbelt(tb) {
    state.toolbeltData = tb;
    const wrap = $('toolbelt-wrap');
    if (!tb || typeof tb !== 'object') {
      wrap.innerHTML = '';
      return;
    }
    const size = Math.min(12, Math.max(8, Number(tb.size) || 10));
    const sel = Number(tb.selected || tb.held || 0);
    const slots = tb.slots || {};
    const qMap = state.config.qualityColors || DEFAULT_Q;

    const frag = document.createDocumentFragment();
    for (let i = 1; i <= size; i++) {
      const item = slots[String(i)] || slots[i];
      const slotEl = document.createElement('div');
      const isAct = i === sel;
      const q = item && Number(item.quality) > 0 ? clamp(Math.round(Number(item.quality)), 0, 6) : 0;
      slotEl.className = 'tb-slot' + (isAct ? ' active' : '') + (q > 0 ? ' has-quality' : '');
      if (q > 0 && qMap[q]) slotEl.style.setProperty('--q-color', qMap[q]);

      let inner = '';
      if (item && item.name) {
        const icKey = item.icon || item.name;
        const src = state.icons.get(icKey);
        if (src) {
          inner += `<img class="tb-icon" src="${src}" alt="">`;
        } else {
          requestIcon(icKey);
          const shortLbl = String(item.label || item.name).slice(0, 8);
          inner += `<span class="tb-fallback">${escapeHtml(shortLbl)}</span>`;
        }
        if (Number(item.count) > 1) {
          inner += `<span class="tb-count">${Math.round(Number(item.count))}</span>`;
        }
        if (item.uses != null && Number.isFinite(Number(item.uses))) {
          const dur = clamp(1 - Number(item.uses), 0, 1);
          inner += `<div class="tb-dur-track"><div class="tb-dur-fill" style="transform:scaleX(${dur.toFixed(3)})"></div></div>`;
        } else if (q > 0) {
          inner += `<div class="tb-dur-track"><div class="tb-dur-fill" style="transform:scaleX(1)"></div></div>`;
        }
      }

      slotEl.innerHTML = `<div class="tb-box">${inner}</div><div class="tb-key">${i === 10 ? '10' : i}</div>`;
      frag.appendChild(slotEl);
    }
    wrap.innerHTML = '';
    wrap.appendChild(frag);
  }

  // ==================== ACTIVE WEAPON & VEHICLE SPEEDOMETER ====================
  function renderActiveItem(item) {
    state.activeItemData = item;
    const panel = $('weapon-panel');
    if (state.inVehicle || !state.config.widgets.ActiveWeapon || !item || typeof item !== 'object' || !item.name) {
      panel.classList.add('hidden');
      return;
    }

    const key = `${item.slot || ''}:${item.name}`;
    if (key !== state.lastWeaponKey && state.config.animations !== false) {
      state.lastWeaponKey = key;
      panel.classList.remove('swap');
      void panel.offsetWidth;
      panel.classList.add('swap');
    }
    panel.classList.remove('hidden');

    const ammoRow = $('weapon-ammo-row');
    if (item.loadedAmmo != null || item.magazineSize != null) {
      ammoRow.classList.remove('hidden');
      const mag = Math.max(0, Math.round(Number(item.loadedAmmo) || 0));
      const res = Math.max(0, Math.round(Number(item.reserveAmmo) || 0));
      const cap = Math.max(1, Math.round(Number(item.magazineSize) || 1));
      $('weapon-mag').textContent = String(mag);
      $('weapon-res').textContent = `/ ${res}`;
      ammoRow.classList.toggle('low', mag <= Math.max(1, Math.floor(cap * 0.25)));
    } else if (Number(item.count) > 1) {
      ammoRow.classList.remove('hidden');
      $('weapon-mag').textContent = String(Math.round(Number(item.count)));
      $('weapon-res').textContent = '';
      ammoRow.classList.remove('low');
    } else {
      ammoRow.classList.add('hidden');
    }

    $('weapon-name').textContent = item.label || item.name;

    const durRow = $('weapon-dur-row');
    if (item.durability != null && Number.isFinite(Number(item.durability))) {
      durRow.classList.remove('hidden');
      const dur = clamp(Number(item.durability), 0, 1);
      const maxD = Number(item.maxDurability);
      $('weapon-dur-val').textContent = Number.isFinite(maxD) && maxD > 1
        ? String(Math.round(dur * maxD))
        : `${Math.round(dur * 100)}%`;
    } else {
      durRow.classList.add('hidden');
    }

    const icKey = item.icon || item.name;
    const src = state.icons.get(icKey);
    const img = $('weapon-icon');
    if (src) {
      img.src = src;
      img.classList.remove('hidden');
    } else {
      img.classList.add('hidden');
      requestIcon(icKey);
    }
  }

  const DIAL_LEN = 345;

  function renderVehicle(veh) {
    const show = Boolean(veh && typeof veh === 'object' && state.config.widgets.VehicleHud);
    state.inVehicle = show;
    $('vehicle-panel').classList.toggle('hidden', !show);
    if (!show) {
      if (state.activeItemData) renderActiveItem(state.activeItemData);
      return;
    }
    $('weapon-panel').classList.add('hidden');

    const rawSpeed = Math.abs(Number(veh.speed != null ? veh.speed : veh.forwardSpeed) || 0);
    const isMph = state.config.speedUnit === 'mph';
    const kmh = rawSpeed * 3.6;
    const disp = isMph ? (kmh * 0.621371) : kmh;
    const maxS = Math.max(10, (Number(veh.maxTurboSpeed || veh.maxSpeed) || 14) * 3.6 * (isMph ? 0.621371 : 1));
    const speedFrac = clamp(disp / maxS, 0, 1);

    $('veh-unit').textContent = isMph ? 'mph' : 'kmh';
    $('veh-speed').textContent = disp.toFixed(1);
    $('veh-speed-arc').style.strokeDashoffset = (DIAL_LEN * (1 - speedFrac)).toFixed(2);

    const fuel = Math.max(0, Number(veh.fuel) || 0);
    const maxFuel = Math.max(1, Number(veh.maxFuel) || 100);
    const fuelFrac = clamp(fuel / maxFuel, 0, 1);
    $('veh-fuel-fill').style.transform = `scaleX(${fuelFrac.toFixed(3)})`;
    $('veh-fuel-pct').textContent = `${Math.round(fuelFrac * 100)}%`;

    const hp = Math.max(0, Number(veh.health) || 0);
    const maxHp = Math.max(1, Number(veh.maxHealth) || 100);
    $('veh-hp-fill').style.transform = `scaleY(${clamp(hp / maxHp, 0, 1).toFixed(3)})`;

    const lightsOn = veh.headlightsOn === true;
    const lightsChip = $('veh-lights').parentElement;
    $('veh-lights').textContent = lightsOn ? 'ON' : 'OFF';
    lightsChip.classList.toggle('on', lightsOn);

    const turboOn = veh.turboOn === true;
    const turboChip = $('veh-turbo').parentElement;
    $('veh-turbo').textContent = turboOn ? 'BOOST' : 'STD';
    turboChip.classList.toggle('on', turboOn);
  }

  // ==================== BUFFS (WITH SMOOTH 1S LOCAL COUNTDOWN) ====================
  function renderBuffs() {
    const wrap = $('buffs-wrap');
    if (!state.config.widgets.Buffs || !state.buffs.length) {
      wrap.innerHTML = '';
      return;
    }
    const elapsed = (Date.now() - state.buffReceivedAt) / 1000;
    const frag = document.createDocumentFragment();
    for (let i = 0; i < Math.min(8, state.buffs.length); i++) {
      const b = state.buffs[i];
      if (!b || b.hidden) continue;
      const row = document.createElement('div');
      const kind = b.kind === 'injury' ? 'injury' : (b.kind === 'illness' ? 'illness' : 'other');
      row.className = `buff-row ${kind}`;

      const icKey = b.icon || '';
      const src = icKey ? state.icons.get(icKey) : null;
      if (icKey && !src) requestIcon(icKey);

      const leftSec = b.secondsLeft != null ? Math.max(0, Number(b.secondsLeft) - elapsed) : null;
      const timeStr = leftSec != null && leftSec > 0 ? formatDuration(leftSec) : '';
      row.innerHTML = `<div class="buff-ic-box">${src ? `<img src="${src}" alt="">` : '<span class="buff-dot"></span>'}</div>`
        + `<span class="buff-name">${escapeHtml(b.label || b.name)}</span>`
        + (timeStr ? `<span class="buff-time">${timeStr}</span>` : '');
      frag.appendChild(row);
    }
    wrap.innerHTML = '';
    wrap.appendChild(frag);
  }

  setInterval(() => {
    if (state.visible && state.buffs.length > 0) renderBuffs();
  }, 1000);

  // ==================== HITMARKER & TARGET BANNER ====================
  function triggerHit(msg) {
    if (state.config.widgets.Hitmarker) {
      const hm = $('hitmarker');
      hm.className = 'hitmarker';
      if (msg.headshot) hm.classList.add('headshot');
      else if (msg.critical) hm.classList.add('critical');
      if (msg.killed) hm.classList.add('killed');
      void hm.offsetWidth;
      hm.classList.add('show');

      const dmg = Math.round(Number(msg.damage) || 0);
      if (dmg > 0) {
        const pop = $('damage-pop');
        pop.textContent = msg.killed ? `${dmg} KILL` : `${dmg}`;
        pop.className = 'damage-pop' + (msg.headshot ? ' headshot' : (msg.critical ? ' critical' : ''));
        void pop.offsetWidth;
        pop.classList.add('show');
      }
    }

    if (state.config.widgets.TargetBar && msg.entityClass) {
      const wrap = $('target-wrap');
      const cls = String(msg.entityClass);
      const low = cls.toLowerCase();
      wrap.className = 'target-wrap';
      if (low.includes('radiated')) wrap.classList.add('radiated');
      else if (low.includes('feral')) wrap.classList.add('feral');
      else if (low.includes('bear') || low.includes('dire') || low.includes('grace') || low.includes('demolisher')) wrap.classList.add('boss');

      $('target-name').textContent = cleanEntityName(cls);
      const tag = $('target-tag');
      if (msg.killed) { tag.textContent = 'ELIMINATED'; tag.classList.remove('hidden'); }
      else if (msg.headshot) { tag.textContent = 'HEADSHOT'; tag.classList.remove('hidden'); }
      else if (msg.critical) { tag.textContent = 'CRITICAL'; tag.classList.remove('hidden'); }
      else { tag.classList.add('hidden'); }

      const dmg = Math.round(Number(msg.damage) || 0);
      const hpFrac = msg.killed ? 0 : (msg.health != null && msg.maxHealth ? clamp(msg.health / msg.maxHealth, 0, 1) : 0.62);
      $('target-fill').style.transform = `scaleX(${hpFrac.toFixed(3)})`;
      $('target-val').textContent = (msg.health != null && msg.maxHealth)
        ? `${Math.round(msg.health)}/${Math.round(msg.maxHealth)}`
        : (msg.killed ? `ELIMINATED (-${dmg})` : `-${dmg} DMG`);

      clearTimeout(state.targetHideTimer);
      state.targetHideTimer = setTimeout(() => wrap.classList.add('hidden'), 3200);
    }
  }

  // ==================== INTERACTION PROMPT + HOLD PROGRESS ====================
  function formatPromptText(raw) {
    return escapeHtml(raw).replace(/\[([^\]]+)\]/g, '<span class="prompt-key">$1</span>');
  }

  function showPrompt(id, text, holdMs, holding) {
    if (!state.config.widgets.InteractionPrompt) return;
    state.promptId = id;
    state.promptHoldMs = Number(holdMs) || 0;
    $('prompt-text').innerHTML = formatPromptText(text || '');
    const track = $('prompt-hold-track');
    track.classList.toggle('hidden', state.promptHoldMs <= 0);
    $('prompt-hold-fill').style.transform = 'scaleX(0)';
    $('prompt-wrap').classList.remove('hidden');
    if (holding && state.promptHoldMs > 0) setPromptHold(true);
  }

  function hidePrompt(id) {
    if (id != null && state.promptId != null && id !== state.promptId) return;
    cancelAnimationFrame(state.promptHoldRaf);
    state.promptId = null;
    $('prompt-wrap').classList.add('hidden');
  }

  function setPromptHold(holding) {
    cancelAnimationFrame(state.promptHoldRaf);
    const fill = $('prompt-hold-fill');
    if (!holding || state.promptHoldMs <= 0) {
      fill.style.transform = 'scaleX(0)';
      return;
    }
    const start = performance.now();
    const dur = state.promptHoldMs;
    const step = (now) => {
      const f = clamp((now - start) / dur, 0, 1);
      fill.style.transform = `scaleX(${f.toFixed(3)})`;
      if (f < 1 && state.promptId !== null) {
        state.promptHoldRaf = requestAnimationFrame(step);
      }
    };
    state.promptHoldRaf = requestAnimationFrame(step);
  }

  // ==================== TOAST NOTIFICATIONS & PICKUPS ====================
  function pushToast(text, title, kind, seconds) {
    if (!state.config.widgets.Notifications || !text) return;
    const stack = $('toast-stack');
    const ms = clamp((Number(seconds) || 4.5) * 1000, 1500, 15000);
    const card = document.createElement('div');
    const k = ['success', 'warning', 'error'].includes(kind) ? kind : 'info';
    card.className = `toast-card ${k}`;
    card.innerHTML = (title ? `<div class="toast-title">${escapeHtml(title)}</div>` : '')
      + `<div class="toast-body">${escapeHtml(text)}</div>`
      + `<div class="toast-bar"></div>`;
    stack.appendChild(card);
    while (stack.children.length > 4) stack.removeChild(stack.firstChild);

    const bar = card.querySelector('.toast-bar');
    if (state.config.animations !== false && bar) {
      bar.style.transition = `transform ${ms}ms linear`;
      requestAnimationFrame(() => { bar.style.transform = 'scaleX(0)'; });
    }
    setTimeout(() => {
      card.classList.add('out');
      setTimeout(() => card.remove(), 220);
    }, ms);
  }

  function pushPickup(msg) {
    if (!state.config.widgets.PickupFeed) return;
    const feed = $('pickup-feed');
    const qMap = state.config.qualityColors || DEFAULT_Q;
    const pill = document.createElement('div');
    pill.className = 'pickup-pill';
    if (msg.quality > 0 && qMap[msg.quality]) {
      pill.style.borderRightColor = qMap[msg.quality];
    }
    const ic = msg.icon || msg.name;
    const src = state.icons.get(ic);
    if (!src && ic) requestIcon(ic);
    pill.innerHTML = `${src ? `<img src="${src}" alt="">` : ''}<span class="pickup-cnt">+${Math.round(Number(msg.count) || 1)}</span><span>${escapeHtml(msg.label || msg.name)}</span>`;
    feed.appendChild(pill);
    while (feed.children.length > 5) feed.removeChild(feed.firstChild);
    setTimeout(() => {
      pill.classList.add('out');
      setTimeout(() => pill.remove(), 240);
    }, 3200);
  }

  // ==================== CUSTOM CHAT ====================
  function pushChatLine(author, text, channel) {
    if (!state.config.widgets.CustomChat) return;
    const feed = $('chat-feed');
    const row = document.createElement('div');
    row.className = `chat-line ${channel || 'global'}`;
    row.innerHTML = (author ? `<span class="chat-author">${escapeHtml(author)}:</span>` : '') + escapeHtml(text);
    feed.appendChild(row);
    while (feed.children.length > 7) feed.removeChild(feed.firstChild);
    feed.classList.remove('idle');
    clearTimeout(state.chatIdleTimer);
    if (!state.chatOpen) {
      state.chatIdleTimer = setTimeout(() => feed.classList.add('idle'), 8000);
    }
  }

  function openChatInput() {
    if (!state.config.widgets.CustomChat) return;
    state.chatOpen = true;
    $('chat-wrap').classList.add('open');
    $('chat-feed').classList.remove('idle');
    $('chat-input-row').classList.remove('hidden');
    const inp = $('chat-input');
    inp.value = '';
    setTimeout(() => inp.focus(), 10);
  }

  function closeChatInput(submitText) {
    state.chatOpen = false;
    $('chat-wrap').classList.remove('open');
    $('chat-input-row').classList.add('hidden');
    clearTimeout(state.chatIdleTimer);
    state.chatIdleTimer = setTimeout(() => $('chat-feed').classList.add('idle'), 6000);
    const endpoint = submitText != null ? 'chatSubmit' : 'chatClose';
    fetch(`https://${RES_NAME}/${endpoint}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(submitText != null ? { text: submitText } : {}),
    }).catch(() => {});
  }

  $('chat-input').addEventListener('keydown', (ev) => {
    if (ev.key === 'Enter') {
      ev.preventDefault();
      closeChatInput($('chat-input').value);
    } else if (ev.key === 'Escape') {
      ev.preventDefault();
      closeChatInput(null);
    }
  });

  // ==================== ACTION TIMER & VOICE ====================
  function renderActionTimer(timer) {
    const el = $('action-timer');
    if (!state.config.widgets.ActionTimer || !timer || !timer.active) {
      el.classList.add('hidden');
      return;
    }
    el.classList.remove('hidden');
    const p = clamp(Number(timer.progress) || 0, 0, 1);
    $('action-label').textContent = timer.label || 'Working';
    $('action-pct').textContent = `${Math.round(p * 100)}%`;
    $('action-fill').style.transform = `scaleX(${p.toFixed(3)})`;
  }

  function renderVoice(voice) {
    const badge = $('voice-badge');
    if (!state.config.widgets.Voice || !voice || !voice.available) {
      badge.classList.add('hidden');
      return;
    }
    badge.classList.remove('hidden');
    badge.classList.toggle('talking', voice.talking === true);
  }

  // ==================== MESSAGE DISPATCH ====================
  window.addEventListener('message', (ev) => {
    const msg = ev.data;
    if (!msg || typeof msg !== 'object') return;
    switch (msg.type) {
      case 'config': applyConfig(msg.config); break;
      case 'visibility': applyVisibility(msg.visible); break;
      case 'day8:stats': renderStats(msg.stats); break;
      case 'day8:location': renderLocation(msg.location); break;
      case 'toolbelt': renderToolbelt(msg.toolbelt); break;
      case 'activeItem': renderActiveItem(msg.item); break;
      case 'vehicle': renderVehicle(msg.vehicle); break;
      case 'buffs':
        state.buffs = Array.isArray(msg.buffs) ? msg.buffs : [];
        state.buffReceivedAt = Date.now();
        renderBuffs();
        break;
      case 'hitmarker': triggerHit(msg); break;
      case 'actionTimer': renderActionTimer(msg.timer); break;
      case 'interactionShown': showPrompt(msg.id, msg.text, msg.holdMs, msg.holding); break;
      case 'interactionHidden': hidePrompt(msg.id); break;
      case 'interactionHold': setPromptHold(msg.holding); break;
      case 'notify': pushToast(msg.text, msg.title, msg.kind, msg.seconds); break;
      case 'pickup': pushPickup(msg); break;
      case 'chatLine': pushChatLine(msg.author, msg.text, msg.channel); break;
      case 'chatOpen': openChatInput(); break;
      case 'voiceState': renderVoice(msg.voice); break;
      case 'voiceTalking': $('voice-badge').classList.toggle('talking', msg.talking === true); break;
      case 'previewIcons':
        if (msg.icons && typeof msg.icons === 'object') {
          for (const [k, v] of Object.entries(msg.icons)) state.icons.set(k, v);
          if (state.toolbeltData) renderToolbelt(state.toolbeltData);
          if (state.activeItemData) renderActiveItem(state.activeItemData);
          if (state.buffs.length) renderBuffs();
        }
        break;
    }
  });

  // Handshake with client Lua
  buildCompass();
  fetch(`https://${RES_NAME}/ready`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ ready: true }),
  }).catch(() => {});
})();
