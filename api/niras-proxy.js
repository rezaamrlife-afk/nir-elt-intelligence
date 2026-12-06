const NIRAS_ORIGIN = 'https://niras-nir-academy-ai.vercel.app';
const MAX_REQUEST_BYTES = 4 * 1024 * 1024;

function sendError(res, status, message) {
  res.statusCode = status;
  res.setHeader('content-type', 'application/json; charset=utf-8');
  res.setHeader('cache-control', 'no-store');
  res.end(JSON.stringify({ error: message }));
}

async function readRequestBody(req) {
  const chunks = [];
  let size = 0;
  for await (const chunk of req) {
    const part = Buffer.isBuffer(chunk) ? chunk : Buffer.from(chunk);
    size += part.length;
    if (size > MAX_REQUEST_BYTES) {
      const error = new Error('Request body is too large.');
      error.statusCode = 413;
      throw error;
    }
    chunks.push(part);
  }
  return Buffer.concat(chunks);
}

function rewriteManifest(source) {
  const manifest = JSON.parse(source);
  manifest.start_url = '/niras/';
  manifest.scope = '/niras/';
  for (const item of [...(manifest.icons || []), ...(manifest.screenshots || [])]) {
    if (typeof item.src === 'string' && item.src.startsWith('/')) {
      item.src = '/niras' + item.src;
    }
  }
  for (const shortcut of manifest.shortcuts || []) {
    if (typeof shortcut.url === 'string' && shortcut.url.startsWith('/')) {
      shortcut.url = '/niras' + shortcut.url;
    }
    for (const icon of shortcut.icons || []) {
      if (typeof icon.src === 'string' && icon.src.startsWith('/')) {
        icon.src = '/niras' + icon.src;
      }
    }
  }
  return JSON.stringify(manifest);
}

function rewriteServiceWorker(source) {
  return source
    .replace(/(['"])\/(?!\/)/g, '$1/niras/')
    .replaceAll('niras-ai-v1', 'niras-ai-intelligence-v2');
}

function injectLoginFirst(source) {
  let html = source
    .replaceAll('href="/manifest.json"', 'href="/niras/manifest.json"')
    .replaceAll('href="/icons/', 'href="/niras/icons/')
    .replaceAll("'/api/groq'", "'/niras/api/groq'")
    .replaceAll('"/api/groq"', '"/niras/api/groq"')
    .replaceAll("register('/sw.js'", "register('/niras/sw.js'");

  const storageScope = `
<script id="niras-intelligence-storage-scope">
(function () {
  try {
    var nativeStorage = window.localStorage;
    var prefix = '__niras_intelligence__:';
    function scopedKeys() {
      var result = [];
      for (var index = 0; index < nativeStorage.length; index++) {
        var key = nativeStorage.key(index);
        if (key && key.indexOf(prefix) === 0) result.push(key);
      }
      return result;
    }
    var scopedStorage = new Proxy({}, {
      get: function (_, property) {
        if (property === 'length') return scopedKeys().length;
        if (property === 'key') return function (index) {
          var key = scopedKeys()[Number(index)];
          return key ? key.slice(prefix.length) : null;
        };
        if (property === 'getItem') return function (key) {
          return nativeStorage.getItem(prefix + String(key));
        };
        if (property === 'setItem') return function (key, value) {
          nativeStorage.setItem(prefix + String(key), String(value));
        };
        if (property === 'removeItem') return function (key) {
          nativeStorage.removeItem(prefix + String(key));
        };
        if (property === 'clear') return function () {
          scopedKeys().forEach(function (key) { nativeStorage.removeItem(key); });
        };
        if (typeof property === 'string') {
          return nativeStorage.getItem(prefix + property);
        }
        return undefined;
      },
      set: function (_, property, value) {
        if (typeof property !== 'string') return false;
        nativeStorage.setItem(prefix + property, String(value));
        return true;
      },
      deleteProperty: function (_, property) {
        if (typeof property !== 'string') return false;
        nativeStorage.removeItem(prefix + property);
        return true;
      },
      ownKeys: function () {
        return scopedKeys().map(function (key) { return key.slice(prefix.length); });
      },
      getOwnPropertyDescriptor: function (_, property) {
        if (typeof property !== 'string') return undefined;
        var value = nativeStorage.getItem(prefix + property);
        return value === null ? undefined : {
          configurable: true, enumerable: true, writable: true, value: value
        };
      }
    });
    Object.defineProperty(window, 'localStorage', {
      configurable: true, value: scopedStorage
    });
  } catch (error) {
    console.error('[NIRAS integration] Storage isolation could not be enabled:', error);
  }
})();
</script>`;

  if (html.includes('</head>')) {
    html = html.replace('</head>', storageScope + '\n</head>');
  }

  const bootstrap = `
<script id="niras-intelligence-bootstrap">
(function () {
  function initialiseNirasEntry() {
    try {
      var intro = document.getElementById('intro-overlay');
      if (intro) intro.classList.add('hidden');
      try { localStorage.setItem('niras_intro_seen_v1', '1'); } catch (_) {}

      var originalShowPage = window.showPage;
      if (typeof originalShowPage === 'function' && !originalShowPage.__nirasLoginFirst) {
        var guardedShowPage = function (name, tab) {
          if (name === 'landing') return originalShowPage.call(this, 'auth', 'login');
          return originalShowPage.apply(this, arguments);
        };
        guardedShowPage.__nirasLoginFirst = true;
        window.showPage = guardedShowPage;
      }

      var hasSession = false;
      try { hasSession = typeof sb !== 'undefined' && sb.restoreSession(); } catch (_) {}
      if (!hasSession && typeof window.showPage === 'function') {
        window.showPage('auth', 'login');
      }
    } catch (error) {
      console.error('[NIRAS integration] Login-first initialisation failed:', error);
    }
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', initialiseNirasEntry, { once: true });
  } else {
    initialiseNirasEntry();
  }
})();
</script>`;

  return html.includes('</body>')
    ? html.replace('</body>', bootstrap + '\n</body>')
    : html + bootstrap;
}

function rewriteCsp(value) {
  const directives = String(value || '')
    .split(';')
    .map((part) => part.trim())
    .filter((part) => part && !/^frame-ancestors\b/i.test(part));
  directives.push("frame-ancestors 'self'");
  return directives.join('; ');
}

module.exports = async function nirasProxy(req, res) {
  if (!['GET', 'HEAD', 'POST', 'OPTIONS'].includes(req.method)) {
    return sendError(res, 405, 'Method not allowed.');
  }

  const incoming = new URL(req.url || '/', 'https://niras-proxy.internal');
  const pathValue = Array.isArray(req.query && req.query.path)
    ? req.query.path[0]
    : (req.query && req.query.path) || incoming.searchParams.get('path') || '/';

  if (typeof pathValue !== 'string') {
    return sendError(res, 400, 'Invalid NIRAS path.');
  }
  let decodedPath = pathValue;
  try {
    for (let attempt = 0; attempt < 2; attempt++) {
      const decoded = decodeURIComponent(decodedPath);
      if (decoded === decodedPath) break;
      decodedPath = decoded;
    }
  } catch (_) {
    return sendError(res, 400, 'Invalid NIRAS path.');
  }
  if (!decodedPath.startsWith('/') || decodedPath.startsWith('//') ||
      decodedPath.includes('\\') ||
      decodedPath.split('/').some((part) => part === '..')) {
    return sendError(res, 400, 'Invalid NIRAS path.');
  }

  let upstreamUrl;
  try {
    upstreamUrl = new URL(pathValue, NIRAS_ORIGIN);
  } catch (_) {
    return sendError(res, 400, 'Invalid NIRAS path.');
  }
  if (upstreamUrl.origin !== NIRAS_ORIGIN) {
    return sendError(res, 400, 'Invalid NIRAS path.');
  }
  for (const [key, value] of incoming.searchParams.entries()) {
    if (key !== 'path') upstreamUrl.searchParams.append(key, value);
  }

  const headers = new Headers();
  for (const [key, rawValue] of Object.entries(req.headers || {})) {
    const lower = key.toLowerCase();
    if (['host', 'connection', 'content-length', 'accept-encoding'].includes(lower) ||
        rawValue == null) continue;
    headers.set(key, Array.isArray(rawValue) ? rawValue.join(', ') : String(rawValue));
  }
  headers.set('origin', NIRAS_ORIGIN);
  headers.set('referer', NIRAS_ORIGIN + '/');
  headers.set('accept-encoding', 'identity');

  let body;
  if (!['GET', 'HEAD'].includes(req.method)) {
    try {
      body = await readRequestBody(req);
      if (body.length) headers.set('content-length', String(body.length));
    } catch (error) {
      return sendError(res, error.statusCode || 400, error.message || 'Could not read request.');
    }
  }

  let upstream;
  try {
    upstream = await fetch(upstreamUrl, {
      method: req.method,
      headers,
      body: ['GET', 'HEAD'].includes(req.method) ? undefined : body,
      redirect: 'manual'
    });
  } catch (_) {
    return sendError(res, 502, 'The original NIRAS service is temporarily unavailable.');
  }

  const responseHeaders = new Headers(upstream.headers);
  responseHeaders.delete('content-length');
  responseHeaders.delete('content-encoding');
  responseHeaders.delete('transfer-encoding');
  responseHeaders.delete('connection');
  responseHeaders.delete('x-frame-options');

  const contentType = responseHeaders.get('content-type') || '';
  let responseBody = Buffer.from(await upstream.arrayBuffer());

  if (upstream.status >= 300 && upstream.status < 400) {
    const location = responseHeaders.get('location');
    if (location) {
      try {
        const redirectUrl = new URL(location, NIRAS_ORIGIN);
        if (redirectUrl.origin === NIRAS_ORIGIN) {
          responseHeaders.set('location', '/niras' + redirectUrl.pathname + redirectUrl.search + redirectUrl.hash);
        }
      } catch (_) {}
    }
  }

  if (upstreamUrl.pathname === '/api/groq') {
    responseHeaders.set('cache-control', 'no-store');
  }

  if (contentType.includes('text/html') &&
      (upstreamUrl.pathname === '/' || upstreamUrl.pathname === '/index.html')) {
    responseBody = Buffer.from(injectLoginFirst(responseBody.toString('utf8')));
    responseHeaders.set('content-type', 'text/html; charset=utf-8');
    responseHeaders.set('cache-control', 'no-store, max-age=0');
    responseHeaders.set('content-security-policy', rewriteCsp(responseHeaders.get('content-security-policy')));
  } else if (upstreamUrl.pathname === '/manifest.json' && contentType.includes('json')) {
    try {
      responseBody = Buffer.from(rewriteManifest(responseBody.toString('utf8')));
      responseHeaders.set('content-type', 'application/manifest+json; charset=utf-8');
    } catch (_) {
      return sendError(res, 502, 'The original NIRAS manifest could not be processed.');
    }
  } else if (upstreamUrl.pathname === '/sw.js' &&
             (contentType.includes('javascript') || contentType.includes('ecmascript'))) {
    responseBody = Buffer.from(rewriteServiceWorker(responseBody.toString('utf8')));
    responseHeaders.set('cache-control', 'no-cache');
  }

  if (typeof responseHeaders.getSetCookie === 'function') {
    const cookies = responseHeaders.getSetCookie();
    if (cookies.length) res.setHeader('set-cookie', cookies);
  }
  responseHeaders.forEach((value, key) => {
    if (key.toLowerCase() !== 'set-cookie') res.setHeader(key, value);
  });

  res.statusCode = upstream.status;
  res.setHeader('content-length', String(responseBody.length));
  res.end(req.method === 'HEAD' ? undefined : responseBody);
};

module.exports.config = { api: { bodyParser: false } };
