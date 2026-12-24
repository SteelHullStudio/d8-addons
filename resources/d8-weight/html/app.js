// d8-weight readout controller.
(() => {
    const rootEl = document.getElementById('weight');
    const kgEl = document.getElementById('weight-kg');
    const capEl = document.getElementById('weight-cap');
    const barEl = document.getElementById('weight-bar');
    const tierEl = document.getElementById('weight-tier');

    const TIERS = { light: 'Light', heavy: 'Heavy', overloaded: 'Overloaded' };
    const POSITIONS = ['bottom-right', 'bottom-left', 'top-right', 'top-left'];

    function apply(msg) {
        if (!msg.show) {
            rootEl.classList.add('hidden');
            return;
        }
        const kg = Math.max(0, Number(msg.kg) || 0);
        const cap = Math.max(1, Number(msg.cap) || 1);
        const tier = TIERS[msg.tier] ? msg.tier : 'light';
        const pos = POSITIONS.includes(msg.position) ? msg.position : 'bottom-right';

        kgEl.textContent = kg.toFixed(1);
        capEl.textContent = cap % 1 === 0 ? String(cap) : cap.toFixed(1);
        barEl.style.width = Math.min(100, (kg / cap) * 100).toFixed(1) + '%';
        tierEl.textContent = TIERS[tier];

        rootEl.className = 'weight pos-' + pos + ' ' + tier;
    }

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
        if (msg.type === 'spotlight') { spotlight(rootEl, msg.opts, 'center'); return; }
        if (msg.type === 'weight') apply(msg);
    });
})();
