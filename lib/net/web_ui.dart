/// The page served at `/` so a phone without Fileshare installed — an iPhone
/// with nothing but Safari, for example — can still send and receive files.
///
/// It talks to the same endpoints as the app: unlock with the six digit code,
/// then chunked uploads (`x-fileshare-*` headers) and plain downloads.
String buildWebUi({String deviceName = '', String appVersion = ''}) {
  final name = deviceName.replaceAll('&', '&amp;').replaceAll('<', '&lt;');
  return _page
      .replaceAll('__DEVICE__', name)
      .replaceAll('__VERSION__', appVersion);
}

const String _page = r'''<!doctype html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta name="theme-color" content="#080d13">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-title" content="Fileshare">
<title>Fileshare</title>
<style>
  :root {
    --bg: #080d13;
    --surface: #10161e;
    --line: #1f2a37;
    --ink: #eef4f8;
    --muted: #7d8b9a;
    --mint: #3fdc97;
    --cyan: #3fc9f4;
  }
  * { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
  body {
    margin: 0;
    padding: 20px 16px 40px;
    background: radial-gradient(120% 80% at 50% 0%, #0d1a24 0%, var(--bg) 60%);
    color: var(--ink);
    font: 15px/1.5 -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
    min-height: 100vh;
  }
  header { display: flex; align-items: center; gap: 12px; margin-bottom: 18px; }
  .mark {
    width: 42px; height: 42px; border-radius: 13px;
    background: linear-gradient(145deg, var(--mint), var(--cyan));
    display: grid; place-items: center; color: #07130d;
    font-size: 20px; font-weight: 800;
  }
  h1 { font-size: 19px; margin: 0; letter-spacing: -0.3px; }
  .sub { color: var(--muted); font-size: 12px; margin: 2px 0 0; }
  .card {
    background: var(--surface);
    border: 1px solid var(--line);
    border-radius: 20px;
    padding: 16px;
    margin-bottom: 14px;
  }
  h2 { font-size: 14px; margin: 0 0 10px; color: #cfe0ea; font-weight: 700; }
  .hint { color: var(--muted); font-size: 12.5px; margin: 0 0 12px; }
  input[type=text] {
    width: 100%; padding: 15px;
    background: #0a1119; color: var(--ink);
    border: 1px solid var(--line); border-radius: 14px;
    font-size: 24px; letter-spacing: 9px; text-align: center;
    font-variant-numeric: tabular-nums;
  }
  input[type=text]:focus { outline: none; border-color: var(--mint); }
  button {
    width: 100%; margin-top: 10px; padding: 14px;
    border: 0; border-radius: 14px;
    background: linear-gradient(135deg, var(--mint), var(--cyan));
    color: #07130d; font-size: 15px; font-weight: 700;
  }
  button:disabled { opacity: .45; }
  button.ghost {
    background: transparent; color: var(--ink);
    border: 1px solid var(--line); font-weight: 600;
  }
  .error { color: #ff8a8a; font-size: 12.5px; min-height: 18px; margin: 8px 0 0; }
  .hidden { display: none !important; }
  ul { list-style: none; margin: 0; padding: 0; }
  li {
    display: flex; align-items: center; gap: 10px;
    padding: 11px 0; border-top: 1px solid var(--line);
  }
  li:first-child { border-top: 0; }
  .meta { flex: 1; min-width: 0; }
  .fname {
    font-size: 13.5px; white-space: nowrap; overflow: hidden;
    text-overflow: ellipsis; direction: ltr; text-align: right;
  }
  .fsize { color: var(--muted); font-size: 11.5px; }
  a.get {
    flex: 0 0 auto; white-space: nowrap;
    color: #07130d; background: var(--mint);
    padding: 7px 16px; border-radius: 999px;
    font-size: 12px; font-weight: 700; text-decoration: none;
  }
  .empty { color: var(--muted); font-size: 12.5px; padding: 4px 0; }
  .pick {
    display: block; text-align: center;
    border: 1px dashed var(--line); border-radius: 16px;
    padding: 22px 12px; color: var(--muted); font-size: 13px;
  }
  .pick input { display: none; }
  .row { padding: 10px 0; border-top: 1px solid var(--line); }
  .row:first-child { border-top: 0; }
  .bar { height: 5px; border-radius: 99px; background: #0a1119; overflow: hidden; margin-top: 7px; }
  .bar > i { display: block; height: 100%; width: 0; background: linear-gradient(90deg, var(--mint), var(--cyan)); transition: width .2s; }
  .state { font-size: 11.5px; color: var(--muted); }
  .done { color: var(--mint); }
  .fail { color: #ff8a8a; }
  footer { color: var(--muted); font-size: 11.5px; text-align: center; margin-top: 6px; }
</style>
</head>
<body>
<header>
  <div class="mark">⇄</div>
  <div>
    <h1>Fileshare</h1>
    <p class="sub"><span id="device">__DEVICE__</span> · بدون إنترنت · offline</p>
  </div>
</header>

<section id="gate" class="card">
  <h2>رمز الاقتران · Pairing code</h2>
  <p class="hint">الرمز من ٦ أرقام يظهر على شاشة الهاتف الآخر.</p>
  <input id="code" type="text" inputmode="numeric" autocomplete="one-time-code"
         maxlength="6" placeholder="••••••">
  <button id="connect">اتصال · Connect</button>
  <p id="gate-error" class="error"></p>
</section>

<section id="panel" class="hidden">
  <div class="card">
    <h2>إرسال ملفات إلى هذا الهاتف · Send to this phone</h2>
    <label class="pick">
      <input id="files" type="file" multiple>
      اضغط لاختيار ملفات من هاتفك
    </label>
    <div id="queue"></div>
  </div>

  <div class="card">
    <h2>ملفات مشتركة · Shared files</h2>
    <ul id="outbox"><li class="empty">…</li></ul>
    <button id="refresh" class="ghost">تحديث · Refresh</button>
  </div>
</section>

<footer>Fileshare __VERSION__ · الشبكة المحلية فقط · LAN only</footer>

<script>
(function () {
  var API = '/api/v1';
  var CHUNK = 512 * 1024;
  var token = null;

  var $ = function (id) { return document.getElementById(id); };
  var gate = $('gate'), panel = $('panel'), codeInput = $('code');
  var queue = $('queue'), outbox = $('outbox');

  function bytes(n) {
    if (n < 1024) return n + ' B';
    var units = ['KB', 'MB', 'GB', 'TB'], i = -1;
    do { n /= 1024; i++; } while (n >= 1024 && i < units.length - 1);
    return n.toFixed(n < 10 ? 2 : 1) + ' ' + units[i];
  }

  function hex(bytesCount) {
    var out = '', buf = new Uint8Array(bytesCount);
    crypto.getRandomValues(buf);
    for (var i = 0; i < buf.length; i++) out += buf[i].toString(16).padStart(2, '0');
    return out;
  }

  function b64url(text) {
    var bytes = new TextEncoder().encode(text), bin = '';
    for (var i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
    return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
  }

  function authHeaders(extra) {
    var headers = { 'x-fileshare-token': token };
    for (var key in extra || {}) headers[key] = extra[key];
    return headers;
  }

  function showGate(message) {
    gate.classList.remove('hidden');
    panel.classList.add('hidden');
    $('gate-error').textContent = message || '';
  }

  function showPanel() {
    gate.classList.add('hidden');
    panel.classList.remove('hidden');
    loadOutbox();
  }

  function unlock(code) {
    return fetch(API + '/unlock', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ code: code })
    }).then(function (res) {
      if (res.status === 403) throw new Error('الرمز غير صحيح · wrong code');
      if (!res.ok) throw new Error('تعذّر الاتصال · cannot connect');
      return res.json();
    }).then(function (data) {
      token = data.token;
      try { sessionStorage.setItem('fileshare-token', token); } catch (e) {}
      showPanel();
    });
  }

  function loadOutbox() {
    return fetch(API + '/outbox', { headers: authHeaders() })
      .then(function (res) {
        if (res.status === 401) { showGate('انتهت الجلسة · session expired'); throw new Error('unauthorized'); }
        return res.json();
      })
      .then(function (data) {
        outbox.innerHTML = '';
        var files = data.files || [];
        if (!files.length) {
          outbox.innerHTML = '<li class="empty">لا توجد ملفات مشتركة · nothing shared yet</li>';
          return;
        }
        files.forEach(function (file) {
          var li = document.createElement('li');
          var meta = document.createElement('div');
          meta.className = 'meta';
          var name = document.createElement('div');
          name.className = 'fname';
          name.textContent = file.name;
          var size = document.createElement('div');
          size.className = 'fsize';
          size.textContent = bytes(file.size);
          meta.appendChild(name);
          meta.appendChild(size);
          var link = document.createElement('a');
          link.className = 'get';
          link.textContent = 'تنزيل';
          link.href = API + '/download?id=' + encodeURIComponent(file.id) +
                      '&token=' + encodeURIComponent(token);
          link.setAttribute('download', file.name);
          li.appendChild(meta);
          li.appendChild(link);
          outbox.appendChild(li);
        });
      })
      .catch(function () {});
  }

  function addRow(name, size) {
    var wrap = document.createElement('div');
    wrap.className = 'row';
    var title = document.createElement('div');
    title.className = 'fname';
    title.textContent = name;
    var state = document.createElement('div');
    state.className = 'state';
    state.textContent = bytes(0) + ' / ' + bytes(size);
    var bar = document.createElement('div');
    bar.className = 'bar';
    var fill = document.createElement('i');
    bar.appendChild(fill);
    wrap.appendChild(title);
    wrap.appendChild(state);
    wrap.appendChild(bar);
    queue.appendChild(wrap);
    return {
      progress: function (done) {
        fill.style.width = Math.round(done * 100) + '%';
        state.textContent = bytes(done * size) + ' / ' + bytes(size);
      },
      done: function () {
        fill.style.width = '100%';
        state.textContent = 'تم · sent';
        state.className = 'state done';
      },
      fail: function (error) {
        state.textContent = 'فشل · ' + error;
        state.className = 'state fail';
      }
    };
  }

  function upload(file) {
    var row = addRow(file.name, file.size);
    var id = hex(8);
    var sent = 0;

    function step() {
      if (sent >= file.size) {
        row.done();
        return Promise.resolve();
      }
      var slice = file.slice(sent, Math.min(sent + CHUNK, file.size));
      return slice.arrayBuffer().then(function (buffer) {
        return fetch(API + '/upload', {
          method: 'POST',
          headers: authHeaders({
            'x-fileshare-id': id,
            'x-fileshare-name': b64url(file.name),
            'x-fileshare-offset': String(sent),
            'x-fileshare-total': String(file.size)
          }),
          body: buffer
        });
      }).then(function (res) {
        if (!res.ok) throw new Error('HTTP ' + res.status);
        return res.json();
      }).then(function (data) {
        sent = data.received;
        row.progress(file.size ? sent / file.size : 1);
        return step();
      });
    }

    return step().catch(function (error) { row.fail(error.message || error); });
  }

  $('connect').addEventListener('click', function () {
    var code = codeInput.value.replace(/\D/g, '');
    if (code.length !== 6) { showGate('الرمز من ٦ أرقام · six digits'); return; }
    unlock(code).catch(function (error) { showGate(error.message); });
  });

  codeInput.addEventListener('input', function () {
    codeInput.value = codeInput.value.replace(/\D/g, '');
  });

  $('files').addEventListener('change', function (event) {
    var files = Array.prototype.slice.call(event.target.files || []);
    event.target.value = '';
    files.reduce(function (chain, file) {
      return chain.then(function () { return upload(file); });
    }, Promise.resolve()).then(function () { loadOutbox(); });
  });

  $('refresh').addEventListener('click', loadOutbox);

  var remembered = null;
  try { remembered = sessionStorage.getItem('fileshare-token'); } catch (e) {}
  var fromLink = (location.hash || '').replace('#', '').replace(/\D/g, '');

  fetch(API + '/info').then(function (res) { return res.json(); }).then(function (info) {
    if (info && info.name) $('device').textContent = info.name;
  }).catch(function () {});

  if (remembered) {
    token = remembered;
    fetch(API + '/outbox', { headers: authHeaders() }).then(function (res) {
      if (res.ok) showPanel(); else showGate('');
    }).catch(function () { showGate(''); });
  } else if (fromLink.length === 6) {
    codeInput.value = fromLink;
    unlock(fromLink).catch(function (error) { showGate(error.message); });
  } else {
    showGate('');
  }
})();
</script>
</body>
</html>
''';
