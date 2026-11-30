/* Aksi global RUANG TEGAK — tombol berada di header seluruh halaman. */
(()=>{
 if(window.__rtGlobalShareReady)return;window.__rtGlobalShareReady=true;
 const start=()=>{
  // Halaman utama pendaftaran memakai panel merek, bukan elemen <header>.
  const header=document.querySelector('header')||document.querySelector('.max-w-lg > .bg-amber-900.text-white.p-6.text-center')||document.querySelector('.rt-header-brand')?.closest('.brand')||document.querySelector('.top');
  if(!header||document.getElementById('rt-global-app-actions'))return;
  // Hilangkan tombol unduh lama di header; distribusi aplikasi menggunakan PWA, bukan APK.
  [...header.querySelectorAll('a,button,[role="button"]')].forEach(el=>{
   const label=(el.innerText||el.getAttribute('aria-label')||'').trim().toLowerCase();
   if(/^(unduh|download)( aplikasi| app)?$/.test(label))el.remove();
  });
  const wrap=document.createElement('div');wrap.id='rt-global-app-actions';wrap.setAttribute('aria-label','Bagikan atau instal RUANG TEGAK');
  wrap.innerHTML='<button type="button" id="rt-global-share" aria-label="Bagikan aplikasi RUANG TEGAK">↗ <span>Bagikan</span></button><button type="button" id="rt-global-install" aria-label="Instal aplikasi RUANG TEGAK">＋ <span>Instal</span></button><span id="rt-global-app-status" role="status" aria-live="polite"></span>';
  const style=document.createElement('style');style.id='rt-global-app-actions-style';
  style.textContent='#rt-global-app-actions{position:relative;z-index:35;width:100%;box-sizing:border-box;display:flex;justify-content:flex-end;align-items:center;gap:8px;padding:0 0 8px;margin:0 0 4px;font:700 13px/1.2 system-ui,sans-serif}#rt-global-app-actions button{display:inline-flex;align-items:center;justify-content:center;gap:6px;min-height:38px;padding:8px 13px;border-radius:11px;font-weight:850;box-shadow:0 2px 5px #24170e25;transition:filter .18s ease,transform .15s ease}#rt-global-app-actions #rt-global-share{background:linear-gradient(135deg,#d7353e,#a91825)!important;color:#fff!important;border:1px solid #941722!important}#rt-global-app-actions #rt-global-install{background:#fff!important;color:#382817!important;border:1px solid #d8c8b3!important}#rt-global-app-actions button:active{transform:translateY(1px)}#rt-global-app-actions button:focus-visible{outline:3px solid #765638;outline-offset:2px}#rt-global-app-actions #rt-global-app-status{position:absolute;right:0;top:calc(100% - 2px);max-width:min(88vw,360px);padding:8px 11px;border-radius:10px;background:#3b2619;color:white;font-weight:600;display:none;box-shadow:0 3px 12px #0003}#rt-global-app-actions #rt-global-app-status.show{display:block}@media(max-width:380px){#rt-global-app-actions{gap:6px;padding-bottom:7px}#rt-global-app-actions button{min-height:35px;padding:7px 10px;font-size:12px}}';
  document.head.appendChild(style);
  if(header.matches('.max-w-lg > .bg-amber-900.text-white.p-6.text-center'))header.appendChild(wrap);
  else header.insertBefore(wrap,header.firstChild);
  const share=wrap.querySelector('#rt-global-share'),install=wrap.querySelector('#rt-global-install'),status=wrap.querySelector('#rt-global-app-status');
  const url=new URL('./',location.href).href;
  const data={title:'RUANG TEGAK',text:'Aplikasi RUANG TEGAK — ruang belajar dan aktivitas Pramuka Penegak.',url};
  let promptEvent=null;
  const say=msg=>{status.textContent=msg;status.classList.add('show');clearTimeout(say.timer);say.timer=setTimeout(()=>status.classList.remove('show'),5500)};
  const installed=()=>matchMedia('(display-mode: standalone)').matches||navigator.standalone===true;
  if(installed())install.hidden=true;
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
