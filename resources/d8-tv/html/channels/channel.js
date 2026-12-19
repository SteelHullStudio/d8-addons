// d8-tv channel page helper. Receives the synced TV state from the client
// (SendWorldScreenMessage arrives as a window 'message' event) and keeps a
// local clock so every viewer shows the same moment of the channel.
//
// Open a channel page with ?preview in a normal browser to see it with demo data.
(() => {
    const listeners = { state: [], info: [] };
    const current = {
        channel: null,
        data: {},
        baseTime: null,   // performance.now() in seconds at channel start
        slideOffset: 0,
        info: null,
    };

    function nowSeconds() {
        return performance.now() / 1000;
    }

    function emit(kind) {
        listeners[kind].forEach((fn) => {
            try { fn(current); } catch (err) { console.error(err); }
        });
    }

    function applyState(msg) {
        const channel = msg.channel || {};
        current.channel = channel;
        current.data = channel.data || {};
        current.baseTime = nowSeconds() - (Number(msg.elapsed) || 0);
        current.slideOffset = Number(msg.slideOffset) || 0;
        if (msg.info) current.info = msg.info;
        emit('state');
        if (msg.info) emit('info');
    }

    window.addEventListener('message', (e) => {
        const msg = e.data;
        if (!msg || typeof msg !== 'object') return;
        if (msg.type === 'd8tv:state') {
            applyState(msg);
        } else if (msg.type === 'd8tv:info' && msg.info) {
            current.info = msg.info;
            emit('info');
        }
    });

    window.D8Channel = {
        // Seconds since the channel was switched on (same for every viewer).
        elapsed() {
            return current.baseTime === null ? 0 : Math.max(0, nowSeconds() - current.baseTime);
        },
        get state() {
            return current;
        },
        onState(fn) {
            listeners.state.push(fn);
            if (current.channel) fn(current);
        },
        onInfo(fn) {
            listeners.info.push(fn);
            if (current.info) fn(current);
        },
        pad2(n) {
            return String(n).padStart(2, '0');
        },
        // Demo data for opening a page outside the game with ?preview.
        preview(channel) {
            if (!/[?&]preview\b/.test(window.location.search)) return;
            setTimeout(() => {
                window.postMessage({
                    type: 'd8tv:state',
                    channel,
                    elapsed: 5,
                    slideOffset: 0,
                    info: { name: 'Preview Server', players: 7, maxPlayers: 16, day: 12, hour: 21, minute: 40 },
                }, '*');
            }, 50);
        },
    };
})();
