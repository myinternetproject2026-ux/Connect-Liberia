/* Connect Liberia app shell cache.
   Authentication, profiles, messages, uploads and all Supabase requests stay network-only. */
const CACHE_NAME='connect-liberia-shell-v1';
const APP_ROOT=new URL('./',self.location.href);
const SHELL_FILES=[new URL('./',self.location.href).href,new URL('./index.html',self.location.href).href,new URL('./manifest.webmanifest',self.location.href).href,new URL('./connect-liberia-icon.svg',self.location.href).href];
self.addEventListener('install',event=>{
 event.waitUntil(caches.open(CACHE_NAME).then(cache=>cache.addAll(SHELL_FILES)).then(()=>self.skipWaiting()));
});
self.addEventListener('activate',event=>{
 event.waitUntil(caches.keys().then(keys=>Promise.all(keys.filter(key=>key.startsWith('connect-liberia-shell-')&&key!==CACHE_NAME).map(key=>caches.delete(key)))).then(()=>self.clients.claim()));
});
self.addEventListener('fetch',event=>{
 const request=event.request;
 if(request.method!=='GET'||new URL(request.url).origin!==self.location.origin)return;
 if(request.mode==='navigate'){
  event.respondWith(fetch(request).then(response=>{
   if(response&&response.ok){const copy=response.clone();caches.open(CACHE_NAME).then(cache=>cache.put(new URL('./index.html',self.location.href).href,copy));}
   return response;
  }).catch(()=>caches.match(new URL('./index.html',self.location.href).href)));
 }
});
