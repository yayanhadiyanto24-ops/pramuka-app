/* Aksi global Bagikan dan Instal RUANG TEGAK — tersedia di seluruh halaman. */
(()=>{
 if(window.__rtGlobalShareReady)return;window.__rtGlobalShareReady=true;
 const start=()=>{
  if(document.getElementById('rt-global-app-actions'))return;
  const wrap=document.createElement('aside');wrap.id='rt-global-app-actions';wrap.setAttribute('aria-label','Bagikan atau instal RUANG TEGAK');
  wrap.innerHTML='<button type="button" id="rt-global-share" aria-label="Bagikan aplikasi">↗ <span>Bagikan</span></button><button type="button" id="rt-global-install" aria-label="Instal aplikasi">⬇ <span>Instal</span></button><span id="rt-global-app-status" role="status" aria-live="polite"></span>';
  const style=document.createElement('style');style.id='rt-global-app-actions-style';
  style.textContent='#rt-global-app-actions{position:fixed;z-index:99990;right:12px;bottom:calc(12px + env(safe-area-inset-bottom));display:flex;align-items:center;gap:8px;padding:7px;border:1px solid #c9a45e;border-radius:16px;background:rgba(255,250,235,.97);box-shadow:0 4px 18px #24170e35;backdrop-filter:blur(8px);font:700 13px/1.2 system-ui,sans-serif}#rt-global-app-actions button{display:inline-flex;align-items:center;justify-content:center;gap:6px;min-height:40px;padding:8px 12px;border:1px solid #b88b31;border-radius:11px;background:linear-gradient(120deg,#fff3ad,#ffdc35 55%,#d6a400);color:#382817;font-weight:850}#rt-global-app-actions button:active{transform:translateY(1px)}#rt-global-app-actions button:focus-visible{outline:3px solid #765638;outline-offset:2px}#rt-global-app-actions #rt-global-app-status{position:absolute;right:0;bottom:calc(100% + 8px);max-width:min(88vw,360px);padding:8px 11px;border-radius:10px;background:#3b2619;color:white;font-weight:600;box-shadow:0 3px 12px #0003;display:none}#rt-global-app-actions #rt-global-app-status.show{display:block}@media(max-width:380px){#rt-global-app-actions{right:8px;bottom:calc(8px + env(safe-area-inset-bottom));gap:5px;padding:5px}#rt-global-app-actions button{padding:7px 9px;font-size:12px}}';
  document.head.appendChild(style);document.body.appendChild(wrap);
  const share=wrap.querySelector('#rt-global-share'),install=wrap.querySelector('#rt-global-install'),status=wrap.querySelector('#rt-global-app-status');
  const url=new URL('./',location.href).href;
  const data={title:'RUANG TEGAK',text:'Aplikasi RUANG TEGAK — ruang belajar dan aktivitas Pramuka Penegak.',url};
  let promptEvent=null;
  const say=msg=>{status.textContent=msg;status.classList.add('show');clearTimeout(say.timer);say.timer=setTimeout(()=>status.classList.remove('show'),5500)};
  const installed=()=>matchMedia('(display-mode: standalone)').matches||navigator.standalone===true;
  if(installed()){install.hidden=true;}
  addEventListener('beforeinstallprompt',e=>{e.preventDefault();promptEvent=e;install.hidden=installed()});
  addEventListener('appinstalled',()=>{promptEvent=null;install.hidden=true;say('RUANG TEGAK sudah terpasang di perangkat ini.')});
  install.addEventListener('click',async()=>{
   if(installed()){say('Aplikasi RUANG TEGAK sudah terpasang.');return}
   if(!promptEvent){say('Untuk memasang, buka menu Chrome (⋮), lalu pilih “Instal aplikasi” atau “Tambahkan ke layar utama”.');return}
   install.disabled=true;
   try{await promptEvent.prompt();const choice=await promptEvent.userChoice;say(choice?.outcome==='accepted'?'Permintaan pemasangan diterima.':'Pemasangan belum dilakukan.')}
   catch(e){say('Pemasangan belum tersedia. Gunakan menu Chrome untuk menambahkan ke layar utama.')}
   promptEvent=null;install.disabled=false;
  });
  share.addEventListener('click',async()=>{
   try{
    if(navigator.share&&(!navigator.canShare||navigator.canShare(data))){await navigator.share(data);say('Menu berbagi telah dibuka.')}
    else if(navigator.clipboard&&isSecureContext){await navigator.clipboard.writeText(url);say('Tautan aplikasi berhasil disalin.')}
    else{const field=document.createElement('textarea');field.value=url;field.style.cssText='position:fixed;opacity:0';document.body.appendChild(field);field.select();const ok=document.execCommand('copy');field.remove();say(ok?'Tautan aplikasi berhasil disalin.':'Salin tautan: '+url)}
   }catch(e){if(e?.name==='AbortError')say('Berbagi dibatalkan.');else say('Tautan aplikasi: '+url)}
  });
 };
 if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',start,{once:true});else start();
})();
