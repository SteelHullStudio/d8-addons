// d8-radio tuner NUI controller.
(() => {
    const RES_NAME = 'd8-radio';

    const rootEl = document.getElementById('radio-root');
    const titleEl = document.getElementById('title');
    const subtitleEl = document.getElementById('subtitle');
    const noticeEl = document.getElementById('notice');
    const powerBtn = document.getElementById('btn-power');
    const nowNameEl = document.getElementById('now-name');
    const listEl = document.getElementById('station-list');
    const volumeEl = document.getElementById('volume');
    const volumeValEl = document.getElementById('volume-val');
    const statusDot = document.getElementById('status-dot');
    const statusText = document.getElementById('status-text');
    const closeBtn = document.getElementById('btn-close');

    const TITLES = { block: 'RADIO', vehicle: 'CAR RADIO', walkman: 'WALKMAN' };

    const state = {
        open: false,
        key: null,
        mode: 'block',
        on: false,
        station: null,
        volume: 0.6,
        maxVolume: 1,
        stations: [],
        volumeTimer: null,
    };

    function postNui(action, payload) {
        fetch(`https://${RES_NAME}/${action}`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(payload || {}),
        }).catch(() => {});
    }

    function stationName(id) {
        const st = state.stations.find((s) => s.id === id);
        return st ? st.name : null;
    }

    function setStatus(text, cls) {
        statusText.textContent = text;
        statusDot.className = 'status-dot' + (cls ? ' ' + cls : '');
    }

    function renderStations() {
        listEl.innerHTML = '';
        if (!state.stations.length) {
            const empty = document.createElement('div');
            empty.className = 'empty';
            empty.textContent = 'No stations configured.';
            listEl.appendChild(empty);
            return;
        }
        state.stations.forEach((st) => {
            const btn = document.createElement('button');
            btn.className = 'station' + (state.on && st.id === state.station ? ' active' : '');
            const pip = document.createElement('span');
            pip.className = 'station-pip';
            const name = document.createElement('span');
            name.textContent = st.name;
            btn.appendChild(pip);
            btn.appendChild(name);
            btn.addEventListener('click', () => {
                state.station = st.id;
                state.on = true;
                render();
                setStatus('Tuning...', 'wait');
                postNui('control', { station: st.id, power: true });
            });
            listEl.appendChild(btn);
        });
    }

    function renderVolume() {
        const pct = Math.round(state.volume * 100);
        volumeEl.max = String(Math.round(state.maxVolume * 100));
        volumeEl.value = String(pct);
        volumeValEl.textContent = pct + '%';
    }

    function render() {
        powerBtn.textContent = state.on ? 'ON' : 'OFF';
        powerBtn.classList.toggle('on', state.on);
        nowNameEl.textContent = state.on ? (stationName(state.station) || 'Unknown station') : 'Nothing';
        renderStations();
        if (!state.on) setStatus('Off', '');
    }

    function applyState(st) {
        if (!st || typeof st !== 'object') return;
        state.on = st.on === true;
        if (st.station) state.station = st.station;
        if (typeof st.volume === 'number') state.volume = st.volume;
        renderVolume();
        render();
    }

    function open(msg) {
        state.open = true;
        state.key = msg.key;
        state.mode = msg.mode || 'block';
        state.stations = Array.isArray(msg.stations) ? msg.stations : [];
        state.maxVolume = typeof msg.maxVolume === 'number' ? msg.maxVolume : 1;
        state.station = null;
        state.volume = 0.6;
        titleEl.textContent = TITLES[state.mode] || 'RADIO';
        subtitleEl.textContent = msg.title || '';
        noticeEl.classList.toggle('hidden', msg.audioSupported !== false);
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
        if (state.on && !state.station && state.stations.length) {
            state.station = state.stations[0].id;
        }
        render();
        if (state.on) setStatus('Tuning...', 'wait');
        postNui('control', { power: state.on });
    });

    volumeEl.addEventListener('input', () => {
        state.volume = Number(volumeEl.value) / 100;
        volumeValEl.textContent = Math.round(state.volume * 100) + '%';
        // Send at most every 250 ms while dragging.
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
        } else if (msg.type === 'status') {
            if (!state.open || !state.on) return;
            if (msg.error) {
                setStatus('Stream error: ' + String(msg.error).slice(0, 80), 'err');
            } else if (msg.playing) {
                setStatus('Playing', 'ok');
            } else if (msg.idle) {
                setStatus('Waiting for the stream...', 'wait');
            } else {
                setStatus('Buffering...', 'wait');
            }
        }
    });
})();
