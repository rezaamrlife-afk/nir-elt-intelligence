const test = require('node:test');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const nirasProxy = require('../api/niras-proxy.js');

function responseRecorder() {
  return {
    statusCode: 0,
    headers: {},
    body: undefined,
    setHeader(name, value) { this.headers[name.toLowerCase()] = value; },
    end(value) { this.body = value; }
  };
}

function request(path, method = 'GET') {
  return {
    method,
    url: '/api/niras-proxy?path=' + encodeURIComponent(path),
    query: { path },
    headers: { host: 'nir-elt-intelligence.vercel.app', accept: '*/*' },
    async *[Symbol.asyncIterator]() {}
  };
}

test('proxies original NIRAS HTML and forces the original login screen first', async (t) => {
  const previousFetch = global.fetch;
  t.after(() => { global.fetch = previousFetch; });
  global.fetch = async (url) => {
    assert.equal(new URL(url).origin, 'https://niras-nir-academy-ai.vercel.app');
    assert.equal(new URL(url).pathname, '/');
    return new Response(
      '<html><head><link rel="manifest" href="/manifest.json"></head><body>' +
      '<div id="intro-overlay"></div><div id="page-landing" class="page active"></div>' +
      '<div id="page-auth" class="page"></div><script>function showPage(){}; const sb={restoreSession(){return false}};</script>' +
      '<script>fetch(\'/api/groq\'); navigator.serviceWorker.register(\'/sw.js\');</script></body></html>',
      { headers: { 'content-type': 'text/html; charset=utf-8', 'x-frame-options': 'DENY' } }
    );
  };

  const res = responseRecorder();
  await nirasProxy(request('/'), res);
  const html = String(res.body);
  assert.equal(res.statusCode, 200);
  assert.match(html, /href="\/niras\/manifest\.json"/);
  assert.match(html, /\/niras\/api\/groq/);
  assert.match(html, /\/niras\/sw\.js/);
  assert.match(html, /window\.showPage\('auth', 'login'\)/);
  assert.match(html, /niras-intelligence-bootstrap/);
  assert.match(html, /niras-intelligence-storage-scope/);
  assert.ok(html.indexOf('niras-intelligence-storage-scope') < html.indexOf('function showPage'));

  const storageScript = html.match(
    /<script id="niras-intelligence-storage-scope">([\s\S]*?)<\/script>/
  )[1];
  const values = new Map([['flutter.shell.session', 'keep-me']]);
  const nativeStorage = {
    get length() { return values.size; },
    key(index) { return Array.from(values.keys())[index] ?? null; },
    getItem(key) { return values.has(key) ? values.get(key) : null; },
    setItem(key, value) { values.set(key, String(value)); },
    removeItem(key) { values.delete(key); }
  };
  const window = { localStorage: nativeStorage };
  vm.runInNewContext(storageScript, { window, console });
  window.localStorage.setItem('nir_exam_session', 'niras-session');
  assert.equal(values.get('__niras_intelligence__:nir_exam_session'), 'niras-session');
  assert.equal(window.localStorage.getItem('nir_exam_session'), 'niras-session');
  window.localStorage.clear();
  assert.equal(values.get('flutter.shell.session'), 'keep-me');
  assert.equal(values.has('__niras_intelligence__:nir_exam_session'), false);

  const loginScript = html.match(
    /<script id="niras-intelligence-bootstrap">([\s\S]*?)<\/script>/
  )[1];
  const calls = [];
  const introClasses = [];
  const browserWindow = {
    showPage(name, tab) { calls.push([name, tab]); }
  };
  const browserDocument = {
    readyState: 'complete',
    getElementById() {
      return { classList: { add: (value) => introClasses.push(value) } };
    }
  };
  const scopedWrites = [];
  vm.runInNewContext(loginScript, {
    window: browserWindow,
    document: browserDocument,
    localStorage: { setItem: (key, value) => scopedWrites.push([key, value]) },
    sb: { restoreSession: () => false },
    console
  });
  assert.deepEqual(calls, [['auth', 'login']]);
  assert.deepEqual(introClasses, ['hidden']);
  assert.deepEqual(scopedWrites, [['niras_intro_seen_v1', '1']]);
  browserWindow.showPage('landing');
  assert.deepEqual(calls[1], ['auth', 'login']);
  assert.equal(res.headers['x-frame-options'], undefined);
  assert.match(res.headers['content-security-policy'], /frame-ancestors 'self'/);
  assert.equal(res.headers['cache-control'], 'no-store, max-age=0');
});

test('rewrites the original PWA manifest and service-worker scope', async (t) => {
  const previousFetch = global.fetch;
  t.after(() => { global.fetch = previousFetch; });
  global.fetch = async (url) => {
    const path = new URL(url).pathname;
    if (path === '/manifest.json') {
      return new Response(JSON.stringify({
        start_url: '/', scope: '/', icons: [{ src: '/icons/icon-192x192.png' }],
        shortcuts: [{ url: '/?action=new', icons: [{ src: '/icons/icon-192x192.png' }] }]
      }), { headers: { 'content-type': 'application/json' } });
    }
    return new Response("const CACHE_NAME = 'niras-ai-v1'; const A = ['/','/index.html']; if (url.pathname.startsWith('/api/')) return;", {
      headers: { 'content-type': 'application/javascript' }
    });
  };

  const manifestRes = responseRecorder();
  await nirasProxy(request('/manifest.json'), manifestRes);
  const manifest = JSON.parse(String(manifestRes.body));
  assert.equal(manifest.start_url, '/niras/');
  assert.equal(manifest.scope, '/niras/');
  assert.equal(manifest.icons[0].src, '/niras/icons/icon-192x192.png');
  assert.equal(manifest.shortcuts[0].url, '/niras/?action=new');

  const swRes = responseRecorder();
  await nirasProxy(request('/sw.js'), swRes);
  const sw = String(swRes.body);
  assert.match(sw, /niras-ai-intelligence-v2/);
  assert.match(sw, /'\/niras\/'/);
  assert.match(sw, /startsWith\('\/niras\/api\/'\)/);
});

test('rejects path traversal instead of forwarding it', async () => {
  const res = responseRecorder();
  await nirasProxy(request('/%2e%2e/api/groq'), res);
  assert.equal(res.statusCode, 400);
  assert.match(String(res.body), /Invalid NIRAS path/);
});


test('forwards original Groq POST requests and preserves their JSON body', async (t) => {
  const previousFetch = global.fetch;
  t.after(() => { global.fetch = previousFetch; });
  global.fetch = async (url, init) => {
    assert.equal(new URL(url).pathname, '/api/groq');
    assert.equal(init.method, 'POST');
    assert.equal(init.headers.get('origin'), 'https://niras-nir-academy-ai.vercel.app');
    assert.equal(Buffer.from(init.body).toString(), '{"prompt":"NIRAS integration test"}');
    return new Response('{"ok":true}', {
      status: 200,
      headers: { 'content-type': 'application/json' }
    });
  };

  const req = request('/api/groq', 'POST');
  req.headers['content-type'] = 'application/json';
  req[Symbol.asyncIterator] = async function* () {
    yield Buffer.from('{"prompt":"NIRAS integration test"}');
  };
  const res = responseRecorder();
  await nirasProxy(req, res);
  assert.equal(res.statusCode, 200);
  assert.equal(String(res.body), '{"ok":true}');
  assert.equal(res.headers['cache-control'], 'no-store');
});

test('keeps every NIRAS path under the dedicated Vercel prefix', () => {
  const config = require('../vercel.json');
  assert.ok(config.rewrites.some((rule) =>
    rule.source === '/niras/:path*' &&
    rule.destination === '/api/niras-proxy?path=/:path*'
  ));
  assert.ok(config.rewrites.some((rule) =>
    rule.source === '/niras' &&
    rule.destination === '/api/niras-proxy?path=/'
  ));
  assert.ok(config.rewrites.some((rule) =>
    rule.source === '/niras/' &&
    rule.destination === '/api/niras-proxy?path=/'
  ));
  assert.equal(config.functions['api/niras-proxy.js'].maxDuration, 60);
});
