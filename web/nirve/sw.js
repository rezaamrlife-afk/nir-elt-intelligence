const CACHE = 'nirve-intelligence-v2';
const ASSETS = ['/nirve/'];

self.addEventListener('install', e => {
  e.waitUntil(caches.open(CACHE).then(c => c.addAll(ASSETS)));
  self.skipWaiting();
});

self.addEventListener('activate', e => {
  e.waitUntil(caches.keys().then(keys =>
    Promise.all(keys.filter(k => k.startsWith('nirve-intelligence-') && k !== CACHE).map(k => caches.delete(k)))
  ));
  self.clients.claim();
});

self.addEventListener('fetch', e => {
  const url = new URL(e.request.url);
  if (
    url.hostname.includes('supabase.co') ||
    url.hostname.includes('groq.com') ||
    url.pathname.startsWith('/nirve-api/') ||
    url.pathname.startsWith('/auth/') ||
    e.request.method !== 'GET'
  ) return;
  e.respondWith(fetch(e.request).catch(() => caches.match(e.request)));
});
