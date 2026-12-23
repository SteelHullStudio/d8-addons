// d8-emotes Minimal Dark NUI controller: categories, search, favourites and 1-6 quick-slots.
(() => {
    const RES_NAME = 'd8-emotes';

    const overlayEl = document.getElementById('overlay');
    const activeLabelEl = document.getElementById('active-label');
    const noticeEl = document.getElementById('native-notice');
    const favSlotsEl = document.getElementById('fav-slots');
    const searchEl = document.getElementById('search-input');
    const tabsEl = document.getElementById('category-tabs');
    const listEl = document.getElementById('emote-list');
    const toastEl = document.getElementById('toast');

    const state = {
        open: false,
        emotes: [],
        categories: [],
        favourites: { slots: [false, false, false, false, false, false], starred: {} },
        favouriteKeys: ['NUMPAD1', 'NUMPAD2', 'NUMPAD3', 'NUMPAD4', 'NUMPAD5', 'NUMPAD6'],
        maxSlots: 6,
        selectedCategory: 'All',
        query: '',
        active: false,
        nativesAvailable: false,
    };

    let toastTimer = null;

    function postNui(action, payload) {
        fetch(`https://${RES_NAME}/${action}`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(payload || {}),
        }).catch(() => {});
    }

    function escapeHtml(str) {
        return String(str || '')
            .replace(/&/g, '&amp;')
            .replace(/</g, '&lt;')
            .replace(/>/g, '&gt;')
            .replace(/"/g, '&quot;');
    }

    function showToast(text, ok) {
        if (!text) return;
        toastEl.textContent = text;
        toastEl.classList.toggle('ok', !!ok);
        toastEl.classList.remove('hidden');
        if (toastTimer) clearTimeout(toastTimer);
        toastTimer = setTimeout(() => toastEl.classList.add('hidden'), 3200);
    }

    function findEmote(name) {
        if (!name) return null;
        return state.emotes.find((e) => e.name === name) || null;
    }

    function updateHeader() {
        const cur = findEmote(state.active);
        if (cur) {
            activeLabelEl.textContent = `Playing: ${cur.label}`;
            activeLabelEl.classList.add('playing');
        } else {
            activeLabelEl.textContent = 'Idle';
            activeLabelEl.classList.remove('playing');
        }
        noticeEl.classList.toggle('hidden', state.nativesAvailable);
    }

    function renderFavouriteSlots() {
        const slots = (state.favourites && Array.isArray(state.favourites.slots))
            ? state.favourites.slots
            : [];
        const html = [];
        for (let i = 0; i < state.maxSlots; i++) {
            const slotNum = i + 1;
            const boundName = slots[i] || false;
            const entry = boundName ? findEmote(boundName) : null;
            const keyLabel = (state.favouriteKeys && state.favouriteKeys[i]) || `SLOT ${slotNum}`;
            const isPlaying = boundName && state.active === boundName;
            html.push(`
                <div class="fav-slot ${isPlaying ? 'active' : ''}" data-slot-play="${escapeHtml(boundName || '')}">
                    <div class="fav-slot-main">
                        <span class="fav-slot-key">${slotNum} · ${escapeHtml(keyLabel)}</span>
                        <span class="fav-slot-name ${entry ? '' : 'empty'}">${entry ? escapeHtml(entry.label) : 'Empty'}</span>
                    </div>
                    ${entry ? `<button class="fav-slot-clear" type="button" data-slot-clear="${slotNum}" title="Clear slot">×</button>` : ''}
                </div>
            `);
        }
        favSlotsEl.innerHTML = html.join('');
    }

    function renderTabs() {
        const allTabs = ['All', 'Favourites', ...state.categories];
        tabsEl.innerHTML = allTabs.map((cat) => `
            <button class="tab ${state.selectedCategory === cat ? 'active' : ''}" type="button" data-cat="${escapeHtml(cat)}">
                ${escapeHtml(cat)}
            </button>
        `).join('');
    }

    function renderEmoteList() {
        const q = state.query.trim().toLowerCase();
        const starred = (state.favourites && state.favourites.starred) || {};
        const slots = (state.favourites && Array.isArray(state.favourites.slots)) ? state.favourites.slots : [];

        const filtered = state.emotes.filter((e) => {
            if (state.selectedCategory === 'Favourites') {
                const inSlot = slots.includes(e.name);
                if (!starred[e.name] && !inSlot) return false;
            } else if (state.selectedCategory !== 'All' && e.category !== state.selectedCategory) {
                return false;
            }
            if (q) {
                const hay = `${e.name} ${e.label} ${e.category}`.toLowerCase();
                if (!hay.includes(q)) return false;
            }
            return true;
        });

        if (filtered.length === 0) {
            listEl.innerHTML = '<div class="empty-state">No emotes match this filter.</div>';
            return;
        }

        listEl.innerHTML = filtered.map((e) => {
            const isStarred = !!starred[e.name];
            const isPlaying = state.active === e.name;
            const badges = [];
            if (e.loop) badges.push('<span class="badge">LOOP</span>');
            if (e.upperBody) badges.push('<span class="badge">UPPER</span>');
            if (e.prop) badges.push('<span class="badge">PROP</span>');

            const slotButtons = [];
            for (let i = 1; i <= state.maxSlots; i++) {
                const isBound = slots[i - 1] === e.name;
                slotButtons.push(
                    `<button class="slot-btn ${isBound ? 'bound' : ''}" type="button" data-bind-slot="${i}" data-bind-name="${escapeHtml(e.name)}" title="Bind to favourite slot ${i}">${i}</button>`
                );
            }

            return `
                <div class="emote-row ${isPlaying ? 'playing' : ''}">
                    <div class="emote-info" data-play="${escapeHtml(e.name)}">
                        <div class="emote-title-line">
                            <span class="emote-label">${escapeHtml(e.label)}</span>
                            <span class="emote-cmd">/e ${escapeHtml(e.name)}</span>
                        </div>
                        <div class="emote-badges">
                            <span class="badge">${escapeHtml(e.category)}</span>
                            ${badges.join('')}
                        </div>
                    </div>
                    <div class="emote-actions">
                        <button class="star-btn ${isStarred ? 'starred' : ''}" type="button" data-star="${escapeHtml(e.name)}" title="Toggle favourite">★</button>
                        ${slotButtons.join('')}
                    </div>
                </div>
            `;
        }).join('');
    }

    function renderAll() {
        updateHeader();
        renderFavouriteSlots();
        renderTabs();
        renderEmoteList();
    }

    window.addEventListener('message', (event) => {
        const msg = event.data;
        if (!msg || typeof msg !== 'object') return;

        if (msg.type === 'setOpen') {
            const wasOpen = state.open;
            state.open = !!msg.open;
            if (Array.isArray(msg.emotes)) state.emotes = msg.emotes;
            if (Array.isArray(msg.categories)) state.categories = msg.categories;
            if (msg.favourites) state.favourites = msg.favourites;
            if (Array.isArray(msg.favouriteKeys)) state.favouriteKeys = msg.favouriteKeys;
            if (typeof msg.maxSlots === 'number') state.maxSlots = msg.maxSlots;
            if (msg.active !== undefined) state.active = msg.active;
            if (typeof msg.nativesAvailable === 'boolean') state.nativesAvailable = msg.nativesAvailable;

            overlayEl.classList.toggle('hidden', !state.open);
            if (state.open && !wasOpen) {
                state.query = '';
                searchEl.value = '';
            }
            if (state.open) {
                renderAll();
                setTimeout(() => searchEl.focus(), 20);
            }
        } else if (msg.type === 'favouritesUpdated' && msg.favourites) {
            state.favourites = msg.favourites;
            if (state.open) {
                renderFavouriteSlots();
                renderEmoteList();
            }
        } else if (msg.type === 'activeUpdated') {
            state.active = msg.active || false;
            if (state.open) {
                updateHeader();
                renderFavouriteSlots();
                renderEmoteList();
            }
        } else if (msg.type === 'toast') {
            showToast(msg.text, msg.ok);
        }
    });

    document.getElementById('btn-close').addEventListener('click', () => postNui('close'));
    document.getElementById('btn-stop').addEventListener('click', () => postNui('stop'));

    searchEl.addEventListener('input', () => {
        state.query = searchEl.value || '';
        renderEmoteList();
    });

    tabsEl.addEventListener('click', (e) => {
        const btn = e.target.closest('[data-cat]');
        if (!btn) return;
        state.selectedCategory = btn.dataset.cat;
        renderTabs();
        renderEmoteList();
    });

    favSlotsEl.addEventListener('click', (e) => {
        const clearBtn = e.target.closest('[data-slot-clear]');
        if (clearBtn) {
            e.stopPropagation();
            postNui('setSlot', { slot: Number(clearBtn.dataset.slotClear), name: '' });
            return;
        }
        const slotEl = e.target.closest('[data-slot-play]');
        if (slotEl && slotEl.dataset.slotPlay) {
            postNui('play', { name: slotEl.dataset.slotPlay });
        }
    });

    listEl.addEventListener('click', (e) => {
        const starBtn = e.target.closest('[data-star]');
        if (starBtn) {
            postNui('toggleStar', { name: starBtn.dataset.star });
            return;
        }
        const bindBtn = e.target.closest('[data-bind-slot]');
        if (bindBtn) {
            const slot = Number(bindBtn.dataset.bindSlot);
            const name = bindBtn.dataset.bindName;
            const slots = (state.favourites && state.favourites.slots) || [];
            const already = slots[slot - 1] === name;
            postNui('setSlot', { slot, name: already ? '' : name });
            return;
        }
        const playEl = e.target.closest('[data-play]');
        if (playEl && playEl.dataset.play) {
            postNui('play', { name: playEl.dataset.play });
        }
    });

    window.addEventListener('keydown', (e) => {
        if (e.key === 'Escape' && state.open) {
            postNui('close');
        }
    });
})();
