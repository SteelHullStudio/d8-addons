// Runs inside a page: what a player on a small screen, or with a controller cursor, cannot use.
// Returns { small, outside, tiny, hover }. Thresholds: text under 12 px, targets under 32 px.
(() => {
    const W = innerWidth, H = innerHeight;
    const out = { small: [], outside: [], tiny: [], hover: [] };
    const name = (el) => {
        let s = el.tagName.toLowerCase();
        if (el.id) s += '#' + el.id;
        else if (el.classList.length) s += '.' + [...el.classList].slice(0, 2).join('.');
        const p = el.parentElement;
        if (p && p !== document.body && !el.id) s = (p.id ? '#' + p.id : p.classList.length ? '.' + p.classList[0] : p.tagName.toLowerCase()) + ' > ' + s;
        return s;
    };
    const shown = (el) => el.checkVisibility({ opacityProperty: true, visibilityProperty: true });
    const text = (el) => [...el.childNodes].filter((n) => n.nodeType === 3).map((n) => n.textContent.trim()).join(' ').trim();
    const isTarget = (el, cs) => {
        if (el.matches('button, a[href], input:not([type=hidden]), select, textarea, [role=button], [onclick], label[for]')) return true;
        if (cs.cursor !== 'pointer') return false;
        const p = el.parentElement;
        return !p || getComputedStyle(p).cursor !== 'pointer';   // the outermost clickable, not its contents
    };
    const seenOut = new Set();
    for (const el of document.querySelectorAll('body *')) {
        if (el.tagName === 'SCRIPT' || el.tagName === 'STYLE') continue;
        if (!shown(el)) continue;
        const r = el.getBoundingClientRect();
        if (r.width < 1 || r.height < 1) continue;
        const cs = getComputedStyle(el);
        let scale = el.offsetHeight > 0 ? r.height / el.offsetHeight : 1;
        if (Math.abs(scale - 1) < 0.06) scale = 1;   // a fractional box against a whole-pixel offsetHeight, not a transform
        const t = text(el);
        if (t) {
            const px = parseFloat(cs.fontSize) * scale;
            if (px < 12) out.small.push({ el: name(el), px: Math.round(px * 10) / 10, text: t.slice(0, 40) });
        }
        const off = r.right > W + 1 || r.bottom > H + 1 || r.left < -1 || r.top < -1;
        if (off && (t || isTarget(el, cs) || el.children.length === 0) && !(el.parentElement && seenOut.has(el.parentElement))) {
            const p = el.closest('[style*="overflow"], .scroll');
            out.outside.push({ el: name(el), rect: [Math.round(r.left), Math.round(r.top), Math.round(r.right), Math.round(r.bottom)], text: t.slice(0, 30) });
        }
        if (off) seenOut.add(el);
        if (isTarget(el, cs) && (r.width < 32 || r.height < 32))
            out.tiny.push({ el: name(el), w: Math.round(r.width), h: Math.round(r.height), text: (t || el.getAttribute('title') || el.getAttribute('aria-label') || el.value || '').toString().slice(0, 30) });
    }
    // Things that only appear under the mouse: a :hover rule that shows something else (a descendant or sibling).
    const showing = /(^|;)\s*(display|visibility|opacity|max-height|height|pointer-events|transform)\s*:/;
    const walk = (rules) => {
        for (const rule of rules) {
            if (rule.cssRules && !rule.selectorText) { walk(rule.cssRules); continue; }
            const sel = rule.selectorText || '';
            if (!sel.includes(':hover')) continue;
            for (const part of sel.split(',')) {
                const after = part.split(':hover')[1] || '';
                if (/[\s>~+]\s*[.#\w\[*]/.test(after) && showing.test(rule.style.cssText)) out.hover.push(part.trim() + ' { ' + rule.style.cssText.slice(0, 80) + ' }');
            }
        }
    };
    for (const sheet of document.styleSheets) { try { walk(sheet.cssRules); } catch (e) { } }
    return out;
})()
