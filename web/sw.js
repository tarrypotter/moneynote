/* MoneyNote 서비스 워커: 앱 파일은 새 것을 먼저 받고, 오프라인이면 저장본을 쓴다. */
const CACHE = 'moneynote-app-v3.1.1';
const FONTS = 'moneynote-fonts';
const SHELL = ['./', 'index.html', 'flutter_bootstrap.js', 'main.dart.js', 'manifest.json',
  'favicon.png', 'icons/Icon-192.png', 'icons/Icon-512.png', 'version.json',
  'assets/AssetManifest.bin.json', 'assets/FontManifest.json',
  'assets/fonts/MaterialIcons-Regular.otf',
  'assets/assets/fonts/Pretendard-Regular.woff2', 'assets/assets/fonts/Pretendard-SemiBold.woff2',
  'assets/assets/fonts/Pretendard-Bold.woff2', 'assets/assets/fonts/Pretendard-ExtraBold.woff2',
  'canvaskit/chromium/canvaskit.js', 'canvaskit/chromium/canvaskit.wasm',
  'canvaskit/canvaskit.js', 'canvaskit/canvaskit.wasm'];

self.addEventListener('install', (e) => {
  e.waitUntil(caches.open(CACHE)
    .then((c) => Promise.all(SHELL.map((u) => c.add(new Request(u, { cache: 'reload' })).catch(() => {}))))
    .then(() => self.skipWaiting()));
});
self.addEventListener('activate', (e) => {
  e.waitUntil(caches.keys()
    .then((ks) => Promise.all(ks.filter((k) => k.startsWith('moneynote-app-') && k !== CACHE).map((k) => caches.delete(k))))
    .then(() => self.clients.claim()));
});
self.addEventListener('fetch', (e) => {
  const url = new URL(e.request.url);
  if (e.request.method !== 'GET') return;
  if (url.hostname === 'fonts.gstatic.com') {
    e.respondWith(caches.open(FONTS).then(async (c) => {
      const hit = await c.match(e.request);
      if (hit) return hit;
      const res = await fetch(e.request);
      if (res.ok) c.put(e.request, res.clone());
      return res;
    }));
    return;
  }
  if (url.origin !== location.origin || !url.pathname.startsWith(new URL('./', location).pathname)) return;
  e.respondWith((async () => {
    const c = await caches.open(CACHE);
    try {
      const res = await fetch(e.request);
      if (res.ok) c.put(e.request, res.clone());
      return res;
    } catch (err) {
      const hit = await c.match(e.request, { ignoreSearch: true }) || (e.request.mode === 'navigate' && await c.match('index.html'));
      if (hit) return hit;
      throw err;
    }
  })());
});
