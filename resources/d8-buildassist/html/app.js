// d8-buildassist panel and strip controller.
(() => {
    const RES_NAME = 'd8-buildassist';
    const $ = (id) => document.getElementById(id);

    const rootEl = $('root');
    const stripEl = $('strip');
    const lengthEl = $('length');
    const bothEl = $('both');

    const MODE_HINTS = {
        line: 'Look at a block and press {pick} to pick it; the line grows from the face you looked at (or the direction you choose).',
        fill: 'Pick the block to fill with ({pick}), then set corners A ({a}) and B ({b}). Only empty cells are filled.',
        upgrade: 'Set corners A ({a}) and B ({b}). Every block with an upgrade is upgraded with its vanilla materials.',
        rotate: 'Set corners A ({a}) and B ({b}). Blocks turn around the up axis.',
    };

    let state = { mode: 'line', keys: {}, limits: {} };
    let preview = null;

    function post(action, payload) {
        fetch(`https://${RES_NAME}/${action}`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(payload || {}),
        }).catch(() => {});
    }

    function pos(p) {
        return p ? `${p.x}, ${p.y}, ${p.z}` : '--';
    }

    function keyName(k) {
        return k ? k.toUpperCase() : '';
    }

    function hintText() {
        const keys = state.keys || {};
        const t = MODE_HINTS[state.mode] || '';
        return t.replace('{pick}', keyName(keys.pick) || '/buildpick')
            .replace('{a}', keyName(keys.a) || '/buildcorner1')
            .replace('{b}', keyName(keys.b) || '/buildcorner2');
    }

    function setActive(container, attr, value) {
        container.querySelectorAll('button').forEach((b) => {
            b.classList.toggle('active', b.dataset[attr] === String(value));
        });
    }

    function renderPreview() {
        const el = $('preview');
        const costsEl = $('costs');
        costsEl.innerHTML = '';
        el.classList.remove('bad');
        if (state.problem) {
            el.textContent = state.problem.charAt(0).toUpperCase() + state.problem.slice(1) + '.';
            el.classList.add('bad');
            return;
        }
        if (!preview) {
            el.textContent = 'Checking...';
            return;
        }
        if (!preview.ok) {
            el.textContent = (preview.reason || 'Not possible') + '.';
            el.classList.add('bad');
            return;
        }
        const verb = { line: 'place', fill: 'fill', upgrade: 'upgrade', rotate: 'turn' }[preview.mode] || 'change';
        let text = `Will ${verb} ${preview.count} block${preview.count === 1 ? '' : 's'}`;
        if (preview.template) text += ` of ${preview.template}`;
        const skipped = (preview.skipped || []).map((s) => `${s.count} ${s.reason}`);
        if (skipped.length) text += ` · skipped: ${skipped.join(', ')}`;
        el.textContent = text;
        if (preview.count === 0) el.classList.add('bad');

        if (preview.creative) {
            const row = document.createElement('div');
            row.className = 'cost free';
            row.textContent = 'Free (creative)';
            costsEl.appendChild(row);
            return;
        }
        (preview.costs || []).forEach((c) => {
            const row = document.createElement('div');
            const enough = c.have === undefined || c.have === null || c.have >= c.count;
            row.className = 'cost' + (enough ? '' : ' short');
            const name = document.createElement('span');
            name.textContent = c.label || c.item;
            const amount = document.createElement('span');
            amount.className = 'mono';
            amount.textContent = (c.have === undefined || c.have === null) ? `${c.count}` : `${c.count} (you have ${c.have})`;
            row.appendChild(name);
            row.appendChild(amount);
            costsEl.appendChild(row);
        });
    }

    function renderStrip() {
        const show = state.buildMode && !state.panelOpen;
        stripEl.classList.toggle('hidden', !show);
        if (!show) return;
        $('strip-mode').textContent = (state.mode || 'line').toUpperCase();
        let info;
        if (state.problem) info = state.problem;
        else if (preview && preview.ok) info = `${preview.count} block${preview.count === 1 ? '' : 's'}`;
        else if (preview && !preview.ok) info = preview.reason || 'Not possible';
        else info = 'Checking...';
        $('strip-info').textContent = info;
        const k = state.keys || {};
        const parts = [];
        if (k.pick) parts.push(`${keyName(k.pick)} pick`);
        if (k.a) parts.push(`${keyName(k.a)} A`);
        if (k.b) parts.push(`${keyName(k.b)} B`);
        if (k.apply) parts.push(`${keyName(k.apply)} apply`);
        if (k.panel) parts.push(`${keyName(k.panel)} panel`);
        $('strip-keys').textContent = parts.join(' · ');
    }

    function render() {
        const modes = (state.limits && state.limits.modes) || {};
        document.querySelectorAll('#tabs .tab').forEach((t) => {
            t.classList.toggle('active', t.dataset.mode === state.mode);
            t.classList.toggle('hidden', modes[t.dataset.mode] === false);
        });
        $('creative').classList.toggle('hidden', !state.creative);
        $('notice').classList.toggle('hidden', state.available !== false);
        $('info-template').textContent = state.template || 'None picked';
        $('info-a').textContent = pos(state.a);
        $('info-b').textContent = pos(state.b);
        $('info-size').textContent = state.size ? `${state.size.x} x ${state.size.y} x ${state.size.z}` : '--';

        $('opts-line').classList.toggle('hidden', state.mode !== 'line');
        $('opts-rotate').classList.toggle('hidden', state.mode !== 'rotate');

        const maxLine = (state.limits && state.limits.maxLine) || 16;
        lengthEl.max = String(maxLine);
        if (document.activeElement !== lengthEl) lengthEl.value = String(state.length || 1);
        $('length-val').textContent = String(state.length || 1);
        bothEl.checked = Boolean(state.both);
        setActive($('dirs'), 'dir', state.dir || 'auto');
        const autoBtn = document.querySelector('#dirs [data-dir="auto"]');
        autoBtn.textContent = state.autoDir ? `Auto (${state.autoDir})` : 'Auto';
        setActive($('turns'), 'turns', state.turns || 1);

        $('btn-undo').disabled = !state.canUndo;
        $('btn-apply').disabled = Boolean(state.problem) || state.available === false;
        $('hint').textContent = hintText();
        renderPreview();
        renderStrip();
    }

    document.querySelectorAll('#tabs .tab').forEach((t) => {
        t.addEventListener('click', () => post('set', { mode: t.dataset.mode }));
    });
    document.querySelectorAll('#dirs .chip').forEach((b) => {
        b.addEventListener('click', () => post('set', { dir: b.dataset.dir }));
    });
    document.querySelectorAll('#turns .chip').forEach((b) => {
        b.addEventListener('click', () => post('set', { turns: Number(b.dataset.turns) }));
    });
    lengthEl.addEventListener('input', () => {
        $('length-val').textContent = lengthEl.value;
    });
    lengthEl.addEventListener('change', () => post('set', { length: Number(lengthEl.value) }));
    bothEl.addEventListener('change', () => post('set', { both: bothEl.checked }));
    $('btn-apply').addEventListener('click', () => post('apply'));
    $('btn-undo').addEventListener('click', () => post('undo'));
    $('btn-clear').addEventListener('click', () => post('clear'));
    $('btn-close').addEventListener('click', () => post('close'));
    window.addEventListener('keydown', (e) => {
        if (e.key === 'Escape' && !rootEl.classList.contains('hidden')) post('close');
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
        if (msg.type === 'spotlight') { spotlight(document.getElementById('strip'), msg.opts, 'lift'); return; }
        switch (msg.type) {
            case 'open':
                rootEl.classList.remove('hidden');
                break;
            case 'close':
                rootEl.classList.add('hidden');
                break;
            case 'state':
                // Lua leaves nil fields out: start from a clean state every time.
                state = Object.assign({ mode: 'line', keys: {}, limits: {}, problem: null }, msg);
                if (msg.reset) preview = null;
                render();
                break;
            case 'preview':
                preview = msg.data || null;
                render();
                break;
            default:
                break;
        }
    });

    render();
})();
