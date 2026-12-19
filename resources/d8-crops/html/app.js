// d8-crops NUI tooltip controller.
(() => {
    const cardEl = document.getElementById('crop-card');
    const nameEl = document.getElementById('crop-name');
    const stageEl = document.getElementById('crop-stage');
    const barEl = document.getElementById('crop-bar');
    const pctEl = document.getElementById('crop-pct');
    const timeEl = document.getElementById('crop-time');

    window.addEventListener('message', (e) => {
        const msg = e.data;
        if (!msg || typeof msg !== 'object') return;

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
