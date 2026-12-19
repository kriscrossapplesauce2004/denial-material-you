// Keep the launcher reachable even when the app strip overflows.
const shelf = $('nav')
const strip = $('#strip')
const launcher = $('#launcher')
const before = $('#earlier')
const after = $('#later')
let activeApp = 'chrome'
let unread = 3
let menuAnchor
let dragPin
const titles = {chrome:'New tab', files:'Downloads', editor:'Untitled note'}

function syncShelf() {
 const overflow = strip.scrollWidth > shelf.clientWidth - launcher.offsetWidth - 32
 shelf.classList.toggle('overflow', overflow)
 before.disabled = strip.scrollLeft < 1
 after.disabled = strip.scrollLeft + strip.clientWidth >= strip.scrollWidth - 1
 if (current === 'appMenu') positionMenu()
}
new ResizeObserver(syncShelf).observe(shelf)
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
 const buttons = [launcher,...strip.querySelectorAll('button')]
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
