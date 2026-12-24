// d8-sleep page: the counter of sleepers and the fade to black. It only changes when a message comes.
(function () {
  var fade = document.getElementById('fade');
  var counter = document.getElementById('counter');
  var line = document.getElementById('line');
  var lastText = null, lastShow = null, timer = null;

  function show(on, text) {
    if (text !== undefined && text !== lastText) { line.textContent = text; lastText = text; }
    if (on !== lastShow) { counter.classList.toggle('hidden', !on); lastShow = on; }
  }

  function doFade(outMs, inMs) {
    clearTimeout(timer);
    fade.style.transitionDuration = outMs + 'ms';
    fade.style.opacity = '1';
    // Black a little longer than the server needs to move the clock, then back to the morning.
    timer = setTimeout(function () {
      fade.style.transitionDuration = inMs + 'ms';
      fade.style.opacity = '0';
    }, outMs + 600);
  }

  window.addEventListener('message', function (e) {
    var m = e.data || {};
    if (m.type === 'counter') show(!!m.show, m.text);
    else if (m.type === 'fade') doFade(m.outMs || 1500, m.inMs || 1500);
  });
})();
