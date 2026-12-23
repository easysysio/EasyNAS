// The graphs of the last 2 minutes, and how speeds are written: for Home's
// widgets (easynas-home.js) and a network card's page (easynas-card.js).
// say(key, ...) gives the page's own texts: net_in, net_out, net_ago, net_now.
window.easynasGraph = function (say) {
  var SECS = 120;
  function el(tag, cls, text) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined && text !== null) e.textContent = text;
    return e;
  }
  function amount(n, step, units) {
    var i = 0;
    while (n >= step && i < units.length - 1) { n /= step; i++; }
    return (i && n < 10 ? n.toFixed(1).replace(/\.0$/, '') : Math.round(n)) + ' ' + units[i];
  }
  function rate(bytes) { return amount(bytes, 1024, ['B/s', 'KB/s', 'MB/s', 'GB/s']); }
  function link(mbit) { return amount(mbit, 1000, ['Mbit/s', 'Gbit/s']); }
  // The top of the graph: the first of 10, 20, 50, 100, 200, 500 KB/s, 1 MB/s,
  // ... that the highest speed fits under.
  function top(max) {
    var steps = [1, 2, 5, 10, 20, 50, 100, 200, 500], unit = 1024, i = 3;
    while (steps[i] * unit < max) { if (++i === steps.length) { i = 0; unit *= 1024; } }
    return steps[i] * unit;
  }
  var SVG = 'http://www.w3.org/2000/svg';
  // (max: the top, for one line of percents; else speeds, in and out)
  function graph(h, t, height, grid, label, max) {
    var svg = document.createElementNS(SVG, 'svg'), most = max || top(Math.max.apply(null, h.map(function (v) { return Math.max(v[0], v[1]); }).concat(0)));
    svg.setAttribute('viewBox', '0 0 200 ' + height);
    svg.setAttribute('preserveAspectRatio', 'none');
    svg.setAttribute('role', 'img');
    svg.setAttribute('aria-label', label);
    function add(tag, attrs) {
      var e = document.createElementNS(SVG, tag);
      attrs.fill = 'none'; attrs['vector-effect'] = 'non-scaling-stroke';
      Object.keys(attrs).forEach(function (k) { e.setAttribute(k, attrs[k]); });
      svg.appendChild(e);
    }
    if (grid) add('path', { d: 'M0 1H200M0 25H200M0 49H200M0 0V50M50 0V50M100 0V50M150 0V50M200 0V50', stroke: '#999', 'stroke-opacity': '0.35' });
    (max ? [0] : [1, 0]).forEach(function (k) {
      add('polyline', { 'class': k ? 'net-out-line' : 'net-in-line', 'stroke-width': '2', 'stroke-linejoin': 'round',
        points: h.map(function (v) { return (200 * (1 - (t - v[2]) / SECS)).toFixed(1) + ',' + (height - 1 - (height - 2) * v[k] / most).toFixed(1); }).join(' ') });
    });
    return { svg: svg, most: most };
  }
  // A small one, and one with the values up the side and the minutes below.
  function small(h, label, max) {
    var g = graph(h, h[h.length - 1][2], 40, false, label, max);
    g.svg.setAttribute('class', 'net-line');
    return g.svg;
  }
  function boxed(h, label, text, max) {
    var one = el('div', 'net-one'), box = el('div', 'net-graph'), side = el('div', 'net-speeds'), axis = el('div', 'net-axis');
    var g = graph(h, h[h.length - 1][2], 50, true, label, max);
    [text(g.most), text(g.most / 2), text(0)].forEach(function (s) { side.appendChild(el('span', '', s)); });
    [say('net_ago', 2), say('net_ago', 1), say('net_now')].forEach(function (s) { axis.appendChild(el('span', '', s)); });
    box.appendChild(side); box.appendChild(g.svg);
    one.appendChild(box); one.appendChild(axis);
    return one;
  }
  // One more value: [in or percent, out, time]; none older than the graph.
  function keep(h, v) {
    h.push(v);
    while (h.length > 1 && v[2] - h[1][2] >= SECS) h.shift();
  }
  function arrows(v) {
    var p = el('span');
    [['fa-arrow-down', 'net-in', say('net_in', rate(v[0]))], ['fa-arrow-up', 'net-out', say('net_out', rate(v[1]))]].forEach(function (a, i) {
      if (i) p.appendChild(document.createTextNode('\u2003'));
      p.appendChild(el('i', 'fa ' + a[0] + ' ' + a[1]));
      p.appendChild(document.createTextNode(' ' + a[2]));
    });
    return p;
  }
  return { amount: amount, rate: rate, link: link, small: small, boxed: boxed, keep: keep, arrows: arrows };
};
