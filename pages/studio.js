const studio=el('studio'),url=new URL('viewer.html',location.href)
url.search=location.search
url.searchParams.set('scene',studio.dataset.scene)
if(matchMedia('(prefers-reduced-motion:reduce)').matches)url.searchParams.set('paused','1')
studio.onload=()=>{
 const win=studio.contentWindow,doc=win.document
 if(!win.VIEWER?.gl||doc.getElementById('error')?.textContent){
  el('poster').hidden=false
  const note=document.createElement('p')
  note.textContent='Live rendering unavailable on this device. The preview and source are still available.'
  studio.replaceWith(note);return
 }
 el('poster').hidden=true
 new ResizeObserver(()=>studio.style.height=Math.ceil(doc.body.getBoundingClientRect().height)+'px').observe(doc.body)
 el('share').textContent='Share settings'
 const embed=document.createElement('button')
 embed.textContent='Copy embed'
 el('share').after(embed)
 embed.onclick=()=>{
  const permalink=window.shareURL()
  const src=new URL('viewer.html',permalink)
  src.search=new URL(permalink).search
  src.searchParams.set('scene',studio.dataset.scene)
  src.searchParams.set('paused','1')
  const frame=document.createElement('iframe')
  frame.src=src.href;frame.title=studio.title;frame.loading='lazy'
  frame.style.cssText='width:100%;height:620px;border:0;border-radius:12px'
  const credit=document.createElement('a')
  credit.href=permalink
  credit.textContent=document.querySelector('h1').textContent+' · Shader Skills by Gökay Aydoğan'
  clip(frame.outerHTML+'\n'+credit.outerHTML)
 }
 window.shareURL=()=>{
  const u=new URL(location.pathname,location.origin),s=win.VIEWER_API.getState()
  for(const [k,v] of Object.entries({...win.VIEWER.parameters,mode:s.mode,quality:s.quality}))
   if(Number.isFinite(v))u.searchParams.set(k,v)
  if(doc.getElementById('play').textContent==='Play')u.searchParams.set('paused','1')
  return u.href
 }
}
studio.src=url;studio.hidden=false
