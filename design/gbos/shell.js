// Local design study. System actions are simulated and all state is per page.
const $ = s => document.querySelector(s)
const desk = $('#desktop'), panel = $('#panel')
const icon = name => '<i aria-hidden="true">'+name+'</i>'
const action = (name, glyph, label=name) => '<button data-open="'+name+'" title="'+label+'" aria-label="'+label+'">'+icon(glyph)+'</button>'
const markUrl = id => {
 const file = 'logo-'+id+'.png'
 return typeof embeddedMarks === 'undefined' ? 'assets/'+file : embeddedMarks[file]
}
const logo = id => '<span class="icon '+id+'">'+(id==='gemini'?'':id==='editor'?icon('edit_square'):'<img alt="" src="'+markUrl(id)+'">')+'</span>'
const apps={gemini:'Gemini',chrome:'Chrome',gmail:'Gmail',calendar:'Calendar',files:'Files',youtube:'YouTube',photos:'Photos',play:'Play Store',editor:'Notes',google:'Google',maps:'Maps',drive:'Drive',meet:'Meet'}
const pins=Object.keys(apps).slice(0,8), running=new Set(['chrome','files','editor'])
let current='', noticeTimer, selected='wifi', edits=[], dragged
const level={Brightness:40.5,Volume:0}
const spec={
 wifi:['wifi','Wi-Fi','Networks available'],bluetooth:['bluetooth_disabled','Bluetooth'],
 cast:['cast','Cast','No Wi-Fi or Ethernet'],record:['screen_record','Screen record','Start'],
 modes:['do_not_disturb_on','Modes'],share:['sync','Quick Share'],
 saver:['battery_saver','Battery Saver'],mic:['mic','Microphone access'],camera:['videocam','Camera access'],
 note:['chat','Note-taking'],dark:['contrast','Dark theme'],flash:['flashlight_on','Flashlight'],
 rotate:['screen_rotation','Auto-rotate'],alarm:['alarm','Alarm'],dnd:['notifications_off','Do not disturb']
}
const initial=Object.keys(spec).slice(0,11)
const state=new Set(['mic','camera'])
let order=initial.slice(), wide=new Set(initial.slice(0,6))
function resize(){
 const compact=innerWidth<700
 desk.classList.toggle('compact',compact)
 desk.style.zoom=compact?Math.min(1,innerWidth/468):Math.min(1,Math.max(.65,innerHeight/1020),innerWidth/1060)
}
onresize=resize
resize()
function notify(message){
 const notice=$('output')
 notice.textContent=message
 notice.hidden=false
 clearTimeout(noticeTimer)
 noticeTimer=setTimeout(()=>notice.hidden=true,2300)
}
// Keep the launcher reachable even when the app strip overflows.
const shelf = $('nav')
const strip = $('#strip')
const launcher = $('#launcher')
const before = $('#earlier')
const after = $('#later')
let activeApp = 'chrome'
let unread = 0
let menuAnchor
let dragPin
const titles = {chrome:'New tab', files:'Downloads', editor:'Untitled note'}

function syncShelf() {
 const overflow = strip.scrollWidth > shelf.clientWidth - launcher.offsetWidth - $('#overview').offsetWidth - 46
 shelf.classList.toggle('overflow', overflow)
 before.disabled = strip.scrollLeft < 1
 after.disabled = strip.scrollLeft + strip.clientWidth >= strip.scrollWidth - 1
 if (current === 'appMenu') positionMenu()
}
new ResizeObserver(syncShelf).observe(desk)
strip.onscroll = syncShelf
strip.onwheel = e => {
 if (strip.scrollWidth <= strip.clientWidth || Math.abs(e.deltaX) >= Math.abs(e.deltaY)) return
 e.preventDefault()
 strip.scrollLeft += e.deltaY
}
before.onclick = () => strip.scrollBy({left:-strip.clientWidth * .8,behavior:'smooth'})
after.onclick = () => strip.scrollBy({left:strip.clientWidth * .8,behavior:'smooth'})

function shelfButton(id) {
 return strip.querySelector('[data-shelf="'+id+'"]')
}
function taskbar(reveal) {
 const oldOffset = strip.scrollLeft
 const focus = document.activeElement?.dataset.shelf
 strip.replaceChildren()
 const others = [...running].filter(id => !pins.includes(id))
 for (const id of [...pins,...others]) {
  if (id === others[0] && pins.length) strip.insertAdjacentHTML('beforeend','<em aria-hidden="true"></em>')
  const b = document.createElement('button')
  const count = id === 'gmail' ? unread : 0
  const status = id === activeApp ? 'Focused' : running.has(id) ? 'Running' : ''
  b.dataset.shelf = id
  b.title = apps[id]
  b.setAttribute('aria-label', [apps[id],status,count ? count+' unread' : ''].filter(Boolean).join(', '))
  b.classList.toggle('running',running.has(id))
  if (id === activeApp) b.setAttribute('aria-current','true')
  b.innerHTML = logo(id) + (count ? '<span class="badge">'+count+'</span>' : '')
  b.onclick = () => {
   if (activeApp === id) {
    activeApp = null
    hide()
    taskbar()
    notify(apps[id]+' minimised')
   } else launch(id)
  }
  b.onauxclick = event => {
   if (event.button === 1 && running.has(id)) closeApp(id)
  }
  b.oncontextmenu = event => {event.preventDefault(); appMenu(id)}
  b.draggable = pins.includes(id)
  const image = b.querySelector('img')
  if (image) image.draggable = false
  b.ondragstart = e => {
   dragPin = id
   e.dataTransfer.effectAllowed = 'move'
   e.dataTransfer.setData('text/plain',apps[id])
   b.classList.add('dragging')
  }
  b.ondragover = e => {
   if (!dragPin || id === dragPin || !pins.includes(id)) return
   e.preventDefault()
   b.dataset.insert = pins.indexOf(dragPin) < pins.indexOf(id) ? 'after' : 'before'
  }
  b.ondragleave = () => delete b.dataset.insert
  b.ondrop = e => {
   e.preventDefault()
   if (dragPin && pins.includes(id)) movePin(dragPin,pins.indexOf(id))
   dragPin = null
  }
  b.ondragend = () => {
   dragPin = null
   b.classList.remove('dragging')
   strip.querySelectorAll('[data-insert]').forEach(el => delete el.dataset.insert)
  }
  strip.append(b)
 }
 syncShelf()
 strip.scrollLeft = oldOffset
 if (focus) shelfButton(focus)?.focus({preventScroll:true})
 if (reveal) shelfButton(reveal)?.scrollIntoView({inline:'nearest',block:'nearest'})
 syncShelf()
}
function movePin(id, target) {
 const from = pins.indexOf(id)
 if (from < 0 || target < 0 || target >= pins.length) return
 pins.splice(target,0,...pins.splice(from,1))
 taskbar(id)
}
shelf.onkeydown = event => {
 const buttons = [launcher,$('#overview'),...strip.querySelectorAll('button')]
 const index = buttons.indexOf(event.target)
 if (index < 0) return
 const step = {ArrowLeft:-1,ArrowRight:1}[event.key]
 if (step && event.shiftKey) {
  event.preventDefault()
  const id = event.target.dataset.shelf
  movePin(id,pins.indexOf(id)+step)
  return
 }
 const target = step ? buttons[index+step] : event.key === 'Home' ? launcher : event.key === 'End' ? buttons.at(-1) : null
 if (target) {
  event.preventDefault()
  target.focus()
  target.scrollIntoView({inline:'nearest',block:'nearest'})
 }
}
function positionMenu() {
 const anchor = shelfButton(menuAnchor) || launcher
 const rect = anchor.getBoundingClientRect()
 const x = (rect.left + rect.width/2) / Number(desk.style.zoom)
 panel.style.left = Math.max(12,Math.min(x - panel.offsetWidth/2, desk.clientWidth - panel.offsetWidth - 12))+'px'
}
function appMenu(id) {
 menuAnchor = id
 const pinned = pins.includes(id)
 const open = running.has(id)
 setView('appMenu',
  '<div class="app-heading">'+logo(id)+'<span>'+apps[id]+(open?'<small>'+(titles[id]||'Running')+'</small>':'')+'</span></div>'+
  '<button id="activate">'+icon('open_in_new')+(open?'Switch to app':'Open')+'</button>'+
  '<button id="pin">'+icon(pinned?'keep_off':'keep')+(pinned?'Unpin from taskbar':'Pin to taskbar')+'</button>'+
  (open?'<button id="closeApp">'+icon('close')+'Close app</button>':''))
 positionMenu()
 $('#activate').onclick = () => launch(id)
 $('#pin').onclick = () => {
  pinned ? pins.splice(pins.indexOf(id),1) : pins.push(id)
  hide()
  taskbar(id)
  ;(shelfButton(id)||launcher).focus({preventScroll:true})
 }
 if (open) $('#closeApp').onclick = () => closeApp(id)
 $('#activate').focus({preventScroll:true})
}
function closeApp(id) {
 running.delete(id)
 if (activeApp === id) activeApp = null
 hide()
 taskbar()
}
function launch(id) {
 running.add(id)
 activeApp = id
 if (id === 'gmail') unread = 0
 taskbar(id)
 if (id === 'calendar') show('calendar')
 else if (id === 'editor') show('notes')
 else {hide(); notify(apps[id]+' · App preview')}
}
$('#items').innerHTML=[[39.1,8,'New folder'],[50,8,'New folder (1)'],[6.5,33.9,'New folder (3)'],[17.4,33.9,'New folder (2)'],[6.5,59.6,'Play Store'],[17.4,59.6,'Google']].map(([x,y,label],i)=>
 '<button style="left:'+x+'%;top:'+y+'%" data-open="'+(i<4?'folder':i===4?'play':'apps')+'">'+(i<4?icon('folder'):i===4?logo('play'):'<div class="group">'+['youtube','maps','google'].map(logo).join('')+'</div>')+label+'</button>').join('')
taskbar()
const head=(title,back='quick')=>'<div class="hd">'+action(back,'arrow_back','Back')+title+action('settings','settings','Settings')+'</div>'
function slider(label){
 return '<div class="level"><label class="track">'+icon(label==='Brightness'?'brightness_6':'volume_off')+'<input type="range" min="0" max="100" step=".5" aria-label="'+label+'" value="'+level[label]+'"></label>'+(label==='Volume'?action('audio','more_vert','Audio devices').replace('<button','<button class="more"'):'')+'</div>'
}
function tracks(){
 for(const input of panel.querySelectorAll('input[type=range]')){
  input.oninput=()=>{
   const name=input.getAttribute('aria-label'), v=level[name]=Number(input.value)
   input.parentNode.style.setProperty('--v','calc('+v+'% + '+(2-v*.04)+'px)')
   input.setAttribute('aria-valuetext',v+'%')
   input.title=v+'%'
   const glyph=input.previousElementSibling
   glyph.style.color=v>93?'var(--on)':'var(--ink)'
   if(name==='Volume')glyph.innerHTML=v>50?'volume_up':v?'volume_down':'volume_off'
  }
  input.oninput()
 }
}
function tiles(edit=false){
 return '<div class="tiles">'+order.map(id=>{
  const [glyph,title,sub]=spec[id], on=state.has(id)
  const disabled=!edit&&(id==='saver'||id==='cast'&&!state.has('wifi'))
  const button='<button title="'+title+'" aria-label="'+title+'" aria-pressed="'+on+'" '+(disabled?'disabled':'')+' data-toggle="'+id+'">'+icon(id==='bluetooth'&&on?'bluetooth':glyph)+'</button>'
  if(edit)return '<button class="tile '+(wide.has(id)?'wide ':'')+(selected===id?'selected':'')+'" data-id="'+id+'" draggable="true" aria-label="'+title+'" aria-pressed="'+(selected===id)+'">'+icon(glyph)+(wide.has(id)?'<span>'+title+'</span>':'')+'</button>'
  const info=on?(id==='wifi'?'Home':id==='record'?'Stop':'On'):sub
  const text='<button data-detail="'+id+'" '+(disabled?'disabled':'')+'>'+title+(info&&!edit?'<small>'+info+'</small>':'')+'</button>'
  return '<div class="tile '+(wide.has(id)?'wide ':'')+(on?'on ':'')+(disabled?'disabled ':'')+'" data-id="'+id+'">'+button+(wide.has(id)?text:'')+'</div>'
 }).join('')+'</div>'
}
function setView(view,content){
 current=view;panel.style.left='';panel.className=view;panel.hidden=false;panel.innerHTML=content;panel.scrollTop=0
 launcher.setAttribute('aria-expanded', String(!!$('#filter')))
 $('#bell').classList.toggle('open',view==='notifications')
 tracks()
}
function hide(){launcher.setAttribute('aria-expanded','false');panel.style.left='';current='';panel.hidden=true;$('#bell').classList.remove('open')}
function quick(){
 setView('quick','<div class="tools">'+action('edit','edit','Edit tiles')+action('settings','settings','Settings')+'<button class="power" data-open="power" title="Power" aria-label="Power">'+icon('power_settings_new')+icon('expand_more')+'</button></div>'+slider('Brightness')+slider('Volume')+tiles())
}
function toggle(id){
 if(id==='note'){show('notes');return}
 state.has(id)?state.delete(id):state.add(id)
 desk.classList.toggle('dark',state.has('dark'))
 if(id==='record')notify('Screen recording · Simulation only')
 quick()
}
function change(fn){
 edits.push([order.slice(),new Set(wide),selected]);fn();edit()
}
function edit(){
 const scrollTop=current==='edit'?panel.scrollTop:0
 const pool=Object.keys(spec).filter(id=>!order.includes(id))
 const pos=order.indexOf(selected)
 setView('edit','<div class="hd">'+action('quick','arrow_back','Done')+'Edit tiles'+action('undo','undo','Undo')+'</div>'+tiles(true)+
 '<div class="row">'+(pos<0?'':'<button id="moveLeft">Earlier</button><button id="moveRight">Later</button><button id="size">'+(wide.has(selected)?'Compact':'Wide')+'</button><button id="remove">Remove</button>')+'</div><h4>Add tiles</h4><div class="row">'+pool.map(id=>'<button data-add="'+id+'">+ '+spec[id][1]+'</button>').join('')+'</div><h4><button id="reset">Reset to default</button></h4>')
 panel.scrollTop=scrollTop
 function move(from,to){if(from>=0&&to>=0&&to<order.length&&from!==to)change(()=>order.splice(to,0,...order.splice(from,1)))}
 for(const tile of panel.querySelectorAll('.tile')){
  tile.onclick=e=>{
   e.stopPropagation()
   selected=tile.dataset.id
   edit()
   panel.querySelector('.tile.selected').focus({preventScroll:true})
  }
  tile.ondragstart=()=>dragged=tile.dataset.id
  tile.ondragover=e=>e.preventDefault()
  tile.ondrop=e=>{e.preventDefault();move(order.indexOf(dragged),order.indexOf(tile.dataset.id))}
 }
 if(pos>=0){
  $('#moveLeft').onclick=()=>move(pos,pos-1)
  $('#moveRight').onclick=()=>move(pos,pos+1)
  $('#size').onclick=()=>change(()=>wide.has(selected)?wide.delete(selected):wide.add(selected))
  $('#remove').onclick=()=>change(()=>{order.splice(pos,1);selected=order[0]})
 }
 $('#reset').onclick=()=>change(()=>{order=initial.slice();wide=new Set(initial.slice(0,6));selected='wifi'})
}
function drawer(){
 setView('drawer','<input id="filter" type="search" placeholder="Search apps" aria-label="Search apps"><div class="apps"></div>')
 const field=$('#filter')
 field.oninput=()=>{
  $('.apps').innerHTML=Object.keys(apps).filter(id=>apps[id].toLowerCase().includes(field.value.toLowerCase())).map(id=>'<button data-app="'+id+'">'+logo(id)+apps[id]+'</button>').join('')||'No apps found'
 }
 field.oninput();field.focus()
 field.onkeydown=e=>{if(e.key==='Enter')$('.apps button')?.click()}
}
const messages=[['settings','Device Setup','Finish setting up your device'],['usb','USB debugging connected','Select to disable USB debugging.'],['battery_charging_full','Charging this device','Battery at 87%']]
function show(id){
 if(!id)return hide()
 switch(id){
 case 'overview':return setView('overview','<h4>Open windows</h4>'+([...running].map(id=>'<button class="card" data-app="'+id+'">'+logo(id)+apps[id]+'</button>').join('')||'<h4>No open windows</h4>'))
 case 'quick':return quick()
 case 'apps':return drawer()
 case 'edit':return edit()
 case 'undo':if(edits.length)[order,wide,selected]=edits.pop();return edit()
 case 'play':return launch(id)
 case 'folder':setView('drawer',head('New folder','')+'<h4>Empty folder</h4>');break
 case 'audio':setView(id,head('Volume')+'<h4>Output</h4><button class="card" data-open="outputs"><span><small>Audio will play on</small>This computer (internal)</span>'+icon('speaker')+'</button>'+slider('Volume')+'<h4>Input</h4><button class="card" data-toggle="mic"><span><small>Current mic is</small>'+(state.has('mic')?'This computer (internal)':'Access blocked')+'</span>'+icon('mic')+'</button><h4>Effects</h4><div class="row"><button data-effect>Noise cancellation</button><button data-effect>Spatial audio</button></div>');break
 case 'outputs':setView(id,head('Output','audio')+'<button class="card" data-open="audio">This computer (internal) ✓</button>');break
 case 'power':setView(id,head('Power')+['Lock','Sign out','Restart','Power off'].map(t=>'<button class="entry" data-demo>'+t+'</button>').join(''));break
 case 'settings':setView(id,head('Settings')+['wifi','bluetooth','audio','edit'].map((v,i)=>'<button class="entry" data-open="'+v+'">'+['Wi-Fi','Bluetooth','Volume','Quick Settings'][i]+'</button>').join(''));break
 case 'calendar':setView(id,head('May 2026','')+'<div style="display:grid;grid-template-columns:repeat(7,1fr);text-align:center;line-height:43px">'+['M','T','W','T','F','S','S','','','','',...Array.from({length:31},(_,i)=>i+1)].map(x=>'<span style="'+(x===11?'background:var(--active);color:var(--on);border-radius:25px':'')+'">'+x+'</span>').join('')+'</div>');panel.style.left='24px';break
 case 'notifications':$('#bell').classList.toggle('empty',!messages.length);setView(id,(!messages.length?'<h4>No notifications</h4>':'')+messages.map(([ic,title,body],i)=>(ic==='battery_charging_full'?'<h4>Silent</h4>':'')+'<div class="card '+(i?'':'strong')+'">'+icon(ic)+'<span>'+title+'<small>'+body+'</small></span><button data-clear="'+i+'" title="Dismiss">'+icon('close')+'</button></div>').join('')+'<div class="row">'+action('history','history','History')+'<button data-clear="all">Clear all</button></div>');break
 case 'notes':setView(id,head('Notes')+'<textarea aria-label="Note" placeholder="New note" rows="6"></textarea>');break
 case 'history':setView(id,head('History','notifications')+'<h4>No earlier notifications</h4>');break
 case 'magic':return notify('Assistant · Preview only')
 default:if(spec[id])setView(id,head(spec[id][1])+'<button class="card" data-toggle="'+id+'">'+icon(spec[id][0])+'<span>'+spec[id][1]+'</span>'+(state.has(id)?'On':'Off')+'</button>'+(id==='wifi'?'<h4>Available networks</h4><button class="card" data-toggle="wifi">Home</button>':''))
 }
}
document.addEventListener('click',event=>{
 const b=event.target.closest('button')
 if(!b){if(!panel.contains(event.target))hide();return}
 const d=b.dataset
 if('open'in d){if(d.open===current||d.open==='apps'&&$('#filter')&&!panel.hidden)hide();else show(d.open)}
 else if(d.toggle)toggle(d.toggle)
 else if(d.detail)show(d.detail)
 else if(d.app)launch(d.app)
 else if(d.add)change(()=>{order.push(d.add);selected=d.add})
 else if('demo'in d){hide();notify(b.textContent+' · Preview only')}
 else if('effect'in d)b.classList.toggle('selected')
 else if(d.clear){d.clear==='all'?messages.splice(0):messages.splice(+d.clear,1);show('notifications')}
})
document.addEventListener('contextmenu',e=>{
 const app=e.target.closest('[data-app]')
 if(app){e.preventDefault();appMenu(app.dataset.app)}
})
document.addEventListener('keydown',e=>{
 if(e.key==='Escape' && current==='appMenu'){
  hide()
  ;(shelfButton(menuAnchor)||launcher).focus()
  return
 }
 if(e.key==='Escape')current&& !['drawer','notifications','quick','calendar'].includes(current)?quick():hide()
 if(e.target.matches('input,textarea'))return
 if(e.key==='q')show('quick')
 if(e.key==='n')show('notifications')
 if(e.key==='/'){e.preventDefault();drawer()}
})
show(new URLSearchParams(location.search).get('view')||'quick')
