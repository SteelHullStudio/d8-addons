(() => {
  'use strict';

  const RES_NAME = (typeof GetParentResourceName === 'function')
    ? GetParentResourceName()
    : (document.title || 'd8-custom-hud-v2');

  const hud = document.getElementById('hud');
  if (!hud) return;

  const esc = (s) => String(s == null ? '' : s)
    .replace(/&/g, '&amp;').replace(/</g, '&lt;')
    .replace(/>/g, '&gt;').replace(/"/g, '&quot;');
  const clamp = (v, lo, hi) => {
    const n = Number(v);
    return Number.isFinite(n) ? Math.max(lo, Math.min(hi, n)) : lo;
  };
  const cleanName = (raw) => String(raw || 'Target')
    .replace(/^zombie/i, '').replace(/^animal/i, '')
    .replace(/([a-z])([A-Z])/g, '$1 $2').replace(/_/g, ' ').trim() || String(raw || 'Target');

  // Inject extended screen containers cleanly into #hud
  const frag = document.createElement('div');
  frag.innerHTML = `
    <div id="sc-vignette" class="sc-vignette" aria-hidden="true"></div>
    <div id="sc-target" class="sc-target hidden">
      <div class="sc-target-head"><span id="sc-target-name">Target</span><span id="sc-target-tag" class="sc-target-tag hidden">HIT</span></div>
      <div class="sc-target-track"><div id="sc-target-fill" class="sc-target-fill"></div><span id="sc-target-val" class="sc-target-val">-0 DMG</span></div>
    </div>
    <div id="sc-dmg-pop" class="sc-dmg-pop" aria-hidden="true"></div>
    <div id="sc-prompt" class="sc-prompt hidden">
      <div id="sc-prompt-text" class="sc-prompt-text"></div>
      <div id="sc-hold-track" class="sc-hold-track hidden"><div id="sc-hold-fill" class="sc-hold-fill"></div></div>
    </div>
    <div id="sc-toasts" class="sc-toasts" aria-live="polite"></div>
    <div id="sc-pickups" class="sc-pickups"></div>
    <div id="sc-chat" class="sc-chat hidden">
      <div id="sc-chat-feed" class="sc-chat-feed"></div>
      <div id="sc-chat-row" class="sc-chat-row hidden">
        <span class="sc-chat-tag">COMMS</span>
        <input id="sc-chat-in" class="sc-chat-in" type="text" maxlength="220" autocomplete="off" placeholder="Message or /command..." />
      </div>
    </div>
    <div id="sc-voice" class="sc-voice hidden"><span class="sc-voice-dot"></span><span id="sc-voice-lbl">VOICE</span></div>
    <div id="sc-veh" class="sc-veh hidden">
      <div class="sc-veh-ring">
        <svg viewBox="0 0 92 92"><circle class="sc-veh-track" cx="46" cy="46" r="38"></circle><circle id="sc-veh-arc" class="sc-veh-arc" cx="46" cy="46" r="38"></circle></svg>
        <div class="sc-veh-spd-box"><span id="sc-veh-spd" class="sc-veh-spd">0</span><span id="sc-veh-unit" class="sc-veh-unit">kmh</span></div>
      </div>
      <div class="sc-veh-meta">
        <div class="sc-veh-bar-row"><div class="sc-veh-bar-head"><span>FUEL</span><span id="sc-veh-fuel-pct">100%</span></div><div class="sc-veh-bar-track"><div id="sc-veh-fuel" class="sc-veh-bar-fill sc-veh-fuel"></div></div></div>
        <div class="sc-veh-bar-row"><div class="sc-veh-bar-head"><span>HULL</span><span id="sc-veh-hp-pct">100%</span></div><div class="sc-veh-bar-track"><div id="sc-veh-hp" class="sc-veh-bar-fill sc-veh-hp"></div></div></div>
        <div class="sc-veh-flags"><span id="sc-veh-lights" class="sc-veh-flag">LGT OFF</span><span id="sc-veh-turbo" class="sc-veh-flag">STD</span></div>
      </div>
    </div>
  `;
  while (frag.firstElementChild) hud.appendChild(frag.firstElementChild);

  const $ = (id) => document.getElementById(id);
  const st = {
    animations: true,
    speedUnit: 'kmh',
    widgets: {
      VehicleHud: true, TargetBar: true, InteractionPrompt: true,
      Notifications: true, PickupFeed: true, CustomChat: true, Voice: true,
    },
    lastHp: null,
    lastWpn: '',
    inVeh: false,
    promptId: null,
    promptHoldMs: 0,
    holdRaf: 0,
    targetTimer: 0,
    chatIdle: 0,
    chatOpen: false,
  };

  function toggleWeaponForVehicle(inVeh) {
    const ww = $('weapon-wrap');
    if (!ww) return;
    if (inVeh) {
      ww.dataset.prevHidden = ww.classList.contains('hidden') ? '1' : '0';
      ww.classList.add('hidden');
    } else if (ww.dataset.prevHidden === '0') {
      ww.classList.remove('hidden');
    }
  }

  function closeChat(submitText) {
    st.chatOpen = false;
    $('sc-chat').classList.remove('open');
    $('sc-chat-row').classList.add('hidden');
    clearTimeout(st.chatIdle);
    st.chatIdle = setTimeout(() => $('sc-chat-feed').classList.add('idle'), 6000);
    const ep = submitText != null ? 'chatSubmit' : 'chatClose';
    fetch(`https://${RES_NAME}/${ep}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(submitText != null ? { text: submitText } : {}),
    }).catch(() => {});
  }

  $('sc-chat-in').addEventListener('keydown', (ev) => {
    if (ev.key === 'Enter') { ev.preventDefault(); closeChat($('sc-chat-in').value); }
    else if (ev.key === 'Escape') { ev.preventDefault(); closeChat(null); }
  });

  window.addEventListener('message', (ev) => {
    const m = ev.data;
    if (!m || typeof m !== 'object') return;

    if (m.type === 'config' && m.config) {
      st.animations = m.config.animations !== false;
      st.speedUnit = m.config.speedUnit === 'mph' ? 'mph' : 'kmh';
      if (m.config.widgets) Object.assign(st.widgets, m.config.widgets);
      document.body.classList.toggle('no-anim', !st.animations);
      $('sc-chat').classList.toggle('hidden', !st.widgets.CustomChat);
      $('sc-veh-unit').textContent = st.speedUnit;
      return;
    }

    if (m.type === 'day8:stats' && m.stats) {
      const hp = Math.round(Number(m.stats.health) || 0);
      if (st.lastHp !== null && hp < st.lastHp - 2 && st.animations) {
        const vig = $('sc-vignette');
        vig.classList.add('hit');
        clearTimeout(vig._t);
        vig._t = setTimeout(() => vig.classList.remove('hit'), 260);
      }
      st.lastHp = hp;
      return;
    }

    if (m.type === 'activeItem' && m.item && m.item.name) {
      const key = `${m.item.slot || ''}:${m.item.name}`;
      if (key !== st.lastWpn && st.animations) {
        st.lastWpn = key;
        const card = document.querySelector('.weapon-card, .weapon-capsule, .ordnance-plate');
        if (card) { card.classList.remove('sc-swap'); void card.offsetWidth; card.classList.add('sc-swap'); }
      }
      if (st.inVeh) toggleWeaponForVehicle(true);
      return;
    }

    if (m.type === 'vehicle') {
      const show = Boolean(m.vehicle && typeof m.vehicle === 'object' && st.widgets.VehicleHud);
      st.inVeh = show;
      $('sc-veh').classList.toggle('hidden', !show);
      toggleWeaponForVehicle(show);
      if (!show) return;
      const v = m.vehicle;
      const raw = Math.abs(Number(v.speed != null ? v.speed : v.forwardSpeed) || 0);
      const isMph = st.speedUnit === 'mph';
      const disp = raw * 3.6 * (isMph ? 0.621371 : 1);
      const maxS = Math.max(10, (Number(v.maxTurboSpeed || v.maxSpeed) || 14) * 3.6 * (isMph ? 0.621371 : 1));
      $('sc-veh-spd').textContent = disp.toFixed(0);
      $('sc-veh-unit').textContent = st.speedUnit;
      $('sc-veh-arc').style.strokeDashoffset = (238 * (1 - clamp(disp / maxS, 0, 1))).toFixed(1);
      const fFrac = clamp((Number(v.fuel) || 0) / Math.max(1, Number(v.maxFuel) || 100), 0, 1);
      $('sc-veh-fuel').style.transform = `scaleX(${fFrac.toFixed(3)})`;
      $('sc-veh-fuel-pct').textContent = `${Math.round(fFrac * 100)}%`;
      const hFrac = clamp((Number(v.health) || 0) / Math.max(1, Number(v.maxHealth) || 100), 0, 1);
      $('sc-veh-hp').style.transform = `scaleX(${hFrac.toFixed(3)})`;
      $('sc-veh-hp-pct').textContent = `${Math.round(hFrac * 100)}%`;
      const lgt = $('sc-veh-lights');
      lgt.textContent = v.headlightsOn ? 'LGT ON' : 'LGT OFF';
      lgt.classList.toggle('on', v.headlightsOn === true);
      const trb = $('sc-veh-turbo');
      trb.textContent = v.turboOn ? 'BOOST' : 'STD';
      trb.classList.toggle('on', v.turboOn === true);
      return;
    }

    if (m.type === 'hitmarker') {
      const dmg = Math.round(Number(m.damage) || 0);
      if (dmg > 0) {
        const pop = $('sc-dmg-pop');
        pop.textContent = m.killed ? `${dmg} KILL` : String(dmg);
        pop.className = 'sc-dmg-pop' + (m.headshot ? ' headshot' : (m.critical ? ' critical' : ''));
        void pop.offsetWidth;
        pop.classList.add('show');
      }
      if (st.widgets.TargetBar && m.entityClass) {
        const el = $('sc-target');
        el.classList.remove('hidden');
        $('sc-target-name').textContent = cleanName(m.entityClass);
        const tag = $('sc-target-tag');
        if (m.killed) { tag.textContent = 'ELIMINATED'; tag.classList.remove('hidden'); }
        else if (m.headshot) { tag.textContent = 'HEADSHOT'; tag.classList.remove('hidden'); }
        else if (m.critical) { tag.textContent = 'CRIT'; tag.classList.remove('hidden'); }
        else tag.classList.add('hidden');
        const frac = m.killed ? 0 : (m.health != null && m.maxHealth ? clamp(m.health / m.maxHealth, 0, 1) : 0.6);
        $('sc-target-fill').style.transform = `scaleX(${frac.toFixed(3)})`;
        $('sc-target-val').textContent = (m.health != null && m.maxHealth)
          ? `${Math.round(m.health)}/${Math.round(m.maxHealth)}`
          : (m.killed ? `ELIMINATED (-${dmg})` : `-${dmg} DMG`);
        clearTimeout(st.targetTimer);
        st.targetTimer = setTimeout(() => el.classList.add('hidden'), 3000);
      }
      return;
    }

    if (m.type === 'interactionShown' && st.widgets.InteractionPrompt) {
      st.promptId = m.id;
      st.promptHoldMs = Number(m.holdMs) || 0;
      $('sc-prompt-text').innerHTML = esc(m.text || '').replace(/\[([^\]]+)\]/g, '<span class="sc-key">$1</span>');
      $('sc-hold-track').classList.toggle('hidden', st.promptHoldMs <= 0);
      $('sc-hold-fill').style.transform = 'scaleX(0)';
      $('sc-prompt').classList.remove('hidden');
      return;
    }

    if (m.type === 'interactionHidden') {
      if (m.id != null && st.promptId != null && m.id !== st.promptId) return;
      cancelAnimationFrame(st.holdRaf);
      st.promptId = null;
      $('sc-prompt').classList.add('hidden');
      return;
    }

    if (m.type === 'interactionHold') {
      cancelAnimationFrame(st.holdRaf);
      const fill = $('sc-hold-fill');
      if (!m.holding || st.promptHoldMs <= 0) { fill.style.transform = 'scaleX(0)'; return; }
      const start = performance.now();
      const dur = st.promptHoldMs;
      const step = (now) => {
        const f = clamp((now - start) / dur, 0, 1);
        fill.style.transform = `scaleX(${f.toFixed(3)})`;
        if (f < 1 && st.promptId !== null) st.holdRaf = requestAnimationFrame(step);
      };
      st.holdRaf = requestAnimationFrame(step);
      return;
    }

    if (m.type === 'notify' && st.widgets.Notifications && m.text) {
      const stack = $('sc-toasts');
      const ms = clamp((Number(m.seconds) || 4.5) * 1000, 1500, 15000);
      const card = document.createElement('div');
      const k = ['success', 'warning', 'error'].includes(m.kind) ? m.kind : 'info';
      card.className = `sc-toast ${k}`;
      card.innerHTML = (m.title ? `<div class="sc-toast-title">${esc(m.title)}</div>` : '')
        + `<div class="sc-toast-body">${esc(m.text)}</div><div class="sc-toast-bar"></div>`;
      stack.appendChild(card);
      while (stack.children.length > 4) stack.removeChild(stack.firstChild);
      const bar = card.querySelector('.sc-toast-bar');
      if (st.animations && bar) {
        bar.style.transition = `transform ${ms}ms linear`;
        requestAnimationFrame(() => { bar.style.transform = 'scaleX(0)'; });
      }
      setTimeout(() => { card.classList.add('out'); setTimeout(() => card.remove(), 220); }, ms);
      return;
    }

    if (m.type === 'pickup' && st.widgets.PickupFeed) {
      const feed = $('sc-pickups');
      const el = document.createElement('div');
      el.className = 'sc-pickup';
      el.innerHTML = `<span class="sc-pickup-cnt">+${Math.round(Number(m.count) || 1)}</span><span>${esc(m.label || m.name)}</span>`;
      feed.appendChild(el);
      while (feed.children.length > 5) feed.removeChild(feed.firstChild);
      setTimeout(() => { el.classList.add('out'); setTimeout(() => el.remove(), 220); }, 3200);
      return;
    }

    if (m.type === 'chatLine' && st.widgets.CustomChat) {
      const feed = $('sc-chat-feed');
      const row = document.createElement('div');
      row.className = `sc-chat-line ${m.channel || 'global'}`;
      row.innerHTML = (m.author ? `<span class="sc-chat-author">${esc(m.author)}:</span>` : '') + esc(m.text);
      feed.appendChild(row);
      while (feed.children.length > 7) feed.removeChild(feed.firstChild);
      feed.classList.remove('idle');
      clearTimeout(st.chatIdle);
      if (!st.chatOpen) st.chatIdle = setTimeout(() => feed.classList.add('idle'), 8000);
      return;
    }

    if (m.type === 'chatOpen' && st.widgets.CustomChat) {
      st.chatOpen = true;
      $('sc-chat').classList.add('open');
      $('sc-chat-feed').classList.remove('idle');
      $('sc-chat-row').classList.remove('hidden');
      const inp = $('sc-chat-in');
      inp.value = '';
      setTimeout(() => inp.focus(), 10);
      return;
    }

    if (m.type === 'voiceState' && st.widgets.Voice) {
      const v = m.voice;
      const el = $('sc-voice');
      if (!v || !v.available) { el.classList.add('hidden'); return; }
      el.classList.remove('hidden');
      el.classList.toggle('talking', v.talking === true);
      $('sc-voice-lbl').textContent = v.radioChannel ? `CH ${v.radioChannel}` : 'VOICE';
      return;
    }

    if (m.type === 'voiceTalking' && st.widgets.Voice) {
      $('sc-voice').classList.toggle('talking', m.talking === true);
    }
  });
})();
