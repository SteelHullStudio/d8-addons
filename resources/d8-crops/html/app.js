// d8-crops NUI tooltip controller.
(() => {
    const cardEl = document.getElementById('crop-card');
    const nameEl = document.getElementById('crop-name');
    const stageEl = document.getElementById('crop-stage');
    const barEl = document.getElementById('crop-bar');
    const pctEl = document.getElementById('crop-pct');
    const timeEl = document.getElementById('crop-time');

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
        if (msg.type === 'spotlight') { spotlight(cardEl, msg.opts, 'center'); return; }

        if (msg.type === 'hideCrop') {
            cardEl.classList.add('hidden');
            return;
        }

        if (msg.type === 'showCrop') {
            const pct = Math.max(0, Math.min(100, Number(msg.percent) || 0));
            const mature = Boolean(msg.mature) || pct >= 100;

            nameEl.textContent = msg.label || 'Crop';
            stageEl.textContent = msg.stageLabel || (mature ? 'Mature' : 'Growing');
            stageEl.classList.toggle('mature', mature);

            barEl.style.width = pct + '%';
            barEl.classList.toggle('mature', mature);

            pctEl.textContent = pct + '%';
            timeEl.textContent = mature ? 'Ready to harvest' : (msg.timeLabel || '--');
            timeEl.classList.toggle('mature', mature);

            cardEl.classList.remove('hidden');
        }
    });
})();
