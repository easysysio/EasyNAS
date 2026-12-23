// Home (templates/easynas/dashboard.html.ep): fills the line on top and the
// widgets, each asked for by itself and again every so often, and "Edit Home".
// Whatever comes from the NAS is put in as text, never as HTML.
(function () {
  function id(n) { return document.getElementById(n); }
  function all(q, in_) { return [].slice.call((in_ || document).querySelectorAll(q)); }
  function el(tag, cls, text) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined && text !== null) e.textContent = text;
    return e;
  }
  var SAY = JSON.parse(id('home-say').textContent), page = id('page');
  function say(key) {
    var args = [].slice.call(arguments, 1), t = SAY[key] || '';
    return t.replace(/%[sd]/g, function (m) { return args.length ? args.shift() : m; });
  }
  function widget(name) { return id('widget-' + name); }
  function shown(name) { var w = widget(name); return w && !w.hidden; }
  function wide(w) { return w.getAttribute('data-size') === 'wide'; }

  // ---- a widget
  function bar(percent, level) {
    var b = el('div', 'bar' + (level ? ' is-' + level : '')), f = el('div');
    f.style.width = Math.max(0, Math.min(100, percent)) + '%';
    b.setAttribute('role', 'img'); b.setAttribute('aria-label', percent + '%');
    b.appendChild(f);
    return b;
  }
  function number(v) { return typeof v === 'number' || (typeof v === 'string' && v !== '' && !isNaN(v)); }
  var DATA = {};                                    // what each was last given
  function draw(name, d) {
    var w = widget(name);
    if (!w || !d) return;
    DATA[name] = d;
    w.setAttribute('data-level', d.level || '');
    w.querySelector('.widget-big').textContent = d.big || '';
    w.querySelector('.widget-sub').textContent = d.sub || '';
    var more = w.querySelector('.widget-more'), rows = wide(w) && d.rows ? d.rows : [];
    more.textContent = '';
    if (d.hist && d.hist.length) more.appendChild(wide(w) ? percents(d) : small(d.hist, d.graph, 100));
    if (rows.length) rows.slice(0, 8).forEach(function (r) {
      var row = el('div', 'widget-row'), line = el('div');
      line.appendChild(el('span', '', r.name));
      line.appendChild(el('span', r.level ? 'is-' + r.level : '', r.text));
      row.appendChild(line);
      if (number(r.percent)) row.appendChild(bar(+r.percent, r.level));
      more.appendChild(row);
    });
    else if (number(d.percent) && !d.hist) more.appendChild(bar(+d.percent, d.level));
  }

  // ---- the line on top
  var ICON = { ok: 'fa-check', info: 'fa-wand-magic-sparkles', warn: 'fa-triangle-exclamation', bad: 'fa-circle-exclamation' };
  function state(s) {
    var box = id('home-state'), see = id('home-see'), list = id('home-problems'), was = box.getAttribute('data-was'), is = JSON.stringify(s);
    if (was === is) return;                         // (read out again only when it changed)
    box.setAttribute('data-was', is);
    box.setAttribute('data-level', s.level);
    box.querySelector('.home-mark i').className = 'fa ' + (ICON[s.level] || 'fa-ellipsis');
    id('home-title').textContent = s.title;
    id('home-text').textContent = s.text || '';
    see.hidden = !s.url;
    if (s.url) { see.href = s.url; see.textContent = s.see || ''; }
    list.textContent = '';
    list.hidden = !(s.problems && s.problems.length);
    (s.problems || []).forEach(function (p) {
      var li = el('li'), words = el('div'), a = el('a', 'btn btn-default', say('see'));
      li.appendChild(el('i', 'fa ' + ICON[p.level] + ' is-' + p.level));
      words.appendChild(el('strong', '', p.title));
      if (p.text) words.appendChild(el('small', '', p.text));
      li.appendChild(words);
      a.href = p.url;
      a.setAttribute('aria-label', say('see') + ': ' + p.title);
      li.appendChild(a);
      list.appendChild(li);
    });
  }

  // ---- asking
  function ask(url) {
    return fetch(url, { headers: { Accept: 'application/json' } }).then(function (r) {
      // Signed out: the answer is the sign-in page.
      if (r.redirected) { location.reload(); return new Promise(function () {}); }
      if (!r.ok) throw new Error(r.status);
      return r.json();
    });
  }
  // One part, now and every "secs" while it is shown and someone looks. What
  // came due while nobody did is asked for as soon as someone does.
  var AGAIN = {}, due = [];
  document.addEventListener('visibilitychange', function () {
    if (!document.hidden) due.splice(0).forEach(function (go) { go(); });
  });
  function part(name, secs, needed) {
    var timer, asked = false;
    function next(s) { clearTimeout(timer); timer = setTimeout(go, s * 1000); }
    function go() {
      if (document.hidden && asked) { due.push(go); return; }
      if (!needed()) { next(secs); return; }
      asked = true;
      ask('/?action=status&part=' + encodeURIComponent(name)).then(function (d) {
        if (d.state) state(d.state);
        Object.keys(d.widgets || {}).forEach(function (n) { draw(n, d.widgets[n]); });
        next(secs);
      }).catch(function () {
        if (name === 'health') state({ level: 'warn', title: say('no_answer'), text: say('no_answer_text') });
        else if (!DATA[name]) draw(name, { big: say('part_failed') });
        next(Math.min(secs, 10));
      });
    }
    AGAIN[name] = go;
    go();
  }

  // ---- the processor, the memory and the network: every 3 seconds
  // Speeds come from the change in each connection's byte counters since the
  // last time; those of the last 2 minutes are drawn as a graph, each at the
  // time it was measured (an answer can be late: a slow NAS, a page in the
  // back).
  var NET = { last: null, hist: {}, now: {} }, NET_SECS = 120;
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
        points: h.map(function (v) { return (200 * (1 - (t - v[2]) / NET_SECS)).toFixed(1) + ',' + (height - 1 - (height - 2) * v[k] / most).toFixed(1); }).join(' ') });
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
  function percents(d) { return boxed(d.hist, d.graph, function (n) { return n + '%'; }, 100); }
  // One more value: [in or percent, out, time]; none older than the graph.
  function keep(h, v) {
    h.push(v);
    while (h.length > 1 && v[2] - h[1][2] >= NET_SECS) h.shift();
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
  function measure(cur, t) {
    var last = NET.last, all_ = [0, 0];
    NET.last = { net: cur, time: t };
    if (!last || !(t > last.time)) return;
    NET.now = {};
    Object.keys(cur).sort().forEach(function (n) {
      var p = last.net[n], c = cur[n], dt = t - last.time;
      var v = p ? [Math.max(0, (c.rx - p.rx) / dt), Math.max(0, (c.tx - p.tx) / dt), t] : [0, 0, t];
      NET.now[n] = c.speed;
      all_[0] += v[0]; all_[1] += v[1];
      keep(NET.hist[n] = NET.hist[n] || [], v);
    });
    Object.keys(NET.hist).forEach(function (n) { if (n !== '' && !(n in cur)) delete NET.hist[n]; });
    keep(NET.hist[''] = NET.hist[''] || [], [all_[0], all_[1], t]);   // all of them together
    network();
  }
  function network() {
    var w = widget('network'), h = NET.hist[''], names = Object.keys(NET.now);
    if (!w || w.hidden || !h) return;
    var v = h[h.length - 1], more = w.querySelector('.widget-more');
    w.querySelector('.widget-big').textContent = names.length ? say('net_in', rate(v[0])) : say('net_none');
    w.querySelector('.widget-sub').textContent = names.length ? say('net_out', rate(v[1])) : '';
    more.textContent = '';
    if (!names.length) return;
    if (!wide(w)) { more.appendChild(small(h, say('net_graph'))); return; }
    names.forEach(function (n) {
      var hn = NET.hist[n], line = el('div'), one = boxed(hn, say('net_graph'), function (s) { return s ? rate(s) : '0'; });
      line.appendChild(el('strong', '', n));
      line.appendChild(document.createTextNode((NET.now[n] ? ' (' + link(NET.now[n]) + ')' : '') + '\u2003'));
      line.appendChild(arrows(hn[hn.length - 1]));
      one.insertBefore(line, one.firstChild);
      more.appendChild(one);
    });
  }
  function unit(s) { return String(s).replace(/\s*([KMGTP])$/, ' $1B'); }
  var CPU = [], MEMORY = [];
  function system(c, m, t) {
    var hot = function (n) { return n > 90 ? 'warn' : ''; };
    var rows = [{ name: say('cpu') + ': ' + c.model, text: c.usage + '%', percent: c.usage, level: hot(c.usage) },
                { name: say('memory'), text: unit(m.used) + ' / ' + unit(m.total), percent: m.percentage, level: hot(m.percentage) }];
    if (m.has_swap) rows.push({ name: say('swap'), text: unit(m.swap_used) + ' / ' + unit(m.swap_total), percent: m.swap_percentage });
    if (c.load1) rows.push({ name: say('load'), text: [c.load1, c.load5, c.load15].join('  ') });
    draw('system', { big: say('busy', c.usage), sub: say('memory_used', unit(m.used), unit(m.total)), percent: m.percentage,
                     level: hot(Math.max(c.usage, m.percentage)), rows: rows });
    // The same in two widgets, each with its last 2 minutes.
    keep(CPU, [+c.usage || 0, 0, t]); keep(MEMORY, [+m.percentage || 0, 0, t]);
    draw('cpu', { big: say('busy', c.usage), sub: say('cores', c.cores, c.load1 || '-'), level: hot(c.usage), hist: CPU, graph: say('cpu_graph'),
                  rows: [{ name: c.model, text: '' }].concat(rows.slice(m.has_swap ? 3 : 2)) });
    draw('memory', { big: say('memory_big', unit(m.used)), sub: say('memory_free', unit(m.available), unit(m.total)), level: hot(m.percentage), hist: MEMORY, graph: say('memory_graph'),
                     rows: rows.slice(1, m.has_swap ? 3 : 2) });
  }
  (function stats() {
    var first = !NET.last;
    if (document.hidden && !first) { due.push(stats); return; }
    if (!['network', 'cpu', 'memory', 'system'].some(shown)) { setTimeout(stats, 3000); return; }
    ask('/?action=stats').then(function (d) { system(d.cpu, d.memory, d.time); measure(d.net, d.time); })
      .catch(function () {}).then(function () { setTimeout(stats, first && NET.last ? 1000 : 3000); });
  })();
  if (widget('network')) widget('network').querySelector('.widget-sub').textContent = say('net_waiting');

  part('health', 60, function () { return true; });
  part('people', 15, function () { return shown('people'); });
  part('messages', 30, function () { return shown('messages'); });
  all('.widget[data-addon]').forEach(function (w) {
    var n = w.getAttribute('data-name');
    // (The folders change slowly, and asking takes a few steps.)
    part(n, n === 'folders' ? 60 : 15, function () { return shown(n); });
  });

  // The Messages widget opens the bell.
  document.addEventListener('click', function (e) {
    var a = e.target.closest ? e.target.closest('.widget h2 a[href="#bell"]') : null, b = document.querySelector('#bell > a');
    if (!a) return;
    e.preventDefault(); e.stopPropagation();
    if (b) { window.scrollTo(0, 0); setTimeout(function () { b.click(); b.focus(); }, 0); }
  });

  // ---- "Edit Home"
  var editing = false, edit = id('home-edit'), tools = id('home-tools'), note = id('home-note');
  var KIND = {
    widget: { box: id('widgets'), items: '.widget', tray: id('add-widgets') },
    app:    { box: id('home-apps'), items: '.app[data-name]', tray: id('add-apps') }
  };
  function visible(k) { return all(KIND[k].items, KIND[k].box).filter(function (x) { return !x.hidden; }); }
  function names(k, hidden) {
    return all(KIND[k].items, KIND[k].box).filter(function (x) { return x.hidden === hidden; }).map(function (x) { return x.getAttribute('data-name'); });
  }
  // Saved one after the other, so the last change is the one that stays.
  var saving = Promise.resolve();
  function post(fields) {
    saving = saving.then(function () {
      return fetch('/home', { method: 'POST', headers: { Accept: 'application/json' }, body: new URLSearchParams(fields) });
    }).then(function (r) {
      if (r.redirected) { location.reload(); return false; }
      return r.ok ? r.json().then(function (d) { return !!d.ok; }) : false;
    }).catch(function () { return false; }).then(function (ok) { note.textContent = ok ? '' : say('not_saved'); return ok; });
    return saving;
  }
  function save() {
    post({ layout: JSON.stringify({
      widgets: visible('widget').map(function (w) { return [w.getAttribute('data-name'), w.getAttribute('data-size')]; }),
      hidden: names('widget', true), favourites: names('app', false) }) });
  }
  function button(icon, label, does) {
    var b = el('button');
    b.type = 'button'; b.title = label; b.setAttribute('aria-label', label);
    b.appendChild(el('i', 'fa ' + icon));
    b.addEventListener('click', does);
    return b;
  }
  function move(k, x, by) {
    var v = visible(k), to = v[v.indexOf(x) + by];
    if (!to) return;
    KIND[k].box.insertBefore(x, by < 0 ? to : to.nextSibling);
    save();
  }
  function buttons(k, x) {
    var old = x.querySelector('.edit-buttons'), b = el('div', 'edit-buttons'), title = x.getAttribute('data-title');
    if (old) old.remove();
    x.draggable = editing;
    if (!editing) return;
    [['fa-arrow-left', 'before', -1], ['fa-arrow-right', 'after', 1]].forEach(function (m) {
      var one = button(m[0], say(m[1], title), function () { move(k, x, m[2]); one.focus(); });
      b.appendChild(one);
    });
    if (k === 'widget') b.appendChild(button(wide(x) ? 'fa-compress' : 'fa-expand', say(wide(x) ? 'small' : 'wide', title), function () {
      x.setAttribute('data-size', wide(x) ? 'small' : 'wide');
      if (x.getAttribute('data-name') === 'network') network(); else draw(x.getAttribute('data-name'), DATA[x.getAttribute('data-name')]);
      buttons(k, x);
      x.querySelectorAll('.edit-buttons button')[2].focus();
      save();
    }));
    b.appendChild(button('fa-xmark', say('hide', title), function () {
      x.hidden = true; tray(k); save();
      var t = KIND[k].tray.querySelector('button');
      if (t) t.focus();
    }));
    x.appendChild(b);
  }
  function tray(k) {
    var t = KIND[k].tray, out = all(KIND[k].items, KIND[k].box).filter(function (x) { return x.hidden; });
    var full = k === 'app' && visible('app').length >= SAY.max_apps;
    t.textContent = '';
    if (k === 'app') KIND.app.box.hidden = !visible('app').length;   // no favourites: no line
    if (!out.length) { t.appendChild(el('span', 'text-muted', say('all_there'))); return; }
    out.forEach(function (x) {
      var b = el('button', '', '+ ' + x.getAttribute('data-title'));
      b.type = 'button'; b.disabled = full;
      b.addEventListener('click', function () {
        var v = visible(k), last = v[v.length - 1];
        KIND[k].box.insertBefore(x, last ? last.nextSibling : KIND[k].box.firstChild);
        x.hidden = false;
        buttons(k, x); tray(k); save();
        var name = x.getAttribute('data-name');
        if (k === 'widget') { if (name === 'network') network(); else if (AGAIN[name] && !DATA[name]) AGAIN[name](); }
        x.querySelector('.edit-buttons button').focus();
      });
      t.appendChild(b);
    });
    if (full) t.appendChild(el('span', 'text-muted', say('apps_full')));
  }
  function mode(on) {
    editing = on;
    page.classList.toggle('home-editing', on);
    tools.hidden = !on;
    edit.setAttribute('aria-pressed', on ? 'true' : 'false');
    ['widget', 'app'].forEach(function (k) { all(KIND[k].items, KIND[k].box).forEach(function (x) { buttons(k, x); }); tray(k); });
  }
  edit.addEventListener('click', function () { mode(!editing); });
  id('home-done').addEventListener('click', function () { mode(false); edit.focus(); });
  id('home-reset').addEventListener('click', function () {
    if (confirm(say('reset_ask'))) post({ reset: 1 }).then(function (ok) { if (ok) location.reload(); });
  });

  // Dragging: what is dragged moves in front of or behind what it is over.
  var dragged = null, kind = null, moved = false;
  ['widget', 'app'].forEach(function (k) {
    KIND[k].box.addEventListener('dragstart', function (e) {
      var x = editing && e.target.closest ? e.target.closest(KIND[k].items) : null;
      if (!x) return;
      dragged = x; kind = k; moved = false;
      e.dataTransfer.effectAllowed = 'move';
      e.dataTransfer.setData('text/plain', x.getAttribute('data-title'));
      setTimeout(function () { x.classList.add('dragged'); }, 0);
    });
    KIND[k].box.addEventListener('dragover', function (e) {
      if (!dragged || kind !== k) return;
      e.preventDefault();
      var over = e.target.closest(KIND[k].items);
      if (!over || over === dragged) return;
      var v = visible(k), r = over.getBoundingClientRect(), forward = v.indexOf(dragged) < v.indexOf(over);
      // Only past its middle, or two of different sizes would keep swapping.
      if (forward ? e.clientX < r.left + r.width / 2 && e.clientY < r.bottom - 10 : e.clientX > r.left + r.width / 2 && e.clientY > r.top + 10) return;
      KIND[k].box.insertBefore(dragged, forward ? over.nextSibling : over);
      moved = true;
    });
    KIND[k].box.addEventListener('drop', function (e) { if (dragged) e.preventDefault(); });
    KIND[k].box.addEventListener('dragend', function () {
      if (!dragged) return;
      dragged.classList.remove('dragged');
      dragged = null;
      if (moved) save();
    });
  });
})();
