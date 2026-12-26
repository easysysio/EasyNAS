// The search at the top of every page: finds the pages and apps by their name
// or by the extra words they carry (data-words), while typing. The arrows
// choose, Enter opens, Escape closes; Ctrl+K (or Cmd+K) goes to it.
(function () {
  document.addEventListener('DOMContentLoaded', function () {
    var box = document.getElementById('find'), text = document.getElementById('find-text'),
        list = document.getElementById('find-list'), none = document.getElementById('find-none');
    if (!box || !text || !list) return;
    var all = [].slice.call(list.querySelectorAll('[role=option]')), shown = [], at = -1;

    function mark(n) {
      at = n;
      shown.forEach(function (o, i) { o.setAttribute('aria-selected', i === at ? 'true' : 'false'); });
      if (at >= 0) { text.setAttribute('aria-activedescendant', shown[at].id); shown[at].scrollIntoView({ block: 'nearest' }); }
      else text.removeAttribute('aria-activedescendant');
    }
    function close() { list.hidden = true; text.setAttribute('aria-expanded', 'false'); mark(-1); }
    function find() {
      var words = text.value.toLowerCase().split(/\s+/).filter(Boolean);
      if (!words.length) { close(); return; }
      // Every word typed has to begin a word of the page; names come first.
      shown = all.map(function (o) {
        var name = o.textContent.toLowerCase().trim(), has = ' ' + o.getAttribute('data-words').toLowerCase();
        var ok = words.every(function (w) { return has.indexOf(' ' + w) >= 0; });
        return { o: o, rank: !ok ? -1 : name.indexOf(words[0]) === 0 ? 0 : (' ' + name).indexOf(' ' + words[0]) >= 0 ? 1 : 2 };
      }).filter(function (r) { r.o.hidden = r.rank < 0; return r.rank >= 0; })
        .sort(function (a, b) { return a.rank - b.rank; })
        .map(function (r) { list.insertBefore(r.o, none); return r.o; });
      none.hidden = shown.length > 0;
      list.hidden = false;
      text.setAttribute('aria-expanded', 'true');
      mark(shown.length ? 0 : -1);
    }

    text.addEventListener('input', find);
    text.addEventListener('focus', find);
    text.addEventListener('keydown', function (e) {
      if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
        if (list.hidden) find();
        if (!shown.length) return;
        e.preventDefault();
        mark((at + (e.key === 'ArrowDown' ? 1 : -1) + shown.length) % shown.length);
      }
      else if (e.key === 'Enter' && at >= 0 && !list.hidden) { e.preventDefault(); shown[at].querySelector('a').click(); }
      else if (e.key === 'Escape') { text.value = ''; close(); }
    });
    document.addEventListener('click', function (e) { if (!box.contains(e.target)) close(); });
    box.addEventListener('focusout', function (e) { if (e.relatedTarget && !box.contains(e.relatedTarget)) close(); });
    document.addEventListener('keydown', function (e) {
      if ((e.ctrlKey || e.metaKey) && !e.shiftKey && !e.altKey && e.key.toLowerCase() === 'k') { e.preventDefault(); text.focus(); text.select(); }
    });
  });
})();

// The menu at the bottom: a click on a group shows what is in it, another
// click, one elsewhere or Escape hides it again.
(function () {
  document.addEventListener('DOMContentLoaded', function () {
    var dock = document.getElementById('dock');
    if (!dock) return;
    var groups = [].slice.call(dock.querySelectorAll('button[aria-controls]'));
    function show(b, on) {
      b.setAttribute('aria-expanded', on ? 'true' : 'false');
      document.getElementById(b.getAttribute('aria-controls')).hidden = !on;
    }
    function open() { return groups.filter(function (b) { return b.getAttribute('aria-expanded') === 'true'; })[0]; }
    function only(b) { groups.forEach(function (g) { show(g, g === b); }); }
    groups.forEach(function (b) { b.addEventListener('click', function () { only(open() === b ? null : b); }); });
    document.addEventListener('click', function (e) { if (!dock.contains(e.target)) only(null); });
    dock.addEventListener('focusout', function (e) { if (e.relatedTarget && !dock.contains(e.relatedTarget)) only(null); });
    document.addEventListener('keydown', function (e) {
      var b = open();
      if (e.key === 'Escape' && b) { only(null); b.focus(); }
    });
    // Back in the browser shows the page as it was left: with nothing open.
    window.addEventListener('pageshow', function () { only(null); });
  });
})();

// The bell looks again by itself, on every page, so an alert shows without
// opening another one: soon after the page is there (what a page just did may
// be told a moment later), then every half a minute while it is looked at. Not
// while its list is open: it would change under the pointer.
(function () {
  document.addEventListener('DOMContentLoaded', function () {
    var bell = document.getElementById('bell'), timer;
    if (!bell || !window.fetch) return;
    function put(fresh) {
      var link = bell.querySelector('a'), old = document.getElementById('bell-count'), count = fresh.getElementById('bell-count');
      if (old) old.remove();
      if (count) link.appendChild(document.importNode(count, true));
      document.getElementById('bell-list').replaceWith(document.importNode(fresh.getElementById('bell-list'), true));
    }
    function look() {
      clearTimeout(timer);
      if (document.hidden) return;                     // (visibilitychange looks again)
      fetch('/notifications?back=' + encodeURIComponent(location.pathname), { cache: 'no-store', credentials: 'same-origin' })
        .then(function (r) { return r.ok ? r.text() : ''; })
        .then(function (html) {
          var fresh = new DOMParser().parseFromString(html, 'text/html');
          // (Signed out meanwhile: that is the sign-in page.)
          if (fresh.getElementById('bell-list') && !bell.classList.contains('open')) put(fresh);
        })
        .catch(function () {})
        .finally(function () { clearTimeout(timer); timer = setTimeout(look, 30000); });
    }
    timer = setTimeout(look, 5000);
    document.addEventListener('visibilitychange', function () { if (!document.hidden) look(); });
  });
})();
