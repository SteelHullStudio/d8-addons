// d8-concrete NUI tooltip controller.
(() => {
    const cardEl = document.getElementById('cure-card');
    const nameEl = document.getElementById('cure-name');
    const stageEl = document.getElementById('cure-stage');
    const barEl = document.getElementById('cure-bar');
    const pctEl = document.getElementById('cure-pct');
    const timeEl = document.getElementById('cure-time');
    const noteEl = document.getElementById('cure-note');

    function render(msg) {
        const pct = Math.max(0, Math.min(100, Math.round(Number(msg.percent) || 0)));
        nameEl.textContent = msg.label || 'Concrete';
        stageEl.textContent = msg.stage || 'Curing';
        barEl.style.width = pct + '%';
        barEl.classList.toggle('rain', Boolean(msg.raining));
        pctEl.textContent = pct + '%';
        timeEl.textContent = msg.remaining ? 'Cured in ' + msg.remaining : '--';

        const notes = [];
        if (msg.raining) notes.push('Slowed by rain');
        if (msg.finished) notes.push('Finished');
        else if (msg.canFinish && msg.finishCommand) notes.push('/' + msg.finishCommand + ' with a finishing tool');
        noteEl.textContent = notes.join(' · ');
        noteEl.classList.toggle('hidden', notes.length === 0);
        noteEl.classList.toggle('rain', Boolean(msg.raining));

        cardEl.classList.remove('hidden');
    }

    window.addEventListener('message', (e) => {
        const msg = e.data;
        if (!msg || typeof msg !== 'object') return;
        if (msg.type === 'hideCure') {
            cardEl.classList.add('hidden');
        } else if (msg.type === 'showCure') {
            render(msg);
        }
    });
})();
