'use strict';
/* =====================================================================
   Denial Converge — one shell from keyboard phone to desktop.
   Tinted Glass: liquid lenses tinted by the wallpaper's Material scheme.
   ===================================================================== */
const ICON = __ICONMAP__;
const MISSING = new Set();
const ic = n => { const c = ICON[n]; if (!c) MISSING.add(n); return c || ''; };
const I = (n, cls = '') => `<span class="ms ${cls}">${ic(n)}</span>`;
const $ = (s, r = document) => r.querySelector(s), $$ = (s, r = document) => [...r.querySelectorAll(s)];
const hydrate = (r = document) => $$('[data-i]', r).forEach(e => { e.textContent = ic(e.dataset.i); e.classList.add('ms'); });
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const esc = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const store = { get(k, d) { try { const v = localStorage.getItem('dcv.' + k); return v == null ? d : JSON.parse(v); } catch { return d; } }, set(k, v) { try { localStorage.setItem('dcv.' + k, JSON.stringify(v)); } catch { } } };
const raf = () => new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r)));
const pad2 = n => String(n).padStart(2, '0');
const mmss = s => `${Math.floor(s / 60)}:${pad2(Math.floor(s % 60))}`;

/* ---------------------------------------------------------------- springs → CSS linear() */
function spring(k, z) {
  const w = Math.sqrt(k), wd = w * Math.sqrt(Math.max(1e-6, 1 - z * z));
  const f = t => z < 1 ? 1 - Math.exp(-z * w * t) * (Math.cos(wd * t) + z * w / wd * Math.sin(wd * t)) : 1 - Math.exp(-w * t) * (1 + w * t);
  let dur = 0.1; for (let t = 0; t < 3; t += 1 / 120) { if (Math.abs(1 - f(t)) > 0.002) dur = t + 1 / 120; }
  const n = clamp(Math.round(dur * 50), 12, 70), pts = [];
  for (let i = 0; i <= n; i++) pts.push(i === n ? 1 : +f(i / n * dur).toFixed(4));
  return [`linear(${pts.join(',')})`, Math.round(dur * 1000)];
}
(function setSprings() {
  const r = document.documentElement.style;
  for (const [n, [k, z]] of Object.entries({ sp: [560, .84], spf: [1300, .86], spb: [400, .6], fx: [1700, 1] })) {
    const [e, d] = spring(k, z); r.setProperty(`--${n}-e`, e); r.setProperty(`--${n}-d`, d + 'ms');
  }
})();
const SPD = () => parseInt(getComputedStyle(document.documentElement).getPropertyValue('--sp-d')) || 350;

/* ---------------------------------------------------------------- expressive shapes (same point count, so they morph) */
const SHAPES = {};
function shape(kind) {
  if (SHAPES[kind]) return SHAPES[kind];
  const N = 72, pts = [];
  for (let i = 0; i < N; i++) {
    const a = i / N * Math.PI * 2 - Math.PI / 2, c = Math.cos(a), s = Math.sin(a); let r = 1;
    if (kind === 'cookie9') r = .9 + .1 * Math.cos(9 * (a + Math.PI / 2));
    else if (kind === 'cookie12') r = .93 + .07 * Math.cos(12 * (a + Math.PI / 2));
    else if (kind === 'clover') r = .8 + .2 * Math.pow(Math.abs(Math.cos(2 * (a + Math.PI / 4))), .6);
    else if (kind === 'sunny') r = .9 + .1 * Math.cos(8 * a);
    else if (kind === 'flower') r = .84 + .16 * Math.pow(Math.abs(Math.cos(3 * a)), .8);
    else if (kind === 'squircle') r = Math.pow(Math.pow(Math.abs(c), 4) + Math.pow(Math.abs(s), 4), -1 / 4) * .98;
    else if (kind === 'square') r = Math.pow(Math.pow(Math.abs(c), 7) + Math.pow(Math.abs(s), 7), -1 / 7) * .98;
    r = Math.min(r, 1.0);
    pts.push(`${(50 + 50 * r * c).toFixed(2)}% ${(50 + 50 * r * s).toFixed(2)}%`);
  }
  return SHAPES[kind] = `polygon(${pts.join(',')})`;
}

/* ---------------------------------------------------------------- wallpapers */
const WALLS = [
  { name: 'Trails', img: true },
  { name: 'Ember', c: ['#2a1206', '#c45a1c', '#f3b06a', '#5b2410', '#ffdcae'] },
  { name: 'Tide', c: ['#04212a', '#0f6e78', '#62cbc4', '#0a3a52', '#c9fff6'] },
  { name: 'Bloom', c: ['#1c0a24', '#8d2f6d', '#ec93b9', '#3b1452', '#ffd6ec'] },
  { name: 'Moss', c: ['#0d180b', '#41702b', '#b1cc6e', '#1e3517', '#eef7c8'] },
  { name: 'Slate', c: ['#15171a', '#3b4046', '#8c939a', '#22262b', '#d9dde1'] },
];
function rng(seed) { return () => (seed = (seed * 16807) % 2147483647) / 2147483647; }
function mixHex(a, b, t) {
  const pa = [1, 3, 5].map(k => parseInt(a.slice(k, k + 2), 16)), pb = [1, 3, 5].map(k => parseInt(b.slice(k, k + 2), 16));
  return '#' + pa.map((v, k) => Math.round(v + (pb[k] - v) * t).toString(16).padStart(2, '0')).join('');
}
function paintWall(p, i) {
  const Wd = 1600, Ht = 1000, cv = document.createElement('canvas'); cv.width = Wd; cv.height = Ht; const x = cv.getContext('2d');
  const r = rng(97 + i * 131);
  const bg = x.createRadialGradient(Wd * .7, Ht * .35, 40, Wd * .6, Ht * .5, 1100);
  bg.addColorStop(0, mixHex(p.c[3], p.c[0], .2)); bg.addColorStop(1, mixHex(p.c[0], '#000000', .45));
  x.fillStyle = bg; x.fillRect(0, 0, Wd, Ht);
  const ribbons = [
    { a: [-120, 80 + r() * 140], c1: [320 + r() * 140, 220 + r() * 90], c2: [520 + r() * 140, 700], b: [1020 + r() * 180, 1120], d: [2.6, 1.4, 3.8, 4.6] },
    { a: [800 + r() * 160, -140], c1: [650 + r() * 90, 450], c2: [1100 + r() * 140, 980], b: [1780, 620 + r() * 140], d: [2.4, 2.8, 3, 2.6] }];
  if (i % 2) ribbons.push({ a: [-100, 880], c1: [500, 650 + r() * 70], c2: [1000, 950], b: [1750, 800], d: [1.8, 2, 1.8, 2.2] });
  const draw = (rb, n, alpha, width) => {
    for (let k = 0; k < n; k++) {
      const t = k / (n - 1), tw = Math.sin(t * Math.PI) * 30, d = rb.d;
      x.strokeStyle = mixHex(mixHex(p.c[1], p.c[2], t), p.c[4], Math.pow(Math.sin(t * Math.PI), 6) * .7);
      x.globalAlpha = alpha * (.35 + .65 * Math.sin(t * Math.PI)); x.lineWidth = width;
      x.beginPath(); x.moveTo(rb.a[0] + k * d[0] * .3, rb.a[1] + k * d[0]);
      x.bezierCurveTo(rb.c1[0] + k * d[1] + tw, rb.c1[1] + k * d[1] * .4, rb.c2[0] + k * d[2] * .6 - tw, rb.c2[1] + k * d[2] * .5, rb.b[0] + k * d[3], rb.b[1] + k * d[3] * .5);
      x.stroke();
    }
  };
  x.globalCompositeOperation = 'lighter';
  x.filter = 'blur(30px)'; for (const rb of ribbons) draw(rb, 18, .22, 20);
  x.filter = 'none'; for (const rb of ribbons) draw(rb, 80, .5, 1.1);
  x.globalCompositeOperation = 'source-over'; x.globalAlpha = 1;
  return cv;
}
const DENIAL_WALL = 'data:image/jpeg;base64,__DENIALWALL__';
const wallCanvases = [];
const wallURLs = WALLS.map((p, i) => { if (p.img) return DENIAL_WALL; const cv = paintWall(p, i); wallCanvases[i] = cv; return cv.toDataURL('image/jpeg', .88); });
const wallReady = new Promise(res => { const im = new Image(); im.onload = () => { const cv = document.createElement('canvas'); cv.width = 1600; cv.height = 900; cv.getContext('2d').drawImage(im, 0, 0, 1600, 900); wallCanvases[0] = cv; res(); }; im.onerror = res; im.src = DENIAL_WALL; });

/* ---------------------------------------------------------------- scheme (material-color-utilities) */
let M = null;
const S = { wall: store.get('wall', 0), variant: store.get('variant', 'tonalSpot'), mode: store.get('mode', 'dark'), contrast: store.get('contrast', 0), seed: 0xff8f7fd8 };
const VARIANTS = [['tonalSpot', 'Tonal Spot'], ['vibrant', 'Vibrant'], ['expressive', 'Expressive'], ['content', 'Content'], ['fidelity', 'Fidelity'], ['monochrome', 'Monochrome']];
const ROLES = ['primary', 'onPrimary', 'primaryContainer', 'onPrimaryContainer', 'secondary', 'onSecondary', 'secondaryContainer', 'onSecondaryContainer', 'tertiary', 'onTertiary', 'tertiaryContainer', 'onTertiaryContainer',
  'error', 'onError', 'errorContainer', 'onErrorContainer', 'surface', 'surfaceDim', 'onSurface', 'onSurfaceVariant', 'outline', 'outlineVariant', 'surfaceContainerLowest', 'surfaceContainerLow', 'surfaceContainer', 'surfaceContainerHigh', 'surfaceContainerHighest',
  'inverseSurface', 'inverseOnSurface', 'primaryFixedDim'];
const CSSVAR = { surfaceContainerLowest: 'sc-lowest', surfaceContainerLow: 'sc-low', surfaceContainer: 'sc', surfaceContainerHigh: 'sc-high', surfaceContainerHighest: 'sc-highest' };
const kebab = s => CSSVAR[s] || s.replace(/[A-Z]/g, m => '-' + m.toLowerCase());
const hex = argb => '#' + ((argb >>> 0) & 0xffffff).toString(16).padStart(6, '0');
const isDark = () => S.mode === 'dark' || (S.mode === 'auto' && matchMedia('(prefers-color-scheme: dark)').matches);
function makeScheme(variant, seed, dark, contrast) {
  const C = { tonalSpot: M.SchemeTonalSpot, vibrant: M.SchemeVibrant, expressive: M.SchemeExpressive, content: M.SchemeContent, fidelity: M.SchemeFidelity, monochrome: M.SchemeMonochrome }[variant];
  return new C(M.Hct.fromInt(seed), dark, contrast);
}
function rolesOf(scheme) { const o = {}; for (const r of ROLES) { const dc = M.MaterialDynamicColors[r]; if (dc) o[r] = M.hexFromArgb(dc.getArgb(scheme)); } return o; }
function applyScheme() {
  const dark = isDark(), root = document.documentElement;
  root.dataset.theme = dark ? 'dark' : 'light';
  root.style.setProperty('color-scheme', dark ? 'dark' : 'light');
  $('#seedchip').style.setProperty('--seed', hex(S.seed)); $('#seedchip span').textContent = 'seed ' + hex(S.seed).toUpperCase();
  if (!M) return;
  const scheme = makeScheme(S.variant, S.seed, dark, S.contrast);
  for (const [k, v] of Object.entries(rolesOf(scheme))) root.style.setProperty('--' + kebab(k), v);
  root.style.setProperty('--t-bg', M.hexFromArgb(scheme.neutralPalette.tone(dark ? 6 : 98)));
  root.style.setProperty('--t-fg', M.hexFromArgb(scheme.neutralPalette.tone(dark ? 90 : 15)));
  const art = (a, b) => `linear-gradient(135deg, ${M.hexFromArgb(scheme.tertiaryPalette.tone(a))}, ${M.hexFromArgb(scheme.primaryPalette.tone(b))})`;
  root.style.setProperty('--art', `radial-gradient(circle at 28% 22%, ${M.hexFromArgb(scheme.tertiaryPalette.tone(85))}, transparent 38%), radial-gradient(circle at 80% 85%, ${M.hexFromArgb(scheme.secondaryPalette.tone(55))}, transparent 50%), radial-gradient(circle at 75% 20%, ${M.hexFromArgb(scheme.primaryPalette.tone(70))}aa, transparent 40%), ${art(40, 20)}`);
  VCACHE.clear();
  syncHarness(); if (BOOTED) { renderSettings(); }
}
async function seedFromCanvas(cv) {
  const s = document.createElement('canvas'); s.width = 128; s.height = 80; const x = s.getContext('2d'); x.drawImage(cv, 0, 0, 128, 80);
  const d = x.getImageData(0, 0, 128, 80).data, px = [];
  for (let i = 0; i < d.length; i += 4) px.push((0xff << 24 | d[i] << 16 | d[i + 1] << 8 | d[i + 2]) >>> 0);
  return M.Score.score(M.QuantizerCelebi.quantize(px, 128), { desired: 1, fallbackColorARGB: 0xff4285f4, filter: true })[0] >>> 0;
}
async function setWall(i) {
  S.wall = i; store.set('wall', i);
  const url = `url(${wallURLs[i]})`;
  $('#wall').style.backgroundImage = url; $$('.lbg').forEach(e => e.style.backgroundImage = url);
  if (M) { await wallReady; S.seed = await seedFromCanvas(wallCanvases[i]); }
  applyScheme(); LG.soon();
}
const VCACHE = new Map();
function variantSwatches(v) {
  if (!M) return ['var(--primary)', 'var(--secondary)', 'var(--tertiary)', 'var(--sc-highest)'];
  if (VCACHE.has(v)) return VCACHE.get(v);
  const r = rolesOf(makeScheme(v, S.seed, isDark(), S.contrast));
  const o = [r.primary, r.secondaryContainer, r.tertiary, r.surfaceContainerHighest]; VCACHE.set(v, o); return o;
}

/* ---------------------------------------------------------------- device forms */
const FORMS = {
  phone: { name: 'Phone', icon: 'mobile', w: 412, h: 892, input: 'touch' },
  kbd: { name: 'Keyboard phone', icon: 'keyboard', w: 480, h: 480, input: 'keys' },
  pad: { name: 'Handheld', icon: 'sports_esports', w: 900, h: 412, input: 'pad' },
  fold: { name: 'Foldable', icon: 'devices_fold', w: 760, h: 840, input: 'touch' },
  tablet: { name: 'Tablet', icon: 'tablet', w: 1194, h: 834, input: 'touch' },
  laptop: { name: 'Laptop', icon: 'laptop_mac', w: 1440, h: 900, input: 'mouse' },
  desktop: { name: 'Desktop', icon: 'desktop_windows', w: 1920, h: 1080, input: 'mouse' },
};
const INPUTS = [['touch', 'Touch', 'touch_app'], ['mouse', 'Mouse', 'mouse'], ['keys', 'Keys', 'keyboard'], ['pad', 'Pad', 'sports_esports']];

/* ---------------------------------------------------------------- state */
const D = {
  form: 'phone', w: 412, h: 892, input: 'touch', size: 'compact', short: false,
  page: 1, app: null, split: null, ws: 1, launcher: false, lfull: false, shade: false, cal: false, overview: false,
  hubMode: 'open', hubPeek: false, lock: null, pin: '', ringOn: false, ringEl: null, alt: false, speed: false,
  bright: .8, vol: .55, large: false, q: '',
};
let BOOTED = false;
const scr = $('#scr'), dev = $('#dev');
let SC = 1;

/* ---------------------------------------------------------------- apps */
const APPS = {
  hub: { name: 'Hub', icon: 'inbox', shape: 'sunny', bg: 'var(--primary)', fg: 'var(--on-primary)' },
  files: { name: 'Files', icon: 'folder', shape: 'squircle', bg: 'var(--primary-container)', fg: 'var(--on-primary-container)', far: '3/4' },
  music: { name: 'Music', icon: 'music_note', shape: 'circle', bg: 'var(--tertiary-container)', fg: 'var(--on-tertiary-container)' },
  clock: { name: 'Clock', icon: 'timer', shape: 'cookie12', bg: 'var(--secondary-container)', fg: 'var(--on-secondary-container)' },
  notes: { name: 'Notes', icon: 'sticky_note_2', shape: 'square', bg: 'var(--tertiary)', fg: 'var(--on-tertiary)' },
  calc: { name: 'Calculator', icon: 'calculate', shape: 'clover', bg: 'var(--sc-highest)', fg: 'var(--primary)' },
  calendar: { name: 'Calendar', icon: 'calendar_month', shape: 'squircle', bg: 'var(--secondary)', fg: 'var(--on-secondary)' },
  photos: { name: 'Photos', icon: 'photo_library', shape: 'flower', bg: 'var(--tertiary-container)', fg: 'var(--on-tertiary-container)' },
  settings: { name: 'Settings', icon: 'settings', shape: 'cookie9', bg: 'var(--secondary-container)', fg: 'var(--on-secondary-container)' },
  terminal: { name: 'Terminal', icon: 'terminal', shape: 'square', bg: 'var(--inverse-surface)', fg: 'var(--inverse-on-surface)' },
  game: { name: 'Starlane', icon: 'sports_esports', shape: 'squircle', bg: 'var(--tertiary)', fg: 'var(--on-tertiary)' },
};
const GRID = ['hub', 'files', 'music', 'clock', 'notes', 'calendar', 'photos', 'calc', 'settings', 'terminal'];
const PINNED = ['files', 'music', 'notes', 'clock', 'settings'];
const GAMES = [['Starlane', 'game', 0], ['Tidewalk', 'game', 2], ['Moss & Ember', 'game', 4], ['Bloom Rally', 'game', 3]];
const aic = (id, extra = '') => { const a = APPS[id]; return `<span class="aic ${extra}" style="--ai-bg:${a.bg};--ai-fg:${a.fg};--clip:${shape(a.shape)}">${I(a.icon)}</span>`; };

/* ---------------------------------------------------------------- live data */
const L = {
  music: { playing: true, pos: 71, idx: 0 },
  tracks: [['Night Swim', 'Lowtide', 214], ['Glass Harbour', 'Lowtide', 188], ['Paper Moons', 'Vela Ross', 245], ['Undertow', 'Lowtide', 201], ['Slow Lights', 'Kite Theory', 232]],
  timer: { total: 300, left: 263, run: true },
  copy: { pct: 52, files: 24, need: false, done: false },
  notes: [
    { id: 'n1', title: 'Climbing', body: 'Bring the new shoes. Chalk is nearly out. Ask about the Thursday beginners slot for Sam.' },
    { id: 'n2', title: 'Release checklist', body: 'Captions screenshots\nGlass contrast pass\nHandheld focus order\nKeyboard shortcuts sheet' },
    { id: 'n3', title: 'Groceries', body: 'Oat milk, lemons, rice, coffee beans, basil' },
  ],
  noteSel: 'n1',
  calc: { e: '', r: '0', hist: [['128 × 3', '384'], ['1,920 ÷ 16', '120']] },
  setPage: 'look', filesPlace: 'Downloads',
  qs: { wifi: true, bt: false, dnd: false, flash: false, rot: false, saver: false, plane: false },
};
const T0 = Date.now();
const ago = m => T0 - m * 60000;

/* ---------------------------------------------------------------- Hub data */
const ACCTS = [
  { id: 'all', name: 'All', icon: 'inbox' }, { id: 'msg', name: 'Messages', icon: 'forum' }, { id: 'home', name: 'Personal', icon: 'mail' },
  { id: 'work', name: 'Work', icon: 'work' }, { id: 'call', name: 'Calls', icon: 'call' }, { id: 'cal', name: 'Invites', icon: 'event' }, { id: 'app', name: 'Updates', icon: 'notifications' }];
const acct = id => ACCTS.find(a => a.id === id);
let HUB = [
  { id: 'h1', a: 'msg', k: 'msg', from: 'Maya Chen', t: ago(6), unread: true, thread: [[0, 'Did you see the new route on the north wall?'], [1, 'The blue one? Looks brutal'], [0, 'Are we still on for climbing at 6? I booked the wall']] },
  { id: 'h2', a: 'work', k: 'mail', from: 'Theo Park', subj: 'Release notes draft', t: ago(31), unread: true, body: ['Hey,', 'I added the caption section and the new glass screenshots. Could you sanity check them before lunch? The handheld ones still show the old focus ring.', 'Thanks!'] },
  { id: 'h3', a: 'call', k: 'call', from: 'Mum', t: ago(48), unread: true, missed: true },
  { id: 'h4', a: 'cal', k: 'invite', from: 'Priya Natarajan', subj: 'Design review', when: 'Thursday, 14:00 to 15:00', where: 'Room 3 and online', t: ago(75), unread: true },
  { id: 'h5', a: 'msg', k: 'msg', from: 'Sam Okafor', t: ago(102), unread: false, thread: [[0, 'Photos from the weekend are up'], [1, 'Amazing, the lake one is my new wallpaper'], [0, 'Told you the light was perfect']] },
  { id: 'h6', a: 'home', k: 'mail', from: 'Riverside Bikes', subj: 'Your service is booked', t: ago(160), unread: false, body: ['Hi,', 'Your bike service is booked for Saturday at 10:00. Bring the bike in any time after 9.', 'See you then.'] },
  { id: 'h7', a: 'work', k: 'mail', from: 'Ana Ruiz', subj: 'Offsite agenda', t: ago(220), unread: false, flag: true, body: ['Team,', 'Draft agenda for the offsite is attached. Day one is planning, day two is building. Please add anything missing by Wednesday.', 'Ana'] },
  { id: 'h8', a: 'app', k: 'update', app: 'music', from: 'Music', subj: 'New release from Lowtide', t: ago(300), unread: false, act: [['Play', 'play_arrow']] },
  { id: 'h9', a: 'msg', k: 'msg', from: 'Jonas Weber', t: ago(60 * 20), unread: false, thread: [[1, 'Did you fix the build?'], [0, 'Yes, it was the font path'], [0, 'lol yes']] },
  { id: 'h10', a: 'call', k: 'call', from: 'Maya Chen', t: ago(60 * 22), unread: false, missed: false, dur: '4 min' },
  { id: 'h11', a: 'home', k: 'mail', from: 'City Library', subj: 'Two books due Friday', t: ago(60 * 26), unread: false, body: ['Hello,', 'Two of your books are due back on Friday. You can renew them once online.'] },
  { id: 'h12', a: 'work', k: 'mail', from: 'Theo Park', subj: 'Re: Handheld focus order', t: ago(60 * 28), unread: false, body: ['Agreed. L1 and R1 move between the Hub, frames and apps, and B always goes back.'] },
];
const H = { acct: 'all', filter: 'all', sel: null, det: false, replying: null, compose: false, via: 'msg', archived: [] };
const avColor = name => { const h = [...name].reduce((a, c) => a + c.charCodeAt(0), 0) % 3; return [['var(--primary-container)', 'var(--on-primary-container)'], ['var(--tertiary-container)', 'var(--on-tertiary-container)'], ['var(--secondary-container)', 'var(--on-secondary-container)']][h]; };
const initials = n => n.split(/\s+/).map(w => w[0]).join('').slice(0, 2).toUpperCase();
function avatar(it, size = 40) {
  const [bg, fg] = avColor(it.from);
  const inner = it.k === 'update' ? I(APPS[it.app]?.icon || 'notifications') : it.k === 'call' ? I(it.missed ? 'call_missed' : 'call_made') : esc(initials(it.from));
  return `<span class="av shape" style="width:${size}px;height:${size}px;--av-bg:${bg};--av-fg:${fg};--clip:${shape(it.unread ? 'cookie9' : 'circle')}">${inner}</span>`;
}
const fmtT = t => { const d = new Date(t), now = new Date(); return d.toDateString() === now.toDateString() ? `${pad2(d.getHours())}:${pad2(d.getMinutes())}` : d.toLocaleDateString('en-GB', { weekday: 'short' }); };
const unreadOf = a => HUB.filter(i => i.unread && (a === 'all' || i.a === a)).length;
function preview(it) {
  if (it.k === 'msg') { const m = it.thread[it.thread.length - 1]; return (m[0] ? 'You: ' : '') + m[1]; }
  if (it.k === 'mail') return it.body.slice(1).join(' ');
  if (it.k === 'call') return it.missed ? 'Missed call' : `Outgoing call, ${it.dur}`;
  if (it.k === 'invite') return `${it.when} · ${it.where}`;
  return it.body || '';
}

/* ---------------------------------------------------------------- windows */
let WSEQ = 0;
const WINS = [];
function newWin(app, f, ws = 1) { const w = { id: 'w' + (++WSEQ), app, ws, f: { ...f }, max: false, min: false, el: null, vis: false }; WINS.push(w); return w; }
newWin('files', { x: .015, y: .025, w: .56, h: .56 });
newWin('music', { x: .59, y: .025, w: .395, h: .5 });
newWin('notes', { x: .015, y: .61, w: .56, h: .37 });
newWin('clock', { x: .59, y: .55, w: .395, h: .43 });
newWin('terminal', { x: .1, y: .1, w: .6, h: .6 }, 2);
let ZORDER = ['w5', 'w4', 'w3', 'w1', 'w2'];
const winById = id => WINS.find(w => w.id === id);
const winOfApp = app => WINS.find(w => w.app === app);
const focusedWin = () => { for (let i = ZORDER.length - 1; i >= 0; i--) { const w = winById(ZORDER[i]); if (w && !w.min && (D.size !== 'expanded' || w.ws === D.ws)) return w; } return null; };

/* =====================================================================
   Layout: one fluid shell, three size classes, poured by springs
   ===================================================================== */
function metrics() {
  const { w, h, input } = D, touch = input !== 'mouse';
  // a handheld (pad, landscape, short) keeps the phone's flow: it is compact, laid out for thumbs and sticks
  const hand = input === 'pad' && h < 560 && w >= 600 && w < 1300;
  const size = hand ? 'compact' : w < 600 ? 'compact' : w < 1000 ? 'medium' : 'expanded';
  const short = h < 520;
  const sth = size === 'expanded' ? 0 : hand ? 26 : short ? 24 : 30;
  const tabh = hand ? 46 : 0;
  const barh = size === 'expanded' ? (touch ? 44 : 36) : 0;
  const navh = input === 'pad' ? 34 : size === 'compact' ? (short ? 50 : 66) : size === 'medium' ? 64 : 0;
  const openw = size === 'medium' ? Math.round(clamp(w * .42, 300, 380)) : 384;
  const mode = D.hubMode;
  let hubw;
  if (size === 'compact') hubw = w;
  else hubw = mode === 'wide' ? w : mode === 'rail' ? 84 : mode === 'min' ? 0 : openw;
  const hubpw = size === 'compact' ? w : mode === 'min' ? openw : hubw; // the pane keeps a real width when hidden, so it can peek
  return { size, hand, short, sth, tabh, barh, navh, hubw, hubpw, openw, caph: touch ? 44 : 36 };
}
let MX = metrics();
function layout(anim = true) {
  const m = MX = metrics();
  const sizeChanged = D.size !== m.size; D.size = m.size; D.short = m.short;
  if (m.size === 'expanded') { D.app = null; }
  if (m.size !== 'compact' && D.page !== 1) D.page = 1;
  const s = scr.style;
  s.width = D.w + 'px'; s.height = D.h + 'px';
  s.setProperty('--sth', m.sth + 'px'); s.setProperty('--barh', m.barh + 'px'); s.setProperty('--navh', m.navh + 'px');
  s.setProperty('--hubw', m.size === 'compact' ? '100%' : m.hubw + 'px'); s.setProperty('--hubpw', m.size === 'compact' ? '100%' : m.hubpw + 'px'); s.setProperty('--caph', m.caph + 'px'); s.setProperty('--tabh', m.tabh + 'px');
  s.setProperty('--page', D.page);
  const ds = scr.dataset;
  ds.size = m.size; ds.input = D.input; ds.form = D.form;
  toggleAttr(ds, 'short', m.short); toggleAttr(ds, 'app', !!D.app && m.size !== 'expanded'); toggleAttr(ds, 'launcher', D.launcher); toggleAttr(ds, 'lfull', D.lfull);
  toggleAttr(ds, 'shade', D.shade); toggleAttr(ds, 'cal', D.cal); toggleAttr(ds, 'overview', D.overview); toggleAttr(ds, 'hubwide', D.hubMode === 'wide' && m.size !== 'compact'); toggleAttr(ds, 'hubmin', D.hubMode === 'min' && m.size !== 'compact'); toggleAttr(ds, 'hubrail', D.hubMode === 'rail' && m.size !== 'compact'); toggleAttr(ds, 'hubpeek', D.hubPeek && D.hubMode === 'min' && m.size !== 'compact'); toggleAttr(ds, 'hand', m.hand); toggleAttr(ds, 'lock', !!D.lock); toggleAttr(ds, 'large', D.large);
  dev.dataset.form = D.form; dev.dataset.input = D.input;
  fitStage();
  placeWins(anim || sizeChanged);
  renderStatus(); renderTopbar(); renderNav(); renderFrames(); renderEdgeTab(); renderHandTabs();
  $('#scrubv').textContent = `${D.w} × ${D.h}`; $('#scrub').value = D.w;
  hint();
  LG.soon(); ringCheck();
}
function toggleAttr(ds, k, on) { if (on) ds[k] = ''; else delete ds[k]; }
function fitStage() {
  const stage = $('#stage'), avail = Math.min(stage.parentElement.clientWidth, 1432);
  const dw = dev.offsetWidth || D.w + 40, dh = dev.offsetHeight || D.h + 40;
  SC = Math.min(1, (avail - 40) / dw, (innerHeight * .86) / dh);
  dev.style.transform = `scale(${SC})`;
  stage.style.height = (dh * SC + 30) + 'px';
}
addEventListener('resize', () => fitStage());

/* windows placement per size class */
function workArea() { const m = MX; return { x: m.size === 'expanded' ? m.hubw : 0, y: m.barh, w: D.w - (m.size === 'expanded' ? m.hubw : 0), h: D.h - m.barh - m.navh }; }
function targetRect(w) {
  const m = MX;
  if (m.size === 'compact') return w.id === D.app ? { x: 0, y: m.sth, w: D.w, h: D.h - m.sth - m.navh } : null;
  if (m.size === 'medium') {
    if (!D.app || D.hubMode === 'wide') return null;
    const main = { x: m.hubw + 8, y: m.sth + 4, w: D.w - m.hubw - 16, h: D.h - m.sth - m.navh - 8 };
    const sp = D.split && winById(D.split) && D.split !== D.app ? D.split : null;
    if (w.id === D.app) return sp ? { ...main, w: (main.w - 8) / 2 } : main;
    if (w.id === sp) return { ...main, x: main.x + (main.w + 8) / 2, w: (main.w - 8) / 2 };
    return null;
  }
  if (w.ws !== D.ws || w.min) return null;
  const wa = workArea();
  if (w.max) return { ...wa };
  if (w.snap) return { x: wa.x + w.snap[0] * wa.w + 4, y: wa.y + w.snap[1] * wa.h + 4, w: w.snap[2] * wa.w - 8, h: w.snap[3] * wa.h - 8 };
  const f = w.f;
  const ww = clamp(f.w * wa.w, 300, wa.w), hh = clamp(f.h * wa.h, 220, wa.h);
  return { x: wa.x + clamp(f.x * wa.w, 0, wa.w - ww), y: wa.y + clamp(f.y * wa.h, 0, wa.h - hh), w: ww, h: hh };
}
function setRect(el, r) { Object.assign(el.style, { left: r.x + 'px', top: r.y + 'px', width: r.w + 'px', height: r.h + 'px' }); }
function placeWins(anim, from) {
  const fw = focusedWin();
  for (const w of WINS) {
    if (!w.el) buildWin(w);
    const r = targetRect(w), el = w.el;
    el.style.zIndex = 10 + ZORDER.indexOf(w.id);
    el.classList.toggle('focus', !!fw && fw.id === w.id);
    if (r) {
      if (!w.vis) {
        const src = (from && from[w.id]) || awayRect(w);
        el.classList.remove('anim', 'gone'); setRect(el, src); el.style.transform = '';
        el.offsetWidth; el.classList.add('anim'); el.classList.remove('going'); setRect(el, r); w.vis = true;
      } else {
        el.classList.toggle('anim', !!anim); el.classList.remove('going'); setRect(el, r);
      }
    } else if (w.vis) {
      w.vis = false; const to = (from && from[w.id]) || awayRect(w);
      el.classList.add('anim', 'going'); setRect(el, to);
      clearTimeout(w.gt); w.gt = setTimeout(() => { if (!w.vis) el.classList.add('gone'); }, SPD());
    } else el.classList.add('gone');
  }
}
/* where a hidden window lives: its frame, its bar pill or its taskbar icon */
function relRect(el) {
  if (!el) return null; const a = el.getBoundingClientRect(), b = scr.getBoundingClientRect();
  if (!a.width) return null;
  return { x: (a.left - b.left) / SC, y: (a.top - b.top) / SC, w: a.width / SC, h: a.height / SC };
}
function awayRect(w) {
  const m = MX; let r = null;
  if (m.size === 'expanded') r = relRect($(`#topbar [data-w="${w.id}"]`));
  else if (m.size === 'compact') { r = frameSlotRect(w); }
  else r = relRect($(`#navbar [data-app="${w.app}"]`)) || frameSlotRect(w);
  if (!r) r = { x: D.w / 2 - 20, y: D.h / 2 - 20, w: 40, h: 40 };
  return r;
}
function frameSlotRect(w) {
  // compute where the frame card sits on the Frames page, ignoring the page's current scroll offset
  const card = $(`#frames [data-w="${w.id}"] .fcard`); if (!card) return null;
  const r = relRect(card); if (!r) return null;
  if (MX.size === 'compact') r.x -= (1 - D.page) * D.w; // pane transform
  return r;
}

/* =====================================================================
   Window chrome and app bodies
   ===================================================================== */
function buildWin(w) {
  const a = APPS[w.app];
  const el = document.createElement('div');
  el.className = 'win gone'; el.dataset.w = w.id;
  el.innerHTML = `<div class="cap">
      <button class="capapp" data-act="capmenu" data-arg="${w.id}" title="${a.name} menu">${aic(w.app)}<span class="t">${a.name}</span>${I('expand_more', 'chev')}</button>
      <span class="sp"></span>
      <button class="ib" data-act="wmin" data-arg="${w.id}" title="Minimise">${I('remove')}</button>
      <button class="ib max" data-act="wmax" data-arg="${w.id}" title="Maximise. Hold for layouts">${I('crop_square')}</button>
      <button class="ib x" data-act="wclose" data-arg="${w.id}" title="Close">${I('close')}</button></div>
    <div class="handle"><button data-act="handlemenu" data-arg="${w.id}" title="Window options"><i></i></button></div>
    <div class="wbody"></div><div class="rsz"></div>`;
  $('#wins').appendChild(el); w.el = el;
  renderBody(w);
  wireWin(w);
}
function renderBody(w) {
  const b = $('.wbody', w.el); const fn = BODIES[w.app]; b.innerHTML = fn ? fn(w) : '';
  b.closest('.win').classList.toggle('settings', w.app === 'settings');
  hydrate(b); MOUNT[w.app]?.(b, w); drawWaves();
}
const refreshApp = app => WINS.filter(w => w.app === app && w.el).forEach(renderBody);
const abar = (w, title, extra = '') => `<div class="abar"><button class="ib back" data-act="home" title="Back">${I('arrow_back')}</button><div class="tt">${title}</div>${extra}</div>`;

const BODIES = {
  files(w) {
    const places = [['Recent', 'schedule'], ['Documents', 'description'], ['Downloads', 'download'], ['Pictures', 'image'], ['Music', 'music_note'], ['Projects', 'folder']];
    const items = { Downloads: [['Trails wallpapers', 0], ['Release notes.pdf', 1], ['Handheld focus.mp4', 1], ['Offsite agenda.pdf', 1], ['Fonts', 0], ['Photos import', 0]], Documents: [['Taxes', 0], ['Letters', 0], ['Lease.pdf', 1], ['Recipes', 0]], Pictures: [['Weekend', 0], ['Lake.jpg', 1], ['Screenshots', 0]] }[L.filesPlace] || [['Nothing new here', 1]];
    const c = L.copy;
    const card = c.done ? '' : c.need
      ? `<div class="copycard need">${I('error')}<div class="t"><b>2 photos already exist in Pictures</b>Keep both copies, or replace the old ones?</div><button class="btn sm out" data-act="copyfix" data-arg="keep">Keep both</button><button class="btn sm fill" data-act="copyfix" data-arg="replace">Replace</button></div>`
      : `<div class="copycard">${I('content_copy')}<div class="t"><b>Copying ${c.files} photos to Pictures</b><span data-live="copytxt">${Math.round(c.pct)}% · about a minute left</span><div class="lbar"><i data-live="copyp" style="--p:${c.pct}%"></i></div></div></div>`;
    return abar(w, 'Files', `<button class="ib" title="Search">${I('search')}</button><button class="ib" title="View">${I('grid_view')}</button>`) +
      `<div class="chiprow narrowonly">${places.map(([n]) => `<button class="chip" data-act="fplace" data-arg="${n}" aria-pressed="${n === L.filesPlace}">${n}</button>`).join('')}</div>
      <div class="split"><nav class="side">${places.map(([n, i]) => `<button class="nav ${n === L.filesPlace ? 'on' : ''}" data-act="fplace" data-arg="${n}">${I(i)}${n}</button>`).join('')}</nav>
      <div class="main scroll">${card}<div class="fgrid">${items.map(([n, f]) => `<button class="fi ${f ? 'doc' : ''}">${I(f ? 'description' : 'folder')}<span>${esc(n)}</span></button>`).join('')}</div></div></div>`;
  },
  music(w) {
    const [t, a, d] = L.tracks[L.music.idx];
    return abar(w, 'Music', `<button class="ib" title="Cast">${I('cast')}</button>`) +
      `<div class="music ${L.music.playing ? 'playing' : ''}"><div class="art"></div>
      <div class="mm"><div class="mt"><b>${t}</b><span class="sub">${a}</span></div>
      <div><canvas class="wave" data-h="28"></canvas><div class="times"><span data-live="mpos">${mmss(L.music.pos)}</span><span>${mmss(d)}</span></div></div>
      <div class="mctl"><button class="ib" title="Shuffle">${I('shuffle')}</button><button class="ib" data-act="mprev" title="Previous">${I('skip_previous', 'f')}</button>
      <button class="playb" data-act="mplay" title="Play or pause">${I(L.music.playing ? 'pause' : 'play_arrow')}</button>
      <button class="ib" data-act="mnext" title="Next">${I('skip_next', 'f')}</button><button class="ib" title="Repeat">${I('repeat')}</button></div>
      <div class="queue">${L.tracks.map((q, i) => `<button class="qrow ${i === L.music.idx ? 'on' : ''}" data-act="mtrack" data-arg="${i}"><i></i><span style="flex:1;text-align:left"><b>${q[0]}</b><br><span class="sub">${q[1]}</span></span><span class="sub">${mmss(q[2])}</span></button>`).join('')}</div></div></div>`;
  },
  clock(w) {
    const tm = L.timer;
    return abar(w, 'Timer', `<button class="ib" title="Alarms">${I('alarm')}</button>`) +
      `<div class="clockapp"><div class="dial"><svg viewBox="0 0 100 100"><circle cx="50" cy="50" r="45" fill="none" stroke="var(--sc-highest)" stroke-width="7"/>
      <circle data-live="timerp" cx="50" cy="50" r="45" fill="none" stroke="var(--primary)" stroke-width="7" stroke-linecap="round" pathLength="100" stroke-dasharray="100" stroke-dashoffset="${100 - tm.left / tm.total * 100}" style="transition:stroke-dashoffset .9s linear"/></svg>
      <div class="tm" data-live="timer">${mmss(tm.left)}</div></div>
      <div class="presets">${[1, 5, 10, 25].map(n => `<button class="chip" data-act="tpreset" data-arg="${n}">${n} min</button>`).join('')}</div>
      <div style="display:flex;gap:10px"><button class="btn out" data-act="treset">${I('replay')}Reset</button><button class="btn fill" data-act="trun">${I(tm.run ? 'pause' : 'play_arrow')}${tm.run ? 'Pause' : 'Start'}</button></div></div>`;
  },
  notes(w) {
    const n = L.notes.find(x => x.id === L.noteSel) || L.notes[0];
    return abar(w, 'Notes', `<button class="ib" data-act="nnew" title="New note">${I('edit_square')}</button>`) +
      `<div class="split"><nav class="side scroll" style="width:250px"><div class="nlist">${L.notes.map(x => `<button class="ncard ${x.id === n.id ? 'on' : ''}" data-act="nsel" data-arg="${x.id}"><b>${esc(x.title)}</b><span>${esc(x.body)}</span></button>`).join('')}</div></nav>
      <div class="ned scroll" contenteditable="true" spellcheck="false" data-note="${n.id}"><h2>${esc(n.title)}</h2>${esc(n.body).replace(/\n/g, '<br>')}</div></div>`;
  },
  calc(w) {
    const K = ['AC', '()', '%', '÷', '7', '8', '9', '×', '4', '5', '6', '−', '1', '2', '3', '+', '0', '.', '⌫', '='];
    const cls = k => k === '=' ? 'eq' : '÷×−+'.includes(k) ? 'op' : ['AC', '()', '%'].includes(k) ? 'fn' : '';
    return abar(w, 'Calculator') + `<div class="calc"><div class="calcm"><div class="cdisp"><div class="e" data-live="ce">${esc(L.calc.e)}</div><div class="r" data-live="cr">${esc(L.calc.r)}</div></div>
      <div class="ckeys">${K.map(k => `<button class="ck ${cls(k)}" data-act="ck" data-arg="${k}">${k}</button>`).join('')}</div></div>
      <div class="chist scroll"><span class="sub">History</span>${L.calc.hist.map(([e, r]) => `<div>${e}<b>${r}</b></div>`).join('')}</div></div>`;
  },
  calendar(w) { return abar(w, 'November', `<button class="ib" title="Today">${I('today')}</button>`) + `<div class="calapp scroll"><div>${monthGrid()}</div><div><div class="slabel">Up next</div>${agenda()}</div></div>`; },
  photos(w) {
    const tiles = Array.from({ length: 30 }, (_, i) => `<i style="background-image:url(${wallURLs[i % 6]});background-position:${(i * 37) % 100}% ${(i * 53) % 100}%"></i>`).join('');
    return abar(w, 'Photos', `<button class="ib" title="Search">${I('search')}</button>`) + `<div class="main scroll"><div class="slabel">This week</div><div class="pgrid">${tiles}</div></div>`;
  },
  terminal() {
    return `<div class="term scroll"><span class="c1">you@denial</span> <span class="c3">~</span> $ denial-plugins status
  <span class="c2">Material You</span>     active
  Tinted Glass     active
<span class="c1">you@denial</span> <span class="c3">~</span> $ uptime
 up 3 days, 2:14
<span class="c1">you@denial</span> <span class="c3">~</span> $ <span style="background:var(--t-fg)"> </span></div>`;
  },
  game() { return `<div class="game"><canvas class="gcv"></canvas><div class="hud">Starlane<small>Press Home for the quick menu</small></div></div>`; },
  settings(w) { return settingsHTML(); },
};
const MOUNT = {
  notes(b) {
    const ed = $('.ned', b); if (!ed) return;
    ed.addEventListener('input', () => { const n = L.notes.find(x => x.id === ed.dataset.note); if (!n) return; const h = $('h2', ed); n.title = (h?.textContent || 'Untitled').trim() || 'Untitled'; n.body = [...ed.childNodes].filter(x => x !== h).map(x => x.textContent).join('\n').trim(); $$('.ncard.on b', b).forEach(e => e.textContent = n.title); renderFrames(); });
  },
  game(b) { const cv = $('.gcv', b); if (cv) GAMECV.add(cv); },
};

/* calendar bits shared by the app and the clock flyout */
const EVENTS = [{ d: 20, t: '18:00', n: 'Climbing with Maya', p: 0 }, { d: 21, t: '10:00', n: 'Bike service', p: 1 }, { d: 23, t: '09:30', n: 'Offsite planning', p: 1 }, { d: 26, t: '14:00', n: 'Design review', p: 0 }];
function monthGrid() {
  const now = new Date(), y = now.getFullYear(), mo = now.getMonth(), first = (new Date(y, mo, 1).getDay() + 6) % 7, days = new Date(y, mo + 1, 0).getDate(), prev = new Date(y, mo, 0).getDate();
  let h = ['M', 'T', 'W', 'T', 'F', 'S', 'S'].map(d => `<div class="dw">${d}</div>`).join('');
  for (let i = 0; i < 42; i++) {
    const n = i - first + 1, o = n < 1 || n > days, dd = n < 1 ? prev + n : n > days ? n - days : n;
    if (i >= 35 && n > days && i % 7 === 0) break;
    h += `<button class="d ${o ? 'o' : ''} ${!o && dd === now.getDate() ? 'today' : ''} ${!o && EVENTS.some(e => e.d === dd) ? 'ev' : ''}">${dd}</button>`;
  }
  return `<div class="cal">${h}</div>`;
}
const agenda = () => `<div class="agenda">${EVENTS.map(e => `<div class="agi ${e.p ? 'p' : ''}"><i></i><div><b>${e.n}</b><span class="t">${e.d === new Date().getDate() ? 'Today' : 'Nov ' + e.d} · ${e.t}</span></div></div>`).join('')}</div>`;

/* ---------------------------------------------------------------- Settings (convergent list-detail) */
const SETS = [
  ['look', 'Look', 'Wallpaper, colour style, dark theme', 'palette', 'var(--primary-container)', 'var(--on-primary-container)'],
  ['hub', 'Hub', 'Accounts and what shows up', 'inbox', 'var(--tertiary-container)', 'var(--on-tertiary-container)'],
  ['lock', 'Lock screen', 'Always-on, PIN, Hub counts', 'lock', 'var(--secondary-container)', 'var(--on-secondary-container)'],
  ['wifi', 'Wi-Fi', 'Home network', 'wifi', 'var(--primary-container)', 'var(--on-primary-container)'],
  ['sound', 'Sound', 'Volume, Do not disturb', 'volume_up', 'var(--tertiary-container)', 'var(--on-tertiary-container)'],
  ['display', 'Display and text', 'Text size, bar size', 'text_fields', 'var(--secondary-container)', 'var(--on-secondary-container)'],
  ['about', 'About', 'Denial 0.6.7', 'info', 'var(--sc-highest)', 'var(--on-surface)'],
];
const PREF = { aod: true, lockCounts: true, convo: true, acc: { msg: true, home: true, work: true, call: true, cal: true, app: true } };
const sw = (on, act, arg = '') => `<button class="sw" role="switch" aria-checked="${on}" data-act="${act}" data-arg="${arg}" title="Switch"></button>`;
function settingsDetail(p) {
  if (p === 'look') return `<div class="slabel">Wallpaper</div><div class="wpick">${WALLS.map((x, i) => `<button aria-pressed="${i === S.wall}" data-act="swall" data-arg="${i}" title="${x.name}" style="background-image:url(${wallURLs[i]})"></button>`).join('')}</div>
    <div class="slabel">Colour style</div><div class="vpick">${VARIANTS.map(([v, n]) => { const c = variantSwatches(v); return `<button class="vcard" aria-pressed="${v === S.variant}" data-act="svar" data-arg="${v}"><span class="vsw">${c.map(x => `<i style="background:${x}"></i>`).join('')}</span>${n}</button>`; }).join('')}</div>
    <div class="slabel">Theme</div><div class="sgrp"><div class="sitem"><div class="t"><b>Dark theme</b><span class="sub">Easier on the eyes at night</span></div>${sw(isDark(), 'sdark')}</div>
    <div class="sitem"><div class="t"><b>More contrast</b><span class="sub">Stronger edges and text</span></div>${sw(S.contrast > 0, 'scontrast')}</div></div>`;
  if (p === 'hub') return `<div class="slabel">Show in the Hub</div><div class="sgrp">${ACCTS.slice(1).map(a => `<div class="sitem">${I(a.icon)}<div class="t"><b>${a.name}</b><span class="sub">${unreadOf(a.id)} new</span></div>${sw(PREF.acc[a.id], 'sacc', a.id)}</div>`).join('')}</div>
    <div class="sgrp"><div class="sitem"><div class="t"><b>Group by conversation</b><span class="sub">One row per person, not per message</span></div>${sw(PREF.convo, 'sconvo')}</div></div>`;
  if (p === 'lock') return `<div class="sgrp"><div class="sitem"><div class="t"><b>Always-on screen</b><span class="sub">Time and Hub counts while the screen is off</span></div>${sw(PREF.aod, 'saod')}</div>
    <div class="sitem"><div class="t"><b>Hub counts on the lock screen</b><span class="sub">How many new, per account. Never the text.</span></div>${sw(PREF.lockCounts, 'slcount')}</div></div>
    <button class="btn tonal" data-act="lock">${I('lock')}Lock now</button>`;
  if (p === 'wifi') return `<div class="sgrp"><div class="sitem"><div class="t"><b>Wi-Fi</b></div>${sw(L.qs.wifi, 'qt', 'wifi')}</div></div><div class="sgrp">${[['Home network', 'Connected', 1], ['Riverside Guest', 'Open', 0], ['Library', 'Saved', 0]].map(([n, s, on]) => `<div class="sitem wifi-row">${I('wifi', on ? 'f' : '')}<div class="t"><b>${n}</b><span class="sub">${on && L.qs.wifi ? 'Connected' : s}</span></div></div>`).join('')}</div>`;
  if (p === 'sound') return `<div class="slabel">Volume</div><div class="xsl" data-sl="vol" style="--v:${D.vol}"><div class="fl"></div>${I('volume_up')}</div>
    <div class="sgrp" style="margin-top:14px"><div class="sitem"><div class="t"><b>Do not disturb</b><span class="sub">The Hub still collects everything, quietly</span></div>${sw(L.qs.dnd, 'qt', 'dnd')}</div></div>`;
  if (p === 'display') return `<div class="sgrp"><div class="sitem"><div class="t"><b>Larger text</b><span class="sub">Across the Hub, apps and bars</span></div>${sw(D.large, 'slarge')}</div></div>
    <div class="slabel">Brightness</div><div class="xsl" data-sl="bright" style="--v:${D.bright}"><div class="fl"></div>${I('brightness_6')}</div>`;
  return `<div class="dcard"><div class="big">Denial</div><span class="sub">Version 0.6.7 · Material You · Tinted Glass</span></div><div class="sgrp" style="margin-top:14px"><div class="sitem"><div class="t"><b>One shell</b><span class="sub">This same shell runs on phones, keyboard phones, handhelds, tablets and desktops.</span></div></div></div>`;
}
function settingsHTML() {
  const cur = SETS.find(s => s[0] === L.setPage);
  return `<div class="abar"><button class="ib back" data-act="home" title="Back">${I('arrow_back')}</button><div class="tt">Settings</div><button class="ib" title="Search settings" data-act="search">${I('search')}</button></div>
  <div class="split"><nav class="slist scroll">${SETS.map(([id, n, s, i, bg, fg]) => `<button class="srow2 ${id === L.setPage ? 'on' : ''}" data-act="spage" data-arg="${id}"><span class="si" style="--si-bg:${bg};--si-fg:${fg}">${I(i)}</span><span class="t"><b>${n}</b><span class="sub">${s}</span></span></button>`).join('')}</nav>
  <section class="sdet"><div class="abar"><button class="ib back" data-act="sback" title="Back">${I('arrow_back')}</button><div class="tt">${cur[1]}</div></div><div class="dbody scroll">${settingsDetail(L.setPage)}</div></section></div>`;
}
function renderSettings() { WINS.filter(w => w.app === 'settings' && w.el).forEach(w => { const det = w.el.classList.contains('det'); const sc = $('.sdet .scroll', w.el)?.scrollTop || 0; renderBody(w); w.el.classList.toggle('det', det); const s = $('.sdet .scroll', w.el); if (s) s.scrollTop = sc; }); }

/* =====================================================================
   Status bar, top bar, nav bar
   ===================================================================== */
const now = () => new Date();
const hhmm = () => { const d = now(); return `${pad2(d.getHours())}:${pad2(d.getMinutes())}`; };
const dateLong = () => now().toLocaleDateString('en-GB', { weekday: 'long', day: 'numeric', month: 'long' });
const dateShort = () => now().toLocaleDateString('en-GB', { weekday: 'short', day: 'numeric', month: 'short' });
function renderStatus() {
  const n = unreadOf('all');
  $('#statusbar').innerHTML = `<button class="half" data-act="sbhub" title="Hub"><b data-live="clock">${hhmm()}</b>${n ? `<span class="hubct">${I('inbox')}${n}</span>` : ''}</button>
    <button class="half" data-act="shade" title="Quick settings">${L.qs.dnd ? I('do_not_disturb_on') : ''}${L.qs.plane ? I('airplanemode_active') : `${I('signal_cellular_alt')}${L.qs.wifi ? I('wifi') : ''}`}${I('battery_5_bar')}<b>84</b></button>`;
}
function renderTopbar() {
  const tb = $('#topbar');
  if (!tb.dataset.built) {
    tb.dataset.built = 1; tb.classList.add('glass', 'lg');
    tb.innerHTML = `<button class="bp appsbtn" data-act="launcher" title="Apps">${I('apps')}</button>
      <div class="bp wsd" title="Workspaces">${[1, 2, 3].map(n => `<button data-act="ws" data-arg="${n}" title="Workspace ${n}"></button>`).join('')}</div>
      <div class="apills"></div>
      <button class="bp hpill" data-act="hubtoggle" title="Hub">${I('inbox')}<span class="badge soft" data-live="hubn"></span></button>
      <div class="bp mpill" data-act="openmusic" title="Music"><span class="art"></span><span class="mt" data-live="mtitle"></span><canvas class="wave" data-h="14" data-mini="1"></canvas><button class="pp" data-act="mplay" title="Play or pause"></button></div>
      <button class="bp spill" data-act="shade" title="Quick settings">${I('wifi')}${I('volume_up')}${I('battery_5_bar')}<b>84%</b></button>
      <button class="bp cpill" data-act="cal" title="Calendar and Hub"><span class="d" data-live="dshort"></span><span data-live="clock"></span></button>`;
  }
  $$('.wsd button', tb).forEach((b, i) => { b.classList.toggle('on', i + 1 === D.ws); b.classList.toggle('has', WINS.some(w => w.ws === i + 1)); });
  const fw = focusedWin();
  keyed($('.apills', tb), WINS.filter(w => w.ws === D.ws), w => w.id,
    w => { const b = document.createElement('button'); b.className = 'bp apill'; b.dataset.act = 'pill'; b.dataset.arg = w.id; b.dataset.w = w.id; b.innerHTML = `<span class="fill"></span>${aic(w.app)}<span class="t">${APPS[w.app].name}</span>`; return b; },
    (b, w) => {
      b.classList.toggle('focus', !!fw && fw.id === w.id && !w.min); b.classList.toggle('min', w.min); b.title = APPS[w.app].name;
      const fill = $('.fill', b); fill.style.setProperty('--p', w.app === 'files' && !L.copy.need && !L.copy.done ? L.copy.pct + '%' : '0%');
      const need = w.app === 'files' && L.copy.need; let nd = $('.need', b); if (need && !nd) b.insertAdjacentHTML('beforeend', '<i class="need"></i>'); if (!need && nd) nd.remove();
      $('.t', b).textContent = w.app === 'music' ? `${APPS.music.name} · ${L.tracks[L.music.idx][0]}` : APPS[w.app].name;
    });
  $('.hpill', tb).setAttribute('aria-expanded', String(D.hubMode === 'open' || D.hubMode === 'wide'));
  $('.spill', tb).setAttribute('aria-expanded', String(D.shade)); $('.cpill', tb).setAttribute('aria-expanded', String(D.cal)); $('.appsbtn', tb).setAttribute('aria-expanded', String(D.launcher));
  liveText();
}
function keyed(box, list, key, make, upd) {
  const old = new Map([...box.children].map(c => [c.dataset.key, c])); const seen = new Set();
  list.forEach((item, i) => {
    const k = key(item); seen.add(k); let el = old.get(k);
    if (!el) { el = make(item); el.dataset.key = k; el.classList.add('born'); setTimeout(() => el.classList.remove('born'), 900); }
    upd(el, item); if (box.children[i] !== el) box.insertBefore(el, box.children[i] || null);
  });
  for (const [k, el] of old) if (!seen.has(k)) el.remove();
}
function renderHandTabs() {
  let t = $('#handtabs');
  if (!t) { t = document.createElement('div'); t.id = 'handtabs'; scr.appendChild(t); }
  if (!MX.hand) { t.innerHTML = ''; return; }
  const n = unreadOf('all');
  if (!t.firstChild) t.innerHTML = `<button class="sh" data-act="cycle" data-arg="-1" title="Previous (L1)">L1</button><div class="tabcap hcap glass lg"><span class="blob"></span>
    <button class="tab" data-act="page" data-arg="0">${I('inbox')}<span class="lb">Hub</span><span class="badge" data-live="hubn"></span></button>
    <button class="tab" data-act="page" data-arg="1">${I('view_carousel')}<span class="lb">Frames</span></button>
    <button class="tab" data-act="page" data-arg="2">${I('apps')}<span class="lb">Apps</span></button></div><button class="sh" data-act="cycle" data-arg="1" title="Next (R1)">R1</button>`;
  $('.hcap', t).style.setProperty('--pg', D.page); $$('.tab', t).forEach((b, i) => b.classList.toggle('on', i === D.page));
  liveText();
}
function renderNav() {
  const nb = $('#navbar'), m = MX;
  const mode = D.input === 'pad' ? 'pad' : m.size === 'compact' ? 'flow' : m.size === 'medium' ? 'task' : 'none';
  if (nb.dataset.mode !== mode) {
    nb.dataset.mode = mode;
    if (mode === 'flow') nb.innerHTML = `<div class="tabcap glass lg"><span class="blob"></span>
        <button class="tab" data-act="page" data-arg="0" title="Hub">${I('inbox')}<span class="badge" data-live="hubn"></span></button>
        <button class="tab" data-act="page" data-arg="1" title="Frames">${I('view_agenda')}</button>
        <button class="tab" data-act="page" data-arg="2" title="Apps">${I('apps')}</button><i class="homebar"></i></div>`;
    else if (mode === 'task') nb.innerHTML = `<div class="taskbar glass lg"></div>`;
    else if (mode === 'pad') nb.innerHTML = `<div class="hints"><span><b>A</b><em class="alab">Select</em></span><span><b>B</b>Back</span><span><b>Y</b>Hub</span><span><b>X</b>Search</span><span class="lr"><b class="w">L1</b><b class="w">R1</b>Move between</span><span><b class="w">☰</b>Quick menu</span><span class="hm"><b class="w">${I('radio_button_unchecked')}</b>Frames</span></div>`;
    else nb.innerHTML = '';
  }
  if (mode === 'flow') {
    const cap = $('.tabcap', nb);
    $$('.tab', cap).forEach((t, i) => t.classList.toggle('on', i === D.page));
    cap.style.setProperty('--pg', D.page);
    wireTabcap(cap);
  }
  if (mode === 'task') {
    const ids = [...new Set([...PINNED, ...WINS.map(w => w.app)])];
    const tb = $('.taskbar', nb);
    if (!tb.firstChild) tb.innerHTML = `<button class="tb" data-act="launcher" title="Apps"><span class="ms" style="font-size:24px">${ic('apps')}</span></button><span class="sep"></span><span class="tbapps" style="display:flex;gap:4px"></span>`;
    keyed($('.tbapps', tb), ids, x => x, id => { const b = document.createElement('button'); b.className = 'tb'; b.dataset.act = 'openApp'; b.dataset.arg = id; b.dataset.app = id; b.title = APPS[id].name; b.innerHTML = aic(id); return b; },
      (b, id) => { b.classList.toggle('run', !!winOfApp(id)); b.classList.toggle('focus', !!D.app && winById(D.app)?.app === id); });
  }
  liveText();
}

/* =====================================================================
   Frames: live mini apps (Active Frames)
   ===================================================================== */
function frameBody(w) {
  const a = w.app, c = L.copy;
  if (a === 'music') { const [t, ar] = L.tracks[L.music.idx]; return `<div class="fbody" style="background:var(--art);color:#fff"><span class="k" style="color:#fff;opacity:.85">Now playing</span><div style="flex:1"></div><b style="font-size:18px;font-stretch:115%;line-height:1.1;text-shadow:0 1px 8px rgba(0,0,0,.4)" data-live="mtitle">${t}</b><span style="font-size:12.5px;opacity:.9">${ar}</span><canvas class="wave" data-h="18" data-light="1"></canvas><div style="display:flex;justify-content:space-between;align-items:center"><span data-live="mpos" style="font-size:12px">${mmss(L.music.pos)}</span><button class="ib" data-act="mplay" style="--tap:40px;color:#fff;background:rgba(255,255,255,.2);border-radius:50%" title="Play or pause">${I(L.music.playing ? 'pause' : 'play_arrow', 'f')}</button></div></div>`; }
  if (a === 'clock') return `<div class="fbody"><span class="k">Timer</span><div style="flex:1;display:flex;align-items:center;justify-content:center"><div class="fbig" data-live="timer">${mmss(L.timer.left)}</div></div><div class="lbar"><i data-live="timerbar" style="--p:${L.timer.left / L.timer.total * 100}%"></i></div><button class="btn sm tonal" data-act="trun">${L.timer.run ? 'Pause' : 'Start'}</button></div>`;
  if (a === 'files') return c.need ? `<div class="fbody" style="background:var(--tertiary-container);color:var(--on-tertiary-container)"><span class="k" style="color:inherit">Needs you</span><div style="flex:1"></div><b style="font-size:16px;line-height:1.25">2 photos already exist</b><button class="btn sm fill" data-act="copyfix" data-arg="keep">Keep both</button></div>`
    : `<div class="fbody"><span class="k">${c.done ? 'Done' : 'Copying'}</span><div style="flex:1;display:flex;align-items:center"><div class="fbig" data-live="copypct">${c.done ? '✓' : Math.round(c.pct) + '%'}</div></div><span class="sub">${c.files} photos to Pictures</span><div class="lbar"><i data-live="copyp" style="--p:${c.done ? 100 : c.pct}%"></i></div></div>`;
  if (a === 'notes') { const n = L.notes.find(x => x.id === L.noteSel) || L.notes[0]; return `<div class="fbody" style="background:var(--tertiary-container);color:var(--on-tertiary-container)"><span class="k" style="color:inherit;opacity:.8">Note</span><b style="font-size:17px;font-stretch:110%">${esc(n.title)}</b><span style="font-size:13px;white-space:pre-line;overflow:hidden">${esc(n.body)}</span></div>`; }
  if (a === 'settings') return `<div class="fbody"><span class="k">Settings</span><div style="flex:1"></div>${I(SETS.find(s => s[0] === L.setPage)[3])}<b style="font-size:17px">${SETS.find(s => s[0] === L.setPage)[1]}</b></div>`;
  if (a === 'calc') return `<div class="fbody"><span class="k">Calculator</span><div style="flex:1;display:flex;align-items:flex-end;justify-content:flex-end"><div class="fbig" data-live="cr">${esc(L.calc.r)}</div></div></div>`;
  if (a === 'terminal') return `<div class="fbody" style="background:var(--t-bg);font:11.5px/1.5 var(--mono);color:var(--t-fg)"><span class="k">Terminal</span>$ uptime<br>up 3 days, 2:14<br>$ _</div>`;
  if (a === 'game') return `<div class="fbody" style="background:url(${wallURLs[0]}) center/cover;color:#fff"><span class="k" style="color:#fff">Paused</span><div style="flex:1"></div><b style="font-size:20px;font-stretch:130%;font-weight:800">Starlane</b><span style="font-size:12px">Chapter 3 · 62%</span></div>`;
  if (a === 'calendar') return `<div class="fbody"><span class="k">Up next</span><b style="font-size:16px">${EVENTS[0].n}</b><span class="sub">Today · ${EVENTS[0].t}</span></div>`;
  if (a === 'photos') return `<div class="fbody" style="padding:6px"><div class="pgrid" style="grid-template-columns:1fr 1fr">${[0, 2, 3, 4].map(i => `<i style="background-image:url(${wallURLs[i]});background-position:${i * 20}% 40%"></i>`).join('')}</div></div>`;
  return `<div class="fbody"></div>`;
}
function renderFrames() {
  const box = $('#frames');
  if (!box.firstChild) box.innerHTML = '<div class="fwrap scroll"></div>';
  const wrap = $('.fwrap', box);
  const list = MX.size === 'expanded' ? WINS.filter(w => w.ws === D.ws) : [...ZORDER].reverse().map(winById).filter(Boolean);
  const empty = !list.length;
  let em = $('.fempty', box);
  if (empty && !em) box.insertAdjacentHTML('beforeend', `<div class="fempty"><b>Nothing open</b><span>Apps you open stay here, live.</span><button class="btn tonal" data-act="page" data-arg="2">${I('apps')}Open apps</button></div>`);
  if (!empty && em) em.remove();
  const fw = focusedWin();
  keyed(wrap, list, w => w.id, w => { const d = document.createElement('div'); d.className = 'frame'; d.dataset.w = w.id; return d; },
    (d, w) => {
      d.classList.toggle('focus', MX.size !== 'compact' && fw && fw.id === w.id);
      d.innerHTML = `<div class="fhd">${aic(w.app)}<b>${APPS[w.app].name}</b><button class="ib" data-act="frameclose" data-arg="${w.id}" title="Close">${I('close')}</button></div>
        <div class="fcard" data-act="openWin" data-arg="${w.id}" data-f style="--far:${MX.short ? '4/3' : '3/4'}">${frameBody(w)}</div>`;
    });
  drawWaves();
}

/* =====================================================================
   Hub
   ===================================================================== */
function hubVisible() {
  return HUB.filter(i => PREF.acc[i.a] !== false && (H.acct === 'all' || i.a === H.acct) && (H.filter === 'all' || (H.filter === 'unread' ? i.unread : i.flag))).sort((a, b) => b.t - a.t);
}
function renderHub() {
  const hub = $('#hub');
  if (!hub.firstChild) {
    hub.innerHTML = `<div class="hubin lg"><nav class="hrail"></nav><section class="hlist"><header class="hhead"></header><div class="hchips"></div><div class="keyhint"><span><kbd>R</kbd>reply</span><span><kbd>A</kbd>archive</span><span><kbd>N</kbd><kbd>P</kbd>next, previous</span><span><kbd>U</kbd>unread</span><span><kbd>C</kbd>compose</span><span><kbd>T</kbd><kbd>B</kbd>top, bottom</span></div><div class="hscroll scroll"></div>
      <button class="fab shape" data-act="compose" title="Compose" style="--clip:${shape('sunny')}">${I('edit')}</button></section><section class="hdetail"></section></div><span class="hubedge" title="Drag to resize the Hub"><i></i></span>`;
  }
  const tot = unreadOf('all');
  $('.hrail', hub).innerHTML = (MX.size === 'compact' ? '' : `<button class="ib rtop" data-act="hubmode" data-arg="${D.hubMode === 'rail' ? 'open' : 'rail'}" title="${D.hubMode === 'rail' ? 'Open the Hub' : 'Make the Hub a sidebar'}">${I(D.hubMode === 'rail' ? 'left_panel_open' : 'left_panel_close')}</button>`) +
    ACCTS.filter(a => a.id === 'all' || PREF.acc[a.id]).map(a => { const n = unreadOf(a.id); return `<button class="ra ${H.acct === a.id ? 'on' : ''}" data-act="hubacct" data-arg="${a.id}" title="${a.name}"><span class="pill">${I(a.icon)}</span>${n ? `<span class="badge">${n}</span>` : ''}<span class="l">${a.name}</span></button>`; }).join('') +
    (MX.size === 'compact' ? '' : `<span class="rsp"></span><button class="ib" data-act="hubmode" data-arg="min" title="Hide the Hub">${I('visibility_off')}</button>`);
  const expandBtn = MX.size === 'compact' ? '' : D.hubPeek && D.hubMode === 'min' ? `<button class="btn tonal sm" data-act="hubmode" data-arg="open" title="Keep the Hub open">${I('keep')}Keep open</button>`
    : `<button class="ib" data-act="hubsize" title="Hub size">${I(D.hubMode === 'wide' ? 'view_column' : 'view_sidebar')}</button>`;
  $('.hhead', hub).innerHTML = `<div class="ttl"><b>Hub</b><span>${tot ? `${tot} new` : 'All caught up'}${H.acct !== 'all' ? ` · ${acct(H.acct).name}` : ''}</span></div>
    <button class="ib" data-act="hubfilter" title="Show ${H.filter === 'unread' ? 'all' : 'only new'}" ${H.filter === 'unread' ? 'class="ib on"' : ''}>${I('mark_email_unread')}</button>${expandBtn}`;
  $('.hchips', hub).innerHTML = ACCTS.filter(a => a.id === 'all' || PREF.acc[a.id]).map(a => { const n = unreadOf(a.id); return `<button class="chip" aria-pressed="${H.acct === a.id}" data-act="hubacct" data-arg="${a.id}">${I(a.icon)}${a.name}${n && a.id !== 'all' ? `<span class="badge">${n}</span>` : ''}</button>`; }).join('');
  const list = hubVisible(), sc = $('.hscroll', hub);
  const groups = [];
  for (const it of list) { const d = new Date(it.t), today = d.toDateString() === new Date().toDateString(); const g = today ? 'Today' : 'Earlier'; if (!groups.length || groups[groups.length - 1][0] !== g) groups.push([g, []]); groups[groups.length - 1][1].push(it); }
  sc.innerHTML = list.length ? groups.map(([g, its]) => `<div class="hgrp">${g}</div>` + its.map(hubItem).join('')).join('')
    : `<div class="dempty"><span class="av shape" style="--clip:${shape('cookie12')}">${I('done_all')}</span><b class="title-m">All caught up</b><span class="sub">New messages, mail and calls land here.</span></div>`;
  $$('.hi', sc).forEach(wireHubItem);
  hub.classList.toggle('det', H.det);
  renderHubDetail();
  liveText();
}
function hubItem(it) {
  const a = acct(it.a);
  let acts = '';
  if (it.k === 'invite' && !it.rsvp) acts = `<div class="hacts"><button class="btn sm fill" data-act="rsvp" data-arg="${it.id}|yes">${I('check')}Accept</button><button class="btn sm out" data-act="rsvp" data-arg="${it.id}|maybe">Maybe</button><button class="btn sm text" data-act="rsvp" data-arg="${it.id}|no">Decline</button></div>`;
  else if (it.k === 'invite') acts = `<div class="hacts"><span class="sub">${it.rsvp === 'yes' ? 'You accepted' : it.rsvp === 'no' ? 'You declined' : 'You said maybe'}</span></div>`;
  else if (it.k === 'call') acts = `<div class="hacts"><button class="btn sm tonal" data-act="callback" data-arg="${it.id}">${I('call')}Call back</button><button class="btn sm out" data-act="hubreply" data-arg="${it.id}">${I('chat')}Message</button></div>`;
  else if (it.k === 'update' && it.files) acts = `<div class="hacts"><button class="btn sm out" data-act="copyfix" data-arg="keep">Keep both</button><button class="btn sm fill" data-act="copyfix" data-arg="replace">Replace</button></div>`;
  else if (it.k === 'update' && it.act) acts = `<div class="hacts">${it.act.map(([n, i]) => `<button class="btn sm tonal" data-act="hubupd" data-arg="${it.id}">${I(i)}${n}</button>`).join('')}</div>`;
  const canReply = it.k === 'msg' || it.k === 'mail' || it.k === 'call';
  return `<div class="hi ${it.unread ? 'unread' : ''} ${H.sel === it.id ? 'sel' : ''} ${H.replying === it.id ? 'replying' : ''}" data-id="${it.id}">
    <div class="under arch"><span>${I('archive')}Archive</span><span></span></div>
    <div class="hcard" data-act="hubopen" data-arg="${it.id}" data-f>${avatar(it)}<div class="hmain">
      <div class="htop"><b>${esc(it.from)}</b>${it.flag ? I('flag', 'hflag') : ''}<span class="ms ac">${ic(a.icon)}</span><time>${fmtT(it.t)}</time></div>
      ${it.subj ? `<div class="hsubj">${esc(it.subj)}</div>` : ''}<div class="hpre">${esc(preview(it))}</div>${acts}
      <div class="hreply"><div><div class="composer"><input placeholder="Reply to ${esc(it.from.split(' ')[0])}" data-reply="${it.id}"><button class="send" data-act="hubsend" data-arg="${it.id}" title="Send">${I('send')}</button></div></div></div>
    </div>
    <div class="hquick">${canReply ? `<button class="ib" data-act="hubreply" data-arg="${it.id}" title="Reply here">${I('reply')}</button>` : ''}<button class="ib" data-act="hubflag" data-arg="${it.id}" title="Flag">${I('flag')}</button><button class="ib" data-act="hubsnooze" data-arg="${it.id}" title="Snooze">${I('snooze')}</button><button class="ib" data-act="hubarchive" data-arg="${it.id}" title="Archive">${I('archive')}</button></div></div></div>`;
}
function renderHubDetail() {
  const det = $('#hub .hdetail'); if (!det) return;
  if (H.compose) {
    det.innerHTML = `<div class="dtop"><button class="ib back" data-act="hubback" title="Back">${I('arrow_back')}</button><div class="who"><b>New</b><span class="sub">Pick how to send it</span></div><button class="btn fill sm" data-act="composesend">${I('send')}Send</button></div>
      <div class="dbody scroll"><div class="sendvia">${[['msg', 'Message', 'forum'], ['home', 'Personal mail', 'mail'], ['work', 'Work mail', 'work']].map(([v, n, i]) => `<button class="chip" aria-pressed="${H.via === v}" data-act="via" data-arg="${v}">${I(i)}${n}</button>`).join('')}</div>
      <label class="field"><span>To</span><input id="cto" placeholder="Name" value="${esc(H.composeTo || '')}"></label>${H.via !== 'msg' ? `<label class="field"><span>Subject</span><input id="csubj"></label>` : ''}
      <textarea class="ctext" id="cbody" placeholder="Write something">${esc(H.composeBody || '')}</textarea></div>`;
    hydrate(det); return;
  }
  const it = HUB.find(i => i.id === H.sel);
  if (!it) { det.innerHTML = `<div class="dempty"><span class="av shape" style="--clip:${shape('cookie9')}">${I('inbox')}</span><b class="title-m">Pick something to read</b><span class="sub">Or reply right from the list.</span></div>`; return; }
  const a = acct(it.a);
  let body = '', foot = '';
  if (it.k === 'msg') {
    body = `<div class="bubbles"><div class="btime">Today</div>${it.thread.map(([me, t]) => `<div class="bub ${me ? 'me' : ''}">${esc(t)}</div>`).join('')}</div>`;
    foot = `<div class="dfoot"><div class="composer"><input placeholder="Message" data-reply="${it.id}"><button class="send" data-act="hubsend" data-arg="${it.id}" title="Send">${I('send')}</button></div></div>`;
  } else if (it.k === 'mail') {
    body = `<div class="mailh">${esc(it.subj)}</div><div class="mfrom">${avatar(it, 40)}<div class="sub"><b>${esc(it.from)}</b>to you · ${fmtT(it.t)} · ${a.name}</div></div><div class="mtext">${it.body.map(p => `<p>${esc(p)}</p>`).join('')}</div>${(it.sent || []).map(s => `<div class="bub me" style="margin-left:auto;max-width:90%">${esc(s)}</div>`).join('')}`;
    foot = `<div class="dfoot"><div class="composer"><input placeholder="Reply to ${esc(it.from)}" data-reply="${it.id}"><button class="send" data-act="hubsend" data-arg="${it.id}" title="Send">${I('send')}</button></div></div>`;
  } else if (it.k === 'call') {
    body = `<div class="dempty">${avatar(it, 96)}<b class="title-m">${esc(it.from)}</b><span class="sub">${preview(it)} · ${fmtT(it.t)}</span><div style="display:flex;gap:10px"><button class="btn fill" data-act="callback" data-arg="${it.id}">${I('call')}Call back</button><button class="btn tonal" data-act="hubreply" data-arg="${it.id}">${I('chat')}Message</button></div></div>`;
  } else if (it.k === 'invite') {
    body = `<div class="mailh">${esc(it.subj)}</div><div class="dcard"><div class="big">${esc(it.when)}</div><span class="sub">${esc(it.where)} · from ${esc(it.from)}</span><div class="hacts" style="margin-top:14px">${it.rsvp ? `<span>${it.rsvp === 'yes' ? 'You accepted' : it.rsvp === 'no' ? 'You declined' : 'You said maybe'}</span>` : `<button class="btn fill" data-act="rsvp" data-arg="${it.id}|yes">Accept</button><button class="btn out" data-act="rsvp" data-arg="${it.id}|maybe">Maybe</button><button class="btn text" data-act="rsvp" data-arg="${it.id}|no">Decline</button>`}</div></div>`;
  } else {
    body = `<div class="mailh">${esc(it.subj)}</div><p class="sub">${esc(it.body || '')}</p>`;
  }
  det.innerHTML = `<div class="dtop"><button class="ib back" data-act="hubback" title="Back">${I('arrow_back')}</button>${avatar(it, 40)}<div class="who"><b>${esc(it.from)}</b><span class="sub">${a.name}</span></div>
    <button class="ib" data-act="hubflag" data-arg="${it.id}" title="Flag">${I('flag', it.flag ? 'f' : '')}</button><button class="ib" data-act="hubunread" data-arg="${it.id}" title="Mark as new">${I('mark_email_unread')}</button><button class="ib" data-act="hubarchive" data-arg="${it.id}" title="Archive">${I('archive')}</button></div>
    <div class="dbody scroll">${body}</div>${foot}`;
  const bs = $('.dbody', det); bs.scrollTop = bs.scrollHeight;
}
/* swipe a Hub row: right archives, left snoozes; with a mouse, the quick bar shows on hover */
function wireHubItem(row) {
  const card = $('.hcard', row); let sx = 0, sy = 0, dx = 0, on = false, pid = null;
  card.addEventListener('pointerdown', e => { if (e.button || e.target.closest('button,input')) return; sx = e.clientX; sy = e.clientY; dx = 0; on = false; pid = e.pointerId; });
  card.addEventListener('pointermove', e => {
    if (pid !== e.pointerId) return; const mx = (e.clientX - sx) / SC, my = (e.clientY - sy) / SC;
    if (!on && Math.abs(mx) > 10 && Math.abs(mx) > Math.abs(my) * 1.4) { on = true; row.classList.add('swiping'); card.setPointerCapture(pid); card.style.transition = 'none'; e.stopPropagation(); }
    if (!on) return; e.stopPropagation(); dx = mx;
    const u = $('.under', row); u.className = 'under ' + (dx > 0 ? 'arch' : 'snz'); u.innerHTML = dx > 0 ? `<span>${I('archive')}Archive</span><span></span>` : `<span></span><span>Snooze${I('snooze')}</span>`;
    card.style.transform = `translateX(${dx}px)`;
  });
  const end = e => {
    if (pid !== e.pointerId) return; pid = null; if (!on) return; card.style.transition = ''; e.stopPropagation(); DRAGGED = true; setTimeout(() => DRAGGED = false, 0);
    const wdt = row.offsetWidth;
    if (dx > wdt * .3) { card.style.transform = `translateX(${wdt}px)`; archive(row.dataset.id); }
    else if (dx < -wdt * .3) { card.style.transform = `translateX(${-wdt}px)`; snooze(row.dataset.id, 'Later today'); }
    else { card.style.transform = ''; setTimeout(() => row.classList.remove('swiping'), SPD()); }
  };
  card.addEventListener('pointerup', end); card.addEventListener('pointercancel', end);
}
function removeRow(id, after) {
  const row = $(`#hub .hi[data-id="${id}"]`);
  if (!row) { after(); return; }
  row.style.height = row.offsetHeight + 'px'; row.offsetWidth; row.style.height = '0px'; row.style.marginBottom = '0px';
  setTimeout(after, SPD());
}
function archive(id, verb = 'Archived') {
  const it = HUB.find(i => i.id === id); if (!it) return;
  removeRow(id, () => {
    const idx = HUB.indexOf(it); HUB.splice(idx, 1); H.archived.push(it);
    if (H.sel === id) { H.sel = null; H.det = false; }
    hubChanged(); snack(`${verb}: ${it.from}`, 'Undo', () => { HUB.push(it); hubChanged(); });
  });
}
function snooze(id, when) { archive(id, `Snoozed until ${when.toLowerCase()}`); }
function hubChanged() { renderHub(); renderEdgeTab(); renderStatus(); renderTopbar(); renderNav(); if (D.lock) renderLock(); if (D.shade) renderShade(); if (D.cal) renderCal(); liveText(); }
function hubSend(id, text) {
  const it = HUB.find(i => i.id === id); if (!it || !text.trim()) return;
  if (it.k === 'msg') it.thread.push([1, text.trim()]);
  else if (it.k === 'mail') (it.sent = it.sent || []).push(text.trim());
  else if (it.k === 'call') { it.k = 'msg'; it.a = 'msg'; it.thread = [[1, text.trim()]]; }
  it.unread = false; it.t = Date.now(); H.replying = null;
  hubChanged(); snack(`Sent to ${it.from.split(' ')[0]}`);
}

/* ---------------------------------------------------------------- Hub sizes: wide, column, sidebar, hidden (with a hint and a peek) */
function setHubMode(m, quiet) {
  if (MX.size === 'compact') { hubGo('all'); return; }
  const prev = D.hubMode; if (prev === m && !D.hubPeek) return;
  if (m === 'min' && prev !== 'min') D.hubPrev = prev;
  D.hubMode = m; D.hubPeek = false; H.det = m === 'wide' ? H.det : H.det;
  layout(); renderHub(); renderEdgeTab(true);
  if (m === 'min' && !quiet) {
    const how = { touch: 'Swipe in from the left edge', mouse: 'Point at the left edge', keys: 'Press H', pad: 'Press Y' }[D.input];
    snack(`Hub hidden. ${how} to peek`, 'Undo', () => setHubMode(prev));
  }
}
function renderEdgeTab(fresh) {
  let t = $('#hubtab');
  if (!t) { t = document.createElement('button'); t.id = 'hubtab'; t.className = 'hubtab glass lg'; t.dataset.act = 'hubpeek'; t.title = 'Show the Hub'; scr.appendChild(t); wireEdge(t); }
  const n = unreadOf('all');
  t.innerHTML = `${I('inbox')}${n ? `<span class="badge">${n}</span>` : ''}<span class="tx">${{ touch: 'Swipe in', mouse: 'Point here', keys: 'Press H', pad: 'Press Y' }[D.input]} for the Hub</span>`;
  if (fresh && D.hubMode === 'min') { t.classList.add('say'); clearTimeout(t.st); t.st = setTimeout(() => t.classList.remove('say'), 4200); }
}
function wireEdge(t) {
  let ht = null;
  t.addEventListener('pointerenter', e => { if (e.pointerType === 'mouse') ht = setTimeout(() => ACT.hubpeek(), 220); });
  t.addEventListener('pointerleave', () => clearTimeout(ht));
  // a peeking Hub goes away when the pointer leaves it
  $('#hub').addEventListener('pointerleave', e => { if (e.pointerType !== 'mouse' || !D.hubPeek) return; clearTimeout(wireEdge.lt); wireEdge.lt = setTimeout(() => { if (D.hubPeek && !$('#hub').matches(':hover') && !$('#hub').contains(document.activeElement) && !$('.pop.on')) { D.hubPeek = false; layout(); renderHub(); } }, 450); });
}
/* drag the Hub's edge: it snaps to wide, column, sidebar or hidden; swipe in from the screen edge to peek when hidden */
(function hubEdgeDrag() {
  let s = null;
  scr.addEventListener('pointerdown', e => {
    if (MX.size === 'compact' || D.lock || e.button) return;
    const p = ptr(e), m = MX, top = m.size === 'expanded' ? m.barh : m.sth;
    if (p.y < top || p.y > D.h - m.navh) return;
    const edge = D.hubMode === 'min' ? (D.hubPeek ? m.hubpw : 0) : m.hubw;
    const onHandle = e.target.closest('.hubedge') || (D.hubMode === 'min' && !D.hubPeek && p.x < 14);
    if (!onHandle || D.hubMode === 'wide' && !e.target.closest('.hubedge')) return;
    s = { x0: p.x, w0: edge, id: e.pointerId, on: false }; e.preventDefault();
  }, true);
  scr.addEventListener('pointermove', e => {
    if (!s || s.id !== e.pointerId) return; const p = ptr(e), dx = p.x - s.x0;
    if (!s.on) { if (Math.abs(dx) < 5) return; s.on = true; scr.classList.add('hubdrag'); try { scr.setPointerCapture(e.pointerId); } catch { } }
    const w = clamp(s.w0 + dx, 0, D.w); s.w = w;
    scr.style.setProperty('--hubw', (D.hubMode === 'min' ? 0 : w) + 'px'); scr.style.setProperty('--hubpw', Math.max(w, 84) + 'px');
    $('#hub').style.transform = D.hubMode === 'min' ? `translateX(${Math.min(0, w - MX.openw)}px)` : '';
  });
  const end = e => {
    if (!s || s.id !== e.pointerId) return; const was = s.on, w = s.w ?? s.w0; s = null; scr.classList.remove('hubdrag'); $('#hub').style.transform = '';
    if (!was) return; DRAGGED = true; setTimeout(() => DRAGGED = false, 0);
    if (D.hubMode === 'min' && !D.hubPeek) { if (w > 60) { D.hubPeek = true; layout(); renderHub(); } else layout(); return; }
    const m = w < 42 ? 'min' : w < 200 ? 'rail' : w < D.w * .62 ? 'open' : 'wide';
    if (m === D.hubMode) { layout(); return; } setHubMode(m);
  };
  scr.addEventListener('pointerup', end); scr.addEventListener('pointercancel', end);
})();

/* =====================================================================
   Apps page / launcher with instant search
   ===================================================================== */
function renderApps() {
  const box = $('#apps');
  if (!box.firstChild) {
    box.innerHTML = `<div class="appsin lg"><div class="asearch">${I('search')}<input id="aq" placeholder="Search apps, people, settings" autocomplete="off"><span class="lmodes"><button class="ib" data-act="lfull" title="Full screen or panel">${I('open_in_full')}</button></span></div><div class="ascroll scroll"></div></div>`;
    const q = $('#aq'); q.addEventListener('input', () => { D.q = q.value; renderAppsBody(); });
    q.addEventListener('keydown', e => { if (e.key === 'Enter') { $('#apps .srow')?.click(); } if (e.key === 'Escape') { q.blur(); back(); } e.stopPropagation(); });
  }
  $('#apps .lmodes .ms').textContent = ic(D.lfull ? 'close_fullscreen' : 'open_in_full');
  renderAppsBody();
}
function renderAppsBody() {
  const sc = $('#apps .ascroll'), q = D.q.trim().toLowerCase();
  if (q) {
    const rows = [];
    const raw = D.q.trim();
    rows.push(['act', 'chat', 'var(--primary)', 'var(--on-primary)', `Message “${esc(raw)}”`, 'Instant action · Hub', `iact|msg`]);
    rows.push(['act', 'sticky_note_2', 'var(--tertiary)', 'var(--on-tertiary)', `New note: ${esc(raw)}`, 'Instant action · Notes', `iact|note`]);
    for (const id of GRID) if (APPS[id].name.toLowerCase().includes(q)) rows.unshift(['app', id, null, null, APPS[id].name, 'App', `openApp|${id}`]);
    for (const s of SETS) if ((s[1] + ' ' + s[2]).toLowerCase().includes(q)) rows.push(['set', s[3], 'var(--secondary-container)', 'var(--on-secondary-container)', s[1], 'Settings · ' + s[2], `spageopen|${s[0]}`]);
    for (const it of HUB) if ((it.from + ' ' + (it.subj || '') + ' ' + preview(it)).toLowerCase().includes(q)) rows.push(['hub', null, null, null, esc(it.from), esc(it.subj || preview(it)), `hubopenfrom|${it.id}`, it]);
    sc.innerHTML = `<div class="sres">${rows.slice(0, 12).map(([k, i, bg, fg, t, s, act, it], n) => { const [a, arg] = act.split('|'); const icon = k === 'app' ? aic(i) : k === 'hub' ? avatar(it, 40) : `<span class="aic" style="--ai-bg:${bg};--ai-fg:${fg};--clip:${shape('circle')}">${I(i)}</span>`; return `<button class="srow ${n === 0 ? 'first' : ''}" data-act="${a}" data-arg="${arg}">${icon}<span class="t"><b>${t}</b><span class="sub">${s}</span></span>${I('north_west', 'go')}</button>`; }).join('')}</div>`;
    return;
  }
  const ev = EVENTS[0];
  const open = MX.size !== 'compact' && WINS.length ? `<div class="asec">Open</div><div class="chips" style="margin-bottom:6px">${WINS.map(w => `<button class="chip" data-act="openWin" data-arg="${w.id}">${aic(w.app, 'mini')}${APPS[w.app].name}</button>`).join('')}</div>` : '';
  sc.innerHTML = `<div class="glance"><div class="gw" data-act="openApp" data-arg="clock" data-f><span class="k">${now().toLocaleDateString('en-GB', { weekday: 'long' })}</span><span class="big" data-live="clock">${hhmm()}</span><span class="sub">${now().toLocaleDateString('en-GB', { day: 'numeric', month: 'long' })} · 11° light rain</span></div>
    <div class="gw ev" data-act="openApp" data-arg="calendar" data-f><span class="k">Next</span><b style="font-size:16px;line-height:1.2">${ev.n}</b><span style="font-size:12.5px">Today · ${ev.t}</span></div>
    <div class="gw play" data-act="openmusic" data-f style="background:var(--art);color:#fff"><span class="k" style="color:#fff">Playing</span><b data-live="mtitle">${L.tracks[L.music.idx][0]}</b><canvas class="wave" data-h="14" data-light="1"></canvas></div></div>
    ${open}<div class="asec">Apps</div><div class="agrid">${GRID.map(id => `<button class="atile" data-act="openApp" data-arg="${id}">${aic(id)}<span class="n">${APPS[id].name}</span></button>`).join('')}</div>
    <div class="gamesec"><div class="asec">${I('sports_esports')}Games</div><div class="games">${GAMES.map(([n, , wi]) => `<button class="cover" data-act="openApp" data-arg="game" style="--cv:url(${wallURLs[wi]}) ${wi * 17}% 40%/300%"><b>${n}</b></button>`).join('')}</div></div>`;
  const g = $('.gamesec', sc); if (D.input === 'pad') sc.prepend(g);
  sc.querySelectorAll('.aic.mini').forEach(e => { e.style.width = e.style.height = '22px'; e.style.fontSize = '13px'; });
  drawWaves();
}

/* =====================================================================
   Shade (quick settings) and the clock flyout
   ===================================================================== */
const QS = [['wifi', 'Wi-Fi', 'wifi', () => L.qs.wifi ? 'Home network' : 'Off'], ['bt', 'Bluetooth', 'bluetooth', () => L.qs.bt ? 'Buds connected' : 'Off'], ['dnd', 'Do not disturb', 'do_not_disturb_on', () => L.qs.dnd ? 'On until 08:00' : 'Off'],
  ['dark', 'Dark theme', 'dark_mode', () => isDark() ? 'On' : 'Off'], ['flash', 'Torch', 'flashlight_on', () => L.qs.flash ? 'On' : 'Off'], ['rot', 'Auto-rotate', 'screen_rotation_alt', () => L.qs.rot ? 'On' : 'Off'],
  ['saver', 'Battery saver', 'battery_saver', () => L.qs.saver ? 'On' : '84%, about 9 h'], ['plane', 'Aeroplane mode', 'airplanemode_active', () => L.qs.plane ? 'On' : 'Off']];
const qsOn = id => id === 'dark' ? isDark() : L.qs[id];
function renderShade() {
  const [t, a] = L.tracks[L.music.idx];
  const counts = ACCTS.slice(1).filter(x => unreadOf(x.id));
  $('#shade').innerHTML = `<div class="qhead"><div class="clk"><b data-live="clock">${hhmm()}</b><span>${dateLong()}</span></div><button class="ib" data-act="openApp" data-arg="settings" title="Settings">${I('settings')}</button><button class="ib" data-act="lock" title="Lock">${I('lock')}</button></div>
    <div class="qtiles">${QS.map(([id, n, i, s]) => `<button class="qt ${qsOn(id) ? 'on' : ''}" data-act="qt" data-arg="${id}"><span class="qi">${I(i)}</span><span class="t"><b>${n}</b><span>${s()}</span></span></button>`).join('')}</div>
    <div class="xsl" data-sl="bright" style="--v:${D.bright}" title="Brightness"><div class="fl"></div>${I('brightness_6')}</div>
    <div class="xsl" data-sl="vol" style="--v:${D.vol}" title="Volume"><div class="fl"></div>${I('volume_up')}</div>
    <div class="qmedia"><span class="art"></span><div class="t"><b data-live="mtitle">${t}</b><span class="sub">${a}</span><canvas class="wave" data-h="16"></canvas></div><button class="pp" data-act="mplay" title="Play or pause">${I(L.music.playing ? 'pause' : 'play_arrow')}</button></div>
    ${counts.length ? `<div class="qhub">${counts.map(x => `<button data-act="hubgo" data-arg="${x.id}" title="${x.name}">${I(x.icon)}${unreadOf(x.id)}</button>`).join('')}</div>` : ''}`;
  drawWaves(); LG.soon();
}
function renderCal() {
  const top = HUB.filter(i => i.unread).sort((a, b) => b.t - a.t).slice(0, 3);
  $('#calpop').innerHTML = `<div class="mh"><b>${now().toLocaleDateString('en-GB', { month: 'long', year: 'numeric' })}</b><span class="sub" style="padding-right:6px">${dateShort()}</span></div>${monthGrid()}
    <div class="slabel">Up next</div>${agenda().replace('agenda"', 'agenda" style="max-height:none"')}
    <div class="hsum"><div class="slabel" style="display:flex;justify-content:space-between;align-items:center">In the Hub<button class="btn text sm" data-act="hubgo" data-arg="all">Open Hub</button></div>${top.map(it => `<button class="mini" data-act="hubopenfrom" data-arg="${it.id}">${avatar(it, 34)}<span class="t"><b>${esc(it.from)}</b><span>${esc(it.subj || preview(it))}</span></span></button>`).join('') || '<span class="sub" style="padding:8px">All caught up</span>'}</div>`;
  hydrate($('#calpop')); LG.soon();
}

/* =====================================================================
   Lock and always-on
   ===================================================================== */
function renderLock() {
  const lk = $('#lock'); lk.dataset.st = D.lock || 'face';
  const counts = ACCTS.slice(1).filter(a => unreadOf(a.id));
  const [t, ar] = L.tracks[L.music.idx];
  const d = now();
  const hint = D.input === 'pad' ? 'Press A to unlock' : D.input === 'keys' ? 'Type your PIN' : D.input === 'mouse' ? 'Click or type to unlock' : 'Swipe up to unlock';
  lk.innerHTML = `<div class="lbg" style="background-image:url(${wallURLs[S.wall]})"></div><div class="lin" data-act="lockface">
    <div class="lface"><div class="ldate">${dateLong()}</div><div class="lclock"><span class="h">${pad2(d.getHours())}</span><span class="m">${pad2(d.getMinutes())}</span></div>
    ${PREF.lockCounts && counts.length ? `<div class="lcounts">${counts.map(a => `<span>${I(a.icon)}${unreadOf(a.id)}</span>`).join('')}</div>` : ''}
    ${L.music.playing ? `<div class="lmedia"><span class="art"></span><div class="t"><b>${t}</b>${ar}</div><button class="pp" data-act="mplay" title="Pause">${I('pause')}</button></div>` : ''}</div>
    <div class="lpin"><div class="dots">${[0, 1, 2, 3].map(i => `<i class="${i < D.pin.length ? 'on' : ''}"></i>`).join('')}</div>
      <div class="keys">${[['1', ''], ['2', 'ABC'], ['3', 'DEF'], ['4', 'GHI'], ['5', 'JKL'], ['6', 'MNO'], ['7', 'PQRS'], ['8', 'TUV'], ['9', 'WXYZ']].map(([n, s]) => `<button class="pk" data-act="pin" data-arg="${n}">${n}<small>${s}</small></button>`).join('')}
      <button class="pk plain" data-act="lockcancel">Cancel</button><button class="pk" data-act="pin" data-arg="0">0<small>+</small></button><button class="pk plain" data-act="pindel" title="Delete">${I('backspace')}</button></div>
      <span class="sub" style="color:#fff;opacity:.75">Any four digits unlock this demo</span></div></div>
    <div class="lhint">${D.input === 'touch' || D.input === 'pad' ? `<span class="fp" data-act="unlock" title="Fingerprint">${I('fingerprint')}</span>` : ''}<span class="tx">${D.lock === 'aod' ? '' : hint}</span></div>`;
  wireLockSwipe(lk);
}
function lockNow(st = 'face') { closeAll(); D.lock = PREF.aod && st === 'aod' ? 'aod' : st; D.pin = ''; renderLock(); layout(); }
function unlock() { D.lock = null; D.pin = ''; layout(); }
function pinKey(n) {
  if (!D.lock) return; if (D.lock !== 'pin') { D.lock = 'pin'; renderLock(); }
  if (D.pin.length >= 4) return; D.pin += n; $$('#lock .dots i').forEach((e, i) => e.classList.toggle('on', i < D.pin.length));
  if (D.pin.length === 4) setTimeout(unlock, 260);
}
function wireLockSwipe(lk) {
  let sy = null;
  lk.onpointerdown = e => { sy = e.clientY; };
  lk.onpointerup = e => { if (sy != null && (sy - e.clientY) / SC > 60 && D.lock !== 'pin') { D.lock = 'pin'; renderLock(); DRAGGED = true; setTimeout(() => DRAGGED = false, 0); } sy = null; };
}

/* =====================================================================
   Actions (one delegated click handler; the focus ring calls .click())
   ===================================================================== */
let DRAGGED = false;
function closeAll(except) {
  if (except !== 'shade') D.shade = false; if (except !== 'cal') D.cal = false; if (except !== 'launcher') { D.launcher = false; }
  if (except !== 'overview') D.overview = false; if (except !== 'peek') D.hubPeek = false; hidePop();
}
function hidePop() { $('#menu').classList.remove('on'); $('#snappop').classList.remove('on'); $('.ghost')?.classList.remove('on'); }
function goHome() {
  closeAll();
  if (MX.size === 'compact') { if (D.app) { const w = winById(D.app); D.app = null; D.page = 1; renderFrames(); layout(); } else { D.page = 1; layout(); } }
  else if (MX.size === 'medium') { D.app = null; D.split = null; layout(); }
  else layout();
}
function openWin(w, fromEl) {
  if (!w) return; closeAll(); hidePop();
  const from = {}; const fr = fromEl ? relRect(fromEl) : null; if (fr) from[w.id] = fr;
  if (MX.size === 'expanded') { if (w.ws !== D.ws) D.ws = w.ws; w.min = false; }
  else { if (D.hubMode === 'wide') D.hubMode = 'open'; D.hubPeek = false; D.app = w.id; if (D.split === w.id) D.split = null; }
  ZORDER = ZORDER.filter(x => x !== w.id).concat(w.id);
  MX = metrics();
  scr.dataset.app = ''; // make sure pane visibility flips before measuring
  placeWins(true, from); layout(false); renderApps(); renderHub();
}
function openApp(id, fromEl) {
  if (id === 'hub') { hubGo('all'); return; }
  let w = winOfApp(id);
  if (!w) {
    const wa = workArea();
    w = newWin(id, { x: .12 + (WINS.length % 4) * .06, y: .08 + (WINS.length % 4) * .05, w: id === 'calc' ? .3 : .52, h: id === 'calc' ? .66 : .62 }, D.ws);
    ZORDER.push(w.id); buildWin(w);
  }
  openWin(w, fromEl);
}
function closeWin(w) {
  if (!w) return; const el = w.el; el.classList.remove('anim'); el.classList.add('dying');
  setTimeout(() => el.remove(), SPD());
  WINS.splice(WINS.indexOf(w), 1); ZORDER = ZORDER.filter(x => x !== w.id);
  if (D.app === w.id) { D.app = MX.size === 'medium' && D.split ? D.split : null; D.split = null; }
  if (D.split === w.id) D.split = null;
  layout(); renderApps();
}
function hubGo(a) {
  closeAll('peek'); H.acct = a || 'all'; H.det = false; H.sel = null;
  if (MX.size === 'compact') { D.app = null; D.page = 0; }
  else if (D.hubMode === 'min') D.hubPeek = true; else if (D.hubMode === 'rail') D.hubMode = 'open';
  renderHub(); layout();
}
function back() {
  if ($('#menu.on') || $('#snappop.on')) return hidePop();
  if (D.lock === 'pin') { D.lock = 'face'; D.pin = ''; renderLock(); return; }
  if (D.shade || D.cal || D.launcher || D.overview) { closeAll(); layout(); return; }
  const sw = WINS.find(w => w.app === 'settings' && w.el?.classList.contains('det') && w.vis);
  if (sw && $('.sdet', sw.el) && getComputedStyle($('.sdet', sw.el)).position === 'absolute') { sw.el.classList.remove('det'); return; }
  if (H.det || H.compose) { H.det = false; H.compose = false; renderHub(); return; }
  if (D.hubPeek) { D.hubPeek = false; layout(); renderHub(); return; }
  if (D.hubMode === 'wide') { D.hubMode = 'open'; layout(); renderHub(); return; }
  if (D.app) return goHome();
  if (MX.size === 'compact' && D.page !== 1) { D.page = 1; layout(); }
}
function snack(text, action, fn) {
  const s = $('#snack'); clearTimeout(snack.t);
  s.innerHTML = `<span>${esc(text)}</span>${action ? `<button class="btn text sm" id="snackbtn">${action}</button>` : '<span style="width:12px"></span>'}`;
  s.classList.add('on'); if (action) $('#snackbtn').onclick = e => { e.stopPropagation(); s.classList.remove('on'); fn(); };
  snack.t = setTimeout(() => s.classList.remove('on'), 4200);
}
function menu(anchor, items, alignRight) {
  const m = $('#menu'); m.innerHTML = items.map(x => x === '-' ? '<div class="msep"></div>' : `<button class="mi" data-act="${x[2]}" data-arg="${x[3] ?? ''}">${I(x[1])}${x[0]}${x[4] ? `<kbd>${x[4]}</kbd>` : ''}</button>`).join('');
  const r = relRect(anchor); m.classList.add('on'); m.style.transformOrigin = alignRight ? 'top right' : 'top left';
  const mw = m.offsetWidth, mh = m.offsetHeight;
  m.style.left = clamp(alignRight ? r.x + r.w - mw : r.x, 6, D.w - mw - 6) + 'px'; m.style.top = clamp(r.y + r.h + 4, 6, D.h - mh - 6) + 'px';
  LG.soon(); ringCheck();
}
const ACT = {
  cycle: d => cyclePlace(+d),
  page: n => { closeAll(); if (D.app) { D.app = null; } D.page = +n; layout(); },
  openApp: (id, el) => openApp(id, el?.closest('.atile,.srow,.tb,.gw,.cover')?.querySelector('.aic') || el),
  openWin: (id, el) => openWin(winById(id), el),
  openmusic: (a, el) => openApp('music', el),
  home: () => back(),
  sbhub: () => hubGo(H.acct),
  shade: () => { const on = !D.shade; closeAll(); D.shade = on; if (on) renderShade(); layout(); },
  cal: () => { const on = !D.cal; closeAll(); D.cal = on; if (on) renderCal(); layout(); },
  launcher: () => { const on = !D.launcher; closeAll(); D.launcher = on; if (MX.size === 'compact') { D.launcher = false; D.page = 2; D.app = null; } renderApps(); layout(); if (on && D.input !== 'touch') setTimeout(() => $('#aq')?.focus({ preventScroll: true }), 60); },
  lfull: () => { D.lfull = !D.lfull; renderApps(); layout(); },
  search: () => { closeAll(); if (MX.size === 'compact') { D.app = null; D.page = 2; } else D.launcher = true; renderApps(); layout(); setTimeout(() => $('#aq')?.focus({ preventScroll: true }), 80); },
  ws: n => { n = +n; if (n === D.ws && MX.size === 'expanded') { D.overview = !D.overview; renderFrames(); layout(); return; } closeAll(); D.ws = n; layout(); },
  pill: id => { const w = winById(id); const fw = focusedWin(); if (fw && fw.id === id && !w.min) { w.min = true; layout(); } else openWin(w); },
  wmin: id => { winById(id).min = true; layout(); },
  wmax: id => { const w = winById(id); hidePop(); w.max = !w.max; w.snap = null; layout(); w.el.querySelector('.max .ms').textContent = ic(w.max ? 'filter_none' : 'crop_square'); },
  wclose: id => closeWin(winById(id)),
  frameclose: id => { const f = $(`#frames .frame[data-w="${id}"]`); f?.classList.add('dying'); setTimeout(() => closeWin(winById(id)), 220); },
  capmenu: (id, el) => { const w = winById(id); menu(el, [['Snap left', 'left_panel_close', 'snapz', `${id}|0,0,.5,1`], ['Snap right', 'right_panel_close', 'snapz', `${id}|.5,0,.5,1`], [w.max ? 'Restore' : 'Maximise', 'open_in_full', 'wmax', id], '-',
    ...[1, 2, 3].filter(n => n !== w.ws).map(n => [`Move to workspace ${n}`, 'move_group', 'wsmove', `${id}|${n}`]), '-', ['Minimise', 'remove', 'wmin', id], ['Close', 'close', 'wclose', id, 'Alt F4']]); },
  handlemenu: (id, el) => { const w = winById(id); const other = [...ZORDER].reverse().map(winById).find(x => x && x.id !== id); menu(el, [['Full screen', 'fullscreen', 'unsplit', id], ...(other ? [[`Side by side with ${APPS[other.app].name}`, 'splitscreen', 'split', `${id}|${other.id}`]] : []), ['Back to frames', 'view_agenda', 'home', ''], '-', ['Close', 'close', 'wclose', id]]); },
  split: arg => { const [a, b] = arg.split('|'); hidePop(); D.app = a; D.split = b; layout(); },
  unsplit: id => { hidePop(); D.app = id; D.split = null; layout(); },
  snapz: arg => { const [id, z] = arg.split('|'); const w = winById(id); w.snap = z.split(',').map(Number); w.max = false; hidePop(); layout(); },
  wsmove: arg => { const [id, n] = arg.split('|'); const w = winById(id); w.ws = +n; hidePop(); layout(); snack(`Moved ${APPS[w.app].name} to workspace ${n}`); },
  hubtoggle: () => setHubMode(D.hubMode === 'min' ? (D.hubPrev && D.hubPrev !== 'min' ? D.hubPrev : 'open') : 'min'),
  hubcollapse: () => setHubMode(D.hubMode === 'rail' ? 'open' : 'rail'),
  hubwide: () => setHubMode(D.hubMode === 'wide' ? 'open' : 'wide'),
  hubmode: m => { hidePop(); setHubMode(m); },
  hubsize: (a, el) => menu(el, [['Wide, three panes', 'view_column', 'hubmode', 'wide', ']'], ['Column', 'view_sidebar', 'hubmode', 'open'], ['Sidebar, icons only', 'left_panel_close', 'hubmode', 'rail', '['], ['Hidden, peek from the edge', 'visibility_off', 'hubmode', 'min', 'H']], true),
  hubpeek: () => { D.hubPeek = true; layout(); renderHub(); },
  hubacct: id => { if (D.hubMode === 'rail' && MX.size !== 'compact') D.hubMode = 'open'; H.acct = id; layout(); renderHub(); },
  hubfilter: () => { H.filter = H.filter === 'unread' ? 'all' : 'unread'; renderHub(); },
  hubopen: id => { if (DRAGGED) return; const it = HUB.find(i => i.id === id); H.sel = id; H.det = true; H.compose = false; if (it.unread) { it.unread = false; hubChanged(); } else renderHub(); },
  hubopenfrom: id => { closeAll(); H.acct = 'all'; if (MX.size === 'compact') { D.app = null; D.page = 0; } else if (D.hubMode === 'min') D.hubPeek = true; else if (D.hubMode === 'rail') D.hubMode = 'open'; layout(); ACT.hubopen(id); },
  hubgo: a => hubGo(a),
  hubback: () => { H.det = false; H.compose = false; renderHub(); },
  hubarchive: id => archive(id),
  hubsnooze: (id, el) => menu(el, [['Later today', 'schedule', 'snz', `${id}|Later today`], ['Tomorrow morning', 'wb_sunny', 'snz', `${id}|Tomorrow morning`], ['Next week', 'date_range', 'snz', `${id}|Next week`]], true),
  snz: arg => { const [id, w] = arg.split('|'); hidePop(); snooze(id, w); },
  hubflag: id => { const it = HUB.find(i => i.id === id); it.flag = !it.flag; renderHub(); snack(it.flag ? 'Flagged' : 'Flag removed'); },
  hubunread: id => { const it = HUB.find(i => i.id === id); it.unread = true; H.det = false; hubChanged(); },
  hubreply: id => { H.replying = H.replying === id ? null : id; const it = HUB.find(i => i.id === id); if (it.unread) it.unread = false; hubChanged(); setTimeout(() => $(`#hub .hi[data-id="${id}"] input`)?.focus({ preventScroll: true }), 120); },
  hubsend: id => { const inp = $(`#hub [data-reply="${id}"]`); hubSend(id, inp?.value || ''); },
  hubupd: id => { const it = HUB.find(i => i.id === id); if (it.app === 'music') { L.music.playing = true; refreshMusic(); } archive(id, 'Done'); },
  rsvp: arg => { const [id, v] = arg.split('|'); const it = HUB.find(i => i.id === id); it.rsvp = v; it.unread = false; hubChanged(); snack(v === 'yes' ? `Accepted: ${it.subj}` : v === 'no' ? `Declined: ${it.subj}` : `Maybe: ${it.subj}`); },
  callback: id => { const it = HUB.find(i => i.id === id); it.unread = false; hubChanged(); snack(`Calling ${it.from}…`); },
  compose: () => { H.compose = true; H.det = true; H.composeTo = ''; H.composeBody = ''; renderHub(); setTimeout(() => $('#cto')?.focus({ preventScroll: true }), 120); },
  via: v => { H.composeTo = $('#cto')?.value; H.composeBody = $('#cbody')?.value; H.via = v; renderHubDetail(); },
  composesend: () => {
    const to = ($('#cto')?.value || '').trim() || 'Someone', body = ($('#cbody')?.value || '').trim(); if (!body) { $('#cbody')?.focus(); return; }
    const it = H.via === 'msg' ? { id: 'h' + Date.now(), a: 'msg', k: 'msg', from: to, t: Date.now(), unread: false, thread: [[1, body]] } : { id: 'h' + Date.now(), a: H.via, k: 'mail', from: to, subj: ($('#csubj')?.value || 'No subject'), t: Date.now(), unread: false, body: ['(sent by you)'], sent: [body] };
    HUB.push(it); H.compose = false; H.sel = it.id; hubChanged(); snack(`Sent to ${to}`);
  },
  iact: kind => {
    const q = D.q.trim(); D.q = ''; const inp = $('#aq'); if (inp) inp.value = '';
    if (kind === 'note') { const n = { id: 'n' + Date.now(), title: q.slice(0, 40), body: q }; L.notes.unshift(n); L.noteSel = n.id; refreshApp('notes'); openApp('notes'); snack('Note saved'); }
    else { hubGo('all'); H.composeBody = q; H.compose = true; H.det = true; H.via = 'msg'; renderHub(); setTimeout(() => $('#cto')?.focus(), 150); }
  },
  qt: (id, el, ev) => {
    if (id === 'dark') { S.mode = isDark() ? 'light' : 'dark'; store.set('mode', S.mode); applyScheme(); }
    else { L.qs[id] = !L.qs[id]; }
    if (el && ev && el.classList.contains('qt')) { const r = el.getBoundingClientRect(); el.style.setProperty('--x', (ev.clientX - r.left) / SC + 'px'); el.style.setProperty('--y', (ev.clientY - r.top) / SC + 'px'); }
    if (el?.classList.contains('qt')) { el.classList.toggle('on', qsOn(id)); const q = QS.find(x => x[0] === id); $('.t span', el).textContent = q[3](); }
    else if (D.shade) renderShade();
    renderStatus(); renderSettings(); if (id === 'flash') snack(L.qs.flash ? 'Torch on' : 'Torch off');
  },
  lock: () => lockNow('face'), unlock: () => unlock(),
  lockface: (a, el, ev) => { if (ev?.target.closest('.lpin,.lmedia')) return; if (D.lock === 'aod') { D.lock = 'face'; renderLock(); } else if (D.lock === 'face') { D.lock = 'pin'; renderLock(); } },
  lockcancel: () => { D.lock = 'face'; D.pin = ''; renderLock(); },
  pin: n => pinKey(n), pindel: () => { D.pin = D.pin.slice(0, -1); $$('#lock .dots i').forEach((e, i) => e.classList.toggle('on', i < D.pin.length)); },
  mplay: () => { L.music.playing = !L.music.playing; refreshMusic(); },
  mnext: () => { L.music.idx = (L.music.idx + 1) % L.tracks.length; L.music.pos = 0; refreshMusic(); },
  mprev: () => { L.music.idx = (L.music.idx + L.tracks.length - 1) % L.tracks.length; L.music.pos = 0; refreshMusic(); },
  mtrack: i => { L.music.idx = +i; L.music.pos = 0; L.music.playing = true; refreshMusic(); },
  trun: () => { L.timer.run = !L.timer.run; if (L.timer.left <= 0) L.timer.left = L.timer.total; refreshApp('clock'); renderFrames(); },
  treset: () => { L.timer.left = L.timer.total; L.timer.run = false; refreshApp('clock'); renderFrames(); },
  tpreset: n => { L.timer.total = L.timer.left = n * 60; L.timer.run = true; refreshApp('clock'); renderFrames(); },
  copyfix: v => { L.copy.need = false; L.copy.done = true; const it = HUB.find(i => i.files); if (it) { HUB.splice(HUB.indexOf(it), 1); } refreshApp('files'); renderFrames(); hubChanged(); snack(v === 'keep' ? 'Kept both copies' : 'Replaced 2 photos'); },
  fplace: p => { L.filesPlace = p; refreshApp('files'); },
  nsel: id => { L.noteSel = id; refreshApp('notes'); renderFrames(); },
  nnew: () => { const n = { id: 'n' + Date.now(), title: 'Untitled', body: '' }; L.notes.unshift(n); L.noteSel = n.id; refreshApp('notes'); setTimeout(() => $('.ned')?.focus(), 50); },
  ck: k => calcKey(k),
  spage: (p, el) => { L.setPage = p; renderSettings(); const w = winOfApp('settings'); w?.el.classList.add('det'); renderFrames(); },
  spageopen: p => { L.setPage = p; openApp('settings'); renderSettings(); winOfApp('settings')?.el.classList.add('det'); },
  sback: () => { const w = winOfApp('settings'); w?.el.classList.remove('det'); },
  swall: i => setWall(+i).then(() => { renderSettings(); syncHarness(); }),
  svar: v => { S.variant = v; store.set('variant', v); applyScheme(); },
  sdark: () => { S.mode = isDark() ? 'light' : 'dark'; store.set('mode', S.mode); applyScheme(); },
  scontrast: () => { S.contrast = S.contrast > 0 ? 0 : .5; store.set('contrast', S.contrast); applyScheme(); },
  sacc: id => { PREF.acc[id] = !PREF.acc[id]; if (!PREF.acc[id] && H.acct === id) H.acct = 'all'; hubChanged(); renderSettings(); },
  sconvo: () => { PREF.convo = !PREF.convo; renderSettings(); },
  saod: () => { PREF.aod = !PREF.aod; renderSettings(); },
  slcount: () => { PREF.lockCounts = !PREF.lockCounts; renderSettings(); },
  slarge: () => { D.large = !D.large; renderSettings(); layout(); },
};
scr.addEventListener('click', e => {
  if (DRAGGED) return;
  const t = e.target.closest('[data-act]'); if (!t || !scr.contains(t)) {
    if (!e.target.closest('.shade,.calpop,.pop,.apps,.topbar,.navbar') && (D.shade || D.cal || D.launcher || $('.pop.on'))) { closeAll(); layout(); }
    return;
  }
  if ((D.shade || D.cal || D.launcher) && !t.closest('.shade,.calpop,.apps,.topbar,.navbar,.pop') && t.dataset.act !== 'lockface') { closeAll(); layout(); return; }
  if ($('.pop.on') && !t.closest('.pop') && !['capmenu', 'hubsnooze', 'handlemenu'].includes(t.dataset.act)) hidePop();
  const fn = ACT[t.dataset.act]; if (!fn) return;
  e.stopPropagation(); fn(t.dataset.arg, t, e);
});
scr.addEventListener('keydown', e => { const inp = e.target; if (inp.matches?.('[data-reply]') && e.key === 'Enter') { const id = inp.dataset.reply; hubSend(id, inp.value); } });

/* ---------------------------------------------------------------- calculator */
function calcKey(k) {
  const c = L.calc;
  if (k === 'AC') { c.e = ''; c.r = '0'; }
  else if (k === '⌫') c.e = c.e.slice(0, -1);
  else if (k === '=') { const v = evalCalc(c.e); if (v != null) { c.hist.unshift([c.e, v]); c.hist = c.hist.slice(0, 8); c.r = v; c.e = ''; refreshApp('calc'); renderFrames(); return; } }
  else if (k === '()') c.e += (c.e.split('(').length > c.e.split(')').length) ? ')' : '(';
  else c.e += k;
  const v = evalCalc(c.e); if (v != null) c.r = v;
  $$('[data-live="ce"]').forEach(x => x.textContent = c.e); $$('[data-live="cr"]').forEach(x => x.textContent = c.r);
}
function evalCalc(e) {
  const s = e.replace(/×/g, '*').replace(/÷/g, '/').replace(/−/g, '-').replace(/%/g, '/100').replace(/,/g, '');
  if (!s || !/^[\d+\-*/().\s]+$/.test(s)) return null;
  try { const v = Function(`"use strict";return (${s})`)(); if (!isFinite(v)) return null; return (+v.toFixed(10)).toLocaleString('en-GB', { maximumFractionDigits: 8 }); } catch { return null; }
}

/* =====================================================================
   Gestures: flow paging, tab capsule, window drag/resize/snap, sliders
   ===================================================================== */
function ptr(e) { const r = scr.getBoundingClientRect(); return { x: (e.clientX - r.left) / SC, y: (e.clientY - r.top) / SC }; }
(function flowDrag() {
  let s = null;
  scr.addEventListener('pointerdown', e => {
    if (MX.size !== 'compact' || D.app || D.lock || D.shade || e.button) return;
    if (!e.target.closest('.pane') || e.target.closest('input,textarea,[contenteditable],.hdetail,.xsl')) return;
    s = { x: e.clientX, y: e.clientY, t: performance.now(), on: false, id: e.pointerId };
  });
  scr.addEventListener('pointermove', e => {
    if (!s || s.id !== e.pointerId) return; const dx = (e.clientX - s.x) / SC, dy = (e.clientY - s.y) / SC;
    if (!s.on) { if (Math.abs(dx) > 12 && Math.abs(dx) > Math.abs(dy) * 1.3) { s.on = true; scr.classList.add('dragging'); try { scr.setPointerCapture(e.pointerId); } catch { } } else return; }
    let d = dx; if ((D.page === 0 && d > 0) || (D.page === 2 && d < 0)) d *= .3;
    scr.style.setProperty('--drag', d + 'px');
    const cap = $('#navbar .tabcap'); cap?.style.setProperty('--pg', clamp(D.page - d / D.w, 0, 2));
    cap?.classList.add('moving');
  });
  const end = e => {
    if (!s || s.id !== e.pointerId) return; const was = s.on, dx = (e.clientX - s.x) / SC, v = dx / (performance.now() - s.t); s = null;
    if (!was) return; DRAGGED = true; setTimeout(() => DRAGGED = false, 0);
    scr.classList.remove('dragging'); scr.style.setProperty('--drag', '0px'); $('#navbar .tabcap')?.classList.remove('moving');
    if ((dx < -D.w * .22 || v < -.5) && D.page < 2) D.page++; else if ((dx > D.w * .22 || v > .5) && D.page > 0) D.page--;
    layout();
  };
  scr.addEventListener('pointerup', end); scr.addEventListener('pointercancel', end);
})();
function wireTabcap(cap) {
  if (cap.dataset.wired) return; cap.dataset.wired = 1;
  let s = null;
  cap.addEventListener('pointerdown', e => { s = { x: e.clientX, y: e.clientY, id: e.pointerId, on: false }; });
  cap.addEventListener('pointermove', e => {
    if (!s || s.id !== e.pointerId) return; const dx = (e.clientX - s.x) / SC, dy = (e.clientY - s.y) / SC;
    if (!s.on && Math.hypot(dx, dy) > 8) { s.on = true; cap.setPointerCapture(e.pointerId); }
    if (!s.on) return;
    if (D.app) { cap.style.transform = `translate(${dx * .3}px, ${Math.min(0, dy) * .5}px) scale(${1 + Math.min(0, dy) / -600}, 1)`; }
    else { const tabs = $$('.tab', cap), r0 = tabs[0].getBoundingClientRect(), r2 = tabs[2].getBoundingClientRect(); const f = clamp((e.clientX - r0.left) / (r2.right - r0.left) * 3 - .5, 0, 2); cap.style.setProperty('--pg', f); cap.classList.add('moving'); }
  });
  const end = e => {
    if (!s || s.id !== e.pointerId) return; const dx = (e.clientX - s.x) / SC, dy = (e.clientY - s.y) / SC, was = s.on; s = null; cap.style.transform = ''; cap.classList.remove('moving');
    if (!was) { if (D.app && !e.target.closest('.tab')) goHome(); return; }
    DRAGGED = true; setTimeout(() => DRAGGED = false, 0);
    if (D.app) {
      if (dy < -40) goHome();
      else if (Math.abs(dx) > 50) { const list = [...ZORDER].reverse(); const i = list.indexOf(D.app); const nx = winById(list[(i + (dx < 0 ? 1 : list.length - 1)) % list.length]); if (nx && nx.id !== D.app) openWin(nx); }
    } else { D.page = Math.round(parseFloat(cap.style.getPropertyValue('--pg')) || D.page); layout(); }
  };
  cap.addEventListener('pointerup', end); cap.addEventListener('pointercancel', end);
}
function wireWin(w) {
  const el = w.el, cap = $('.cap', el), rsz = $('.rsz', el);
  el.addEventListener('pointerdown', () => { if (MX.size === 'expanded' && focusedWin()?.id !== w.id) { ZORDER = ZORDER.filter(x => x !== w.id).concat(w.id); placeWins(false); renderTopbar(); } }, true);
  let s = null, lastT = 0, vx = 0, vy = 0;
  cap.addEventListener('dblclick', e => { if (!e.target.closest('button')) ACT.wmax(w.id); });
  cap.addEventListener('pointerdown', e => {
    if (e.button || e.target.closest('button') || MX.size !== 'expanded') return;
    const p = ptr(e), r = relRect(el); s = { p, r, id: e.pointerId, on: false, last: p, t: performance.now() }; cap.setPointerCapture(e.pointerId);
  });
  cap.addEventListener('pointermove', e => {
    if (!s || s.id !== e.pointerId) return; const p = ptr(e), wa = workArea();
    if (!s.on) { if (Math.hypot(p.x - s.p.x, p.y - s.p.y) < 4) return; s.on = true; el.classList.remove('anim');
      if (w.max || w.snap) { const fx = (s.p.x - s.r.x) / s.r.w; w.max = false; w.snap = null; const r = targetRect(w); s.r = { x: s.p.x - fx * r.w, y: s.p.y - 16, w: r.w, h: r.h }; $('.max .ms', el).textContent = ic('crop_square'); }
    }
    const nx = s.r.x + p.x - s.p.x, ny = Math.max(wa.y, s.r.y + p.y - s.p.y);
    w.f.x = (nx - wa.x) / wa.w; w.f.y = (ny - wa.y) / wa.h; w.f.w = s.r.w / wa.w; w.f.h = s.r.h / wa.h;
    setRect(el, { x: nx, y: ny, w: s.r.w, h: s.r.h });
    const now2 = performance.now(), dt = Math.max(8, now2 - s.t); vx = vx * .6 + (p.x - s.last.x) / dt * 16 * .4; vy = vy * .6 + (p.y - s.last.y) / dt * 16 * .4; s.last = p; s.t = now2;
    el.style.transform = `skew(${clamp(-vx * .25, -6, 6)}deg, ${clamp(-vy * .06, -2, 2)}deg) scale(${1 - clamp(Math.hypot(vx, vy) * .002, 0, .04)})`;
    const g = ghost(); const z = p.x < wa.x + 10 ? [0, 0, .5, 1] : p.x > wa.x + wa.w - 10 ? [.5, 0, .5, 1] : p.y < wa.y + 6 ? [0, 0, 1, 1] : null; s.z = z;
    if (z) { setRect(g, { x: wa.x + z[0] * wa.w + 4, y: wa.y + z[1] * wa.h + 4, w: z[2] * wa.w - 8, h: z[3] * wa.h - 8 }); g.classList.add('on'); } else g.classList.remove('on');
  });
  const up = e => {
    if (!s || s.id !== e.pointerId) return; const z = s.z, was = s.on; s = null; ghost().classList.remove('on');
    el.classList.add('anim'); el.style.transform = '';
    if (was && z) { if (z[2] === 1) w.max = true; else w.snap = z; placeWins(true); if (w.max) $('.max .ms', el).textContent = ic('filter_none'); }
  };
  cap.addEventListener('pointerup', up); cap.addEventListener('pointercancel', up);
  let rs = null;
  rsz.addEventListener('pointerdown', e => { e.stopPropagation(); rs = { p: ptr(e), r: relRect(el), id: e.pointerId }; rsz.setPointerCapture(e.pointerId); el.classList.remove('anim'); w.snap = null; w.max = false; });
  rsz.addEventListener('pointermove', e => { if (!rs) return; const p = ptr(e), wa = workArea(); const r = { x: rs.r.x, y: rs.r.y, w: Math.max(300, rs.r.w + p.x - rs.p.x), h: Math.max(220, rs.r.h + p.y - rs.p.y) }; setRect(el, r); w.f.w = r.w / wa.w; w.f.h = r.h / wa.h; });
  rsz.addEventListener('pointerup', () => { rs = null; });
  // hover or hold the maximise button for layouts
  const mx = $('.max', el); let ht = null;
  mx.addEventListener('pointerenter', e => { if (e.pointerType === 'mouse') ht = setTimeout(() => showSnap(w), 520); });
  mx.addEventListener('pointerleave', () => clearTimeout(ht));
  mx.addEventListener('pointerdown', e => { if (e.pointerType !== 'mouse') ht = setTimeout(() => { showSnap(w); DRAGGED = true; setTimeout(() => DRAGGED = false, 300); }, 450); });
  mx.addEventListener('pointerup', () => clearTimeout(ht));
}
function ghost() { let g = $('.ghost', scr); if (!g) { g = document.createElement('div'); g.className = 'ghost'; scr.appendChild(g); } return g; }
const LAYOUTS = [[[0, 0, .5, 1], [.5, 0, .5, 1]], [[0, 0, .667, 1], [.667, 0, .333, 1]], [[0, 0, .5, .5], [0, .5, .5, .5], [.5, 0, .5, 1]], [[0, 0, .5, .5], [.5, 0, .5, .5], [0, .5, .5, .5], [.5, .5, .5, .5]]];
function showSnap(w) {
  const p = $('#snappop');
  p.innerHTML = `<div class="snapcap">Snap ${APPS[w.app].name}</div><div class="snapgrid">${LAYOUTS.map(L2 => {
    const cols = {}; L2.forEach(z => { (cols[z[0]] = cols[z[0]] || []).push(z); });
    return `<div class="lay">${Object.keys(cols).sort().map(k => `<div style="flex:${cols[k][0][2]}">${cols[k].map(z => `<i data-act="snapz" data-arg="${w.id}|${z.join(',')}"></i>`).join('')}</div>`).join('')}</div>`;
  }).join('')}</div>`;
  const r = relRect($('.max', w.el)); p.classList.add('on'); p.style.transformOrigin = 'top right';
  p.style.left = clamp(r.x + r.w - p.offsetWidth + 40, 6, D.w - p.offsetWidth - 6) + 'px'; p.style.top = (r.y + r.h + 4) + 'px';
  LG.soon();
}
/* expressive sliders */
scr.addEventListener('pointerdown', e => {
  const sl = e.target.closest('.xsl'); if (!sl) return; e.stopPropagation();
  const set = ev => { const r = sl.getBoundingClientRect(); const v = clamp((ev.clientX - r.left) / r.width, 0, 1); sl.style.setProperty('--v', v); if (sl.dataset.sl === 'bright') { D.bright = v; applyBright(); } else D.vol = v; };
  sl.classList.add('drag'); sl.setPointerCapture(e.pointerId); set(e);
  const mv = ev => set(ev), up = () => { sl.classList.remove('drag'); sl.removeEventListener('pointermove', mv); sl.removeEventListener('pointerup', up); };
  sl.addEventListener('pointermove', mv); sl.addEventListener('pointerup', up);
});
function applyBright() { let d = $('#dim'); if (!d) { d = document.createElement('div'); d.id = 'dim'; d.style.cssText = 'position:absolute;inset:0;background:#000;pointer-events:none;z-index:150'; scr.appendChild(d); } d.style.opacity = ((1 - D.bright) * .55).toFixed(3); }

/* =====================================================================
   Keys and pad: focus ring, shortcuts, type-to-search
   ===================================================================== */
const ring = $('#ring');
function focusables() {
  const sr = scr.getBoundingClientRect();
  return $$('button, input, [data-f], [contenteditable="true"]', scr).filter(el => {
    if (el.closest('.ring') || el.disabled) return false;
    const r = el.getBoundingClientRect(); if (r.width < 4 || r.height < 4) return false;
    const cx = r.left + r.width / 2, cy = r.top + r.height / 2;
    if (cx < sr.left || cx > sr.right || cy < sr.top || cy > sr.bottom) return false;
    const hit = document.elementFromPoint(cx, cy); return hit && (hit === el || el.contains(hit) || hit.closest('[data-f],button,input') === el);
  });
}
// put the ring on an element without changing what it is on (after a scroll or a pane settles)
function ringPlace(el) {
  const r = relRect(el); if (r.w < 4 || r.h < 4) return;
  Object.assign(ring.style, { left: r.x - 3 + 'px', top: r.y - 3 + 'px', width: r.w + 6 + 'px', height: r.h + 6 + 'px' });
}
scr.addEventListener('scroll', e => { const el = D.ringEl; if (el && ring.classList.contains('on') && e.target.contains?.(el)) { ring.style.transition = 'none'; ringPlace(el); requestAnimationFrame(() => ring.style.transition = ''); } }, true);
function ringTo(el) {
  D.ringEl = el; if (!el) { ring.classList.remove('on'); return; }
  clearTimeout(ringTo.t); ringTo.t = setTimeout(() => { if (D.ringEl === el && document.contains(el)) ringPlace(el); }, SPD() + 60);
  const r = relRect(el); const cs = getComputedStyle(el); let rad = parseFloat(cs.borderTopLeftRadius) || 8; if (cs.borderTopLeftRadius.includes('%')) rad = Math.min(r.w, r.h) / 2;
  if (el.classList.contains('ib')) rad = Math.min(r.w, r.h) / 2;
  Object.assign(ring.style, { left: r.x - 3 + 'px', top: r.y - 3 + 'px', width: r.w + 6 + 'px', height: r.h + 6 + 'px', borderRadius: rad + 3 + 'px' });
  ring.classList.add('on');
  $$('.ringed', scr).forEach(x => x.classList.remove('ringed')); el.classList.add('ringed');
  const al = $('#navbar .alab'); if (al) al.textContent = el.matches('.fcard,.atile,.tb,.gw') ? 'Open' : el.matches('.hcard') ? 'Read' : el.matches('.qt') ? 'Turn on or off' : el.matches('input,textarea') ? 'Type' : 'Select';
  const sc = el.closest('.scroll'); if (sc) { const a = el.getBoundingClientRect(), b = sc.getBoundingClientRect(); if (a.top < b.top + 8 || a.bottom > b.bottom - 8 || a.left < b.left + 8 || a.right > b.right - 8) { el.scrollIntoView({ block: 'nearest', inline: MX.hand ? 'center' : 'nearest', behavior: 'smooth' }); setTimeout(() => D.ringEl === el && ringTo(el), 320); } }
}
function placeRoot() {
  if (D.lock) return $('#lock');
  if ($('.pop.on')) return $('.pop.on');
  if (D.shade) return $('#shade'); if (D.cal) return $('#calpop'); if (D.launcher) return $('#apps');
  if (MX.size === 'compact') return D.app ? winById(D.app)?.el : [$('#hub'), $('#frames'), $('#apps')][D.page];
  if (D.app && MX.size === 'medium') return winById(D.app)?.el;
  return null;
}
function ringStart() {
  const root = placeRoot(); const all = focusables();
  const inRoot = root ? all.filter(e => root.contains(e)) : all;
  // the place may still be pouring in; wait for it rather than landing the ring somewhere off screen
  if (root && !inRoot.length && (ringStart.n = (ringStart.n || 0) + 1) < 6) { clearTimeout(ringStart.t); ringStart.t = setTimeout(ringStart, SPD() + 30); return; }
  ringStart.n = 0;
  const pref = inRoot.find(e => e.matches('.hcard,.fcard,.atile,.qt,.pk,.srow2,.cover')) || inRoot[0] || all[0];
  ringTo(pref);
}
function moveRing(dir) {
  D.ringOn = true;
  const cur = D.ringEl && document.contains(D.ringEl) && focusables().includes(D.ringEl) ? D.ringEl : null;
  if (!cur) return ringStart();
  const a = cur.getBoundingClientRect(), ax = a.left + a.width / 2, ay = a.top + a.height / 2;
  const root = placeRoot(); let best = null, bs = 1e9;
  for (const el of focusables()) {
    if (el === cur || (root && !root.contains(el))) continue;
    const b = el.getBoundingClientRect(), bx = b.left + b.width / 2, by = b.top + b.height / 2, dx = bx - ax, dy = by - ay;
    const main = dir === 'right' ? dx : dir === 'left' ? -dx : dir === 'down' ? dy : -dy, off = dir === 'left' || dir === 'right' ? Math.abs(dy) : Math.abs(dx);
    const edgeOk = dir === 'right' ? b.left >= a.right - 4 : dir === 'left' ? b.right <= a.left + 4 : dir === 'down' ? b.top >= a.bottom - 4 : b.bottom <= a.top + 4;
    if (main <= 2 || !edgeOk) continue; const sc2 = main + off * 2.4; if (sc2 < bs) { bs = sc2; best = el; }
  }
  if (best) ringTo(best);
  else if (MX.size === 'compact' && !D.app && !D.lock && (dir === 'left' || dir === 'right')) { cyclePlace(dir === 'right' ? 1 : -1); }
}
function ringActivate() {
  const el = D.ringEl; if (!el || !document.contains(el)) return ringStart();
  if (el.matches('input,[contenteditable="true"]')) { el.focus({ preventScroll: true }); return; }
  el.click(); setTimeout(ringCheck, SPD() + 30);
}
function ringCheck() {
  if (!(D.input === 'pad' || (D.input === 'keys' && D.ringOn)) || (D.lock && D.lock !== 'pin')) { ring.classList.remove('on'); return; }
  clearTimeout(ringCheck.t);
  ringCheck.t = setTimeout(() => {
    const ok = D.ringEl && document.contains(D.ringEl) && focusables().includes(D.ringEl);
    const root = placeRoot();
    if (!ok || (root && !root.contains(D.ringEl))) ringStart(); else ringTo(D.ringEl);
  }, SPD() + 20);
}
function cyclePlace(d) {
  if (MX.size === 'compact') { if (D.app) goHome(); D.page = clamp(D.page + d, 0, 2); layout(); ringCheck(); return; }
  const places = [$('#hub'), D.app ? winById(D.app)?.el : MX.size === 'expanded' ? focusedWin()?.el : $('#frames'), $('#topbar')].filter(Boolean);
  const i = places.findIndex(p => p.contains(D.ringEl)); const nx = places[(i + d + places.length) % places.length];
  const f = focusables().filter(e => nx.contains(e)); ringTo(f.find(e => e.matches('.hcard,.fcard,.qt')) || f[0]);
}
function pad(b) {
  const btn = $(`.pbtn[data-b="${b}"]`); btn?.classList.add('down'); setTimeout(() => btn?.classList.remove('down'), 140);
  if (D.input !== 'pad') { D.input = 'pad'; layout(); syncHarness(); }
  D.ringOn = true;
  if (D.lock) { if (b === 'a') { if (D.lock === 'pin' && D.ringEl?.closest('#lock')) ringActivate(); else if (D.lock !== 'pin') { D.lock = D.lock === 'aod' ? 'face' : 'pin'; renderLock(); D.ringEl = null; ringCheck(); } else ringStart(); } else if (b === 'b') back(); else if (['up', 'down', 'left', 'right'].includes(b)) moveRing(b); return; }
  if (['up', 'down', 'left', 'right'].includes(b)) return moveRing(b);
  if (b === 'a') return ringActivate();
  if (b === 'b') { back(); return ringCheck(); }
  if (b === 'y') { if (MX.size !== 'compact' && D.hubMode === 'min') { ACT.hubpeek(); } else hubGo('all'); return ringCheck(); }
  if (b === 'x') { ACT.search(); return; }
  if (b === 'l') return cyclePlace(-1);
  if (b === 'r') return cyclePlace(1);
  if (b === 'start') { ACT.shade(); return ringCheck(); }
  if (b === 'select') { if (MX.size === 'expanded') ACT.ws(D.ws); else { goHome(); } return ringCheck(); }
  if (b === 'home') { goHome(); return ringCheck(); }
}
const SPEED = { h: 'hub', f: 'files', m: 'music', n: 'notes', c: 'clock', s: 'settings', k: 'calendar', t: 'terminal', p: 'photos', a: 'calc' };
const BBNUM = { w: '1', e: '2', r: '3', s: '4', d: '5', f: '6', z: '7', x: '8', c: '9', q: '0' };
const lkH = k => k === 'h' || k === 'H';
function hubActive() { return (MX.size === 'compact' && !D.app && D.page === 0) || (D.ringEl && $('#hub').contains(D.ringEl)) || (MX.size !== 'compact' && !D.app && !D.launcher && document.activeElement === document.body && hubHover); }
let hubHover = false; $('#hub').addEventListener('pointerenter', () => hubHover = true); $('#hub').addEventListener('pointerleave', () => hubHover = false);
function hubStep(d) {
  const list = hubVisible(); if (!list.length) return; const i = list.findIndex(x => x.id === H.sel);
  const nx = list[clamp(i < 0 ? 0 : i + d, 0, list.length - 1)]; H.sel = nx.id; renderHub(); const row = $(`#hub .hi[data-id="${nx.id}"] .hcard`); row?.scrollIntoView({ block: 'nearest' }); if (row && (D.input === 'keys' || D.input === 'pad')) { D.ringOn = true; ringTo(row); }
}
function key(k, mods = {}) {
  // returns true when handled
  const typing = document.activeElement && scr.contains(document.activeElement) && document.activeElement.matches('input,textarea,[contenteditable="true"]');
  if (D.lock) {
    if (/^[0-9]$/.test(k)) { pinKey(k); return true; }
    if (D.form === 'kbd' && BBNUM[k.toLowerCase()]) { pinKey(BBNUM[k.toLowerCase()]); return true; }
    if (k === 'Backspace') { ACT.pindel(); return true; } if (k === 'Escape') { back(); return true; }
    if (D.lock !== 'pin') { D.lock = 'pin'; renderLock(); return true; }
    return false;
  }
  if (typing) { if (k === 'Escape') { document.activeElement.blur(); return true; } return false; }
  if (D.input === 'pad') {
    const map = { ArrowUp: 'up', ArrowDown: 'down', ArrowLeft: 'left', ArrowRight: 'right', Enter: 'a', ' ': 'a', Escape: 'b', Backspace: 'b', q: 'l', e: 'r', x: 'x', y: 'y', Tab: 'start', h: 'home', g: 'select' };
    if (map[k]) { pad(map[k]); return true; } return false;
  }
  if (k.startsWith('Arrow')) { D.ringOn = true; moveRing(k.slice(5).toLowerCase()); return true; }
  if (k === 'Enter' && D.ringOn) { ringActivate(); return true; }
  if (k === 'Escape' || (k === 'Backspace' && !typing)) { back(); return true; }
  const lk = k.toLowerCase();
  if ((mods.alt || D.speed) && SPEED[lk]) { D.speed = false; openApp(SPEED[lk]); return true; }
  if (k === 'Meta' || k === 'OS') { ACT.launcher(); return true; }
  if (MX.size !== 'compact' && (k === '[' || k === ']')) { const order = ['min', 'rail', 'open', 'wide']; const i = order.indexOf(D.hubMode); setHubMode(order[clamp(i + (k === ']' ? 1 : -1), 0, 3)]); return true; }
  if (MX.size !== 'compact' && lkH(k) && D.hubMode === 'min' && !D.hubPeek) { ACT.hubpeek(); return true; }
  if (k.length !== 1) return false;
  if (hubActive()) {
    const sel = H.sel || hubVisible()[0]?.id;
    if (lk === 'n' || lk === 'j') { hubStep(1); return true; } if (lk === 'p' || lk === 'k') { hubStep(-1); return true; }
    if (lk === 't') { $('#hub .hscroll').scrollTo({ top: 0, behavior: 'smooth' }); return true; }
    if (lk === 'b') { const s = $('#hub .hscroll'); s.scrollTo({ top: s.scrollHeight, behavior: 'smooth' }); return true; }
    if (lk === 'r' && sel) { H.sel = sel; const it = HUB.find(i => i.id === sel); if (it.k === 'msg' || it.k === 'mail') { H.det = true; it.unread = false; hubChanged(); setTimeout(() => $('#hub .hdetail [data-reply]')?.focus({ preventScroll: true }), 120); } else ACT.hubreply(sel); return true; }
    if (lk === 'a' && sel) { archive(sel); return true; }
    if (lk === 'u' && sel) { const it = HUB.find(i => i.id === sel); it.unread = !it.unread; hubChanged(); return true; }
    if (lk === 'f' && sel) { ACT.hubflag(sel); return true; }
    if (lk === 'c') { ACT.compose(); return true; }
    if (lk === 's') { ACT.search(); return true; }
  }
  if (!D.app || MX.size !== 'compact') {
    if (/^[a-z0-9]$/i.test(k) && (MX.size === 'compact' || D.launcher || D.input === 'keys')) {
      // type anywhere to search: the keyboard-phone way
      if (MX.size === 'compact') { D.page = 2; } else D.launcher = true; closeAll('launcher'); D.launcher = MX.size !== 'compact'; renderApps(); layout();
      const q = $('#aq'); q.value = (q === document.activeElement ? q.value : '') + (mods.shift ? k.toUpperCase() : k); D.q = q.value; renderAppsBody(); q.focus({ preventScroll: true }); return true;
    }
  }
  return false;
}
document.addEventListener('keydown', e => {
  if (e.target.closest?.('.harness')) return;
  const inScr = scr.contains(e.target);
  if (!inScr && e.target !== document.body) return;
  if (inScr && e.target.matches('input,textarea,[contenteditable="true"]') && !['Escape'].includes(e.key)) return;
  if (key(e.key, { alt: e.altKey, shift: e.shiftKey })) e.preventDefault();
});
/* the hardware: keyboard phone keys, handheld buttons, gamepad */
const KROWS = [['q#', 'w1', 'e2', 'r3', 't(', 'y)', 'u_', 'i-', 'o+', 'p@'], ['a*', 's4', 'd5', 'f6', 'g/', 'h:', 'j;', "k'", 'l"', '⌫'], ['alt', 'z7', 'x8', 'c9', 'v?', 'b!', 'n,', 'm.', '$', '⏎'], ['⇧', 'sym', '0', 'space', '★']];
function buildHardware() {
  $('#hwk').innerHTML = KROWS.map(r => `<div class="kbrow">${r.map(k => {
    const ch = k[0], sm = k.slice(1);
    if (k === 'space') return `<button class="key wide" data-k=" ">space</button>`;
    if (k === '⌫') return `<button class="key" data-k="Backspace">${I('backspace')}</button>`;
    if (k === '⏎') return `<button class="key" data-k="Enter">${I('keyboard_return')}</button>`;
    if (k === 'alt') return `<button class="key alt" data-k="alt"><small>alt</small>${I('keyboard_alt')}</button>`;
    if (k === '⇧') return `<button class="key" data-k="shift">${I('shift')}</button>`;
    if (k === 'sym') return `<button class="key" data-k="sym"><small>sym</small>${I('emoji_symbols')}</button>`;
    if (k === '★') return `<button class="key" data-k="speed" title="Speed key: then a letter opens an app"><small>speed</small>${I('bolt')}</button>`;
    if (k === '0') return `<button class="key" data-k="0"><small>0</small>${I('mic')}</button>`;
    if (k === '$') return `<button class="key" data-k="$"><small>$</small>${I('mood')}</button>`;
    return `<button class="key" data-k="${ch}"><small>${sm}</small>${ch.toUpperCase()}</button>`;
  }).join('')}</div>`).join('');
  $('#hwl').innerHTML = `<button class="pbtn shoulder" data-b="l">L1</button><div class="stick"></div>
    <div class="dpad"><span></span><button class="pbtn" data-b="up">${I('arrow_drop_up')}</button><span></span><button class="pbtn" data-b="left">${I('arrow_left')}</button><span></span><button class="pbtn" data-b="right">${I('arrow_right')}</button><span></span><button class="pbtn" data-b="down">${I('arrow_drop_down')}</button><span></span></div>
    <div class="minirow"><button class="pbtn" data-b="select" title="Select">${I('view_agenda')}</button></div>`;
  $('#hwr').innerHTML = `<button class="pbtn shoulder" data-b="r">R1</button>
    <div class="abxy"><span></span><button class="pbtn" data-b="y">Y</button><span></span><button class="pbtn" data-b="x">X</button><span></span><button class="pbtn" data-b="b">B</button><span></span><button class="pbtn" data-b="a">A</button><span></span></div>
    <div class="stick"></div><div class="minirow"><button class="pbtn" data-b="start" title="Controls">${I('menu')}</button><button class="pbtn" data-b="home" title="Home">${I('radio_button_unchecked')}</button></div>`;
  hydrate($('#dev'));
  $$('.pbtn').forEach(b => b.addEventListener('click', e => { e.stopPropagation(); pad(b.dataset.b); }));
  $$('.key').forEach(b => b.addEventListener('pointerdown', e => {
    e.preventDefault(); const k = b.dataset.k;
    if (D.input !== 'keys') { D.input = 'keys'; layout(); syncHarness(); }
    if (k === 'alt') { D.alt = !D.alt; b.classList.toggle('down', D.alt); return; }
    if (k === 'shift' || k === 'sym') return;
    if (k === 'speed') { D.speed = true; snack('Speed key: press a letter. H Hub, M Music, N Notes, F Files, S Settings'); return; }
    let ch = k; if (D.alt && b.querySelector('small') && k.length === 1) { ch = b.querySelector('small').textContent; D.alt = false; $('.key.alt')?.classList.remove('down'); }
    const act = document.activeElement;
    if (act && scr.contains(act) && act.matches('input,textarea')) {
      if (ch === 'Backspace') act.value = act.value.slice(0, -1); else if (ch === 'Enter') act.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', bubbles: true })); else act.value += ch;
      act.dispatchEvent(new Event('input', { bubbles: true })); return;
    }
    if (act && act.isContentEditable && scr.contains(act)) { if (ch === 'Backspace') document.execCommand('delete'); else document.execCommand('insertText', false, ch === 'Enter' ? '\n' : ch); return; }
    key(ch);
  }));
  // the keyboard is also a touchpad: slide over the keys to scroll
  let kd = null;
  $('#hwk').addEventListener('pointerdown', e => { kd = { y: e.clientY, moved: false }; });
  $('#hwk').addEventListener('pointermove', e => {
    if (!kd || !(e.buttons & 1)) return; const dy = (e.clientY - kd.y) / SC; if (Math.abs(dy) < 6 && !kd.moved) return; kd.moved = true; kd.y = e.clientY;
    const root = placeRoot() || scr; const sc = [...root.querySelectorAll('.scroll')].find(s => s.scrollHeight > s.clientHeight && s.offsetParent); sc && (sc.scrollTop -= dy * 2.2);
  });
  addEventListener('pointerup', () => kd = null);
}
(function gamepads() {
  const prev = {}; let rep = {};
  const map = { 0: 'a', 1: 'b', 2: 'x', 3: 'y', 4: 'l', 5: 'r', 8: 'select', 9: 'start', 12: 'up', 13: 'down', 14: 'left', 15: 'right', 16: 'home' };
  function poll() {
    const gps = navigator.getGamepads ? [...navigator.getGamepads()].filter(Boolean) : [];
    for (const gp of gps) {
      for (const [i, b] of Object.entries(map)) { const p = gp.buttons[i]?.pressed; if (p && !prev[gp.index + ':' + i]) pad(b); prev[gp.index + ':' + i] = p; }
      const ax = gp.axes[0] || 0, ay = gp.axes[1] || 0, t = performance.now();
      const dir = Math.abs(ax) > .6 ? (ax > 0 ? 'right' : 'left') : Math.abs(ay) > .6 ? (ay > 0 ? 'down' : 'up') : null;
      if (dir && (!rep[gp.index] || t - rep[gp.index] > 220)) { pad(dir); rep[gp.index] = t; } if (!dir) rep[gp.index] = 0;
    }
    requestAnimationFrame(poll);
  }
  addEventListener('gamepadconnected', () => { snack('Controller connected'); requestAnimationFrame(poll); }, { once: true });
})();

/* =====================================================================
   Tinted Glass: real refraction (SVG displacement lenses) + living rim light
   ===================================================================== */
const LG = (() => {
  const NS = 'http://www.w3.org/2000/svg';
  const svg = document.createElementNS(NS, 'svg'); svg.setAttribute('width', 0); svg.setAttribute('height', 0); svg.style.position = 'absolute';
  document.body.appendChild(svg);
  const cache = new Map(); let n = 0, timer = null, els = [];
  function mapURL(w, h, r) {
    const k = 2, cw = Math.max(8, Math.round(w / k)), ch = Math.max(8, Math.round(h / k));
    const cv = document.createElement('canvas'); cv.width = cw; cv.height = ch; const x = cv.getContext('2d'); const img = x.createImageData(cw, ch), d = img.data;
    const bev = clamp(Math.min(r * 1.1, Math.min(w, h) / 2), 8, 40) / k, rr = Math.min(r / k, cw / 2, ch / 2);
    for (let j = 0; j < ch; j++) for (let i = 0; i < cw; i++) {
      const px = i + .5 - cw / 2, py = j + .5 - ch / 2, qx = Math.abs(px) - (cw / 2 - rr), qy = Math.abs(py) - (ch / 2 - rr);
      const ox = Math.max(qx, 0), oy = Math.max(qy, 0), out = Math.hypot(ox, oy), sd = out + Math.min(Math.max(qx, qy), 0) - rr; // signed distance, negative inside
      const depth = -sd; let dx = 0, dy = 0;
      if (depth > 0 && depth < bev) {
        let nx, ny; if (out > 0) { nx = ox / out * Math.sign(px); ny = oy / out * Math.sign(py); } else if (qx > qy) { nx = Math.sign(px); ny = 0; } else { nx = 0; ny = Math.sign(py); }
        const t = 1 - depth / bev, mag = Math.pow(t, 2.2); dx = -nx * mag; dy = -ny * mag;
      }
      const o = (j * cw + i) * 4; d[o] = 128 + dx * 127; d[o + 1] = 128 + dy * 127; d[o + 2] = 128; d[o + 3] = 255;
    }
    x.putImageData(img, 0, 0); return cv.toDataURL();
  }
  function filterFor(w, h, r) {
    w = Math.round(w); h = Math.round(h); r = Math.round(r);
    const key = `${w}x${h}r${r}`; if (cache.has(key)) return cache.get(key);
    const id = 'lg' + (++n), scale = clamp(Math.min(r, Math.min(w, h) / 2) * 1.5, 18, 70);
    const f = document.createElementNS(NS, 'filter');
    f.setAttribute('id', id); f.setAttribute('x', '0'); f.setAttribute('y', '0'); f.setAttribute('width', w); f.setAttribute('height', h);
    f.setAttribute('filterUnits', 'userSpaceOnUse'); f.setAttribute('primitiveUnits', 'userSpaceOnUse'); f.setAttribute('color-interpolation-filters', 'sRGB');
    f.innerHTML = `<feImage href="${mapURL(w, h, r)}" x="0" y="0" width="${w}" height="${h}" preserveAspectRatio="none" result="map"/>
      <feDisplacementMap in="SourceGraphic" in2="map" scale="${scale}" xChannelSelector="R" yChannelSelector="G" result="r"/>
      <feDisplacementMap in="SourceGraphic" in2="map" scale="${scale * 1.12}" xChannelSelector="R" yChannelSelector="G" result="b"/>
      <feColorMatrix in="r" type="matrix" values="1 0 0 0 0  0 1 0 0 0  0 0 0 0 0  0 0 0 1 0" result="rg"/>
      <feColorMatrix in="b" type="matrix" values="0 0 0 0 0  0 0 0 0 0  0 0 1 0 0  0 0 0 1 0" result="bb"/>
      <feBlend in="rg" in2="bb" mode="screen"/>`;
    svg.appendChild(f); const v = `url(#${id})`; cache.set(key, v);
    if (cache.size > 160) { const [k0] = cache.keys(); const v0 = cache.get(k0); cache.delete(k0); svg.querySelector(v0.slice(5, -1))?.remove(); }
    return v;
  }
  function refresh() {
    els = $$('.lg, .glass', scr).filter(e => e.offsetParent || getComputedStyle(e).position === 'absolute');
    for (const el of els) {
      const w = el.offsetWidth, h = el.offsetHeight; if (w < 8 || h < 8) continue;
      let r = parseFloat(getComputedStyle(el).borderTopLeftRadius) || 0; r = Math.min(r, w / 2, h / 2);
      const k = `${w}x${h}r${Math.round(r)}`; if (el.dataset.lgk === k) continue;
      el.dataset.lgk = k; el.style.setProperty('--lens', filterFor(w, h, r));
    }
  }
  const soon = () => { clearTimeout(timer); timer = setTimeout(refresh, SPD() + 40); };
  // living rim light: follows the pointer; drifts by itself when nobody points
  let P = null, lastMove = 0;
  scr.addEventListener('pointermove', e => { P = ptr(e); lastMove = performance.now(); });
  function light(t) {
    const idle = !P || t - lastMove > 2500 || D.input === 'pad' || D.input === 'keys';
    const amb = t / 1000 * 14;
    for (const el of els) {
      if (!el.isConnected) continue;
      let ang, li;
      if (idle) { ang = (amb + (el.dataset.lgk?.length || 0) * 13) % 360; li = .55; }
      else { const r = relRect(el); if (!r) continue; const cx = r.x + r.w / 2, cy = r.y + r.h / 2; ang = Math.atan2(P.x - cx, -(P.y - cy)) * 180 / Math.PI; const dist = Math.hypot(P.x - cx, P.y - cy); li = clamp(1.1 - dist / 900, .35, 1); }
      el.style.setProperty('--la', ang.toFixed(1) + 'deg'); el.style.setProperty('--li', li.toFixed(2));
    }
    setTimeout(() => requestAnimationFrame(light), 33);
  }
  requestAnimationFrame(light);
  return { soon, refresh };
})();

/* =====================================================================
   Live: clock, timer, music, copy; wavy progress
   ===================================================================== */
function liveText() {
  const n = unreadOf('all');
  $$('[data-live="clock"]').forEach(e => e.textContent = hhmm());
  $$('[data-live="dshort"]').forEach(e => e.textContent = dateShort());
  $$('[data-live="hubn"]').forEach(e => { e.textContent = n || ''; e.hidden = !n; });
  $$('[data-live="mtitle"]').forEach(e => e.textContent = L.tracks[L.music.idx][0]);
  const pp = $('#topbar .mpill .pp'); if (pp) pp.innerHTML = I(L.music.playing ? 'pause' : 'play_arrow');
}
function refreshMusic() { refreshApp('music'); renderFrames(); if (D.shade) renderShade(); if (D.lock) renderLock(); renderTopbar(); liveText(); }
let lastMin = -1;
setInterval(() => {
  const m = L.music, tr = L.tracks[m.idx];
  if (m.playing) { m.pos += 1; if (m.pos >= tr[2]) { m.pos = 0; m.idx = (m.idx + 1) % L.tracks.length; refreshMusic(); } }
  $$('[data-live="mpos"]').forEach(e => e.textContent = mmss(m.pos));
  const t = L.timer;
  if (t.run && t.left > 0) { t.left -= 1; if (t.left === 0) { t.run = false; snack('Timer done', 'Restart', () => ACT.tpreset(t.total / 60)); refreshApp('clock'); renderFrames(); } }
  $$('[data-live="timer"]').forEach(e => e.textContent = mmss(t.left));
  $$('[data-live="timerp"]').forEach(e => e.setAttribute('stroke-dashoffset', 100 - t.left / t.total * 100));
  $$('[data-live="timerbar"]').forEach(e => e.style.setProperty('--p', t.left / t.total * 100 + '%'));
  const c = L.copy;
  if (!c.done && !c.need) {
    c.pct = Math.min(100, c.pct + 1.6);
    $$('[data-live="copyp"]').forEach(e => e.style.setProperty('--p', c.pct + '%'));
    $$('[data-live="copypct"]').forEach(e => e.textContent = Math.round(c.pct) + '%');
    $$('[data-live="copytxt"]').forEach(e => e.textContent = `${Math.round(c.pct)}% · ${c.pct > 80 ? 'a few seconds' : 'about a minute'} left`);
    $$('#topbar .apill[data-w] .fill').forEach(f => { const w = winById(f.parentElement.dataset.w); if (w?.app === 'files') f.style.setProperty('--p', c.pct + '%'); });
    if (c.pct >= 100) {
      c.need = true;
      HUB.push({ id: 'hf', a: 'app', k: 'update', app: 'files', files: true, from: 'Files', subj: '2 photos already exist', body: 'Copying to Pictures paused. Keep both copies, or replace the old ones?', t: Date.now(), unread: true });
      refreshApp('files'); renderFrames(); hubChanged();
    }
  }
  const d = new Date(); if (d.getMinutes() !== lastMin) { lastMin = d.getMinutes(); liveText(); if (D.lock) { const h = $('#lock .lclock'); if (h) h.innerHTML = `<span class="h">${pad2(d.getHours())}</span><span class="m">${pad2(d.getMinutes())}</span>`; } }
}, 1000);
/* M3 wavy progress: the wave flows while playing and lies flat when paused */
let wavePhase = 0, waveAmp = 1;
function drawWaves() {
  const m = L.music, p = m.pos / L.tracks[m.idx][2];
  const cs = getComputedStyle(document.documentElement), pc = cs.getPropertyValue('--primary').trim() || '#c6bfff', tc = cs.getPropertyValue('--sc-highest').trim() || '#333';
  for (const cv of $$('canvas.wave')) {
    if (!cv.offsetParent) continue;
    const w = cv.clientWidth, h = +cv.dataset.h || cv.clientHeight, dpr = devicePixelRatio || 1;
    if (cv.width !== Math.round(w * dpr)) { cv.width = Math.round(w * dpr); cv.height = Math.round(h * dpr); }
    const x = cv.getContext('2d'); x.setTransform(dpr, 0, 0, dpr, 0, 0); x.clearRect(0, 0, w, h);
    const light = cv.dataset.light, col = light ? '#fff' : pc, track = light ? 'rgba(255,255,255,.35)' : tc;
    const lw = cv.dataset.mini ? 3 : 4, px = Math.max(lw, p * w), amp = (h / 2 - lw) * .6 * waveAmp, wl = cv.dataset.mini ? 14 : 22;
    x.lineCap = 'round'; x.lineWidth = lw;
    x.strokeStyle = track; x.beginPath(); x.moveTo(px + 6, h / 2); x.lineTo(w - lw / 2, h / 2); x.stroke();
    x.strokeStyle = col; x.beginPath();
    for (let i = lw / 2; i <= px; i += 1) { const y = h / 2 + Math.sin((i / wl) * Math.PI * 2 - wavePhase) * amp; i === lw / 2 ? x.moveTo(i, y) : x.lineTo(i, y); }
    x.stroke();
    x.fillStyle = col; x.beginPath(); x.roundRect(px + 1, h / 2 - h * .38, lw, h * .76, lw / 2); x.fill();
  }
}
const GAMECV = new Set();
(function frame() {
  const t = performance.now();
  waveAmp += ((L.music.playing ? 1 : 0) - waveAmp) * .08; if (L.music.playing) wavePhase += .09;
  if (L.music.playing || Math.abs(waveAmp) > .01) drawWaves();
  for (const cv of GAMECV) {
    if (!cv.isConnected) { GAMECV.delete(cv); continue; } if (!cv.offsetParent) continue;
    const w = cv.clientWidth, h = cv.clientHeight; if (cv.width !== w) { cv.width = w; cv.height = h; }
    const x = cv.getContext('2d'); x.fillStyle = 'rgba(5,4,14,.25)'; x.fillRect(0, 0, w, h);
    for (let i = 0; i < 40; i++) { const a = i * 2.4 + t / 3000, r = ((t / 6 + i * 97) % 900) / 900; x.fillStyle = `hsla(${250 + i * 3},90%,${60 + r * 30}%,${r})`; x.beginPath(); x.arc(w / 2 + Math.cos(a) * r * w * .7, h / 2 + Math.sin(a) * r * h * .7, 1 + r * 3, 0, 7); x.fill(); }
  }
  requestAnimationFrame(frame);
})();

/* =====================================================================
   Harness
   ===================================================================== */
function setForm(f, keepInput) {
  const F = FORMS[f]; D.form = f; D.w = F.w; D.h = F.h; if (!keepInput) D.input = F.input;
  D.hubMode = 'open'; D.hubPeek = false; D.ringOn = D.input === 'pad';
  closeAll(); renderHub(); renderApps(); syncHarness(); layout(); if (D.lock) renderLock(); setTimeout(fitStage, 30);
}
function syncHarness() {
  $('#forms').innerHTML = Object.entries(FORMS).map(([k, f]) => `<button aria-pressed="${k === D.form}" data-form="${k}">${I(f.icon)}${f.name}</button>`).join('');
  $('#inputs').innerHTML = INPUTS.map(([k, n, i]) => `<button aria-pressed="${k === D.input}" data-input="${k}">${I(i)}${n}</button>`).join('');
  $('#walls').innerHTML = WALLS.map((w, i) => `<button aria-pressed="${i === S.wall}" data-wall="${i}" title="${w.name}" style="background-image:url(${wallURLs[i]})"></button>`).join('');
  $('#variants').innerHTML = VARIANTS.map(([v, n]) => `<button class="chip" aria-pressed="${v === S.variant}" data-variant="${v}">${n}</button>`).join('');
  $('#themes').innerHTML = [['dark', 'Dark', 'dark_mode'], ['light', 'Light', 'light_mode']].map(([k, n, i]) => `<button aria-pressed="${(k === 'dark') === isDark()}" data-mode="${k}">${I(i)}${n}</button>`).join('');
}
$('.harness').addEventListener('click', e => {
  const b = e.target.closest('button'); if (!b) return;
  if (b.dataset.form) setForm(b.dataset.form);
  else if (b.dataset.input) { D.input = b.dataset.input; D.ringOn = D.input === 'pad'; syncHarness(); renderApps(); layout(); if (D.lock) renderLock(); }
  else if (b.dataset.wall) setWall(+b.dataset.wall).then(syncHarness);
  else if (b.dataset.variant) { S.variant = b.dataset.variant; store.set('variant', S.variant); applyScheme(); }
  else if (b.dataset.mode) { S.mode = b.dataset.mode; store.set('mode', S.mode); applyScheme(); }
  else if (b.id === 'hlock') lockNow('face');
  else if (b.id === 'haod') lockNow('aod');
});
$('#scrub').addEventListener('input', e => { D.w = +e.target.value; scr.classList.add('noanim'); layout(false); clearTimeout(D.st); D.st = setTimeout(() => { scr.classList.remove('noanim'); LG.refresh(); }, 120); });
$('#scrub').addEventListener('change', () => layout());
(function grip() {
  const g = $('#grip'); let s = null;
  g.addEventListener('pointerdown', e => { s = { x: e.clientX, y: e.clientY, w: D.w, h: D.h, sc: SC }; g.setPointerCapture(e.pointerId); e.preventDefault(); });
  g.addEventListener('pointermove', e => {
    if (!s) return; D.w = Math.round(clamp(s.w + (e.clientX - s.x) / s.sc, 360, 1920)); D.h = Math.round(clamp(s.h + (e.clientY - s.y) / s.sc, 360, 1200));
    scr.classList.add('noanim'); layout(false); SC = s.sc; dev.style.transform = `scale(${SC})`;
  });
  g.addEventListener('pointerup', () => { s = null; scr.classList.remove('noanim'); layout(); LG.refresh(); });
})();
function hint() {
  const t = { touch: 'Swipe between the Hub, frames and apps. Swipe a Hub row right to archive, left to snooze. Drag the home bar up to leave an app.',
    mouse: 'Drag a caption to move a window, to an edge to snap it. Hover maximise for layouts. Hover a Hub row for reply, flag, snooze, archive.',
    keys: 'Type anywhere to search. In the Hub: <kbd>R</kbd> reply, <kbd>A</kbd> archive, <kbd>N</kbd>/<kbd>P</kbd> next/previous, <kbd>C</kbd> compose. <kbd>★</kbd> then a letter opens an app. Slide over the keys to scroll.',
    pad: 'D-pad or arrows move; <kbd>A</kbd>/Enter selects; <kbd>B</kbd>/Esc goes back; <kbd>L1</kbd>/<kbd>R1</kbd> (Q/E) move between the Hub, frames and apps; <kbd>Y</kbd> Hub; ☰ (Tab) controls. A real controller works too.' }[D.input];
  $('#hint').innerHTML = t;
}

/* ---------------------------------------------------------------- the calls, for the person reading */
const CALLS = [
  ['water_drop', 'Tinted Glass', 'Shell surfaces are liquid lenses: the edge of every bar, pill, sheet and key bends what is behind it (real displacement, with a hint of colour split), and the glass is tinted by the wallpaper’s scheme. Content stays on opaque Material surfaces so text never sits on a busy picture.'],
  ['light_mode', 'Light that lives', 'Each lens has a rim light that turns to face your pointer. Leave it alone and the light drifts slowly around the room on its own. Presses squash on a spring; a dragged window leans into the drag and wobbles back.'],
  ['inbox', 'The Hub is home', 'Hub ← Frames → Apps, the flow from BB10, on a liquid tab capsule. Everything that talks to you lands in one list: reply, accept, call back, archive or snooze without opening an app. Swipe right archives, left snoozes, and Undo is always offered.'],
  ['view_agenda', 'Frames are live', 'Recents are live mini apps, not screenshots: the timer counts, the song plays, a copy fills, and a copy that needs you turns tertiary and asks right there. Tap a frame and the app grows out of it; leave and it shrinks back into it.'],
  ['devices', 'One layout, poured', 'Below 600 px the flow pages swipe. From 600 the Hub becomes a column beside your app and a taskbar appears. From 1000 the top bar arrives, windows float, and the Hub can narrow to a rail or go wide into three panes. Same objects throughout, no mode switch.'],
  ['keyboard', 'Keyboard phones', 'Type anywhere to search, with instant actions (message it, note it). The Hub has single-key shortcuts, the speed key opens apps, the top-row keys type PIN digits, and sliding a finger over the keys scrolls.'],
  ['sports_esports', 'Handheld phones', 'A single focus ring flies between targets on a spring. A selects, B always goes back, L1 and R1 move between the Hub, frames and apps, Y jumps to the Hub, and the games row moves to the top. Button hints replace the home bar.'],
  ['lock', 'Lock and always-on', 'Huge Roboto Flex time (hours in the accent), Hub counts per account but never the text, and glass PIN keys. Always-on thins the same clock rather than swapping it out.'],
  ['settings', 'Settings converges too', 'List and detail side by side when the window is wide, a pushed page when it is narrow. The Look page drives this whole mockup’s colours.'],
];
$('#calls').innerHTML = CALLS.map(([i, h, p]) => `<div class="call"><h3>${I(i)}${h}</h3><p>${p}</p></div>`).join('');

/* =====================================================================
   Boot
   ===================================================================== */
function bootParams() {
  const p = new URLSearchParams(location.hash.slice(1));
  if (p.get('form') && FORMS[p.get('form')]) { const F = FORMS[p.get('form')]; D.form = p.get('form'); D.w = F.w; D.h = F.h; D.input = F.input; }
  if (p.get('w')) D.w = +p.get('w'); if (p.get('h')) D.h = +p.get('h');
  if (p.get('input')) D.input = p.get('input');
  if (p.get('page')) D.page = +p.get('page');
  if (p.get('mode')) S.mode = p.get('mode');
  return p;
}
(async function boot() {
  const p = bootParams();
  buildHardware(); hydrate();
  syncHarness(); renderHub(); renderApps(); renderStatus(); renderShade(); renderLock();
  $('#wall').style.backgroundImage = `url(${wallURLs[S.wall]})`;
  layout(false);
  BOOTED = true;
  try { M = await import('https://cdn.jsdelivr.net/npm/@material/material-color-utilities@0.3.0/+esm'); } catch (e) { console.warn('colour utilities did not load', e); }
  await setWall(S.wall);
  renderHub(); renderApps(); renderFrames(); applyBright();
  // test hooks for headless renders
  if (p.get('app')) openApp(p.get('app'));
  if (p.get('apps')) p.get('apps').split(',').forEach(a => openApp(a));
  if (p.get('hubsel')) ACT.hubopen(p.get('hubsel'));
  if (p.get('shade')) ACT.shade(); if (p.get('cal')) ACT.cal(); if (p.get('launcher')) ACT.launcher();
  if (p.get('lock')) lockNow(p.get('lock'));
  if (p.get('hub')) { setHubMode(p.get('hub'), true); if (p.get('peek')) ACT.hubpeek(); }
  if (p.get('ring')) { D.ringOn = true; setTimeout(ringStart, 600); }
  if (p.get('q')) { ACT.search(); setTimeout(() => { const q = $('#aq'); q.value = p.get('q'); D.q = q.value; renderAppsBody(); }, 100); }
  setTimeout(() => { LG.refresh(); document.body.dataset.ready = '1'; document.body.dataset.missing = [...MISSING].join(','); }, 900);
})();
