/* Aksi aplikasi RUANG TEGAK. Selalu menggantikan tombol unduh pada slot header yang sama. */
(()=>{
 if(window.__rtGlobalShareReady)return;window.__rtGlobalShareReady=true;
 const start=()=>{
  const header=document.querySelector('header');if(!header)return;
  let install=document.getElementById('installAppBtn');
  let wrap=document.getElementById('rt-global-app-actions');
  // Kenali tombol unduh lama berdasarkan teks, bila halaman belum memakai ID standar.
  if(!install){
   const old=[...header.querySelectorAll('button,a,[role="button"]')].find(el=>/^(unduh|download)( aplikasi| app)?$/i.test((el.innerText||el.textContent||'').trim()));
   if(old){install=old;install.id='installAppBtn';install.textContent='＋ Instal';}
  }
  // Jika ada tombol unduh lain yang tersisa, hapus. Jangan menghapus tombol Instal utama.
  [...header.querySelectorAll('button,a,[role="button"]')].forEach(el=>{
   if(el===install)return;
   const label=(el.innerText||el.textContent||el.getAttribute('aria-label')||'').trim().toLowerCase();
   if(/^(unduh|download)( aplikasi| app)?$/.test(label))el.remove();
  });
  if(!wrap){
   wrap=document.createElement('div');wrap.id='rt-global-app-actions';
   wrap.setAttribute('aria-label','Bagikan dan instal RUANG TEGAK');
   wrap.innerHTML='<button type="button" id="rt-global-share" aria-label="Bagikan aplikasi RUANG TEGAK">↗ Bagikan</button>';
  }
  // Hapus tombol Instal duplikat yang pernah dibuat oleh versi komponen sebelumnya.
  wrap.querySelectorAll('#rt-global-install').forEach(el=>el.remove());
  if(!install){
   install=document.createElement('button');install.type='button';install.id='rt-global-install';
   install.setAttribute('aria-label','Instal aplikasi RUANG TEGAK');
   let promptEvent=null;
   addEventListener('beforeinstallprompt',e=>{e.preventDefault();promptEvent=e;});
   addEventListener('appinstalled',()=>{promptEvent=null;install.hidden=true;say('RUANG TEGAK berhasil dipasang.');});
   install.addEventListener('click',async()=>{
    if(matchMedia('(display-mode: standalone)').matches||navigator.standalone){say('RUANG TEGAK sudah terpasang.');return;}
    if(promptEvent){try{await promptEvent.prompt();const choice=await promptEvent.userChoice;say(choice?.outcome==='accepted'?'Permintaan pemasangan diterima.':'Pemasangan belum dilakukan.');}catch(_){say('Pemasangan belum tersedia. Gunakan menu Chrome.');}promptEvent=null;}
    else say('Buka menu Chrome (⋮), lalu pilih “Instal aplikasi” atau “Tambahkan ke layar utama”.');
   });
  }
  install.textContent='＋ Instal';
  install.setAttribute('aria-label','Instal aplikasi RUANG TEGAK');
  install.classList.add('rt-install-action');
  // Letakkan grup persis pada posisi tombol unduh/instal sebelumnya.
  const targetParent=header.querySelector('#admin-header-nav')||header.querySelector('#headerButtons')||header.querySelector('#headerActions')||(install&&install.parentElement)||header;
  if(!wrap.isConnected)targetParent.insertBefore(wrap,install.parentElement===targetParent?install:null);
  else if(wrap.parentElement!==targetParent)targetParent.insertBefore(wrap,install.parentElement===targetParent?install:null);
  if(!wrap.contains(install))wrap.appendChild(install);
  // Jika grup sudah berada di tempat yang salah dari versi lama, pindahkan ke sebelah tombol Perbarui.
  const buttons=header.querySelector('#headerButtons');
  if(buttons&&wrap.parentElement!==buttons){
   const oldParent=install.parentElement;
   if(oldParent&&oldParent!==wrap&&oldParent.contains(install))oldParent.insertBefore(wrap,install);
   else buttons.appendChild(wrap);
  }
  const style=document.getElementById('rt-global-app-actions-style')||document.createElement('style');
  style.id='rt-global-app-actions-style';
  style.textContent='#rt-global-app-actions{display:inline-flex!important;flex-direction:row!important;align-items:center!important;justify-content:flex-start!important;gap:6px!important;width:auto!important;min-width:0!important;max-width:100%!important;margin:0!important;padding:0!important;box-sizing:border-box!important;position:static!important;vertical-align:middle!important;grid-column:span 2!important;align-self:center!important;justify-self:start!important}#rt-global-app-actions button{display:inline-flex!important;align-items:center!important;justify-content:center!important;gap:5px!important;min-width:0!important;max-width:none!important;width:auto!important;min-height:38px!important;height:auto!important;margin:0!important;padding:8px 11px!important;border-radius:10px!important;box-sizing:border-box!important;font:800 12px/1.15 system-ui,sans-serif!important;white-space:nowrap!important;box-shadow:0 2px 5px #24170e25!important}#rt-global-app-actions #rt-global-share{background:linear-gradient(135deg,#d7353e,#a91825)!important;color:#fff!important;border:1px solid #941722!important}#rt-global-app-actions #installAppBtn,#rt-global-app-actions #rt-global-install{background:#fff!important;color:#c62828!important;border:1px solid #c62828!important;text-shadow:none!important}#rt-global-app-actions button:active{transform:translateY(1px)}#rt-global-app-actions button:focus-visible{outline:3px solid #ffd400!important;outline-offset:2px}#rt-global-app-actions #rt-global-app-status{max-width:220px;padding:6px 8px;border-radius:8px;background:#3b2619;color:#fff;font-size:10px;display:none}#rt-global-app-actions #rt-global-app-status.show{display:block}@media(max-width:420px){#rt-global-app-actions{gap:5px!important}#rt-global-app-actions button{padding:7px 9px!important;font-size:11px!important;min-height:34px!important}}';
  if(!style.isConnected)document.head.appendChild(style);
  const share=wrap.querySelector('#rt-global-share');
  if(share&&!share.dataset.bound){
   share.dataset.bound='1';
   share.addEventListener('click',async()=>{
    const url=new URL('./',location.href).href;
    const data={title:'RUANG TEGAK',text:'Aplikasi RUANG TEGAK — ruang belajar dan aktivitas Pramuka Penegak.',url};
    try{
     if(navigator.share&&(!navigator.canShare||navigator.canShare(data)))await navigator.share(data);
     else if(navigator.clipboard&&isSecureContext){await navigator.clipboard.writeText(url);say('Tautan RUANG TEGAK berhasil disalin.');}
     else{const t=document.createElement('textarea');t.value=url;t.style.cssText='position:fixed;opacity:0';document.body.appendChild(t);t.select();const ok=document.execCommand('copy');t.remove();say(ok?'Tautan RUANG TEGAK berhasil disalin.':'Tautan: '+url);}
    }catch(e){if(e?.name!=='AbortError')say('Tautan RUANG TEGAK: '+url);}
   });
  }
  function say(message){
   let status=document.getElementById('rt-global-app-status');
   if(!status){status=document.createElement('span');status.id='rt-global-app-status';status.setAttribute('role','status');status.setAttribute('aria-live','polite');wrap.appendChild(status);}
   status.textContent=message;status.classList.add('show');clearTimeout(say.timer);say.timer=setTimeout(()=>status.classList.remove('show'),5000);
  }
 };
 if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',start,{once:true});else start();
})();
