// Keeps the app on the device, so that it opens quickly and works without
// internet. tool/web/pack.dart writes the three lines below for every build.
const APP = 'app-dev';
const PHOTOS = 'photos-dev';
const SMALL = [];

/** The start page that came last belongs to a later build, whose own sw.js is still on its way. */
let later = false;

/** The parts of the app. They belong to one build and never change within it. */
const part = (path) => /^\/(main\.|canvaskit\/|assets\/|icons\/|zxing\/|start\.css|flutter_bootstrap\.js|favicon|manifest\.json)/.test(path);
const photo = (path) => /^\/(assets\/assets\/dishes\/|dishes\/.+\.jpg)/.test(path);

self.addEventListener('install', (e) => e.waitUntil(caches.open(APP).then((c) => c.add(new Request('/', { cache: 'reload' }))).then(() => self.skipWaiting())));

self.addEventListener('activate', (e) => e.waitUntil((async () => {
  for (const name of await caches.keys()) if (name !== APP && name !== PHOTOS) await caches.delete(name);
  await self.clients.claim();
})()));

self.addEventListener('message', (e) => {
  if (!Array.isArray(e.data?.keep)) return;
  e.waitUntil(Promise.allSettled([...SMALL, ...e.data.keep].map((url) => {
    const path = new URL(url, self.location.origin).pathname;
    return part(path) || photo(path) ? kept(new Request(url)) : null;
  })));
});

/** From the device, or from the internet and then kept. */
async function kept(req) {
  const path = new URL(req.url).pathname, picture = photo(path);
  // The browser's own store may still hold a file of the last build under the same name.
  const ask = () => fetch(picture || path.startsWith('/main.') ? req : new Request(req, { cache: 'no-cache' }));
  // Files of two builds do not fit together.
  if (later && !picture) return ask();
  const store = await caches.open(picture ? PHOTOS : APP);
  const have = await store.match(req, { ignoreSearch: true, ignoreVary: true });
  if (have) return have;
  const got = await ask();
  // A page in place of a file means that the file is not there.
  if (got.status === 200 && !got.headers.get('content-type')?.startsWith('text/html')) await store.put(req, got.clone()).catch(() => {});
  return got;
}

/** The start page comes fresh, so that a new build is seen at once; without internet, the kept one. */
async function page(req) {
  const store = await caches.open(APP), fresh = fetch(req);
  try {
    const got = await Promise.race([fresh, new Promise((_, no) => setTimeout(no, 4000, new Error('slow')))]);
    if (got.ok) {
      later = !(await got.clone().text()).includes(APP.slice(4));
      if (!later) await store.put('/', got.clone()).catch(() => {});
    }
    return got;
  } catch {
    later = false;
    return (await store.match('/')) ?? fresh;
  }
}

self.addEventListener('fetch', (e) => {
  const req = e.request, url = new URL(req.url);
  if (req.method !== 'GET' || url.origin !== self.location.origin) return;
  if (req.mode === 'navigate') {
    if (url.pathname === '/') e.respondWith(page(req));
  } else if (!req.headers.has('range') && (part(url.pathname) || photo(url.pathname))) {
    e.respondWith(kept(req));
  }
});
