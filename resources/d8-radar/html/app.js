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

    const THEMES = {
        dark: {
            bg: '#0d0a08',
            grid: '#1d1713',
            ring: '#2e2620',
            below: 'rgba(118, 107, 96, 0.25)',
            wall: '#52463d',
            above: 'rgba(168, 156, 144, 0.24)',
            door: '#e3561a',
            container: '#8fcf3c',
            water: '#2b4d66',
            sweep: 'rgba(227, 86, 26, 0.22)',
            sweepLine: '#e3561a',
            zombie: '#e3561a',
            animal: '#d9a441',
            player: '#8fcf3c',
            vehicle: '#f5ebe2',
            self: '#f5ebe2',
        },
        amber: {
            bg: '#100c07',
            grid: '#241b0f',
            ring: '#3b2b16',
            below: 'rgba(163, 117, 45, 0.22)',
            wall: '#8c6223',
            above: 'rgba(219, 165, 72, 0.22)',
            door: '#f5b041',
            container: '#e6d07a',
            water: '#4f5d6b',
            sweep: 'rgba(245, 176, 65, 0.20)',
            sweepLine: '#f5b041',
            zombie: '#ff6b35',
            animal: '#f5d061',
            player: '#b8e986',
            vehicle: '#fff1d0',
            self: '#fff1d0',
        },
        emerald: {
            bg: '#08100c',
            grid: '#112219',
            ring: '#1d3a2b',
            below: 'rgba(62, 138, 92, 0.22)',
            wall: '#2f6f4c',
            above: 'rgba(112, 207, 148, 0.22)',
            door: '#8fcf3c',
            container: '#d2f07a',
            water: '#235966',
            sweep: 'rgba(143, 207, 60, 0.20)',
            sweepLine: '#8fcf3c',
            zombie: '#e3561a',
            animal: '#d9c252',
            player: '#8fcf3c',
            vehicle: '#e6f5ec',
            self: '#e6f5ec',
        },
        ice: {
            bg: '#080d12',
            grid: '#121e29',
            ring: '#1f3345',
            below: 'rgba(84, 132, 171, 0.22)',
            wall: '#3a6280',
            above: 'rgba(143, 198, 237, 0.22)',
            door: '#7cc6fe',
            container: '#8fcf3c',
            water: '#234a6e',
            sweep: 'rgba(124, 198, 254, 0.20)',
            sweepLine: '#7cc6fe',
            zombie: '#e3561a',
            animal: '#e0c068',
            player: '#8fcf3c',
            vehicle: '#e8f4fc',
            self: '#e8f4fc',
        },
    };

    const state = {
        drawerOpen: false,
        prefs: {
            visible: false,
            theme: 'dark',
            position: 'top-right',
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

    function applyPrefsToDom() {
        const p = state.prefs;
        hudEl.className = 'hud pos-' + (p.position || 'top-right') + (p.visible ? '' : ' hidden');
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

        if (p.visible && !state.rafId) {
            state.lastTs = 0;
            state.rafId = requestAnimationFrame(renderLoop);
        } else if (!p.visible && state.rafId) {
            cancelAnimationFrame(state.rafId);
            state.rafId = null;
        }
    }

    function classifyCell(val) {
        if (!val) return 0;
        if (typeof val === 'number') return val;
        if (typeof val === 'string') {
            const v = val.toLowerCase();
            if (v === 'w' || v === 'wall' || v === 'solid') return 1;
            if (v === 'd' || v === 'door') return 2;
            if (v === 'c' || v === 'container') return 3;
            if (v === 'water') return 4;
            return 1;
        }
        return 1;
    }

    function drawLevel(level, size, rad, scale, offX, offY, colorOverride, theme) {
        if (!Array.isArray(level) || size <= 0) return;
        const cellPx = Math.max(1.5, scale);

        for (let idx = 0; idx < level.length; idx++) {
            const row = level[idx];
            if (Array.isArray(row)) {
                for (let col = 0; col < row.length; col++) {
                    const kind = classifyCell(row[col]);
                    if (kind > 0) {
                        const gx = (col - rad) * scale + offX;
                        const gy = -(idx - rad) * scale + offY;
                        ctx.fillStyle = colorOverride || (
                            kind === 2 ? theme.door :
                            kind === 3 ? theme.container :
                            kind === 4 ? theme.water : theme.wall
                        );
                        ctx.fillRect(gx - cellPx / 2, gy - cellPx / 2, cellPx + 0.4, cellPx + 0.4);
                    }
                }
            } else {
                const kind = classifyCell(row);
                if (kind > 0) {
                    const col = idx % size;
                    const r = Math.floor(idx / size);
                    const gx = (col - rad) * scale + offX;
                    const gy = -(r - rad) * scale + offY;
                    ctx.fillStyle = colorOverride || (
                        kind === 2 ? theme.door :
                        kind === 3 ? theme.container :
                        kind === 4 ? theme.water : theme.wall
                    );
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

    function renderLoop(ts) {
        if (!state.prefs.visible) {
            state.rafId = null;
            return;
        }
        if (!state.lastTs) state.lastTs = ts;
        const dt = Math.min(0.1, (ts - state.lastTs) / 1000);
        state.lastTs = ts;
        if (state.prefs.sweep) {
            state.sweepAngle = (state.sweepAngle + dt * 1.8) % (Math.PI * 2);
        }
        drawRadar();
        state.rafId = requestAnimationFrame(renderLoop);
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

    window.addEventListener('message', (e) => {
        const msg = e.data;
        if (!msg || typeof msg !== 'object') return;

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
            if (msg.voxels) state.voxels = msg.voxels;
        }
    });
})();
