const CACHE_NAME = "makhzan-alrahman-v2";
const ASSETS = [
  "/makhzan-alrahman/",
  "/makhzan-alrahman/index.html",
  "/makhzan-alrahman/manifest.json",
  "/makhzan-alrahman/sw.js",
  "/makhzan-alrahman/Screenshot_20270101_051936_com_whatsapp_ViewNewsletterProfilePhoto.jpg"
];

self.addEventListener("install", (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME).then((cache) => cache.addAll(ASSETS))
  );
  self.skipWaiting();
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(
        keys.filter((key) => key !== CACHE_NAME).map((key) => caches.delete(key))
      )
    )
  );
  self.clients.claim();
});

self.addEventListener("fetch", (event) => {
  event.respondWith(
    caches.match(event.request).then((cached) => cached || fetch(event.request))
  );
});
