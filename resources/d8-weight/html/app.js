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

    window.addEventListener('message', (e) => {
        const msg = e.data;
        if (!msg || typeof msg !== 'object') return;
        if (msg.type === 'weight') apply(msg);
    });
})();
