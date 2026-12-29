const el=id=>document.getElementById(id);
const frame=el('frame');
el('play').onclick=()=>{
  el('home').hidden=true;
  el('game').hidden=false;
  frame.src='demo/index.html';
  frame.focus();
};
el('privacy').onclick=()=>{
  el('heading').textContent='Privacy';
  el('detail').textContent='This demo saves progress and settings in your browser. Clearing site data may erase your save. The site runs on GitHub Pages and includes no advertising or checkout.';
  el('panel').showModal();
};
el('expand').onclick=()=>frame.requestFullscreen().catch(()=>frame.focus());
el('again').onclick=el('back').onclick=()=>location.reload();
window.addEventListener('message',event=>{
  if(event.origin!==location.origin||event.source!==frame.contentWindow)return;
  const screen=event.data?.screen;
  if(!['menu','settings','playing','complete'].includes(screen))return;
  document.body.dataset.screen=screen;
  el('bar').hidden=screen!=='menu';
  if(screen==='complete'){
    if(document.fullscreenElement)document.exitFullscreen();
    frame.remove();
    el('game').hidden=true;
    el('finish').hidden=false;
  }
});
