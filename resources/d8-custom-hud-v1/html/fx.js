(() => {
  'use strict';

  // Top-tier AAA live instrument & micro-interaction engine for d8-custom-hud v1-v4:
  // - HiDPI <canvas> live P-Q-R-S-T ECG heartbeat oscilloscope (BPM reacts to HP%)
  // - Delayed golden-white ghost-damage drain bars (Health, Stamina, Target)
  // - HiDPI <canvas> 45-tick machined analog tachometer with glowing needle, redline & hex screws
  // - Blood Moon ember/ash particle layer (only active while bloodMoonProgress > 0)
  // - Impact micro-shake + chromatic aberration RGB shock on damage

  const hud = document.getElementById('hud');
  if (!hud) return;

  const fx = {
    anim: true,
    visible: false,
    hpFrac: 1,
    lastHp: null,
    bloodMoon: 0,
    speedFrac: 0,
    speedTarget: 0,
    speedUnit: 'kmh',
    inVehicle: false,
    ecgPhase: 0,
    ecgPoints: new Float32Array(96),
    ecgCtx: null,
    ecgCanvas: null,
    tachoCtx: null,
    tachoCanvas: null,
    emberCtx: null,
    emberCanvas: null,
    embers: [],
    rafId: 0,
    lastFrame: 0,
  };

  function clamp(v, lo, hi) {
    const n = Number(v);
    return Number.isFinite(n) ? Math.max(lo, Math.min(hi, n)) : lo;
  }

  // ==================== 1. DELAYED GHOST-DAMAGE DRAIN BARS ====================
  const ghosts = new Map();
  function ensureGhost(fillId, extraClass) {
    const fill = document.getElementById(fillId);
    if (!fill || !fill.parentElement) return null;
    if (ghosts.has(fillId)) return ghosts.get(fillId);
    const g = document.createElement('div');
    g.className = 'fx-ghost-bar' + (extraClass ? ' ' + extraClass : '');
    const style = window.getComputedStyle(fill);
    g.style.transformOrigin = style.transformOrigin || 'left center';
    fill.parentElement.insertBefore(g, fill);
    const rec = { el: g, val: 1, timer: 0, init: false };
    ghosts.set(fillId, rec);
    return rec;
  }

  function updateGhost(fillId, frac, extraClass) {
    const rec = ensureGhost(fillId, extraClass);
    if (!rec) return;
    const f = clamp(frac, 0, 1);
    if (!rec.init || f >= rec.val) {
      clearTimeout(rec.timer);
      rec.init = true;
      rec.val = f;
      rec.el.style.transition = 'none';
      rec.el.style.transform = `scaleX(${f.toFixed(4)})`;
    } else {
      // Hold ghost chunk for 280ms so player sees the damage chunk, then drain smoothly
      clearTimeout(rec.timer);
      rec.el.style.transition = 'none';
      rec.el.style.transform = `scaleX(${rec.val.toFixed(4)})`;
      rec.timer = setTimeout(() => {
        rec.val = f;
        rec.el.style.transition = fx.anim ? 'transform 850ms cubic-bezier(0.22, 1, 0.36, 1)' : 'none';
        rec.el.style.transform = `scaleX(${f.toFixed(4)})`;
      }, fx.anim ? 280 : 0);
    }
  }

  // ==================== 2. LIVE ECG HEARTBEAT OSCILLOSCOPE ====================
  function ecgWave(t) {
    const p = t % 1;
    if (p < 0.10) return Math.sin((p / 0.10) * Math.PI) * 0.18; // P wave
    if (p < 0.18) return 0;
    if (p < 0.21) return -((p - 0.18) / 0.03) * 0.28; // Q dip
    if (p < 0.26) return -0.28 + ((p - 0.21) / 0.05) * 1.28; // R spike up
    if (p < 0.31) return 1.0 - ((p - 0.26) / 0.05) * 1.38; // S dip down
    if (p < 0.35) return -0.38 + ((p - 0.31) / 0.04) * 0.38;
    if (p < 0.48) return 0;
    if (p < 0.62) return Math.sin(((p - 0.48) / 0.14) * Math.PI) * 0.28; // T wave
    return 0;
  }

  function mountEcg() {
    // Attach subtle live ECG canvas inside Health bar shell (v4, v2, v1 bars, or v3 bio-console)
    const host = document.querySelector('#bar-health-wrap .vital-bar-shell, #hp-block .vital-track, .bio-console .plate-head, #bar-hp-row .hbar-track');
    if (!host || host.querySelector('.fx-ecg-canvas')) return;
    const c = document.createElement('canvas');
    c.className = 'fx-ecg-canvas';
    c.width = 240;
    c.height = 32;
    host.appendChild(c);
    fx.ecgCanvas = c;
    fx.ecgCtx = c.getContext('2d');
    // Pre-populate waveform so even static screenshots show a crisp live ECG trace!
    for (let i = 0; i < fx.ecgPoints.length; i++) {
      fx.ecgPoints[i] = ecgWave((i / fx.ecgPoints.length) * 2.2);
    }
    drawEcg();
  }

  function drawEcg() {
    const ctx = fx.ecgCtx;
    if (!ctx) return;
    const w = fx.ecgCanvas.width;
    const h = fx.ecgCanvas.height;
    ctx.clearRect(0, 0, w, h);

    const low = fx.hpFrac <= 0.30;
    const strokeCol = low ? 'rgba(255, 190, 195, 0.92)' : 'rgba(255, 255, 255, 0.58)';
    const glowCol = low ? 'rgba(255, 50, 60, 0.95)' : 'rgba(255, 140, 140, 0.7)';

    ctx.save();
    ctx.lineWidth = 1.6;
    ctx.lineJoin = 'round';
    ctx.strokeStyle = strokeCol;
    ctx.shadowColor = glowCol;
    ctx.shadowBlur = 5;
    ctx.beginPath();
    const len = fx.ecgPoints.length;
    for (let i = 0; i < len; i++) {
      const x = (i / (len - 1)) * w;
      const y = h * 0.58 - fx.ecgPoints[i] * (h * 0.42);
      if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
    }
    ctx.stroke();

    // Bright leading phosphor dot
    const lastY = h * 0.58 - fx.ecgPoints[len - 1] * (h * 0.42);
    ctx.fillStyle = '#ffffff';
    ctx.beginPath();
    ctx.arc(w - 2, lastY, 2.2, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  }

  // ==================== 3. 45-TICK MACHINED ANALOG TACHOMETER CANVAS ====================
  function mountTacho() {
    const host = document.querySelector('.veh-dial-wrap, .sc-veh-ring');
    if (!host || host.querySelector('.fx-tacho-canvas')) return;
    const isLarge = host.classList.contains('veh-dial-wrap');
    const c = document.createElement('canvas');
    c.className = 'fx-tacho-canvas';
    const sz = isLarge ? 340 : 192;
    c.width = sz;
    c.height = sz;
    host.insertBefore(c, host.firstChild);
    fx.tachoCanvas = c;
    fx.tachoCtx = c.getContext('2d');
    drawTacho(fx.speedFrac);
  }

  function drawTacho(frac) {
    const ctx = fx.tachoCtx;
    if (!ctx) return;
    const S = fx.tachoCanvas.width;
    const cx = S / 2;
    const cy = S / 2;
    const R = S * 0.46;
    const cs = getComputedStyle(document.documentElement);
    const accent = (cs.getPropertyValue('--accent-bright') || cs.getPropertyValue('--sc-bright') || '#ffffff').trim() || '#ffffff';
    const warn = (cs.getPropertyValue('--warning') || cs.getPropertyValue('--sc-warning') || '#ff3842').trim() || '#ff3842';

    ctx.clearRect(0, 0, S, S);

    // Outer machined dark steel bezel ring with metallic gradient
    const bezelGrad = ctx.createLinearGradient(0, 0, S, S);
    bezelGrad.addColorStop(0, '#3a414c');
    bezelGrad.addColorStop(0.35, '#191d24');
    bezelGrad.addColorStop(0.7, '#0d1014');
    bezelGrad.addColorStop(1, '#2b313a');
    ctx.beginPath();
    ctx.arc(cx, cy, R + S * 0.025, 0, Math.PI * 2);
    ctx.fillStyle = bezelGrad;
    ctx.fill();

    // Recessed concave dial face
    const faceGrad = ctx.createRadialGradient(cx, cy - R * 0.25, R * 0.1, cx, cy, R);
    faceGrad.addColorStop(0, 'rgba(26, 31, 38, 0.94)');
    faceGrad.addColorStop(0.78, 'rgba(11, 13, 17, 0.97)');
    faceGrad.addColorStop(1, 'rgba(4, 5, 7, 0.99)');
    ctx.beginPath();
    ctx.arc(cx, cy, R * 0.95, 0, Math.PI * 2);
    ctx.fillStyle = faceGrad;
    ctx.fill();

    // 6 machined hex Allen screws around the bezel
    for (let k = 0; k < 6; k++) {
      const a = (k * Math.PI) / 3 + Math.PI / 6;
      const bx = cx + Math.cos(a) * (R * 0.99);
      const by = cy + Math.sin(a) * (R * 0.99);
      ctx.beginPath();
      ctx.arc(bx, by, S * 0.015, 0, Math.PI * 2);
      ctx.fillStyle = '#0c0e11';
      ctx.fill();
      ctx.beginPath();
      ctx.arc(bx - 0.6, by - 0.6, S * 0.011, 0, Math.PI * 2);
      ctx.fillStyle = '#626b78';
      ctx.fill();
    }

    // 45 radial precision tick marks across 240 deg (150 deg to 390 deg)
    const startA = (145 * Math.PI) / 180;
    const sweepA = (250 * Math.PI) / 180;
    const f = clamp(frac, 0, 1);
    const totalTicks = 45;
    for (let i = 0; i <= totalTicks; i++) {
      const tf = i / totalTicks;
      const ang = startA + tf * sweepA;
      const isMajor = i % 5 === 0;
      const isRedline = tf >= 0.78;
      const isLit = tf <= f;
      const rOut = R * 0.87;
      const rIn = R * (isMajor ? 0.74 : 0.80);

      ctx.beginPath();
      ctx.moveTo(cx + Math.cos(ang) * rIn, cy + Math.sin(ang) * rIn);
      ctx.lineTo(cx + Math.cos(ang) * rOut, cy + Math.sin(ang) * rOut);
      ctx.lineWidth = isMajor ? S * 0.011 : S * 0.0055;
      if (isLit) {
        ctx.strokeStyle = isRedline ? warn : accent;
        ctx.shadowColor = isRedline ? warn : accent;
        ctx.shadowBlur = isMajor ? 8 : 4;
      } else {
        ctx.strokeStyle = isRedline ? 'rgba(255, 56, 66, 0.35)' : 'rgba(210, 222, 238, 0.24)';
        ctx.shadowBlur = 0;
      }
      ctx.stroke();
    }
    ctx.shadowBlur = 0;

    // Sweeping luminous speed arc
    if (f > 0.005) {
      ctx.beginPath();
      ctx.arc(cx, cy, R * 0.89, startA, startA + f * sweepA);
      ctx.lineWidth = S * 0.02;
      ctx.strokeStyle = f >= 0.78 ? warn : accent;
      ctx.shadowColor = f >= 0.78 ? warn : accent;
      ctx.shadowBlur = 12;
      ctx.stroke();
      ctx.shadowBlur = 0;
    }

    // Tapered glowing analog needle tip indicator along outer rim
    const needleA = startA + f * sweepA;
    const tipR = R * 0.88;
    const baseR = R * 0.62;
    const perp = needleA + Math.PI / 2;
    const halfW = S * 0.014;
    ctx.beginPath();
    ctx.moveTo(cx + Math.cos(needleA) * tipR, cy + Math.sin(needleA) * tipR);
    ctx.lineTo(cx + Math.cos(needleA) * baseR + Math.cos(perp) * halfW, cy + Math.sin(needleA) * baseR + Math.sin(perp) * halfW);
    ctx.lineTo(cx + Math.cos(needleA) * baseR - Math.cos(perp) * halfW, cy + Math.sin(needleA) * baseR - Math.sin(perp) * halfW);
    ctx.closePath();
    ctx.fillStyle = warn;
    ctx.shadowColor = warn;
    ctx.shadowBlur = 10;
    ctx.fill();
    ctx.shadowBlur = 0;

    // Curved specular glass dome reflection arc (top-left)
    ctx.beginPath();
    ctx.arc(cx, cy, R * 0.88, Math.PI * 1.08, Math.PI * 1.62);
    ctx.lineWidth = S * 0.026;
    ctx.strokeStyle = 'rgba(255, 255, 255, 0.08)';
    ctx.stroke();
  }

  // ==================== 4. BLOOD MOON EMBER PARTICLES ====================
  function mountEmbers() {
    if (document.getElementById('fx-embers')) return;
    const c = document.createElement('canvas');
    c.id = 'fx-embers';
    c.className = 'fx-embers hidden';
    c.width = 640;
    c.height = 140;
    hud.insertBefore(c, hud.firstChild);
    fx.emberCanvas = c;
    fx.emberCtx = c.getContext('2d');
    for (let i = 0; i < 18; i++) {
      fx.embers.push({
        x: Math.random() * 640,
        y: Math.random() * 140,
        vx: (Math.random() - 0.35) * 0.55,
        vy: -0.25 - Math.random() * 0.45,
        r: 1.0 + Math.random() * 2.0,
        a: 0.35 + Math.random() * 0.55,
      });
    }
  }

  function stepEmbers() {
    if (!fx.emberCtx || !fx.emberCanvas) return;
    const show = fx.bloodMoon > 0;
    fx.emberCanvas.classList.toggle('hidden', !show);
    if (!show) return;
    const ctx = fx.emberCtx;
    ctx.clearRect(0, 0, 640, 140);
    for (const e of fx.embers) {
      e.x += e.vx;
      e.y += e.vy;
      if (e.y < -6) { e.y = 144; e.x = Math.random() * 640; }
      if (e.x < -6) e.x = 644;
      if (e.x > 646) e.x = -4;
      ctx.fillStyle = `rgba(255, 86, 42, ${e.a.toFixed(2)})`;
      ctx.shadowColor = 'rgba(255, 40, 20, 0.9)';
      ctx.shadowBlur = 6;
      ctx.beginPath();
      ctx.arc(e.x, e.y, e.r, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.shadowBlur = 0;
  }

  // ==================== 5. IMPACT SHOCK (MICRO-SHAKE + CHROMATIC ABERRATION) ====================
  function triggerImpactShock() {
    if (!fx.anim) return;
    hud.classList.remove('fx-shock');
    void hud.offsetWidth;
    hud.classList.add('fx-shock');
    clearTimeout(hud._shockT);
    hud._shockT = setTimeout(() => hud.classList.remove('fx-shock'), 240);
  }

  // ==================== 6. LIGHTWEIGHT 30FPS ANIMATION LOOP ====================
  function tick(now) {
    fx.rafId = requestAnimationFrame(tick);
    if (!fx.visible || !fx.anim) return;
    if (now - fx.lastFrame < 33) return; // Cap at 30fps for zero GPU/CPU overhead
    const dt = Math.min(0.1, (now - fx.lastFrame) / 1000);
    fx.lastFrame = now;

    if (fx.ecgCtx) {
      const bpm = fx.hpFrac < 0.30 ? 142 : (fx.hpFrac < 0.60 ? 98 : 68);
      fx.ecgPhase += (bpm / 60) * dt;
      fx.ecgPoints.copyWithin(0, 1);
      fx.ecgPoints[fx.ecgPoints.length - 1] = ecgWave(fx.ecgPhase);
      drawEcg();
    }
    if (fx.inVehicle && fx.tachoCtx) {
      fx.speedFrac += (fx.speedTarget - fx.speedFrac) * 0.25;
      drawTacho(fx.speedFrac);
    }
    if (fx.bloodMoon > 0) stepEmbers();
  }

  // ==================== MESSAGE HOOKS ====================
  window.addEventListener('message', (ev) => {
    const m = ev.data;
    if (!m || typeof m !== 'object') return;

    if (m.type === 'visibility') {
      fx.visible = m.visible === true;
      if (fx.visible) { mountEcg(); mountTacho(); mountEmbers(); }
      return;
    }

    if (m.type === 'config' && m.config) {
      fx.anim = m.config.animations !== false;
      fx.speedUnit = m.config.speedUnit === 'mph' ? 'mph' : 'kmh';
      mountEcg(); mountTacho(); mountEmbers();
      return;
    }

    if (m.type === 'day8:stats' && m.stats) {
      const s = m.stats;
      const hp = Math.max(0, Number(s.health) || 0);
      const maxHp = Math.max(1, Number(s.maxHealth) || 100);
      const hpF = clamp(hp / maxHp, 0, 1);
      const st = Math.max(0, Number(s.stamina) || 0);
      const maxSt = Math.max(1, Number(s.maxStamina) || 100);
      const stF = clamp(st / maxSt, 0, 1);

      if (fx.lastHp !== null && hp < fx.lastHp - 3) triggerImpactShock();
      fx.lastHp = hp;
      fx.hpFrac = hpF;
      fx.bloodMoon = Number(s.bloodMoonProgress) || 0;

      updateGhost('fill-health', hpF, 'ghost-hp');
      updateGhost('fill-stamina', stF, 'ghost-st');
      updateGhost('hp-fill', hpF, 'ghost-hp');
      updateGhost('st-fill', stF, 'ghost-st');
      updateGhost('bar-hp-fill', hpF, 'ghost-hp');
      updateGhost('bar-st-fill', stF, 'ghost-st');

      mountEcg();
      drawEcg();
      mountEmbers();
      if (fx.bloodMoon > 0) stepEmbers();
      return;
    }

    if (m.type === 'vehicle') {
      const v = m.vehicle;
      const wasIn = fx.inVehicle;
      fx.inVehicle = Boolean(v && typeof v === 'object');
      if (fx.inVehicle) {
        mountTacho();
        const raw = Math.abs(Number(v.speed != null ? v.speed : v.forwardSpeed) || 0);
        const isMph = fx.speedUnit === 'mph';
        const disp = raw * 3.6 * (isMph ? 0.621371 : 1);
        const maxS = Math.max(10, (Number(v.maxTurboSpeed || v.maxSpeed) || 14) * 3.6 * (isMph ? 0.621371 : 1));
        fx.speedTarget = clamp(disp / maxS, 0, 1);
        if (!wasIn || !fx.anim) fx.speedFrac = fx.speedTarget;
        drawTacho(fx.speedFrac);
      }
      return;
    }

    if (m.type === 'hitmarker') {
      const frac = m.killed ? 0 : (m.health != null && m.maxHealth ? clamp(m.health / m.maxHealth, 0, 1) : 0.6);
      updateGhost('target-fill', frac, 'ghost-target');
      updateGhost('sc-target-fill', frac, 'ghost-target');
      if (m.headshot || m.killed) triggerImpactShock();
    }
  });

  mountEcg();
  mountTacho();
  mountEmbers();
  fx.rafId = requestAnimationFrame(tick);
})();
