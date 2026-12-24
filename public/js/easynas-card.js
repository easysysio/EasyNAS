// The status box on a network card's page (network_status.html.ep): asks for
// the card's counters every 3 seconds, and draws the speeds between them.
(function () {
  function id(n) { return document.getElementById(n); }
  var box = id('card-status'), SAY = JSON.parse(box.getAttribute('data-say'));
  function say(key) {
    var args = [].slice.call(arguments, 1);
    return (SAY[key] || '').replace(/%[sd]/g, function (m) { return args.length ? args.shift() : m; });
  }
  var G = window.easynasGraph(say), hist = [], last = null, waiting = false;
  function size(n) { return G.amount(n, 1024, ['B', 'KB', 'MB', 'GB', 'TB', 'PB']); }
  function show(d) {
    id('card-dot').className = 'fa fa-circle ' + (d.connected ? 'card-up' : 'card-down');
    id('card-connected').textContent = say(d.connected ? 'connected' : 'not_connected');
    id('card-speed').textContent = d.connected && d.speed ? G.link(d.speed) + (d.duplex ? ', ' + say(d.duplex) : '') : '';
    id('card-mac').textContent = d.mac;
    id('card-received').textContent = size(d.rx);
    id('card-sent').textContent = size(d.tx);
    id('card-errors').textContent = d.errors ? d.errors : say('none');
    if (last && d.time > last.time) {
      var dt = d.time - last.time;
      G.keep(hist, [Math.max(0, (d.rx - last.rx) / dt), Math.max(0, (d.tx - last.tx) / dt), d.time]);
      id('card-now').textContent = '';
      id('card-now').appendChild(G.arrows(hist[hist.length - 1]));
      id('card-graph').textContent = '';
      id('card-graph').appendChild(G.boxed(hist, say('net_graph'), function (s) { return s ? G.rate(s) : '0'; }));
    }
    last = d;
  }
  function ask() {
    // Nobody sees it: wait until the page is in front again.
    if (document.hidden) { waiting = true; return; }
    var first = !last;
    fetch('/network?action=stats&interface=' + encodeURIComponent(box.getAttribute('data-interface')), { credentials: 'same-origin' })
      .then(function (r) { if (!r.ok || r.redirected) throw new Error(r.status); return r.json(); })
      .then(show).catch(function () {}).finally(function () { setTimeout(ask, first && last ? 1000 : 3000); });
  }
  document.addEventListener('visibilitychange', function () { if (!document.hidden && waiting) { waiting = false; ask(); } });
  ask();
})();
