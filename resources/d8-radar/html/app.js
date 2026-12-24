// d8-radar procedural Lidar 3-level voxel floorplan radar renderer.
(() => {
    const RES_NAME = 'd8-radar';

    const hudEl = document.getElementById('radar-hud');
    const contactsEl = document.getElementById('radar-contacts');
    const elevEl = document.getElementById('radar-elev');
    const rangeEl = document.getElementById('radar-range');
    const canvas = document.getElementById('radar-canvas');
    const ctx = canvas.getContext('2d');

    const overlayEl = document.getElementById('drawer-overlay');
    const closeBtn = document.getElementById('btn-close');
    const sizeRange = document.getElementById('size-range');
    const sizeVal = document.getElementById('size-val');
    const themeBtns = Array.from(document.querySelectorAll('[data-theme]'));
    const posBtns = Array.from(document.querySelectorAll('[data-pos]'));

    const chkVisible = document.getElementById('chk-visible');
    const chkRotate = document.getElementById('chk-rotate');
    const chkSweep = document.getElementById('chk-sweep');
    const chkBelow = document.getElementById('chk-below');
    const chkAbove = document.getElementById('chk-above');
    const chkZombies = document.getElementById('chk-zombies');
    const chkAnimals = document.getElementById('chk-animals');
    const chkPlayers = document.getElementById('chk-players');
    const chkVehicles = document.getElementById('chk-vehicles');

    // colors.js: the themes, and what each GetRadarVoxels cell is (3 water, 4 foliage, 5 container)
    const THEMES = window.D8RadarColors.THEMES;
    const voxelKind = window.D8RadarColors.voxelKind;

    const state = {
        drawerOpen: false,
        prefs: {
            visible: false,
            theme: 'dark',
            position: 'top-left',
            size: 236,
            rotate: true,
            sweep: true,
            showBelow: true,
            showAbove: true,
            showZombies: true,
            showAnimals: true,
            showPlayers: true,
            showVehicles: true,
        },
        x: 0,
        y: 0,
        z: 0,
        heading: 0,
        voxels: null,
        sweepAngle: 0,
        rafId: null,
        lastTs: 0,
    };

    function postNui(action, payload) {
        fetch(`https://${RES_NAME}/${action}`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(payload || {}),
        }).catch(() => {});
    }

    // blocks.js: the blocks around the player, from what changed
    const blocks = window.Day8Blocks.create(() => postNui('blocks'));

    function applyPrefsToDom() {
        const p = state.prefs;
        hudEl.className = 'hud pos-' + (p.position || 'top-left') + (p.visible ? '' : ' hidden');
        const sz = Math.max(180, Math.min(320, Number(p.size) || 236));
        if (canvas.width !== sz || canvas.height !== sz) {
            canvas.width = sz;
            canvas.height = sz;
        }
        sizeRange.value = String(sz);
        sizeVal.textContent = sz + 'px';

        themeBtns.forEach((b) => b.classList.toggle('active', b.dataset.theme === p.theme));
        posBtns.forEach((b) => b.classList.toggle('active', b.dataset.pos === p.position));

        chkVisible.checked = Boolean(p.visible);
        chkRotate.checked = Boolean(p.rotate);
        chkSweep.checked = Boolean(p.sweep);
        chkBelow.checked = Boolean(p.showBelow);
        chkAbove.checked = Boolean(p.showAbove);
        chkZombies.checked = Boolean(p.showZombies);
        chkAnimals.checked = Boolean(p.showAnimals);
        chkPlayers.checked = Boolean(p.showPlayers);
        chkVehicles.checked = Boolean(p.showVehicles);

        if (p.visible) {
            requestDraw();
        } else if (state.rafId) {
            cancelAnimationFrame(state.rafId);
            state.rafId = null;
        }
    }

    function drawLevel(level, size, rad, scale, offX, offY, colorOverride, theme) {
        if (!Array.isArray(level) || size <= 0) return;
        const cellPx = Math.max(1.5, scale);

        for (let idx = 0; idx < level.length; idx++) {
            const row = level[idx];
            if (Array.isArray(row)) {
                for (let col = 0; col < row.length; col++) {
                    const kind = voxelKind(row[col]);
                    if (kind) {
                        const gx = (col - rad) * scale + offX;
                        const gy = -(idx - rad) * scale + offY;
                        ctx.fillStyle = colorOverride || theme[kind] || theme.wall;
                        ctx.fillRect(gx - cellPx / 2, gy - cellPx / 2, cellPx + 0.4, cellPx + 0.4);
                    }
                }
            } else {
                const kind = voxelKind(row);
                if (kind) {
                    const col = idx % size;
                    const r = Math.floor(idx / size);
                    const gx = (col - rad) * scale + offX;
                    const gy = -(r - rad) * scale + offY;
                    ctx.fillStyle = colorOverride || theme[kind] || theme.wall;
                    ctx.fillRect(gx - cellPx / 2, gy - cellPx / 2, cellPx + 0.4, cellPx + 0.4);
                }
            }
        }
    }

    function drawRadar() {
        const theme = THEMES[state.prefs.theme] || THEMES.dark;
        const w = canvas.width;
        const h = canvas.height;
        const half = w / 2;
        const vox = state.voxels;
        const radius = (vox && Number(vox.radius)) || 18;
        const scale = (half - 10) / radius;
        const headingRad = (state.heading * Math.PI) / 180;
        const rotRad = -headingRad;

        ctx.clearRect(0, 0, w, h);
        ctx.fillStyle = theme.bg;
        ctx.fillRect(0, 0, w, h);

        // Range rings & crosshair
        ctx.strokeStyle = theme.ring;
        ctx.lineWidth = 1;
        [0.33, 0.66, 1.0].forEach((f) => {
            ctx.beginPath();
            ctx.arc(half, half, (half - 10) * f, 0, Math.PI * 2);
            ctx.stroke();
        });
        ctx.strokeStyle = theme.grid;
        ctx.beginPath();
        ctx.moveTo(half, 6);
        ctx.lineTo(half, h - 6);
        ctx.moveTo(6, half);
        ctx.lineTo(w - 6, half);
        ctx.stroke();

        // 3-level voxel floorplan
        if (vox && Array.isArray(vox.levels) && vox.levels.length > 0) {
            const size = Number(vox.size) || (radius * 2 + 1);
            const rad = Math.floor(size / 2);
            const vcx = Number(vox.cx) || state.x;
            const vcz = Number(vox.cz) || state.z;
            const offX = (vcx - state.x) * scale;
            const offY = -(vcz - state.z) * scale;

            ctx.save();
            ctx.translate(half, half);
            if (state.prefs.rotate) ctx.rotate(rotRad);

            if (vox.levels.length >= 3) {
                if (state.prefs.showBelow) {
                    drawLevel(vox.levels[0], size, rad, scale, offX, offY, theme.below, theme);
                }
                drawLevel(vox.levels[1], size, rad, scale, offX, offY, null, theme);
                if (state.prefs.showAbove) {
                    drawLevel(vox.levels[2], size, rad, scale, offX, offY, theme.above, theme);
                }
            } else {
                drawLevel(vox.levels[0], size, rad, scale, offX, offY, null, theme);
            }
            ctx.restore();
        }

        // Sweep cone animation
        if (state.prefs.sweep) {
            ctx.save();
            ctx.translate(half, half);
            ctx.rotate(state.sweepAngle);
            ctx.fillStyle = theme.sweep;
            ctx.beginPath();
            ctx.moveTo(0, 0);
            ctx.arc(0, 0, half - 10, -0.32, 0);
            ctx.closePath();
            ctx.fill();

            ctx.strokeStyle = theme.sweepLine;
            ctx.lineWidth = 1;
            ctx.beginPath();
            ctx.moveTo(0, 0);
            ctx.lineTo(half - 10, 0);
            ctx.stroke();
            ctx.restore();
        }

        // Entity pings from GetRadarVoxels
        let contactCount = 0;
        if (vox && Array.isArray(vox.entities)) {
            vox.entities.forEach((ent) => {
                if (!ent) return;
                const kind = String(ent.kind || ent.type || ent.entityType || '').toLowerCase();
                if (kind.includes('zombie') && !state.prefs.showZombies) return;
                if (kind.includes('animal') && !state.prefs.showAnimals) return;
                if (kind.includes('player') && !state.prefs.showPlayers) return;
                if (kind.includes('vehicle') && !state.prefs.showVehicles) return;

                const ex = ent.x !== undefined ? ent.x : (ent.pos && ent.pos.x);
                const ez = ent.z !== undefined ? ent.z : (ent.pos && ent.pos.z);
                if (ex === undefined || ez === undefined) return;

                let rx = ex - state.x;
                let ry = -(ez - state.z);
                if (state.prefs.rotate) {
                    const cos = Math.cos(rotRad);
                    const sin = Math.sin(rotRad);
                    const nx = rx * cos - ry * sin;
                    const ny = rx * sin + ry * cos;
                    rx = nx;
                    ry = ny;
                }
                const px = half + rx * scale;
                const py = half + ry * scale;
                if (Math.hypot(px - half, py - half) > half - 8) return;

                contactCount += 1;
                if (kind.includes('zombie')) {
                    ctx.fillStyle = theme.zombie;
                    ctx.beginPath();
                    ctx.moveTo(px, py - 4);
                    ctx.lineTo(px + 4, py);
                    ctx.lineTo(px, py + 4);
                    ctx.lineTo(px - 4, py);
                    ctx.closePath();
                    ctx.fill();
                } else if (kind.includes('animal')) {
                    ctx.fillStyle = theme.animal;
                    ctx.beginPath();
                    ctx.moveTo(px, py - 4);
                    ctx.lineTo(px + 3.5, py + 3);
                    ctx.lineTo(px - 3.5, py + 3);
                    ctx.closePath();
                    ctx.fill();
                } else if (kind.includes('vehicle')) {
                    ctx.fillStyle = theme.vehicle;
                    ctx.fillRect(px - 3.5, py - 3.5, 7, 7);
                } else {
                    ctx.fillStyle = theme.player;
                    ctx.beginPath();
                    ctx.arc(px, py, 3.2, 0, Math.PI * 2);
                    ctx.fill();
                }
            });
        }

        contactsEl.textContent = `${contactCount} ${contactCount === 1 ? 'PING' : 'PINGS'}`;
        elevEl.textContent = `ELEV ${Math.round(state.y)}m`;
        rangeEl.textContent = `${radius}m / ${(vox && Array.isArray(vox.levels) ? vox.levels.length : 3)}L`;

        // Self marker
        ctx.save();
        ctx.translate(half, half);
        if (!state.prefs.rotate) ctx.rotate(headingRad);
        ctx.fillStyle = theme.self;
        ctx.beginPath();
        ctx.moveTo(0, -6);
        ctx.lineTo(4.5, 4.5);
        ctx.lineTo(0, 2);
        ctx.lineTo(-4.5, 4.5);
        ctx.closePath();
        ctx.fill();
        ctx.restore();
    }

    // The radar is drawn when something changed (a tick, the settings). Only the sweep moves by itself: while it is on,
    // it is drawn 30 times a second at the same turning speed. Every drawing repaints the page, and at 60 a second that
    // cost a whole CPU core for the engine.
    const SWEEP_FRAME_MS = 1000 / 30 - 8.4;   // half a 60 Hz frame of slack: every second animation frame
    function requestDraw() {
        state.dirty = true;
        if (!state.rafId && state.prefs.visible) {
            state.lastTs = 0;
            state.rafId = requestAnimationFrame(renderLoop);
        }
    }

    function renderLoop(ts) {
        state.rafId = null;
        if (!state.prefs.visible) return;
        const sweeping = Boolean(state.prefs.sweep);
        const first = !state.lastTs;
        if (first) state.lastTs = ts;
        const elapsed = ts - state.lastTs;
        // with the sweep on, new data waits for the next sweep drawing, so ticks add no drawings of their own
        if (first || (sweeping ? elapsed >= SWEEP_FRAME_MS : state.dirty)) {
            if (sweeping) state.sweepAngle = (state.sweepAngle + Math.min(0.1, elapsed / 1000) * 1.8) % (Math.PI * 2);
            state.lastTs = ts;
            state.dirty = false;
            drawRadar();
        }
        if (sweeping) state.rafId = requestAnimationFrame(renderLoop);
    }

    function pushUpdate(patch) {
        Object.assign(state.prefs, patch);
        applyPrefsToDom();
        postNui('updatePrefs', state.prefs);
    }

    themeBtns.forEach((b) => b.addEventListener('click', () => pushUpdate({ theme: b.dataset.theme })));
    posBtns.forEach((b) => b.addEventListener('click', () => pushUpdate({ position: b.dataset.pos })));
    sizeRange.addEventListener('input', () => pushUpdate({ size: Number(sizeRange.value) }));

    chkVisible.addEventListener('change', () => pushUpdate({ visible: chkVisible.checked }));
    chkRotate.addEventListener('change', () => pushUpdate({ rotate: chkRotate.checked }));
    chkSweep.addEventListener('change', () => pushUpdate({ sweep: chkSweep.checked }));
    chkBelow.addEventListener('change', () => pushUpdate({ showBelow: chkBelow.checked }));
    chkAbove.addEventListener('change', () => pushUpdate({ showAbove: chkAbove.checked }));
    chkZombies.addEventListener('change', () => pushUpdate({ showZombies: chkZombies.checked }));
    chkAnimals.addEventListener('change', () => pushUpdate({ showAnimals: chkAnimals.checked }));
    chkPlayers.addEventListener('change', () => pushUpdate({ showPlayers: chkPlayers.checked }));
    chkVehicles.addEventListener('change', () => pushUpdate({ showVehicles: chkVehicles.checked }));

    closeBtn.addEventListener('click', () => {
        state.drawerOpen = false;
        overlayEl.classList.add('hidden');
        postNui('closeDrawer');
    });

    window.addEventListener('keydown', (e) => {
        if (state.drawerOpen && e.code === 'Escape') {
            e.preventDefault();
            state.drawerOpen = false;
            overlayEl.classList.add('hidden');
            postNui('closeDrawer');
        }
    });

    // SetSpotlight from client Lua (d8-tour and other films): { place = 'center' | 'lift' | 'frame', scale,
    // safe = { top, bottom, side } } in parts of the screen. center: in the middle of the safe frame, larger; lift: where
    // it is, but above the frame's bottom edge; frame: a full-screen page inside the frame. false puts it back. Only
    // the properties it set are put back, and nothing is saved.
    function spotlight(el, opts, place) {
        if (!el) return;
        const was = el._spot || {};
        for (const k in was) {
            if (was[k][0]) el.style.setProperty(k, was[k][0], was[k][1]); else el.style.removeProperty(k);
        }
        el._spot = null;
        if (opts && typeof opts === 'object') {
            const s = opts.safe || {};
            const part = (v, d) => (Number.isFinite(Number(v)) && v !== null && v !== '' ? Number(v) : d) * 100;
            const top = part(s.top, 0.12), bottom = part(s.bottom, 0.12), side = part(s.side, 0.04);
            const how = opts.place || place;
            let props;
            if (how === 'frame') {
                props = { position: 'fixed', top: top + 'vh', bottom: bottom + 'vh', left: side + 'vw', right: side + 'vw', width: 'auto', height: 'auto' };
            } else if (how === 'lift') {
                props = { bottom: `calc(${bottom}vh + 2vh)`, top: 'auto' };
            } else {
                const r = el.getBoundingClientRect();   // as the page draws it now
                const room = Math.min(innerHeight * (100 - top - bottom) / 100 / Math.max(1, r.height),
                    innerWidth * (100 - 2 * side) / 100 / Math.max(1, r.width));
                const k = Math.max(1, Math.min(Number(opts.scale) || 2, room * 0.92));
                props = { position: 'fixed', left: '50%', top: (top + 100 - bottom) / 2 + 'vh', right: 'auto', bottom: 'auto', margin: '0',
                    transform: `translate(-50%, -50%) scale(${k.toFixed(3)})`, 'transform-origin': '50% 50%' };
            }
            const keep = {};
            for (const k in props) {
                keep[k] = [el.style.getPropertyValue(k), el.style.getPropertyPriority(k)];
                el.style.setProperty(k, props[k], 'important');
            }
            el._spot = keep;
        }
        requestAnimationFrame(() => window.dispatchEvent(new Event('resize')));   // a canvas page measures itself again
    }

    window.addEventListener('message', (e) => {
        const msg = e.data;
        if (!msg || typeof msg !== 'object') return;
        if (msg.type === 'spotlight') { spotlight(hudEl, msg.opts, 'center'); return; }

        if (msg.type === 'radarPrefs') {
            if (msg.prefs) Object.assign(state.prefs, msg.prefs);
            applyPrefsToDom();
            return;
        }

        if (msg.type === 'setDrawerOpen') {
            state.drawerOpen = Boolean(msg.open);
            if (msg.prefs) Object.assign(state.prefs, msg.prefs);
            applyPrefsToDom();
            overlayEl.classList.toggle('hidden', !state.drawerOpen);
            return;
        }

        if (msg.type === 'radarTick') {
            state.x = Number(msg.x) || 0;
            state.y = Number(msg.y) || 0;
            state.z = Number(msg.z) || 0;
            state.heading = Number(msg.heading) || 0;
            if (msg.blocks) state.voxels = blocks.take(msg.blocks, msg.number) || state.voxels;
            else blocks.check(msg.number);
            if (msg.voxels) state.voxels = msg.voxels;   // Day8Core before 0.7.232
            requestDraw();
        }
    });
    window.D8_RADAR = { state, renderLoop, requestDraw };
    postNui('ready');
})();
