// EasyNAS night mode: the moon/sun button (#easynas-theme) switches the
// class "easynas-dark" on <html> (css/easynas-dark.css) and keeps the choice
// in this browser. The page's <head> sets the class before anything is
// drawn, so a page never flashes white.
(function () {
  var root = document.documentElement;
  function dark() { return root.classList.contains('easynas-dark'); }
  function show(b) {
    var i = b.querySelector('i');
    if (i) i.className = 'fa fa-fw ' + (dark() ? 'fa-sun' : 'fa-moon');
    b.title = b.getAttribute(dark() ? 'data-light' : 'data-dark') || '';
    b.setAttribute('aria-pressed', dark() ? 'true' : 'false');
  }
  document.addEventListener('DOMContentLoaded', function () {
    var b = document.getElementById('easynas-theme');
    if (!b) return;
    show(b);
    b.addEventListener('click', function (e) {
      e.preventDefault();
      root.classList.toggle('easynas-dark', !dark());
      try { localStorage.setItem('easynas-theme', dark() ? 'dark' : 'light'); } catch (err) {}
      show(b);
    });
  });
})();
