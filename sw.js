const CACHE_NAME='ruang-tegak-shell-v73';
const APP_SHELL=['./','./index.html','./admin-utama.html','./belajar.html','./login-confirm.html','./dokumen.html','./uji.html','./tantangan-pramuka.html','./adu-cerdas.html','./pusat-game.html','./misi-sangga.html','./sandi-teka-teki.html','./ingatan-pramuka.html','./riwayat-ingatan-pramuka.html','./monitoring-ingatan-pramuka.html','./monitoring-sandi-teka-teki.html','./riwayat-tts-pramuka.html','./monitoring-misi-sangga.html','./monitoring-seluruh-game.html','./monitoring-adu-cerdas.html','./monitoring-game.html','./admin-kwarran.html','./sekretaris-daftar.html','./sekretaris-kwarcab.html','./manifest.webmanifest','./assets/ruang-tegak-icon.svg','./assets/tts-pramuka-icon.svg','./assets/ruang-tegak-ui.css','./assets/ruang-tegak-ui.js','./assets/ruang-tegak-share.js'];
// Mendukung tombol Perbarui pada pemberitahuan aplikasi.
self.addEventListener('message',event=>{
 if(event.data&&event.data.type==='SKIP_WAITING')self.skipWaiting();
});
self.addEventListener('install',event=>{
 event.waitUntil((async()=>{
  const cache=await caches.open(CACHE_NAME);
  await Promise.allSettled(APP_SHELL.map(path=>cache.add(path)));
  await self.skipWaiting();
 })());
});
self.addEventListener('activate',event=>{
 event.waitUntil((async()=>{
  const keys=await caches.keys();
  await Promise.all(keys.filter(key=>key.startsWith('ruang-tegak-')&&key!==CACHE_NAME).map(key=>caches.delete(key)));
  await self.clients.claim();
 })());
});
self.addEventListener('fetch',event=>{
 const request=event.request;
 if(request.method!=='GET'||new URL(request.url).origin!==self.location.origin)return;
 if(request.mode==='navigate'){
  event.respondWith((async()=>{
   try{
    const response=await fetch(new Request(request,{cache:'reload'}));
    const cache=await caches.open(CACHE_NAME);
    cache.put(request,response.clone()).catch(()=>{});
    return response;
   }catch(error){
    const cache=await caches.open(CACHE_NAME);
    // Fallback harus tetap ke URL/halaman yang diminta. Jangan pernah
    // menampilkan belajar.html untuk permintaan halaman lain saat offline.
    const requestedUrl=new URL(request.url);
    requestedUrl.search='';
    return await cache.match(request)||await cache.match(requestedUrl.toString())||Response.error();
   }
  })());
 }
});