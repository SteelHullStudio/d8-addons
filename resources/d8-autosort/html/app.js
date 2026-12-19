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

    window.addEventListener('message', (e) => {
        const msg = e.data;
        if (!msg || typeof msg !== 'object') return;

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
