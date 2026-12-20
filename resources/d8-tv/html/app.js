// d8-tv remote NUI controller.
(() => {
    const RES_NAME = 'd8-tv';

    const rootEl = document.getElementById('remote-root');
    const subtitleEl = document.getElementById('subtitle');
    const noticeEl = document.getElementById('notice');
    const powerBtn = document.getElementById('btn-power');
    const nowNameEl = document.getElementById('now-name');
    const listEl = document.getElementById('channel-list');
    const prevBtn = document.getElementById('btn-prev');
    const nextBtn = document.getElementById('btn-next');
    const rotateBtn = document.getElementById('btn-rotate');
    const volumeEl = document.getElementById('volume');
    const volumeValEl = document.getElementById('volume-val');
    const volumeHintEl = document.getElementById('volume-hint');
    const statusDot = document.getElementById('status-dot');
    const statusText = document.getElementById('status-text');
    const closeBtn = document.getElementById('btn-close');

    const state = {
        open: false,
        key: null,
        on: false,
        channel: null,
        face: null,
        fitted: false,
        volume: 0.6,
        maxVolume: 1,
        channels: [],
        volumeTimer: null,
    };

    function postNui(action, payload) {
        fetch(`https://${RES_NAME}/${action}`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(payload || {}),
        }).catch(() => {});
    }

    function currentChannel() {
        return state.channels.find((c) => c.id === state.channel) || null;
    }

    function setStatus(text, cls) {
        statusText.textContent = text;
        statusDot.className = 'status-dot' + (cls ? ' ' + cls : '');
    }

    function renderChannels() {
        listEl.innerHTML = '';
        if (!state.channels.length) {
            const empty = document.createElement('div');
            empty.className = 'empty';
            empty.textContent = 'No channels configured.';
            listEl.appendChild(empty);
            return;
        }
        state.channels.forEach((ch, i) => {
            const btn = document.createElement('button');
            btn.className = 'channel' + (state.on && ch.id === state.channel ? ' active' : '');
            const pip = document.createElement('span');
            pip.className = 'channel-pip';
            const name = document.createElement('span');
            name.textContent = (i + 1) + '  ' + ch.name;
            btn.appendChild(pip);
            btn.appendChild(name);
            btn.addEventListener('click', () => selectChannel(ch.id));
            listEl.appendChild(btn);
        });
    }

    function render() {
        const ch = currentChannel();
        powerBtn.textContent = state.on ? 'ON' : 'OFF';
        powerBtn.classList.toggle('on', state.on);
        nowNameEl.textContent = state.on && ch ? ch.name : 'Nothing';
        const isSlides = state.on && ch && ch.type === 'slides';
        prevBtn.disabled = !isSlides;
        nextBtn.disabled = !isSlides;
        rotateBtn.disabled = !state.on;
        // a TV whose glass d8-tv knows has its screen on the glass: nothing to turn
        rotateBtn.classList.toggle('hidden', state.fitted);
        volumeHintEl.classList.toggle('hidden', !(state.on && ch && !ch.hasAudio));
        renderChannels();
        if (state.on) {
            setStatus('On' + (state.face && !state.fitted ? ' · screen faces ' + state.face : ''), 'ok');
        } else {
            setStatus('Off', '');
        }
    }

    function renderVolume() {
        const pct = Math.round(state.volume * 100);
        volumeEl.max = String(Math.round(state.maxVolume * 100));
        volumeEl.value = String(pct);
        volumeValEl.textContent = pct + '%';
    }

    function applyState(st) {
        if (!st || typeof st !== 'object') return;
        state.on = st.on === true;
        if (st.channel) state.channel = st.channel;
        if (st.face) state.face = st.face;
        if (typeof st.volume === 'number') state.volume = st.volume;
        renderVolume();
        render();
    }

    function selectChannel(id) {
        if (!state.open) return;
        state.channel = id;
        state.on = true;
        render();
        setStatus('Switching...', 'wait');
        postNui('control', { channel: id, power: true });
    }

    function open(msg) {
        state.open = true;
        state.key = msg.key;
        state.channels = Array.isArray(msg.channels) ? msg.channels : [];
        state.maxVolume = typeof msg.maxVolume === 'number' ? msg.maxVolume : 1;
        state.channel = null;
        state.face = null;
        state.fitted = msg.fitted === true;
        state.volume = 0.6;
        subtitleEl.textContent = msg.title || '';

        const notes = [];
        if (msg.screensSupported === false) notes.push('Screens need Day8Core 0.7.159 or newer.');
        if (msg.audioSupported === false) notes.push('Channel sound needs Day8Core 0.7.159 or newer.');
        if (notes.length) notes.push('Others nearby still see your changes.');
        noticeEl.textContent = notes.join(' ');
        noticeEl.classList.toggle('hidden', notes.length === 0);

        applyState(msg.state || { on: false });
        rootEl.classList.remove('hidden');
    }

    function close() {
        state.open = false;
        state.key = null;
        if (state.volumeTimer) {
            clearTimeout(state.volumeTimer);
            state.volumeTimer = null;
        }
        rootEl.classList.add('hidden');
    }

    powerBtn.addEventListener('click', () => {
        if (!state.open) return;
        state.on = !state.on;
        if (state.on && !state.channel && state.channels.length) {
            state.channel = state.channels[0].id;
        }
        render();
        if (state.on) setStatus('Switching on...', 'wait');
        postNui('control', { power: state.on });
    });

    prevBtn.addEventListener('click', () => {
        if (state.open && state.on) postNui('control', { slide: -1 });
    });

    nextBtn.addEventListener('click', () => {
        if (state.open && state.on) postNui('control', { slide: 1 });
    });

    rotateBtn.addEventListener('click', () => {
        if (state.open && state.on) postNui('control', { rotate: true });
    });

    volumeEl.addEventListener('input', () => {
        state.volume = Number(volumeEl.value) / 100;
        volumeValEl.textContent = Math.round(state.volume * 100) + '%';
        if (state.volumeTimer) return;
        state.volumeTimer = setTimeout(() => {
            state.volumeTimer = null;
            if (state.open) postNui('control', { volume: state.volume });
        }, 250);
    });

    closeBtn.addEventListener('click', () => {
        if (!state.open) return;
        close();
        postNui('close', {});
    });

    window.addEventListener('keydown', (e) => {
        if (!state.open) return;
        if (e.code === 'Escape' || e.code === 'Backspace') {
            e.preventDefault();
            close();
            postNui('close', {});
            return;
        }
        // Number keys pick a channel, arrows flip slides.
        const n = parseInt(e.key, 10);
        if (n >= 1 && n <= state.channels.length) {
            selectChannel(state.channels[n - 1].id);
        } else if (e.code === 'ArrowLeft' && !prevBtn.disabled) {
            postNui('control', { slide: -1 });
        } else if (e.code === 'ArrowRight' && !nextBtn.disabled) {
            postNui('control', { slide: 1 });
        }
    });

    window.addEventListener('message', (e) => {
        const msg = e.data;
        if (!msg || typeof msg !== 'object') return;
        if (msg.type === 'open') {
            open(msg);
        } else if (msg.type === 'close') {
            close();
        } else if (msg.type === 'state') {
            if (state.open && msg.key === state.key) applyState(msg.state);
        }
    });
})();
