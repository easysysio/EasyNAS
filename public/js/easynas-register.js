// About: registering this NAS with the portal. The button gets a code; the user
// confirms it there, and this asks every few seconds how that went.
(function () {
  document.addEventListener('DOMContentLoaded', function () {
    var box = document.getElementById('registration');
    if (!box) return;
    var part = function (name) { return box.querySelector('.reg-' + name); };
    var button = part('open').querySelector('button'), said = part('said'), until = 0;

    function show(name) { ['done', 'open', 'code'].forEach(function (n) { part(n).hidden = n !== name; }); }
    function say(why) { said.textContent = why ? box.getAttribute('data-' + why) || box.getAttribute('data-failed') : ''; }
    // Always answers: {ok: 0, why: ...} when something is wrong.
    function post(what) {
      return fetch('/registration/' + what, { method: 'POST', headers: { Accept: 'application/json' } })
        .then(function (r) {
          if (r.redirected) { location.reload(); return { ok: 0, why: '' }; }        // (signed out meanwhile)
          return r.ok ? r.json() : { ok: 0, why: 'failed' };
        }).catch(function () { return { ok: 0, why: 'failed' }; });
    }
    function check() {
      return post('check').then(function (d) {
        if (d.ok && d.state === 'registered') { say(''); show('done'); return; }
        // The portal not answering for a moment is no reason to give up.
        if ((d.ok && d.state === 'waiting') || (!d.ok && d.why === 'unreachable')) {
          if (Date.now() < until) { setTimeout(check, 4000); return; }
          if (!until) return;
        }
        else if (!d.ok) { show('open'); say(d.why); return; }
        if (until) { show('open'); say('expired'); }
      }).catch(function () { say('failed'); });
    }

    button.addEventListener('click', function () {
      button.disabled = true;
      say('');
      post('start').then(function (d) {
        button.disabled = false;
        if (!d.ok) { say(d.why); return; }
        part('code').querySelector('samp').textContent = d.code;
        part('code').querySelector('a').href = d.url;
        show('code');
        until = Date.now() + d.seconds * 1000;
        setTimeout(check, 4000);
      }).catch(function () { button.disabled = false; say('failed'); });
    });
    // A code confirmed after this page was left: look once, when About opens.
    if (box.getAttribute('data-state') === 'pending') {
      document.querySelectorAll('[data-target="#about"]').forEach(function (a) {
        a.addEventListener('click', function () {
          if (until) return;
          button.disabled = true;                 // (one question at a time)
          var again = function () { button.disabled = false; };
          check().then(again).catch(again);
        }, { once: true });
      });
    }
  });
})();
