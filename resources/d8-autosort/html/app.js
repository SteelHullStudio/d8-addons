// d8-autosort NUI filter panel & summary toast controller.
(() => {
    const RES_NAME = 'd8-autosort';

    const toastEl = document.getElementById('toast');
    const toastDot = document.getElementById('toast-dot');
    const toastText = document.getElementById('toast-text');

    const overlayEl = document.getElementById('panel-overlay');
    const catGrid = document.getElementById('cat-grid');
    const protectedInput = document.getElementById('protected-input');
    const protectedVal = document.getElementById('protected-val');
    const excludeInput = document.getElementById('exclude-input');
    const closeBtn = document.getElementById('btn-close');
    const saveBtn = document.getElementById('btn-save');
    const sortBtn = document.getElementById('btn-sort');
    const modeBtns = Array.from(document.querySelectorAll('.mode-btn'));

    let toastTimer = null;
    const state = {
        open: false,
        mode: 'both',
        protectedSlots: 0,
        categories: {},
        categoryDefs: {},
        excludes: [],
    };

    function postNui(action, payload) {
        fetch(`https://${RES_NAME}/${action}`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(payload || {}),
        }).catch(() => {});
    }

    function showToast(text, ok) {
        toastText.textContent = text || 'Sort complete.';
        toastDot.classList.toggle('ok', Boolean(ok));
        toastEl.classList.remove('hidden');
        if (toastTimer) clearTimeout(toastTimer);
        toastTimer = setTimeout(() => {
            toastEl.classList.add('hidden');
        }, 3400);
    }

    function renderModes() {
        modeBtns.forEach((btn) => {
            btn.classList.toggle('active', btn.dataset.mode === state.mode);
        });
    }

    function renderCategories() {
        catGrid.innerHTML = '';
        Object.keys(state.categoryDefs).sort().forEach((catId) => {
            const def = state.categoryDefs[catId] || {};
            const active = state.categories[catId] !== false;
            const el = document.createElement('div');
            el.className = 'cat-item' + (active ? ' active' : '');
            el.innerHTML = `<span>${def.label || catId}</span><span class="cat-pip"></span>`;
            el.addEventListener('click', () => {
                state.categories[catId] = !active;
                renderCategories();
            });
            catGrid.appendChild(el);
        });
    }

    function collectPrefs() {
        const raw = excludeInput.value || '';
        const excludes = raw.split(',').map((s) => s.trim()).filter(Boolean);
        return {
            mode: state.mode,
            protectedSlots: Number(protectedInput.value) || 0,
            categories: state.categories,
            excludes,
        };
    }

    modeBtns.forEach((btn) => {
        btn.addEventListener('click', () => {
            state.mode = btn.dataset.mode || 'both';
            renderModes();
        });
    });

    protectedInput.addEventListener('input', () => {
        state.protectedSlots = Number(protectedInput.value) || 0;
        protectedVal.textContent = String(state.protectedSlots);
    });

    closeBtn.addEventListener('click', () => {
        overlayEl.classList.add('hidden');
        state.open = false;
        postNui('closePanel');
    });

    saveBtn.addEventListener('click', () => {
        postNui('savePrefs', collectPrefs());
        overlayEl.classList.add('hidden');
        state.open = false;
        postNui('closePanel');
    });

    sortBtn.addEventListener('click', () => {
        postNui('savePrefs', collectPrefs());
        overlayEl.classList.add('hidden');
        state.open = false;
        postNui('sortNow');
    });

    window.addEventListener('keydown', (e) => {
        if (state.open && e.code === 'Escape') {
            e.preventDefault();
            overlayEl.classList.add('hidden');
            state.open = false;
            postNui('closePanel');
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
        if (msg.type === 'spotlight') { spotlight(toastEl, msg.opts, 'lift'); return; }

        if (msg.type === 'toast') {
            showToast(msg.text, msg.ok);
            return;
        }

        if (msg.type === 'setPanelOpen') {
            state.open = Boolean(msg.open);
            if (state.open && msg.prefs) {
                state.mode = msg.prefs.mode || 'both';
                state.protectedSlots = Number(msg.prefs.protectedSlots) || 0;
                state.categories = Object.assign({}, msg.prefs.categories || {});
                state.categoryDefs = msg.categories || {};
                state.excludes = Array.isArray(msg.prefs.excludes) ? msg.prefs.excludes : [];

                protectedInput.value = String(state.protectedSlots);
                protectedVal.textContent = String(state.protectedSlots);
                excludeInput.value = state.excludes.join(', ');
                renderModes();
                renderCategories();
            }
            overlayEl.classList.toggle('hidden', !state.open);
        }
    });
})();
