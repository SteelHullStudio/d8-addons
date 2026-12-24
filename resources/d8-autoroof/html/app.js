// d8-autoroof menu: built once when it opens, then only the summary changes when a preview comes.
(function () {
  var RES = (window.GetParentResourceName && window.GetParentResourceName()) || 'd8-autoroof';
  var panel = document.getElementById('panel'), form = document.getElementById('form'), sum = document.getElementById('sum');
  var T = {}, choice = {};

  function post(action, data) {
    fetch('https://' + RES + '/' + action, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data || {}) }).catch(function () {});
  }
  function esc(s) { return String(s == null ? '' : s).replace(/[&<>"]/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]; }); }
  function t(k, d) { return T[k] || d || k; }

  function select(key, label, options) {
    var h = '<div class="row"><label>' + esc(label) + '</label><select data-k="' + key + '">';
    options.forEach(function (o) { h += '<option value="' + esc(o.id) + '"' + (String(choice[key]) === String(o.id) ? ' selected' : '') + '>' + esc(o.label) + '</option>'; });
    return h + '</select></div>';
  }
  function box(key, label) {
    return '<div class="row"><label>' + esc(label) + '</label><input type="checkbox" data-k="' + key + '"' + (choice[key] !== false ? ' checked' : '') + '></div>';
  }

  function build(menu) {
    T = menu.texts || {};
    document.getElementById('title').textContent = t('Title', 'Roof');
    document.getElementById('build').textContent = t('Build', 'Build');
    document.getElementById('undo').textContent = t('Undo', 'Undo');
    var h = select('kind', t('Kind'), menu.kinds) + select('pitch', t('Pitch'), menu.pitches);
    h += '<div class="row"><label>' + esc(t('Overhang')) + '</label><input type="number" min="0" max="' + (menu.maxOverhang || 3) + '" data-k="overhang" value="' + (choice.overhang || 0) + '"></div>';
    h += select('material', t('Material'), menu.materials) + select('shapes', t('Shapes'), menu.shapes);
    h += select('ridge', t('Ridge'), [{ id: 'auto', label: t('Auto') }, { id: 'x', label: t('AlongX') }, { id: 'z', label: t('AlongZ') }]);
    h += select('low', t('Low'), [{ id: 'aimed', label: t('Aimed') }, { id: 'n', label: t('North') }, { id: 'e', label: t('East') }, { id: 's', label: t('South') }, { id: 'w', label: t('West') }]);
    h += box('fillEnds', t('FillEnds')) + box('underlay', t('Underlay'));
    h += '<div class="row"><label>' + esc(t('Courtyards')) + '</label><input type="checkbox" data-k="courtyards"' + (choice.courtyards !== 'roof' ? ' checked' : '') + '></div>';
    form.innerHTML = h;
  }

  form.addEventListener('change', function (e) {
    var el = e.target, k = el.getAttribute('data-k'); if (!k) return;
    var v = el.type === 'checkbox' ? el.checked : el.value;
    if (k === 'overhang') v = Math.max(0, parseInt(v, 10) || 0);
    if (k === 'courtyards') v = el.checked ? 'auto' : 'roof';
    choice[k] = v;
    var d = {}; d[k] = v; post('change', d);
    sum.innerHTML = '<small>…</small>';
  });

  function show(s) {
    if (!s || !s.ok) { sum.innerHTML = '<span class="bad">' + esc(s && s.reason || '') + '</span>'; document.getElementById('build').disabled = true; return; }
    var h = '<div>' + esc(t('Blocks')) + ': <b>' + s.count + '</b>' + (s.total > s.count ? ' <small>(' + (s.total - s.count) + ' ' + esc(t('Skipped')) + ')</small>' : '') + '</div>';
    var lacking = false;
    if (s.costs && s.costs.length && !s.creative) {
      h += '<div>' + esc(t('Cost')) + ':</div>';
      s.costs.forEach(function (c) {
        var lack = c.lack || 0; if (lack > 0) lacking = true;
        h += '<div>&nbsp; ' + c.count + ' ' + esc(c.label || c.item) + (c.have != null ? ' <small>(' + esc(t('Have')) + ' ' + c.have + ')</small>' : '') + (lack > 0 ? ' <span class="lack">' + esc(t('Lack')) + ' ' + lack + '</span>' : '') + '</div>';
      });
    }
    if (s.skipped && s.skipped.length) h += '<div><small>' + s.skipped.map(function (x) { return x.count + ' ' + esc(x.reason); }).join(', ') + '</small></div>';
    if (s.warning) h += '<div class="warn">' + esc(s.warning) + '</div>';
    sum.innerHTML = h;
    document.getElementById('build').disabled = s.count === 0 || lacking;
  }

  document.getElementById('build').onclick = function () { post('build'); };
  document.getElementById('undo').onclick = function () { post('undo'); };
  document.getElementById('x').onclick = function () { post('close'); };
  document.addEventListener('keydown', function (e) { if (e.key === 'Escape') post('close'); });

  window.addEventListener('message', function (e) {
    var m = e.data || {};
    if (m.type === 'open') { choice = m.choice || {}; build(m.menu || {}); sum.innerHTML = '<small>…</small>'; panel.classList.remove('hidden'); }
    else if (m.type === 'close') panel.classList.add('hidden');
    else if (m.type === 'preview') show(m.data);
  });
})();
