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
  hubMode: 'open', hubPeek: false, hubDesk: 'sheet', hubSheet: false, hubCal: false, lock: null, pin: '', ringOn: false, ringEl: null, alt: false, speed: false,
  bright: .8, vol: .55, large: false, q: '',
};
let BOOTED = false;
/* ---------------------------------------------------------------- big motion
   wave(): children are born as beads and spring to size, in order of distance from where the thing opened.
   reveal(): a colour change washes across everything as a circle from the click (View Transitions). */
function wave(root, sel, fx = .5, fy = 0, span = 380, cls = 'wv') {
  if (!root || !BOOTED) return; const els = $$(sel, root).filter(e => e.offsetParent); if (!els.length) return;
  const rr = root.getBoundingClientRect(), k = root.offsetWidth ? rr.width / root.offsetWidth : 1;
  const ox = fx * root.offsetWidth, oy = fy * root.offsetHeight;
  const ds = els.map(el => { const r = el.getBoundingClientRect(); return Math.hypot((r.left + r.width / 2 - rr.left) / k - ox, (r.top + r.height / 2 - rr.top) / k - oy); });
  const far = Math.max(...ds, 1);
  els.forEach((el, i) => { el.style.setProperty('--wd', Math.round(ds[i] / far * span) + 'ms'); el.classList.remove('wv', 'rise'); void el.offsetWidth; el.classList.add(cls); });
  clearTimeout(root._wt); root._wt = setTimeout(() => els.forEach(e => e.classList.remove(cls)), span + SPD() + 300);
}
let REVEAL = null;
function reveal(fn, ev) {
  if (!document.startViewTransition || !BOOTED) { fn(); return; }
  const x = ev ? ev.clientX : innerWidth / 2, y = ev ? ev.clientY : innerHeight / 2, r = Math.hypot(Math.max(x, innerWidth - x), Math.max(y, innerHeight - y));
  const t = document.startViewTransition(async () => { await fn(); });
  t.ready.then(() => document.documentElement.animate({ clipPath: [`circle(0 at ${x}px ${y}px)`, `circle(${r}px at ${x}px ${y}px)`] },
    { duration: 900, easing: getComputedStyle(document.documentElement).getPropertyValue('--sp-e').trim() || 'ease', pseudoElement: '::view-transition-new(root)' })).catch(() => {});
}
const ACT_EXTRA = {}; // actions defined next to the features they drive; merged into ACT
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
/* each game and photo has art of its own, so the wallpaper is only ever the wallpaper */
const GART = {
  'Starlane': 'radial-gradient(circle at 76% 22%, #fff3c4 0 1.6%, transparent 2.2%), radial-gradient(circle at 28% 64%, #fff 0 .8%, transparent 1.3%), radial-gradient(circle at 58% 84%, #cfe3ff 0 1%, transparent 1.6%), radial-gradient(circle at 16% 22%, #fff 0 .7%, transparent 1.2%), linear-gradient(128deg, transparent 44%, rgba(140,180,255,.65) 49%, rgba(255,255,255,.9) 50%, transparent 55%), radial-gradient(120% 90% at 80% 10%, #4a36b0 0, #1a0f4a 45%, #05040f 100%)',
  'Tidewalk': 'repeating-radial-gradient(circle at 50% 125%, transparent 0 22px, rgba(200,255,250,.4) 23px 25px, transparent 26px 46px), radial-gradient(circle at 72% 24%, #fff7d6 0 7%, transparent 8%), linear-gradient(180deg, #9ae6da 0%, #2a9aa4 46%, #07313f 100%)',
  'Moss & Ember': 'radial-gradient(circle at 68% 74%, #ffe08a 0, #ff8a2a 9%, #c8341a 18%, transparent 34%), radial-gradient(ellipse at 22% 28%, #7fc76a 0, #2f6b33 30%, transparent 55%), linear-gradient(165deg, #183a1c 0%, #0a170c 60%, #2b1007 100%)',
  'Bloom Rally': 'radial-gradient(circle at 28% 34%, #fff0f8 0 6%, #ffc2e4 7% 13%, transparent 14%), radial-gradient(circle at 70% 58%, #ffe3f3 0 5%, #ff7ac6 6% 17%, transparent 18%), radial-gradient(circle at 44% 82%, #ffd6ec 0 9%, transparent 10%), linear-gradient(135deg, #6c1a63, #e2418c 58%, #ffcf6a)',
};
const PHOTOS = [
  'radial-gradient(circle at 50% 62%, #ffe6a3 0 9%, transparent 10%), linear-gradient(180deg, #ffb46b 0%, #ff6f61 38%, #5b2a6e 72%, #1d1433 100%)',
  'linear-gradient(180deg, #c3e8ff 0%, #7fb8e6 46%, #2f6f8f 47%, #1b3f55 100%)',
  'radial-gradient(ellipse at 30% 100%, #1e4d2b 0 40%, transparent 41%), radial-gradient(ellipse at 75% 100%, #2c6b3a 0 45%, transparent 46%), linear-gradient(180deg, #e6f6d6, #9cc98a)',
  'radial-gradient(circle at 72% 26%, #fff1b0 0 4%, transparent 5%), linear-gradient(180deg, #0f1b3d 0%, #2b1d4f 62%, #0b0b12 63%, #191926 100%)',
  'linear-gradient(180deg, #9ed8ff 0%, #e8f6ff 52%, #f3d9a4 53%, #d6b274 100%)',
  'linear-gradient(155deg, #e1e8f2 0%, #8a9bb8 42%, #3b4a66 43%, #1f2a40 100%)',
  'radial-gradient(circle at 38% 46%, #ff8fb1 0 13%, transparent 14%), radial-gradient(circle at 66% 62%, #ffd166 0 9%, transparent 10%), linear-gradient(#2f5d3a, #183d22)',
  'linear-gradient(180deg, #f4f8fc, #cfdcec 62%, #9fb3cc)',
];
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
newWin('files', { x: .23, y: .04, w: .5, h: .6 });
newWin('music', { x: .47, y: .36, w: .36, h: .56 });
newWin('notes', { x: .26, y: .5, w: .44, h: .44 }).min = true;
newWin('clock', { x: .6, y: .08, w: .3, h: .5 }).min = true;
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
  const sth = size === 'expanded' ? 0 : hand ? 42 : short ? 24 : 30;
  const tabh = 0;
  const barh = size === 'expanded' ? (touch ? 44 : 36) : 0;
  const navh = input === 'pad' && size !== 'expanded' ? 34 : size === 'compact' ? (short ? 20 : 26) : size === 'medium' ? 64 : 0;
  const openw = size === 'medium' ? Math.round(clamp(w * .42, 300, 380)) : 384;
  const mode = D.hubMode;
  let hubw;
  if (size === 'compact') hubw = w;
  else if (size === 'expanded') hubw = D.hubDesk === 'dock' ? 400 : 0; // the desktop Hub never steals space unless pinned
  else hubw = mode === 'wide' ? w : mode === 'rail' ? 84 : mode === 'min' ? 0 : openw;
  const hubpw = size === 'compact' ? w : mode === 'min' ? openw : hubw; // the pane keeps a real width when hidden, so it can peek
  return { size, hand, short, sth, tabh, barh, navh, hubw, hubpw, openw, caph: touch ? 44 : 36 };
}
let MX = metrics();
function layout(anim = true) {
  const m = MX = metrics();
  const sizeChanged = D.size !== m.size; D.size = m.size; D.short = m.short;
  const wasPage = layout.pg, wasApp = layout.app; layout.pg = D.page; layout.app = D.app;
  if (m.size !== 'expanded') { D.hubSheet = false; if (D.hubDesk === 'window') { const hw = winOfApp('hub'); if (hw) closeWin(hw, true); } }
  if (m.size === 'expanded') { D.app = null; }
  if (m.size !== 'compact' && D.page !== 1) D.page = 1;
  const s = scr.style;
  s.width = D.w + 'px'; s.height = D.h + 'px';
  s.setProperty('--sth', m.sth + 'px'); s.setProperty('--barh', m.barh + 'px'); s.setProperty('--navh', m.navh + 'px');
  s.setProperty('--hubw', m.size === 'compact' ? '100%' : m.hubw + 'px'); s.setProperty('--hubpw', m.size === 'compact' ? '100%' : m.hubpw + 'px'); s.setProperty('--caph', m.caph + 'px'); s.setProperty('--tabh', m.tabh + 'px');
  s.setProperty('--page', D.page); s.setProperty('--ws', D.ws); s.setProperty('--hpage', Math.min(D.page, 1));
  const ds = scr.dataset;
  ds.size = m.size; ds.input = D.input; ds.form = D.form;
  toggleAttr(ds, 'short', m.short); toggleAttr(ds, 'app', !!D.app && m.size !== 'expanded'); toggleAttr(ds, 'launcher', D.launcher); toggleAttr(ds, 'lfull', D.lfull);
  toggleAttr(ds, 'shade', D.shade); toggleAttr(ds, 'cal', D.cal); toggleAttr(ds, 'overview', D.overview); const mid = m.size === 'medium', big = m.size === 'expanded';
  toggleAttr(ds, 'hubwide', D.hubMode === 'wide' && mid); toggleAttr(ds, 'hubmin', D.hubMode === 'min' && mid); toggleAttr(ds, 'hubrail', D.hubMode === 'rail' && mid); toggleAttr(ds, 'hubpeek', D.hubPeek && D.hubMode === 'min' && mid);
  const trad = m.size === 'compact' && !m.hand; toggleAttr(ds, 'trad', trad);
  if (trad) ds.ph = D.recents ? 'recents' : ['hub', 'home', 'drawer'][D.page] || 'home'; else delete ds.ph;
  toggleAttr(ds, 'hubsheet', big && D.hubDesk === 'sheet' && D.hubSheet); toggleAttr(ds, 'hubdock', big && D.hubDesk === 'dock'); toggleAttr(ds, 'hubwin', big && D.hubDesk === 'window'); toggleAttr(ds, 'hand', m.hand); toggleAttr(ds, 'lock', !!D.lock); toggleAttr(ds, 'large', D.large);
  dev.dataset.form = D.form; dev.dataset.input = D.input;
  fitStage();
  placeWins(anim || sizeChanged);
  renderStatus(); renderTopbar(); renderNav(); renderFrames(); renderHome(); renderEdgeTab(); renderHandTabs(); if (sizeChanged || !$('#desk')) renderDesk();
  $('#scrubv').textContent = `${D.w} × ${D.h}`; $('#scrub').value = D.w;
  hint();
  LG.soon(); ringCheck();
  if (m.size === 'compact' && !m.hand && BOOTED) {
    if (D.page === 2 && wasPage !== 2) wave($('#apps'), '.asearch,.asec,.agrid .atile,.games .cover', .5, 1, 420);
    // Android: home does not move while an app is open; coming back, its icons rise gently into place and the one the app went into catches it
    if (D.page === 1 && !D.app && (wasPage !== 1 || wasApp) && !D.recents) {
      wave($('#home'), '.hglance,.hgrid .atile,.hdots,.hdock .atile,.hsearch', .5, 1, 220, 'rise');
      const wa = wasApp && winById(wasApp); const ic = wa && $(`#home [data-app="${wa.app}"] .aic`);
      if (ic) setTimeout(() => { ic.classList.remove('catch'); void ic.offsetWidth; ic.classList.add('catch'); setTimeout(() => ic.classList.remove('catch'), 900); }, SPD() * .7);
    }
    if (D.recents) wave($('#frames'), '.frame', .5, .5, 260);
  }
}
function toggleAttr(ds, k, on) { if (on) ds[k] = ''; else delete ds[k]; }
const EMBED = /(^|[#&])embed=1/.test(location.hash);
if (EMBED) document.documentElement.classList.add('embed');
function fitStage() {
  if (EMBED) { SC = Math.min(innerWidth / D.w, innerHeight / D.h); dev.style.transform = `scale(${SC})`; return; }
  const d2 = $('#dev2');
  if (D.conv2 && d2) {
    // the phone and the display it is driving, side by side; the display sits a touch smaller, as it would further away
    const st = $('#stage'), avail = Math.min(st.parentElement.clientWidth, 1432), pw = dev.offsetWidth, ph = dev.offsetHeight, qw = d2.offsetWidth, qh = d2.offsetHeight, gap = 64;
    let s1 = Math.min(1, innerHeight * .8 / ph), s2 = s1 * ph * .74 / qh;
    const tot = pw * s1 + gap + qw * s2; if (tot > avail - 20) { const f = (avail - 20) / tot; s1 *= f; s2 *= f; }
    SC = s1; const x0 = (st.clientWidth - (pw * s1 + gap + qw * s2)) / 2;
    Object.assign(dev.style, { position: 'absolute', left: x0 + 'px', top: '0px', transformOrigin: 'top left', transform: `scale(${s1})` });
    Object.assign(d2.style, { left: x0 + pw * s1 + gap + 'px', top: (ph * s1 - qh * s2) / 2 + 'px', transform: `scale(${s2})` }); D.k2 = s2;
    st.style.height = ph * s1 + 40 + 'px'; return;
  }
  Object.assign(dev.style, { position: '', left: '', top: '', transformOrigin: '' });
  const stage = $('#stage'), avail = Math.min(stage.parentElement.clientWidth, 1432);
  const dw = dev.offsetWidth || D.w + 40, dh = dev.offsetHeight || D.h + 40;
  SC = Math.min(1, (avail - 40) / dw, (innerHeight * .86) / dh);
  dev.style.transform = `scale(${SC})`;
  stage.style.height = (dh * SC + 30) + 'px';
}
addEventListener('resize', () => fitStage());

/* windows placement per size class */
function workArea() { const m = MX; return { x: 0, y: m.barh, w: D.w - (m.size === 'expanded' ? m.hubw : 0), h: D.h - m.barh - m.navh }; } // a pinned Hub sits on the right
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
  return floatRect(w);
}
function floatRect(w) {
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
        const src = (from && from[w.id]) || awayRect(w), icon = MX.size === 'compact' && !MX.hand;
        el.classList.remove('anim', 'gone'); setRect(el, src); el.style.transform = ''; if (icon) el.style.borderRadius = '50%';
        el.offsetWidth; el.classList.add('anim'); el.classList.remove('going'); setRect(el, r); if (icon) el.style.borderRadius = ''; w.vis = true;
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
  if (m.size === 'expanded' && D.wsSlide && !w.min && D.prevWs) { const ref = w.ws === D.ws ? D.prevWs : D.ws, f = floatRect(w); return { ...f, x: f.x + Math.sign(w.ws - ref) * (D.w + 40) }; }
  if (m.size === 'expanded') r = relRect($(`#topbar [data-w="${w.id}"]`));
  else if (m.size === 'compact' && !m.hand) r = relRect($(`#home [data-app="${w.app}"] .aic`)) || { x: D.w / 2 - 30, y: D.h - 120, w: 60, h: 60 };
  else if (m.size === 'compact') { r = frameSlotRect(w); }
  else r = relRect($(`#navbar [data-app="${w.app}"]`)) || frameSlotRect(w);
  if (!r) r = { x: D.w / 2 - 20, y: D.h / 2 - 20, w: 40, h: 40 };
  return r;
}
function frameSlotRect(w) {
  // compute where the frame card sits on the Frames page, ignoring the page's current scroll offset
  const card = $(`#frames [data-w="${w.id}"] .fcard`); if (!card) return null;
  const r = relRect(card); if (!r) return null;
  if (MX.hand) r.x -= (1 - D.page) * D.w; // pane transform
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
  const b = $('.wbody', w.el); if (w.app === 'hub' && b.contains($('#hub'))) return; const fn = BODIES[w.app]; b.innerHTML = fn ? fn(w) : '';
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
    const tiles = Array.from({ length: 30 }, (_, i) => `<i style="background:${PHOTOS[(i * 5 + (i >> 3)) % PHOTOS.length]}"></i>`).join('');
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
  // the Hub window is not a copy: the one Hub moves into it, and three panes open up because it is wide
  hub(b) { const hub = $('#hub'); hub.classList.add('inwin'); $('.hubin', hub).classList.remove('lg'); b.appendChild(hub); D.hubDesk = 'window'; D.hubSheet = false; renderHub(); },
  notes(b) {
    const ed = $('.ned', b); if (!ed) return;
    ed.addEventListener('input', () => { const n = L.notes.find(x => x.id === ed.dataset.note); if (!n) return; const h = $('h2', ed); n.title = (h?.textContent || 'Untitled').trim() || 'Untitled'; n.body = [...ed.childNodes].filter(x => x !== h).map(x => x.textContent).join('\n').trim(); $$('.ncard.on b', b).forEach(e => e.textContent = n.title); renderFrames(); });
  },
  game(b) { const cv = $('.gcv', b); if (cv) GAMECV.add(cv); },
};

/* calendar bits shared by the app and the clock flyout */
const EVENTS = [{ d: 20, t: '18:00', n: 'Climbing with Maya', p: 0 }, { d: 21, t: '10:00', n: 'Bike service', p: 1 }, { d: 23, t: '09:30', n: 'Offsite planning', p: 1 }, { d: 26, t: '14:00', n: 'Design review', p: 0, inv: 'h4' }];
// an invite in the Hub is already on the calendar, pencilled in; accepting inks it, declining removes it
const invOf = e => e.inv && (HUB.find(i => i.id === e.inv) || H.archived.find(i => i.id === e.inv));
const eventDeclined = e => invOf(e)?.rsvp === 'no';
const eventTent = e => !!e.inv && invOf(e)?.rsvp !== 'yes';
function monthGrid() {
  const now = new Date(), y = now.getFullYear(), mo = now.getMonth(), first = (new Date(y, mo, 1).getDay() + 6) % 7, days = new Date(y, mo + 1, 0).getDate(), prev = new Date(y, mo, 0).getDate();
  let h = ['M', 'T', 'W', 'T', 'F', 'S', 'S'].map(d => `<div class="dw">${d}</div>`).join('');
  for (let i = 0; i < 42; i++) {
    const n = i - first + 1, o = n < 1 || n > days, dd = n < 1 ? prev + n : n > days ? n - days : n;
    if (i >= 35 && n > days && i % 7 === 0) break;
    h += `<button class="d ${o ? 'o' : ''} ${!o && dd === now.getDate() ? 'today' : ''} ${!o && EVENTS.some(e => e.d === dd && !eventDeclined(e)) ? 'ev' : ''}">${dd}</button>`;
  }
  return `<div class="cal">${h}</div>`;
}
const agenda = () => `<div class="agenda">${EVENTS.filter(e => !eventDeclined(e)).sort((a, b) => a.d - b.d || a.t.localeCompare(b.t)).map(e => `<div class="agi ${e.p ? 'p' : ''} ${eventTent(e) ? 'tent' : ''}"><i></i><div><b>${esc(e.n)}</b><span class="t">${e.d === new Date().getDate() ? 'Today' : 'Nov ' + e.d} · ${e.t}${eventTent(e) ? ' · Invited' : ''}</span></div></div>`).join('')}</div>`;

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
    tb.innerHTML = `<button class="bp appsbtn" data-act="launcher" title="Start">${I('apps')}</button>
      <div class="mbar"></div><div class="apills"></div>
      <div class="bp wsd" title="Workspaces">${[1, 2, 3].map(n => `<button data-act="ws" data-arg="${n}" title="Workspace ${n}"></button>`).join('')}</div>
      <div class="bp mpill" data-act="openmusic" title="Music"><span class="art"></span><span class="mt" data-live="mtitle"></span><canvas class="wave" data-h="14" data-mini="1"></canvas><button class="pp" data-act="mplay" title="Play or pause"></button></div>
      <button class="bp spill" data-act="shade" title="Quick settings">${I('wifi')}${I('volume_up')}${I('battery_5_bar')}<b>84%</b></button>
      <button class="bp cpill" data-act="hubsheet" title="Hub and calendar"><span class="d" data-live="dshort"></span><span data-live="clock"></span><span class="hz"><span class="avs"></span><b class="hn" data-live="hubn"></b></span></button>`;
  }
  $$('.wsd button', tb).forEach((b, i) => { b.classList.toggle('on', i + 1 === D.ws); b.classList.toggle('has', WINS.some(w => w.ws === i + 1)); });
  const fw = focusedWin(), app = fw ? APPS[fw.app].name : 'Desktop';
  const mb = $('.mbar', tb);
  keyed($('.apills', tb), WINS.filter(w => w.ws === D.ws), w => w.id,
    w => { const b = document.createElement('button'); b.className = 'bp apill'; b.dataset.act = 'pill'; b.dataset.arg = w.id; b.dataset.w = w.id; b.innerHTML = `<span class="fill"></span>${aic(w.app)}<span class="t">${APPS[w.app].name}</span>`; return b; },
    (b, w) => {
      b.classList.toggle('focus', !!fw && fw.id === w.id && !w.min); b.classList.toggle('min', w.min); b.title = APPS[w.app].name;
      $('.fill', b).style.setProperty('--p', w.app === 'files' && !L.copy.need && !L.copy.done ? L.copy.pct + '%' : '0%');
      const need = w.app === 'files' && L.copy.need; let nd = $('.need', b); if (need && !nd) b.insertAdjacentHTML('beforeend', '<i class="need"></i>'); if (!need && nd) nd.remove();
      const un = w.app === 'hub' ? unreadOf('all') : HUB.filter(i => i.unread && i.app === w.app).length; let ud = $('.unr', b);
      if (un && !ud) b.insertAdjacentHTML('beforeend', '<i class="unr"></i>'); if (!un && ud) ud.remove();
      $('.t', b).textContent = w.app === 'music' ? `${APPS.music.name} · ${L.tracks[L.music.idx][0]}` : APPS[w.app].name;
    });
  const mkey = fw ? fw.app : '';
  if (mb.dataset.app !== mkey) { mb.dataset.app = mkey; mb.innerHTML = `<button class="mt app" data-act="mbm" data-arg="app">${fw ? aic(fw.app) : `<span class="aic dsk">${I('desktop_windows')}</span>`}<b>${esc(app)}</b>${I('expand_more', 'chev')}</button><button class="mt" data-act="mbm" data-arg="window">Window</button>`; }
  // the clock and the Hub are one pill: the newest senders stack up beside the time
  const cp = $('.cpill', tb), seen = new Set();
  const who = HUB.filter(i => i.unread && PREF.acc[i.a] !== false).sort((a, b) => b.t - a.t).filter(i => !seen.has(i.from) && seen.add(i.from)).slice(0, 3);
  const key = who.map(i => i.id).join(',');
  if (cp.dataset.who !== key) { cp.dataset.who = key; $('.avs', cp).innerHTML = who.length ? who.map(i => avatar(i, 22)).join('') : I('inbox'); }
  cp.classList.toggle('has', who.length > 0);
  cp.setAttribute('aria-expanded', String(D.hubSheet || D.hubDesk === 'dock'));
  $('.spill', tb).setAttribute('aria-expanded', String(D.shade)); $('.appsbtn', tb).setAttribute('aria-expanded', String(D.launcher));
  liveText();
}
/* menus for whatever is focused: real actions where the mockup has them, quiet greyed items where it does not */
function barMenu(which, el) {
  const fw = focusedWin(), id = fw?.id, nm = fw ? APPS[fw.app].name : 'Desktop', none = ['', 'block', 'noop', ''];
  const dis = (l, i, k) => [l, i, 'noop', '', k, true];
  const M = {
    app: fw ? [[`New ${nm} window`, 'add', 'openApp', fw.app], ['New note', 'sticky_note_2', 'desknote', ''], '-', [`${nm} settings`, 'settings', 'spageopen', fw.app === 'settings' ? 'look' : 'about'], [`Hide ${nm}`, 'visibility_off', 'wmin', id], [`Close ${nm}`, 'close', 'wclose', id]]
      : [['New note', 'sticky_note_2', 'desknote', ''], ['Open Files', 'folder_open', 'openApp', 'files'], '-', ['Settings', 'settings', 'openApp', 'settings'], ['Lock', 'lock', 'lock', '']],
    window: [...(fw ? [['Minimise', 'remove', 'wmin', id], [fw.max ? 'Leave full size' : 'Full size', 'open_in_full', 'wmax', id], ['Tile left', 'left_panel_close', 'snapz', `${id}|0,0,.5,1`], ['Tile right', 'right_panel_close', 'snapz', `${id}|.5,0,.5,1`], ...[1, 2, 3].filter(n => n !== fw.ws).map(n => [`Move to workspace ${n}`, 'move_item', 'wsmove', `${id}|${n}`]), '-'] : []),
      ['Tile all windows', 'dashboard', 'desktile', ''], ['Show the desktop', 'select_window_2', 'deskshow', '']],
  };
  menu(el, M[which]); $('#menu').dataset.bar = which; $$('#topbar .mt').forEach(b => b.classList.toggle('on', b === el));
}
Object.assign(ACT_EXTRA, {
  mbm: (which, el) => { if ($('#menu.on') && $('#menu').dataset.bar === which) { hidePop(); return; } barMenu(which, el); },
  noop: () => {},
});
// once a bar menu is open, sliding along the bar switches menus, as on a Mac
scr.addEventListener('pointerover', e => { const t = e.target.closest?.('#topbar .mt'); if (!t || !$('#menu.on') || !$('#menu').dataset.bar || $('#menu').dataset.bar === t.dataset.arg) return; barMenu(t.dataset.arg, t); });

/* ---------------------------------------------------------------- things on the desktop: widgets on the left, files on the right */
const DESKFILES = [['Home', 'home', 'folder', 'Home'], ['Release notes.pdf', 'picture_as_pdf', 'pdf', 'Downloads'], ['Offsite agenda.pdf', 'picture_as_pdf', 'pdf', 'Downloads'], ['Trails wallpapers', 'folder', 'folder', 'Downloads'], ['Screenshot 20 Nov.png', 'image', 'img', 'Pictures']];
function renderDesk() {
  let d = $('#desk'); if (!d) { d = document.createElement('div'); d.id = 'desk'; scr.insertBefore(d, $('#hub')); wireDesk(d); }
  if (MX.size !== 'expanded') { d.innerHTML = ''; return; }
  const nx = nextEvent(), evs = EVENTS.filter(e => e.d >= new Date().getDate() && !eventDeclined(e)).sort((a, b) => a.d - b.d || a.t.localeCompare(b.t)).slice(0, 3);
  const n = L.notes.find(x => x.id === 'n2') || L.notes[0];
  d.innerHTML = `<div class="dwid">
      <div class="wd wcal glass lg" data-act="openApp" data-arg="calendar"><div class="day"><span class="k">${now().toLocaleDateString('en-GB', { weekday: 'long' })}</span><b>${now().getDate()}</b></div>
        <div class="evs">${evs.map(e => `<div class="ev ${eventTent(e) ? 'tent' : ''}"><i></i><span><b>${esc(e.n)}</b>${e.d === new Date().getDate() ? 'Today' : 'Nov ' + e.d}, ${e.t}</span></div>`).join('') || '<span class="sub">Nothing coming up</span>'}</div></div>
      <div class="wd wwx glass lg"><div class="wtop"><span class="k">Riverside</span>${I('rainy')}</div><b class="deg">11°</b><span>Light rain</span><span class="sub">High 13° · Low 7°</span></div>
      <div class="wd wnote glass lg" data-act="openApp" data-arg="notes"><span class="k">${I('sticky_note_2')}${esc(n.title)}</span><div class="nb">${esc(n.body).split('\n').map(l => `<div>${l}</div>`).join('')}</div></div>
    </div>
    <div class="dfiles">${DESKFILES.map(([nm, i, k, place]) => `<button class="dfi" data-k="${k}" data-place="${place}" title="${esc(nm)}"><span class="fic">${I(i)}</span><span class="fn">${esc(nm)}</span></button>`).join('')}</div>`;
  hydrate(d); LG.soon();
}
function wireDesk(d) {
  scr.addEventListener('pointerdown', e => { if (!e.target.closest('.dfi')) $$('#desk .dfi.sel').forEach(x => x.classList.remove('sel')); });
  d.addEventListener('click', e => { const f = e.target.closest('.dfi'); $$('.dfi.sel', d).forEach(x => x !== f && x.classList.remove('sel')); if (f) { f.classList.add('sel'); e.stopPropagation(); } });
  d.addEventListener('dblclick', e => { const f = e.target.closest('.dfi'); if (!f) return; L.filesPlace = f.dataset.place; openApp('files', $('.fic', f)); refreshApp('files'); });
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
    <button class="tab" data-act="page" data-arg="1">${I('home')}<span class="lb">Home</span></button>
    <button class="tab" data-act="page" data-arg="2">${I('apps')}<span class="lb">Library</span></button></div><button class="sh" data-act="cycle" data-arg="1" title="Next (R1)">R1</button>`;
  $('.hcap', t).style.setProperty('--pg', D.page); $$('.tab', t).forEach((b, i) => b.classList.toggle('on', i === D.page));
  liveText();
}
/* the gesture bar: tap or flick up to go home, hold (or tap on home) for recent apps, slide sideways to switch apps */
function wireGest(g) {
  let s = null;
  g.addEventListener('pointerdown', e => { s = { x: e.clientX, y: e.clientY, t: performance.now(), id: e.pointerId }; g.setPointerCapture(e.pointerId); g.classList.add('held'); });
  g.addEventListener('pointermove', e => { if (!s || s.id !== e.pointerId) return; const dx = (e.clientX - s.x) / SC, dy = (e.clientY - s.y) / SC; g.style.transform = `translate(${dx * .4}px, ${Math.min(0, dy) * .5}px) scaleX(${1 + Math.min(0, dy) / -400})`; });
  const end = e => {
    if (!s || s.id !== e.pointerId) return; const dx = (e.clientX - s.x) / SC, dy = (e.clientY - s.y) / SC, held = performance.now() - s.t > 380; s = null; g.style.transform = ''; g.classList.remove('held');
    DRAGGED = true; setTimeout(() => DRAGGED = false, 0);
    if (Math.abs(dx) > 50 && Math.abs(dx) > Math.abs(dy) && D.app) { const list = [...ZORDER].reverse(); const i = list.indexOf(D.app); const nx = winById(list[(i + (dx < 0 ? 1 : list.length - 1)) % list.length]); if (nx && nx.id !== D.app) openWin(nx); return; }
    if (held || (!D.app && D.page === 1 && !D.recents && dy > -30)) { ACT.recents(); return; }
    goHome();
  };
  g.addEventListener('pointerup', end); g.addEventListener('pointercancel', end);
}
function renderNav() {
  const nb = $('#navbar'), m = MX;
  const mode = m.size === 'expanded' ? 'none' : D.input === 'pad' ? 'pad' : m.size === 'compact' ? 'gest' : m.size === 'medium' ? 'task' : 'none';
  if (nb.dataset.mode !== mode) {
    nb.dataset.mode = mode;
    if (mode === 'flow') nb.innerHTML = `<div class="tabcap glass lg"><span class="blob"></span>
        <button class="tab" data-act="page" data-arg="0" title="Hub">${I('inbox')}<span class="badge" data-live="hubn"></span></button>
        <button class="tab" data-act="page" data-arg="1" title="Frames">${I('view_agenda')}</button>
        <button class="tab" data-act="page" data-arg="2" title="Apps">${I('apps')}</button><i class="homebar"></i></div>`;
    else if (mode === 'task') nb.innerHTML = `<div class="taskbar glass lg"></div>`;
    else if (mode === 'gest') { nb.innerHTML = `<button class="gbar" title="Home. Hold, or tap on the home screen, for recent apps"><i></i></button>`; wireGest($('.gbar', nb)); }
    else if (mode === 'pad') nb.innerHTML = `<div class="hints"><span><b>A</b><em class="alab">Select</em></span><span><b>B</b>Back</span><span><b>Y</b>Hub</span><span><b>X</b>Search</span><span class="lr"><b class="w">L1</b><b class="w">R1</b>Move between</span><span><b class="w">☰</b>Quick menu</span><span class="hm"><b class="w">${I('radio_button_unchecked')}</b>Home</span></div>`;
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
   Traditional phone home: at a glance, two widgets, icons, search and a dock row
   ===================================================================== */
const HOMEGRID = ['calendar', 'clock', 'notes', 'photos', 'calc', 'terminal', 'game', 'settings'];
const HOMEDOCK = ['hub', 'music', 'files', 'calendar'];
function renderHome() {
  let h = $('#home'); if (!h) { h = document.createElement('div'); h.id = 'home'; h.className = 'pane home'; scr.insertBefore(h, $('#hub')); }
  if (MX.hand) { renderConsole(h); return; }
  if (!(MX.size === 'compact')) { h.innerHTML = ''; h.dataset.sig = ''; return; }
  const nx = nextEvent(), [t, a] = L.tracks[L.music.idx], n = unreadOf('all');
  const tile = id => `<button class="atile" data-act="openApp" data-arg="${id}" data-app="${id}">${aic(id)}<span class="n">${APPS[id].name}</span>${id === 'hub' && n ? `<span class="badge">${n}</span>` : ''}</button>`;
  h.innerHTML = `<div class="hglance" data-act="openApp" data-arg="calendar"><b>${now().toLocaleDateString('en-GB', { weekday: 'long', day: 'numeric' })}</b><span>${I('event')}${nx ? `${esc(nx.n)}, ${nx.d === new Date().getDate() ? '' : 'Nov ' + nx.d + ' '}${nx.t}` : 'No events today'}<i class="dot"></i>${I('rainy')}11°</span></div>
    <span class="hsp"></span>
    <div class="hgrid">${HOMEGRID.map(tile).join('')}</div>
    <div class="hdots"><button data-act="page" data-arg="0" title="Hub">${I('inbox')}${n ? '<i class="nd"></i>' : ''}</button><button class="on" data-act="page" data-arg="1" title="Home"></button></div>
    <div class="hdock">${HOMEDOCK.map(tile).join('')}</div>
    <button class="hsearch" data-act="search">${I('search')}<span>Search</span><span class="mic">${I('mic')}</span></button>`;
  hydrate(h); drawWaves();
}

/* =====================================================================
   Handheld: a console home. The selected tile's art fills the screen behind a big title,
   tiles run along the bottom and grow when chosen, system buttons sit top right.
   ===================================================================== */
const GMETA = [['Continue playing', 'Chapter 3 · 62% · played 2 h ago', 'Continue'], ['Jump back in', 'Level 12 · played yesterday', 'Play'], ['New for you', 'The autumn update is here', 'Play'], ['Your season', 'Cup 4 of 6 · 3 friends playing', 'Play']];
function consoleTiles() {
  const run = id => WINS.some(w => w.app === id);
  const [t, a] = L.tracks[L.music.idx], n = unreadOf('all');
  return [
    ...GAMES.map(([nm, , wi], i) => ({ nm, bg: GART[nm], hero: GART[nm], k: run('game') && i === 0 ? 'Suspended' : GMETA[i][0], meta: GMETA[i][1], go: run('game') && i === 0 ? 'Resume' : GMETA[i][2], act: 'openApp', arg: 'game', game: true })),
    { nm: 'Music', id: 'music', hero: 'var(--art)', k: run('music') ? 'Running' : 'Music', meta: `${t} · ${a}`, go: L.music.playing ? 'Open' : 'Play', act: 'openApp', arg: 'music' },
    { nm: 'Hub', id: 'hub', hero: 'radial-gradient(circle at 70% 30%, var(--primary-container), var(--surface) 70%)', k: 'Messages and mail', meta: n ? `${n} new` : 'All caught up', go: 'Open', act: 'page', arg: '0' },
    { nm: 'Photos', id: 'photos', hero: PHOTOS[0], k: 'Album', meta: 'Screenshots and clips', go: 'Open', act: 'openApp', arg: 'photos' },
    { nm: 'All software', lib: true, hero: 'radial-gradient(circle at 30% 30%, var(--tertiary-container), var(--surface) 75%)', k: 'Library', meta: `${GRID.length + GAMES.length} installed`, go: 'Browse', act: 'page', arg: '2' },
  ];
}
function consoleHero(tl) {
  return `<span class="k">${tl.k}</span><b class="ct">${esc(tl.nm)}</b><span class="cm">${esc(tl.meta)}</span>
    <div class="cbtns"><button class="cbtn pri" data-act="${tl.act}" data-arg="${tl.arg}"><b>A</b>${tl.go}</button><button class="cbtn" data-act="shade"><b class="w">☰</b>Options</button></div>`;
}
function renderConsole(h) {
  const tiles = consoleTiles(); D.cSel = clamp(D.cSel || 0, 0, tiles.length - 1); const tl = tiles[D.cSel], n = unreadOf('all');
  const html = `<div class="con"><div class="cbg" style="background:${tl.hero} center/cover"></div>
    <div class="csys"><button class="cs" data-act="page" data-arg="0" title="Hub">${I('inbox')}${n ? `<span class="badge">${n}</span>` : ''}</button><button class="cs" data-act="openApp" data-arg="photos" title="Album">${I('photo_library')}</button><button class="cs" data-act="openApp" data-arg="settings" title="Settings">${I('settings')}</button><button class="cs" data-act="power" title="Power">${I('power_settings_new')}</button></div>
    <div class="chero">${consoleHero(tl)}</div>
    <div class="crow">${tiles.map((x, i) => `<button class="ctile ${i === D.cSel ? 'sel' : ''} ${x.game ? 'g' : ''} ${x.lib ? 'lib' : ''}" data-ci="${i}" data-act="${x.act}" data-arg="${x.arg}" title="${esc(x.nm)}" ${x.game ? `style="--cv:${x.bg}"` : ''}>${x.game ? '' : x.lib ? I('apps') : aic(x.id)}<span class="cn">${esc(x.nm)}</span>${x.k === 'Suspended' || x.k === 'Running' ? '<i class="crun"></i>' : ''}</button>`).join('')}</div></div>`;
  if (h.dataset.sig === html) return; h.dataset.sig = html; h.innerHTML = html;
  $$('.ctile', h).forEach(b => b.addEventListener('pointerenter', e => { if (e.pointerType === 'mouse') consoleSel(+b.dataset.ci); }));
}
function consoleSel(i) {
  const h = $('#home'), tiles = consoleTiles(); if (!h || !MX.hand || i === D.cSel) return; D.cSel = i; const tl = tiles[i];
  $$('.ctile', h).forEach((b, j) => b.classList.toggle('sel', j === i));
  const bg = $('.cbg', h), nb = bg.cloneNode(); nb.style.background = `${tl.hero} center/cover`; nb.classList.add('in'); bg.after(nb); setTimeout(() => bg.remove(), SPD());
  const ch = $('.chero', h); ch.innerHTML = consoleHero(tl); ch.classList.remove('swap'); void ch.offsetWidth; ch.classList.add('swap'); h.dataset.sig = '';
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
  if (a === 'game') return `<div class="fbody" style="background:${GART.Starlane};color:#fff"><span class="k" style="color:#fff">Paused</span><div style="flex:1"></div><b style="font-size:20px;font-stretch:130%;font-weight:800">Starlane</b><span style="font-size:12px">Chapter 3 · 62%</span></div>`;
  if (a === 'hub') { const top = HUB.filter(i => i.unread).sort((x, y) => y.t - x.t).slice(0, 3); return `<div class="fbody"><span class="k">${unreadOf('all') || 'Nothing'} new</span>${top.map(i => `<div style="display:flex;gap:8px;align-items:center;font-size:12.5px;min-width:0">${avatar(i, 24)}<b style="white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${esc(i.from)}</b></div>`).join('')}</div>`; }
  if (a === 'calendar') return `<div class="fbody"><span class="k">Up next</span><b style="font-size:16px">${EVENTS[0].n}</b><span class="sub">Today · ${EVENTS[0].t}</span></div>`;
  if (a === 'photos') return `<div class="fbody" style="padding:6px"><div class="pgrid" style="grid-template-columns:1fr 1fr">${[0, 2, 3, 4].map(i => `<i style="background:${PHOTOS[i]};background-position:${i * 20}% 40%"></i>`).join('')}</div></div>`;
  return `<div class="fbody"></div>`;
}
/* Frames pack without holes: the newest is a wide hero, the rest are squares, and any
   gap left at the end is closed by widening the last frames. Every row is the same height. */
function packFrames(wrap, n) {
  const grid = MX.size === 'medium', fw = $('#frames').clientWidth;
  const cols = fw >= 1250 ? 5 : fw >= 820 ? 4 : fw >= 520 ? 3 : 2;
  const kids = [...wrap.children];
  kids.forEach(k => { k.classList.remove('wide'); $('.fcard', k).style.setProperty('--far', MX.hand ? '3/4' : MX.size === 'compact' ? (MX.short ? '1/1' : '9/15') : MX.short ? '4/3' : '1/1'); });
  if (!grid || !n) return;
  const wide = new Set([0]);
  const r = (n + 1) % cols; let need = r ? cols - r : 0;
  for (let i = n - 1; need > 0 && i > 0; i--, need--) wide.add(i);
  kids.forEach((k, i) => { if (wide.has(i)) { k.classList.add('wide'); $('.fcard', k).style.setProperty('--far', MX.short ? '8/3' : '2/1'); } });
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
        <div class="fcard" data-act="openWin" data-arg="${w.id}" data-f>${frameBody(w)}</div>`;
    });
  packFrames(wrap, list.length);
  let ca = $('.clearall', box); if (MX.size === 'compact' && !MX.hand && list.length) { if (!ca) box.insertAdjacentHTML('beforeend', `<button class="clearall" data-act="clearall">${I('clear_all')}Clear all</button>`); } else ca?.remove();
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
      <button class="fab shape" data-act="compose" title="Compose" style="--clip:${shape('sunny')}">${I('edit')}</button><div class="hcal"></div></section><section class="hdetail"></section></div><span class="hubedge" title="Drag to resize the Hub"><i></i></span>`;
  }
  const tot = unreadOf('all');
  const mid = MX.size === 'medium', big = MX.size === 'expanded';
  $('.hrail', hub).innerHTML = (!mid ? '' : `<button class="ib rtop" data-act="hubmode" data-arg="${D.hubMode === 'rail' ? 'open' : 'rail'}" title="${D.hubMode === 'rail' ? 'Open the Hub' : 'Make the Hub a sidebar'}">${I(D.hubMode === 'rail' ? 'left_panel_open' : 'left_panel_close')}</button>`) +
    ACCTS.filter(a => a.id === 'all' || PREF.acc[a.id]).map(a => { const n = unreadOf(a.id); return `<button class="ra ${H.acct === a.id ? 'on' : ''}" data-act="hubacct" data-arg="${a.id}" title="${a.name}"><span class="pill">${I(a.icon)}</span>${n ? `<span class="badge">${n}</span>` : ''}<span class="l">${a.name}</span></button>`; }).join('') +
    (!mid ? '' : `<span class="rsp"></span><button class="ib" data-act="hubmode" data-arg="min" title="Hide the Hub">${I('visibility_off')}</button>`);
  const expandBtn = big ? (D.hubDesk === 'window' ? '' : `<button class="ib" data-act="compose" title="Compose">${I('edit')}</button><button class="ib" data-act="hubwin" title="Open in a window">${I('open_in_new')}</button>`
      + (D.hubDesk === 'dock' ? `<button class="ib on" data-act="hubundock" title="Unpin">${I('keep_off')}</button>` : `<button class="ib" data-act="hubdock" title="Pin beside your windows">${I('keep')}</button>`))
    : !mid ? '' : D.hubPeek && D.hubMode === 'min' ? `<button class="btn tonal sm" data-act="hubmode" data-arg="open" title="Keep the Hub open">${I('keep')}Keep open</button>`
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
  renderHubDetail(); renderHubCal();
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
/* on a desktop the Hub is also where the clock lives: a calendar card pours open at its foot */
function nextEvent() { const d = new Date().getDate(); return EVENTS.filter(e => e.d >= d && !eventDeclined(e)).sort((a, b) => a.d - b.d || a.t.localeCompare(b.t))[0]; }
function renderHubCal() {
  const c = $('#hub .hcal'); if (!c) return;
  if (MX.size !== 'expanded' || D.hubDesk === 'window') { c.innerHTML = ''; return; }
  const nx = nextEvent();
  c.classList.toggle('on', D.hubCal);
  c.innerHTML = `<button class="hcalh" data-act="hubcal" aria-expanded="${D.hubCal}"><span class="day"><b>${dateLong()}</b><span class="sub">${nx ? `Next: ${esc(nx.n)}, ${nx.d === new Date().getDate() ? '' : 'Nov ' + nx.d + ' '}${nx.t}` : 'Nothing coming up'}</span></span>${I('expand_less', 'chev')}</button>
    <div class="hcalb"><div><div class="hcalin">${monthGrid()}${agenda()}</div></div></div>`;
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
function hubChanged() { if (MX.size === 'expanded' && $('#desk')) renderDesk(); renderHub(); renderEdgeTab(); renderStatus(); renderTopbar(); renderNav(); if (D.lock) renderLock(); if (D.shade) renderShade(); if (D.cal) renderCal(); liveText(); }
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
    if (MX.size !== 'medium' || D.lock || e.button) return;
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
    box.innerHTML = `<div class="appsin lg"><div class="asearch">${I('search')}<input id="aq" placeholder="Search apps, people, settings" autocomplete="off"><span class="dhandle"></span><span class="lmodes"><button class="ib" data-act="lfull" title="Full screen or panel">${I('open_in_full')}</button></span></div><div class="ascroll scroll"></div><div class="sfoot"></div></div>`;
    const q = $('#aq'); q.addEventListener('input', () => { D.q = q.value; renderAppsBody(); });
    q.addEventListener('keydown', e => { if (e.key === 'Enter') { $('#apps .srow')?.click(); } if (e.key === 'Escape') { q.blur(); back(); } e.stopPropagation(); });
  }
  $('#apps .lmodes .ms').textContent = ic(D.lfull ? 'close_fullscreen' : 'open_in_full');
  renderAppsBody(); renderStartFoot();
}
/* desktop Start: pinned apps (or all of them, A to Z), what you touched recently, and a footer for the day and power */
const RECENT = [
  ['Release notes.pdf', 'picture_as_pdf', 'files', 'Downloads · today, 19:24', 'var(--tertiary-container)', 'var(--on-tertiary-container)'],
  ['Release checklist', 'sticky_note_2', 'notes', 'Notes · edited today', 'var(--tertiary)', 'var(--on-tertiary)'],
  ['Offsite agenda.pdf', 'picture_as_pdf', 'files', 'From Ana Ruiz · today', 'var(--tertiary-container)', 'var(--on-tertiary-container)'],
  ['Trails wallpapers', 'folder', 'files', 'Downloads · yesterday', 'var(--primary-container)', 'var(--on-primary-container)'],
];
/* what Start offers before you type: the few things you are most likely to do next */
function suggestions() {
  const out = [], m = HUB.filter(i => i.unread && i.k === 'msg').sort((a, b) => b.t - a.t)[0];
  if (m) out.push([avatar(m, 28), `Reply to ${esc(m.from.split(' ')[0])}`, esc(preview(m)), 'hubopenfrom', m.id]);
  const inv = HUB.find(i => i.k === 'invite' && !i.rsvp); if (inv) out.push([`<span class="si" style="background:var(--tertiary-container);color:var(--on-tertiary-container)">${I('event')}</span>`, esc(inv.subj), esc(inv.when), 'hubopenfrom', inv.id]);
  const [t] = L.tracks[L.music.idx]; out.push([`<span class="si art"></span>`, L.music.playing ? `Playing ${esc(t)}` : `Resume ${esc(t)}`, 'Music', 'openmusic', '']);
  out.push([`<span class="si" style="background:var(--tertiary-container);color:var(--on-tertiary-container)">${I('picture_as_pdf')}</span>`, 'Release notes.pdf', 'Opened today', 'openApp', 'files']);
  return `<div class="sugg">${out.map(([ic2, a, b, act, arg]) => `<button class="sgc" data-act="${act}" data-arg="${arg}">${ic2}<span class="t"><b>${a}</b><span>${b}</span></span></button>`).join('')}</div>`;
}
const CATS = [['all', 'All', 'apps'], ['work', 'Work', 'work'], ['media', 'Media', 'perm_media'], ['tools', 'Tools', 'construction'], ['games', 'Games', 'sports_esports']];
const CAT = { hub: 'work', files: 'work', notes: 'work', calendar: 'work', terminal: 'tools', music: 'media', photos: 'media', clock: 'tools', calc: 'tools', settings: 'tools', game: 'games' };
function groupedSearch(q, raw) {
  const g = [];
  const apps = GRID.filter(id => APPS[id].name.toLowerCase().includes(q));
  if (apps.length) g.push(['Apps', apps.map(id => [aic(id), APPS[id].name, 'App', 'openApp', id])]);
  const files = [...RECENT.map(r => [r[0], r[1], r[2], r[3]]), ...DESKFILES.map(f => [f[0], f[1], 'files', f[3]])].filter((f, i, a) => f[0].toLowerCase().includes(q) && a.findIndex(x => x[0] === f[0]) === i);
  if (files.length) g.push(['Files', files.map(([n, i, app, sub]) => [`<span class="aic" style="--ai-bg:var(--tertiary-container);--ai-fg:var(--on-tertiary-container);--clip:${shape('square')}">${I(i)}</span>`, esc(n), esc(sub), 'openApp', app])]);
  const ppl = HUB.filter(it => (it.from + ' ' + (it.subj || '') + ' ' + preview(it)).toLowerCase().includes(q)).slice(0, 4);
  if (ppl.length) g.push(['People and messages', ppl.map(it => [avatar(it, 40), esc(it.from), esc(it.subj || preview(it)), 'hubopenfrom', it.id])]);
  const sets = SETS.filter(x => (x[1] + ' ' + x[2]).toLowerCase().includes(q));
  if (sets.length) g.push(['Settings', sets.map(x => [`<span class="aic" style="--ai-bg:${x[4]};--ai-fg:${x[5]};--clip:${shape('circle')}">${I(x[3])}</span>`, x[1], x[2], 'spageopen', x[0]])]);
  g.push(['Do it now', [[`<span class="aic" style="--ai-bg:var(--primary);--ai-fg:var(--on-primary);--clip:${shape('circle')}">${I('chat')}</span>`, `Message “${esc(raw)}”`, 'Hub', 'iact', 'msg'], [`<span class="aic" style="--ai-bg:var(--tertiary);--ai-fg:var(--on-tertiary);--clip:${shape('circle')}">${I('sticky_note_2')}</span>`, `New note: ${esc(raw)}`, 'Notes', 'iact', 'note']]]);
  let first = true;
  return `<div class="sres grouped">${g.map(([h, rows]) => `<div class="sgh">${h}</div>` + rows.map(([icon, t, sub, a, arg]) => { const f = first; first = false; return `<button class="srow ${f ? 'first' : ''}" data-act="${a}" data-arg="${arg}">${icon}<span class="t"><b>${t}</b><span class="sub">${sub}</span></span>${f ? '<kbd class="ent">Enter</kbd>' : I('north_west', 'go')}</button>`; }).join('')).join('')}</div>`;
}
function startBody(full) {
  if (D.lall) {
    const az = [...GRID].sort((a, b) => APPS[a].name.localeCompare(APPS[b].name));
    return `<div class="ssec"><b>All apps</b><button class="btn text sm" data-act="lall">${I('arrow_back')}Pinned</button></div><div class="alist">${az.map((id, i) => {
      const l = APPS[id].name[0], head = i === 0 || APPS[az[i - 1]].name[0] !== l ? `<div class="alet">${l}</div>` : '';
      return head + `<button class="arow" data-act="openApp" data-arg="${id}">${aic(id)}<span>${APPS[id].name}</span>${winOfApp(id) ? '<i class="runs" title="Open"></i>' : ''}</button>`; }).join('')}</div>`;
  }
  const cat = D.lcat || 'all', ids = full ? (cat === 'all' ? [...GRID, 'game'] : [...GRID, 'game'].filter(id => CAT[id] === cat)) : GRID;
  return `${suggestions()}${full ? `<div class="lcats">${CATS.map(([k, n, i]) => `<button class="chip" aria-pressed="${cat === k}" data-act="lcat" data-arg="${k}">${I(i)}${n}</button>`).join('')}</div>` : `<div class="ssec"><b>Pinned</b><button class="btn text sm" data-act="lall">All apps${I('chevron_right')}</button></div>`}
    <div class="sgrid">${ids.map(id => `<button class="atile" data-act="openApp" data-arg="${id}">${aic(id)}<span class="n">${APPS[id].name}</span>${winOfApp(id) ? '<i class="runs"></i>' : ''}</button>`).join('')}</div>
    ${!full || cat === 'all' ? `<div class="ssec"><b>Recent</b></div>
    <div class="srec">${RECENT.map(([n, i, app, sub, bg, fg]) => `<button class="rrow" data-act="openApp" data-arg="${app}"><span class="ri" style="background:${bg};color:${fg}">${I(i)}</span><span class="t"><b>${esc(n)}</b><span class="sub">${esc(sub)}</span></span></button>`).join('')}</div>` : ''}
    ${full && (cat === 'all' || cat === 'games') ? `<div class="ssec"><b>Games</b></div><div class="sgames">${GAMES.map(([n]) => `<button class="cover" data-act="openApp" data-arg="game" style="--cv:${GART[n]}"><b>${n}</b></button>`).join('')}</div>` : ''}`;
}
function renderStartFoot() {
  const f = $('#apps .sfoot'); if (!f) return; const nx = nextEvent();
  f.innerHTML = `<button class="snext" data-act="cal" title="Calendar">${I('event')}<span class="t"><b>${nx ? esc(nx.n) : 'Nothing coming up'}</b>${nx ? `<span class="sub">${nx.d === new Date().getDate() ? 'Today' : 'Nov ' + nx.d}, ${nx.t}</span>` : ''}</span></button>
    <span class="sp"></span><button class="ib" data-act="openApp" data-arg="settings" title="Settings">${I('settings')}</button><button class="ib" data-act="lock" title="Lock">${I('lock')}</button><button class="ib" data-act="power" title="Power">${I('power_settings_new')}</button>`;
}
Object.assign(ACT_EXTRA, {
  lcat: (k, el) => { D.lcat = k; renderAppsBody(); const r = relRect(el), a = relRect($('#apps')); wave($('#apps'), '.sgrid .atile', a ? (r.x + r.w / 2 - a.x) / a.w : .5, .2, 300); },
  lall: () => { D.lall = !D.lall; renderAppsBody(); $('#apps .ascroll').scrollTop = 0; },
  power: (a, el) => menu(el, [['Sleep', 'bedtime', 'pw', 'sleep'], ['Restart', 'restart_alt', 'pw', 'restart'], ['Shut down', 'power_settings_new', 'pw', 'off']], true),
  pw: v => { hidePop(); if (v === 'sleep') { lockNow('aod'); return; } closeAll(); layout(); snack(v === 'off' ? 'This is a mockup, so it stays on' : 'This is a mockup, so nothing restarts'); },
});
function waveStart() { if (MX.size !== 'expanded' || !D.launcher) return; wave($('#apps'), '.sgc,.lcats .chip,.ssec,.sgrid .atile,.rrow,.sgames .cover,.sfoot > *', D.lfull ? .5 : 0, 0, D.lfull ? 520 : 400); }
function renderAppsBody() {
  const sc = $('#apps .ascroll'), q = D.q.trim().toLowerCase();
  if (q) {
    const rows = [];
    const raw = D.q.trim();
    rows.push(['act', 'chat', 'var(--primary)', 'var(--on-primary)', `Message “${esc(raw)}”`, 'Instant action · Hub', `iact|msg`]);
    rows.push(['act', 'sticky_note_2', 'var(--tertiary)', 'var(--on-tertiary)', `New note: ${esc(raw)}`, 'Instant action · Notes', `iact|note`]);
    for (const id of GRID) if (APPS[id].name.toLowerCase().includes(q)) rows.unshift(['app', id, null, null, APPS[id].name, 'App', `openApp|${id}`]);
    for (const s of SETS) if ((s[1] + ' ' + s[2]).toLowerCase().includes(q)) rows.push(['set', s[3], 'var(--secondary-container)', 'var(--on-secondary-container)', s[1], 'Settings · ' + s[2], `spageopen|${s[0]}`]);
    if (MX.size === 'expanded') { sc.innerHTML = groupedSearch(q, raw); return; }
    for (const it of HUB) if ((it.from + ' ' + (it.subj || '') + ' ' + preview(it)).toLowerCase().includes(q)) rows.push(['hub', null, null, null, esc(it.from), esc(it.subj || preview(it)), `hubopenfrom|${it.id}`, it]);
    sc.innerHTML = `<div class="sres">${rows.slice(0, 12).map(([k, i, bg, fg, t, s, act, it], n) => { const [a, arg] = act.split('|'); const icon = k === 'app' ? aic(i) : k === 'hub' ? avatar(it, 40) : `<span class="aic" style="--ai-bg:${bg};--ai-fg:${fg};--clip:${shape('circle')}">${I(i)}</span>`; return `<button class="srow ${n === 0 ? 'first' : ''}" data-act="${a}" data-arg="${arg}">${icon}<span class="t"><b>${t}</b><span class="sub">${s}</span></span>${I('north_west', 'go')}</button>`; }).join('')}</div>`;
    return;
  }
  if (MX.size === 'expanded') { sc.innerHTML = startBody(D.lfull); drawWaves(); return; }
  if (MX.size === 'compact' && !MX.hand) { const az = [...GRID, 'game'].sort((a, b) => APPS[a].name.localeCompare(APPS[b].name)); sc.innerHTML = `<div class="dlabel">All apps</div><div class="agrid">${az.map(id => `<button class="atile" data-act="openApp" data-arg="${id}">${aic(id)}<span class="n">${APPS[id].name}</span></button>`).join('')}</div>`; return; }
  const ev = EVENTS[0];
  const open = MX.size !== 'compact' && WINS.length ? `<div class="asec">Open</div><div class="chips" style="margin-bottom:6px">${WINS.map(w => `<button class="chip" data-act="openWin" data-arg="${w.id}">${aic(w.app, 'mini')}${APPS[w.app].name}</button>`).join('')}</div>` : '';
  sc.innerHTML = `<div class="glance"><div class="gw clockw" data-act="openApp" data-arg="clock" data-f><span class="k">${now().toLocaleDateString('en-GB', { weekday: 'long' })}</span><span class="big" data-live="clock">${hhmm()}</span><span class="sub">${now().toLocaleDateString('en-GB', { day: 'numeric', month: 'long' })} · 11° light rain</span></div>
    <div class="gw ev" data-act="openApp" data-arg="calendar" data-f><span class="k">Next</span><b style="font-size:16px;line-height:1.2">${ev.n}</b><span style="font-size:12.5px">Today · ${ev.t}</span></div>
    <div class="gw play" data-act="openmusic" data-f style="background:var(--art);color:#fff"><span class="k" style="color:#fff">Playing</span><b data-live="mtitle">${L.tracks[L.music.idx][0]}</b><canvas class="wave" data-h="14" data-light="1"></canvas></div></div>
    ${open}<div class="asec">Apps</div><div class="agrid">${GRID.map(id => `<button class="atile" data-act="openApp" data-arg="${id}">${aic(id)}<span class="n">${APPS[id].name}</span></button>`).join('')}</div>
    <div class="gamesec"><div class="asec">${I('sports_esports')}Games</div><div class="games">${GAMES.map(([n]) => `<button class="cover" data-act="openApp" data-arg="game" style="--cv:${GART[n]}"><b>${n}</b></button>`).join('')}</div></div>`;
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
/* Quick settings: the two connections as big tiles that open their own lists, brightness and volume
   as tall liquid bars beside them, six compact toggles, then what is playing. Nothing that lives elsewhere. */
const NETS = [['Home network', 'wifi', true], ['Studio 5G', 'wifi', true], ['Café Lumen', 'wifi_2_bar', false], ['Phone hotspot', 'wifi_tethering', true]];
const BTS = [['Buds', 'earbuds'], ['Desk keyboard', 'keyboard'], ['Kitchen speaker', 'speaker']];
const QSMALL = ['dnd', 'dark', 'flash', 'rot', 'saver', 'plane'];
const QSHORT = { dnd: 'Do not disturb', dark: 'Dark theme', flash: 'Torch', rot: 'Auto-rotate', saver: 'Battery saver', plane: 'Aeroplane' };
/* on a phone the shade also carries notifications: the Hub's new items, each with its one obvious action */
function phoneNotifs() {
  const list = HUB.filter(i => i.unread && PREF.acc[i.a] !== false).sort((a, b) => b.t - a.t);
  if (!list.length) return `<div class="qnh"><b>No notifications</b></div>`;
  return `<div class="qnh"><b>Notifications</b><button class="btn text sm" data-act="hubgo" data-arg="all">Open Hub</button></div><div class="qnl">${list.map(it => {
    const a = acct(it.a); let act = '';
    if (it.k === 'invite') act = `<button class="btn sm fill" data-act="rsvp" data-arg="${it.id}|yes">${I('check')}Accept</button><button class="btn sm text" data-act="rsvp" data-arg="${it.id}|no">Decline</button>`;
    else if (it.k === 'call') act = `<button class="btn sm tonal" data-act="callback" data-arg="${it.id}">${I('call')}Call back</button>`;
    else act = `<button class="btn sm tonal" data-act="hubopenfrom" data-arg="${it.id}">${I('reply')}Reply</button>`;
    return `<div class="qn"><div class="qnb" data-act="hubopenfrom" data-arg="${it.id}">${avatar(it, 36)}<div class="t"><div class="htop"><b>${esc(it.from)}</b><span class="ms ac">${ic(a.icon)}</span><time>${fmtT(it.t)}</time></div>${it.subj ? `<div class="hsubj">${esc(it.subj)}</div>` : ''}<div class="hpre">${esc(preview(it))}</div></div></div>
      <div class="qna">${act}<span class="sp"></span><button class="ib" data-act="hubarchive" data-arg="${it.id}" title="Dismiss">${I('close')}</button></div></div>`; }).join('')}</div>`;
}
function renderShade() {
  const sh = $('#shade'), [t, a] = L.tracks[L.music.idx], big = MX.size === 'expanded';
  if (!L.qs.net) L.qs.net = 'Home network'; if (L.qs.btDev === undefined) L.qs.btDev = 'Buds';
  const sub = { wifi: () => L.qs.plane ? 'Aeroplane mode' : L.qs.wifi ? L.qs.net : 'Off', bt: () => L.qs.bt ? `${L.qs.btDev} connected` : 'Off' };
  const bigTile = (id, name, icon) => `<div class="qbig ${qsOn(id) ? 'on' : ''}"><button class="qt" data-act="qt" data-arg="${id}"><span class="qi">${I(icon)}</span><span class="t"><b>${name}</b><span class="st">${sub[id]()}</span></span></button><button class="qmore" data-act="qdet" data-arg="${id}" title="${name} options">${I('chevron_right')}</button></div>`;
  const vsl = (k, icon, v, title) => `<div class="xsl v" data-sl="${k}" style="--v:${v}" title="${title}"><div class="fl"></div><span class="pct">${Math.round(v * 100)}</span>${I(icon)}</div>`;
  let det = '';
  if (D.qdet === 'wifi') det = `<div class="qdhead"><button class="ib" data-act="qdet" data-arg="" title="Back">${I('arrow_back')}</button><b>Wi-Fi</b>${sw(L.qs.wifi && !L.qs.plane, 'qt', 'wifi')}</div>
      <div class="qlist">${L.qs.wifi && !L.qs.plane ? NETS.map(([n, i, lockd]) => `<button class="qrow ${L.qs.net === n ? 'on' : ''}" data-act="qnet" data-arg="${esc(n)}">${I(i)}<span class="t"><b>${esc(n)}</b><span class="sub">${L.qs.net === n ? 'Connected' : lockd ? 'Secured' : 'Open'}</span></span>${L.qs.net === n ? I('check') : lockd ? I('lock', 'dim') : ''}</button>`).join('') : `<p class="sub qempty">Wi-Fi is off</p>`}</div>
      <button class="btn text sm qset" data-act="spageopen" data-arg="wifi">${I('settings')}Network settings</button>`;
  else if (D.qdet === 'bt') det = `<div class="qdhead"><button class="ib" data-act="qdet" data-arg="" title="Back">${I('arrow_back')}</button><b>Bluetooth</b>${sw(L.qs.bt, 'qt', 'bt')}</div>
      <div class="qlist">${L.qs.bt ? BTS.map(([n, i]) => `<button class="qrow ${L.qs.btDev === n ? 'on' : ''}" data-act="qbt" data-arg="${esc(n)}">${I(i)}<span class="t"><b>${esc(n)}</b><span class="sub">${L.qs.btDev === n ? 'Connected' : 'Paired'}</span></span>${L.qs.btDev === n ? I('check') : ''}</button>`).join('') : `<p class="sub qempty">Bluetooth is off</p>`}</div>`;
  sh.innerHTML = `<div class="qhead">${big ? `<div class="clk sm"><b>${L.qs.saver ? 'Saving battery' : '84%'}</b><span>About 9 h left</span></div>` : `<div class="clk"><b data-live="clock">${hhmm()}</b><span>${dateLong()} · 84%, about 9 h</span></div>`}
      <button class="ib" data-act="openApp" data-arg="settings" title="Settings">${I('settings')}</button><button class="ib" data-act="lock" title="Lock">${I('lock')}</button><button class="ib" data-act="power" title="Power">${I('power_settings_new')}</button></div>
    <div class="qpages ${D.qdet ? 'det' : ''}"><div class="qmain">
      <div class="qtop">${bigTile('wifi', 'Wi-Fi', L.qs.wifi && !L.qs.plane ? 'wifi' : 'wifi_off')}${bigTile('bt', 'Bluetooth', 'bluetooth')}
        ${vsl('bright', 'brightness_6', D.bright, 'Brightness')}${vsl('vol', D.vol < .02 ? 'volume_off' : 'volume_up', D.vol, 'Volume')}</div>
      <div class="qsmall">${QSMALL.map(id => { const q = QS.find(x => x[0] === id); return `<button class="qc ${qsOn(id) ? 'on' : ''}" data-act="qt" data-arg="${id}" title="${q[1]}"><span class="qi">${I(q[2])}</span><span class="l">${QSHORT[id]}</span></button>`; }).join('')}</div>
      <div class="qmedia"><span class="art"></span><div class="t"><b data-live="mtitle">${t}</b><span class="sub">${a}</span><canvas class="wave" data-h="16"></canvas></div>
        <div class="mc"><button class="ib" data-act="mprev" title="Previous">${I('skip_previous')}</button><button class="pp" data-act="mplay" title="Play or pause">${I(L.music.playing ? 'pause' : 'play_arrow')}</button><button class="ib" data-act="mnext" title="Next">${I('skip_next')}</button></div></div>
      ${MX.size === 'compact' ? phoneNotifs() : ''}
    </div><div class="qdet">${det}</div></div>`;
  hydrate(sh); drawWaves(); LG.soon();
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
function unlock() {
  D.lock = null; D.pin = ''; scr.classList.remove('waking'); void scr.offsetWidth; scr.classList.add('waking'); layout();
  setTimeout(() => scr.classList.remove('waking'), SPD() + 500);
  if (MX.size === 'expanded') wave($('#desk'), '.wd,.dfi', .5, .5, 360); else if (MX.hand) wave($('#home'), '.ctile,.chero,.csys', 0, 1, 300);
}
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
  if (except !== 'overview') D.overview = false; if (except !== 'peek') D.hubPeek = false; if (except !== 'hubsheet') D.hubSheet = false; if (except !== 'recents') D.recents = false; hidePop();
}
function hidePop() { $$('#topbar .mt.on').forEach(b => b.classList.remove('on')); $('#menu').classList.remove('on'); $('#snappop').classList.remove('on'); $('.ghost')?.classList.remove('on'); }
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
  if (id === 'hub' && MX.size !== 'expanded') { hubGo('all'); return; }
  let w = winOfApp(id);
  if (!w) {
    const f = id === 'hub' ? { x: .14, y: .05, w: .72, h: .88 } : { x: .12 + (WINS.length % 4) * .06, y: .08 + (WINS.length % 4) * .05, w: id === 'calc' ? .3 : .52, h: id === 'calc' ? .66 : .62 };
    w = newWin(id, f, D.ws);
    ZORDER.push(w.id); buildWin(w);
  }
  openWin(w, fromEl);
}
function restoreHub() {
  const hub = $('#hub'); if (!hub.classList.contains('inwin')) return;
  hub.classList.remove('inwin'); $('.hubin', hub).classList.add('lg'); scr.insertBefore(hub, $('#frames'));
  D.hubDesk = 'sheet'; renderHub();
}
function closeWin(w, quiet) {
  if (!w) return; const el = w.el; el.classList.remove('anim'); el.classList.add('dying');
  if (w.app === 'hub') restoreHub();
  setTimeout(() => el.remove(), SPD());
  WINS.splice(WINS.indexOf(w), 1); ZORDER = ZORDER.filter(x => x !== w.id);
  if (D.app === w.id) { D.app = MX.size === 'medium' && D.split ? D.split : null; D.split = null; }
  if (D.split === w.id) D.split = null;
  if (quiet) return;
  layout(); renderApps();
}
function hubGo(a) {
  if (MX.size === 'expanded') { H.acct = a || 'all'; H.det = false; H.sel = null; showHub(); return; }
  closeAll('peek'); H.acct = a || 'all'; H.det = false; H.sel = null;
  if (MX.size === 'compact') { D.app = null; D.page = 0; }
  else if (D.hubMode === 'min') D.hubPeek = true; else if (D.hubMode === 'rail') D.hubMode = 'open';
  renderHub(); layout();
}
/* desktop: the Hub opens wherever you keep it (sheet, pinned column or window) */
function showHub(cal) {
  if (cal !== undefined) D.hubCal = cal;
  if (D.hubDesk === 'window') { const w = winOfApp('hub'); if (w) { openWin(w); renderHub(); return; } D.hubDesk = 'sheet'; }
  if (D.hubDesk === 'dock') { closeAll(); renderHub(); layout(); return; }
  closeAll('hubsheet'); D.hubSheet = true; foldToasts(); renderHub(); layout(); wave($('#hub'), '.hhead,.hchips,.hi,.hcal', 1, 0, 420);
}
function back() {
  if ($('#menu.on') || $('#snappop.on')) return hidePop();
  if (D.lock === 'pin') { D.lock = 'face'; D.pin = ''; renderLock(); return; }
  if (D.shade || D.cal || D.launcher || D.overview || D.recents) { closeAll(); layout(); return; }
  const sw = WINS.find(w => w.app === 'settings' && w.el?.classList.contains('det') && w.vis);
  if (sw && $('.sdet', sw.el) && getComputedStyle($('.sdet', sw.el)).position === 'absolute') { sw.el.classList.remove('det'); return; }
  if (H.det || H.compose) { H.det = false; H.compose = false; renderHub(); return; }
  if (D.hubSheet) { D.hubSheet = false; layout(); renderTopbar(); return; }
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
/* ---------------------------------------------------------------- desktop: new things arrive as toasts, then fold into the clock pill */
const INCOMING = [
  { a: 'msg', k: 'msg', from: 'Maya Chen', text: 'Running ten minutes late, save me a rope' },
  { a: 'work', k: 'mail', from: 'Priya Natarajan', subj: 'Agenda for Thursday', body: ['Hi,', 'The agenda for the design review is up. Bring the handheld build if you can, we want to try the focus ring on the big screen.', 'Priya'] },
  { a: 'cal', k: 'invite', from: 'Ana Ruiz', subj: 'Offsite dinner', when: 'Wednesday, 19:30', where: 'Harbour Kitchen', ev: { d: 25, t: '19:30', n: 'Offsite dinner', p: 1 } },
  { a: 'msg', k: 'msg', from: 'Sam Okafor', text: 'Dinner on Saturday? The lake place again?' },
  { a: 'call', k: 'call', from: 'Jonas Weber', missed: true },
];
let INC = 0;
function arrive() {
  const src = INCOMING[INC++ % INCOMING.length]; let it = src.k === 'msg' ? HUB.find(i => i.k === 'msg' && i.from === src.from) : null;
  if (it) { it.thread.push([0, src.text]); it.t = Date.now(); it.unread = true; } // the same conversation, not a new row
  else {
    it = { ...JSON.parse(JSON.stringify(src)), id: 'x' + (++INC) + Date.now(), t: Date.now(), unread: true };
    if (it.k === 'msg') { it.thread = [[0, src.text]]; delete it.text; }
    if (it.ev) { EVENTS.push({ ...it.ev, inv: it.id }); delete it.ev; refreshApp('calendar'); }
    HUB.push(it);
  }
  hubChanged();
  const cp = $('#topbar .cpill'); if (cp) { cp.classList.remove('ping'); cp.offsetWidth; cp.classList.add('ping'); }
  if (MX.size === 'expanded' && !L.qs.dnd && !D.lock && !D.hubSheet && D.hubDesk !== 'dock' && !(D.hubDesk === 'window' && focusedWin()?.app === 'hub')) toast(it);
}
function toast(it) {
  const box = $('#toasts'), a = acct(it.a), first = esc(it.from.split(' ')[0]);
  const old = $(`.tslot[data-id="${it.id}"]`, box); if (old) old.remove();
  let acts = '';
  if (it.k === 'invite') acts = `<button class="btn sm fill" data-act="trsvp" data-arg="${it.id}|yes">${I('check')}Accept</button><button class="btn sm text" data-act="trsvp" data-arg="${it.id}|no">Decline</button>`;
  else if (it.k === 'call') acts = `<button class="btn sm tonal" data-act="tcall" data-arg="${it.id}">${I('call')}Call back</button><button class="btn sm out" data-act="treply" data-arg="${it.id}">${I('chat')}Message</button>`;
  else acts = `<button class="btn sm tonal" data-act="treply" data-arg="${it.id}">${I('reply')}Reply</button>`;
  const slot = document.createElement('div'); slot.className = 'tslot'; slot.dataset.id = it.id;
  slot.innerHTML = `<div><div class="toast glass lg born">
    <div class="tt" data-act="topen" data-arg="${it.id}">${avatar(it, 40)}<div class="tm"><div class="htop"><b>${esc(it.from)}</b><span class="ms ac">${ic(a.icon)}</span><time>now</time></div>${it.subj ? `<div class="hsubj">${esc(it.subj)}</div>` : ''}<div class="hpre">${esc(preview(it))}</div></div></div>
    <button class="ib tx" data-act="tfold" data-arg="${it.id}" title="Put it in the Hub">${I('close')}</button>
    <div class="tacts">${acts}<span class="sp"></span><button class="ib" data-act="tarchive" data-arg="${it.id}" title="Archive">${I('archive')}</button></div>
    <div class="treply"><div><div class="composer"><input placeholder="Reply to ${first}" data-treply="${it.id}"><button class="send" data-act="tsend" data-arg="${it.id}" title="Send">${I('send')}</button></div></div></div></div></div>`;
  box.prepend(slot); hydrate(slot);
  const t = $('.toast', slot); setTimeout(() => t.classList.remove('born'), 900);
  [...box.children].slice(3).forEach(x => fold(x));
  const arm = ms => { clearTimeout(slot.t); slot.t = setTimeout(() => fold(slot), ms); };
  slot.addEventListener('pointerenter', () => clearTimeout(slot.t)); slot.addEventListener('pointerleave', () => arm(2600));
  arm(7000); LG.soon();
}
/* a toast never fades: it becomes a bead and drops into the clock pill, which squashes as it lands */
function fold(slot, into = true) {
  if (!slot?.isConnected || slot.classList.contains('closing')) return;
  if (into && (slot.contains(document.activeElement) && document.activeElement.matches('input'))) { slot.t = setTimeout(() => fold(slot), 2500); return; }
  clearTimeout(slot.t); const t = $('.toast', slot), cp = $('#topbar .cpill .hz') || $('#topbar .cpill');
  const r = relRect(t), q = cp && relRect(cp);
  if (into && r && q) { t.style.setProperty('--fx', (q.x + q.w / 2 - (r.x + r.w)) + 'px'); t.style.setProperty('--fy', (q.y + q.h / 2 - r.y) + 'px'); t.classList.add('folding'); }
  else t.classList.add('dying');
  slot.classList.add('closing');
  setTimeout(() => { slot.remove(); if (into && cp) { const p = cp.closest('.cpill'); p.classList.remove('ping'); p.offsetWidth; p.classList.add('ping'); } }, SPD());
}
const foldToasts = () => $$('#toasts .tslot').forEach(x => fold(x));
const toastOf = id => $(`#toasts .tslot[data-id="${id}"]`);
Object.assign(ACT_EXTRA, {
  topen: id => { fold(toastOf(id), false); H.acct = 'all'; showHub(); ACT.hubopen(id); },
  tfold: id => fold(toastOf(id)),
  treply: id => { const s = toastOf(id); $('.toast', s).classList.toggle('replying'); clearTimeout(s.t); setTimeout(() => $('input', s)?.focus({ preventScroll: true }), 120); },
  tsend: id => { const s = toastOf(id), v = $('input', s)?.value || ''; if (!v.trim()) return; document.activeElement?.blur(); hubSend(id, v); fold(s, false); },
  tarchive: id => { fold(toastOf(id), false); archive(id); },
  trsvp: arg => { fold(toastOf(arg.split('|')[0]), false); ACT.rsvp(arg); },
  tcall: id => { fold(toastOf(id), false); ACT.callback(id); },
});

/* ---------------------------------------------------------------- desktop: right-click the wallpaper */
function deskMenu(x, y) {
  let a = $('#ctxa'); if (!a) { a = document.createElement('i'); a.id = 'ctxa'; a.style.cssText = 'position:absolute;width:1px;height:1px;pointer-events:none'; scr.appendChild(a); }
  a.style.left = x + 'px'; a.style.top = (y - 5) + 'px';
  const vis = WINS.filter(w => w.ws === D.ws && !w.min);
  menu(a, [['New note', 'sticky_note_2', 'desknote', ''], ['Hub', 'inbox', 'hubsheet', '', 'H'], '-',
    ...(vis.length ? [['Tile windows', 'dashboard', 'desktile', ''], ['Show the desktop', 'select_window_2', 'deskshow', '']] : WINS.some(w => w.ws === D.ws) ? [['Bring windows back', 'select_window_2', 'deskback', '']] : []), '-',
    ['Change wallpaper', 'wallpaper', 'spageopen', 'look'], ['Settings', 'settings', 'openApp', 'settings']]);
}
Object.assign(ACT_EXTRA, {
  desknote: () => { hidePop(); openApp('notes'); ACT.nnew(); },
  desktile: () => {
    hidePop(); const vis = WINS.filter(w => w.ws === D.ws && !w.min), n = vis.length, cols = Math.ceil(Math.sqrt(n)), rows = Math.ceil(n / cols);
    vis.forEach((w, i) => { const r = Math.floor(i / cols), inRow = r === rows - 1 ? n - cols * (rows - 1) : cols, c = i - r * cols; w.max = false; w.snap = [c / inRow, r / rows, 1 / inRow, 1 / rows]; });
    layout();
  },
  deskshow: () => { hidePop(); WINS.filter(w => w.ws === D.ws).forEach(w => w.min = true); layout(); },
  deskback: () => { hidePop(); WINS.filter(w => w.ws === D.ws).forEach(w => w.min = false); layout(); },
});
scr.addEventListener('contextmenu', e => {
  if (MX.size !== 'expanded' || D.lock || e.target.closest('.win,.hub,.topbar,.apps,.shade,.pop,.toast,.snack,.frames')) return;
  e.preventDefault(); closeAll(); layout(); const p = ptr(e); deskMenu(p.x, p.y);
});

function menu(anchor, items, alignRight) {
  const m = $('#menu'); delete m.dataset.bar; $$('#topbar .mt.on').forEach(b => b.classList.remove('on'));
  m.innerHTML = items.map(x => x === '-' ? '<div class="msep"></div>' : `<button class="mi ${x[5] ? 'dis' : ''}" data-act="${x[2]}" data-arg="${x[3] ?? ''}" ${x[5] ? 'aria-disabled="true"' : ''}>${I(x[1])}${x[0]}${x[4] ? `<kbd>${x[4]}</kbd>` : ''}</button>`).join('');
  const r = relRect(anchor); m.classList.add('on'); m.style.transformOrigin = alignRight ? 'top right' : 'top left';
  const mw = m.offsetWidth, mh = m.offsetHeight;
  m.style.left = clamp(alignRight ? r.x + r.w - mw : r.x, 6, D.w - mw - 6) + 'px'; m.style.top = clamp(r.y + r.h + 4, 6, D.h - mh - 6) + 'px';
  LG.soon(); ringCheck();
}
const ACT = {
  cycle: d => cyclePlace(+d),
  page: n => { closeAll(); if (D.app) { D.app = null; } D.page = +n; layout(); },
  clearall: () => { [...WINS].filter(w => w.ws === D.ws || MX.size !== 'expanded').forEach(w => closeWin(w, true)); D.app = null; D.recents = false; D.page = 1; layout(); },
  recents: () => { const on = !D.recents; closeAll(); D.recents = on; if (on) { D.app = null; renderFrames(); } layout(); },
  openApp: (id, el) => openApp(id, el?.closest('.atile,.srow,.tb,.gw,.cover')?.querySelector('.aic') || el),
  openWin: (id, el) => openWin(winById(id), el),
  openmusic: (a, el) => openApp('music', el),
  home: () => back(),
  sbhub: () => MX.size === 'compact' && !MX.hand ? ACT.shade() : hubGo(H.acct),
  shade: () => { const on = !D.shade; closeAll(); D.shade = on; D.qdet = null; if (on) renderShade(); layout(); if (on) wave($('#shade'), '.qhead,.qbig,.xsl.v,.qc,.qmedia,.qnh,.qn', 1, 0, 340); },
  cal: () => { if (MX.size === 'expanded') return showHub(true); const on = !D.cal; closeAll(); D.cal = on; if (on) renderCal(); layout(); },
  launcher: () => { const on = !D.launcher; closeAll(); D.launcher = on; if (MX.size === 'compact') { D.launcher = false; D.page = 2; D.app = null; } renderApps(); layout(); if (on) waveStart(); if (on && D.input !== 'touch') setTimeout(() => $('#aq')?.focus({ preventScroll: true }), 60); },
  lfull: () => { D.lfull = !D.lfull; renderApps(); layout(); waveStart(); },
  search: () => { closeAll(); if (MX.size === 'compact') { D.app = null; D.page = 2; } else D.launcher = true; renderApps(); layout(); setTimeout(() => $('#aq')?.focus({ preventScroll: true }), 80); },
  ws: n => { n = +n; if (n === D.ws && MX.size === 'expanded') { D.overview = !D.overview; renderFrames(); layout(); return; } closeAll(); D.prevWs = D.ws; D.ws = n; D.wsSlide = true; layout(); setTimeout(() => D.wsSlide = false, SPD() + 50); },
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
  hubsheet: () => { if (MX.size !== 'expanded') return hubGo('all'); if (D.hubDesk === 'sheet' && D.hubSheet) { D.hubSheet = false; layout(); renderTopbar(); return; } showHub(); },
  hubcal: () => { D.hubCal = !D.hubCal; renderHubCal(); LG.soon(); },
  hubdock: () => { const was = D.hubDesk; closeAll(); D.hubDesk = 'dock'; layout(); renderHub(); snack('Pinned beside your windows', 'Undo', () => { D.hubDesk = was; layout(); renderHub(); }); },
  hubundock: () => { D.hubDesk = 'sheet'; D.hubSheet = false; layout(); renderHub(); },
  hubwin: (a, el) => { closeAll(); openApp('hub', $('#topbar .cpill')); },
  hubtoggle: () => MX.size === 'expanded' ? ACT.hubsheet() : setHubMode(D.hubMode === 'min' ? (D.hubPrev && D.hubPrev !== 'min' ? D.hubPrev : 'open') : 'min'),
  hubcollapse: () => setHubMode(D.hubMode === 'rail' ? 'open' : 'rail'),
  hubwide: () => setHubMode(D.hubMode === 'wide' ? 'open' : 'wide'),
  hubmode: m => { hidePop(); setHubMode(m); },
  hubsize: (a, el) => menu(el, [['Wide, three panes', 'view_column', 'hubmode', 'wide', ']'], ['Column', 'view_sidebar', 'hubmode', 'open'], ['Sidebar, icons only', 'left_panel_close', 'hubmode', 'rail', '['], ['Hidden, peek from the edge', 'visibility_off', 'hubmode', 'min', 'H']], true),
  hubpeek: () => { D.hubPeek = true; layout(); renderHub(); },
  hubacct: id => { if (D.hubMode === 'rail' && MX.size !== 'compact') D.hubMode = 'open'; H.acct = id; layout(); renderHub(); },
  hubfilter: () => { H.filter = H.filter === 'unread' ? 'all' : 'unread'; renderHub(); },
  hubopen: id => { if (DRAGGED) return; const it = HUB.find(i => i.id === id); H.sel = id; H.det = true; H.compose = false; if (it.unread) { it.unread = false; hubChanged(); } else renderHub(); },
  hubopenfrom: id => { if (MX.size === 'expanded') { H.acct = 'all'; showHub(); ACT.hubopen(id); return; } closeAll(); H.acct = 'all'; if (MX.size === 'compact') { D.app = null; D.page = 0; } else if (D.hubMode === 'min') D.hubPeek = true; else if (D.hubMode === 'rail') D.hubMode = 'open'; layout(); ACT.hubopen(id); },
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
  rsvp: arg => { const [id, v] = arg.split('|'); const it = HUB.find(i => i.id === id); it.rsvp = v; it.unread = false; hubChanged(); refreshApp('calendar'); snack(v === 'yes' ? `Accepted: ${it.subj}` : v === 'no' ? `Declined: ${it.subj}` : `Maybe: ${it.subj}`); },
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
    if (id === 'dark') { reveal(() => { S.mode = isDark() ? 'light' : 'dark'; store.set('mode', S.mode); applyScheme(); if (D.shade) renderShade(); }, ev); renderStatus(); return; }
    else { L.qs[id] = !L.qs[id]; }
    if (el && ev && el.classList.contains('qt')) { const r = el.getBoundingClientRect(); el.style.setProperty('--x', (ev.clientX - r.left) / SC + 'px'); el.style.setProperty('--y', (ev.clientY - r.top) / SC + 'px'); }
    if (el?.closest('.qbig,.qc') && !el.closest('.qdet')) { const host = el.closest('.qbig') || el; host.classList.toggle('on', qsOn(id)); if (id === 'plane' || id === 'wifi') setTimeout(renderShade, 260); else { const st = $('.st', host); if (st) st.textContent = id === 'bt' ? (L.qs.bt ? `${L.qs.btDev} connected` : 'Off') : QS.find(x => x[0] === id)[3](); } }
    else if (D.shade) renderShade();
    renderStatus(); renderSettings(); if (id === 'flash') snack(L.qs.flash ? 'Torch on' : 'Torch off');
  },
  qdet: id => { D.qdet = id || null; renderShade(); },
  qnet: n => { L.qs.net = n; renderShade(); snack(`Connected to ${n}`); },
  qbt: n => { L.qs.btDev = n; renderShade(); },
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
  swall: (i, el, ev) => reveal(() => setWall(+i).then(() => { renderSettings(); syncHarness(); }), ev),
  svar: (v, el, ev) => reveal(() => { S.variant = v; store.set('variant', v); applyScheme(); }, ev),
  sdark: (a, el, ev) => reveal(() => { S.mode = isDark() ? 'light' : 'dark'; store.set('mode', S.mode); applyScheme(); }, ev),
  scontrast: () => { S.contrast = S.contrast > 0 ? 0 : .5; store.set('contrast', S.contrast); applyScheme(); },
  sacc: id => { PREF.acc[id] = !PREF.acc[id]; if (!PREF.acc[id] && H.acct === id) H.acct = 'all'; hubChanged(); renderSettings(); },
  sconvo: () => { PREF.convo = !PREF.convo; renderSettings(); },
  saod: () => { PREF.aod = !PREF.aod; renderSettings(); },
  slcount: () => { PREF.lockCounts = !PREF.lockCounts; renderSettings(); },
  slarge: () => { D.large = !D.large; renderSettings(); layout(); },
};
Object.assign(ACT, ACT_EXTRA);
scr.addEventListener('click', e => {
  if (DRAGGED) return;
  const t = e.target.closest('[data-act]'); if (!t || !scr.contains(t)) {
    if (!e.target.closest('.shade,.calpop,.pop,.apps,.topbar,.navbar,.hub,.toast,.snack') && (D.shade || D.cal || D.launcher || D.hubSheet || $('.pop.on'))) { closeAll(); layout(); renderTopbar(); }
    return;
  }
  if ((D.shade || D.cal || D.launcher || D.hubSheet) && !t.closest('.shade,.calpop,.apps,.topbar,.navbar,.pop,.hub,.toast') && t.dataset.act !== 'lockface') { closeAll(); layout(); renderTopbar(); return; }
  if ($('.pop.on') && !t.closest('.pop') && !['capmenu', 'hubsnooze', 'handlemenu', 'mbm', 'power'].includes(t.dataset.act)) hidePop();
  const fn = ACT[t.dataset.act]; if (!fn) return;
  e.stopPropagation(); fn(t.dataset.arg, t, e);
});
scr.addEventListener('keydown', e => { const inp = e.target; if (inp.matches?.('[data-reply]') && e.key === 'Enter') { const id = inp.dataset.reply; hubSend(id, inp.value); } if (inp.matches?.('[data-treply]') && e.key === 'Enter') ACT.tsend(inp.dataset.treply); });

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
    if (D.recents) return;
    s = { x: e.clientX, y: e.clientY, t: performance.now(), on: false, id: e.pointerId, trad: !MX.hand };
  });
  scr.addEventListener('pointermove', e => {
    if (!s || s.id !== e.pointerId) return; const dx = (e.clientX - s.x) / SC, dy = (e.clientY - s.y) / SC;
    if (s.v) return;
    if (!s.on && s.trad && Math.abs(dy) > 12 && Math.abs(dy) > Math.abs(dx) * 1.3) { s.v = true; return; }
    if (!s.on && s.trad && D.page > 1) return;
    if (!s.on) { if (Math.abs(dx) > 12 && Math.abs(dx) > Math.abs(dy) * 1.3) { s.on = true; scr.classList.add('dragging'); try { scr.setPointerCapture(e.pointerId); } catch { } } else return; }
    let d = dx; if ((D.page === 0 && d > 0) || (D.page === (s.trad ? 1 : 2) && d < 0)) d *= .3;
    scr.style.setProperty('--drag', d + 'px');
    const cap = $('#navbar .tabcap'); cap?.style.setProperty('--pg', clamp(D.page - d / D.w, 0, 2));
    cap?.classList.add('moving');
  });
  const end = e => {
    if (!s || s.id !== e.pointerId) return;
    if (s.v) { const dy = (e.clientY - s.y) / SC, dx = (e.clientX - s.x) / SC; s = null; if (Math.abs(dy) < 60 || Math.abs(dy) < Math.abs(dx) * 1.3 || D.page === 0) return; DRAGGED = true; setTimeout(() => DRAGGED = false, 0);
      if (D.page === 1 && dy < 0) { D.page = 2; renderApps(); layout(); } else if (D.page === 1 && dy > 0) ACT.shade(); else if (D.page === 2 && dy > 0 && ($('#apps .ascroll')?.scrollTop || 0) < 4) { D.page = 1; layout(); } return; }
    const was = s.on, dx = (e.clientX - s.x) / SC, v = dx / (performance.now() - s.t), top = s.trad ? 1 : 2; s = null;
    if (!was) return; DRAGGED = true; setTimeout(() => DRAGGED = false, 0);
    scr.classList.remove('dragging'); scr.style.setProperty('--drag', '0px'); $('#navbar .tabcap')?.classList.remove('moving');
    if ((dx < -D.w * .22 || v < -.5) && D.page < top) D.page++; else if ((dx > D.w * .22 || v > .5) && D.page > 0) D.page--;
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
/* smooth scrolling: wheel input sets a target and the scroller glides there; snapping carousels keep their own physics */
(function smoothWheel() {
  const ST = new WeakMap();
  scr.addEventListener('wheel', e => {
    if (e.ctrlKey) return;
    const horiz = Math.abs(e.deltaX) > Math.abs(e.deltaY); let el = e.target;
    while (el && el !== scr) { const cs = getComputedStyle(el); const ok = horiz ? /(auto|scroll)/.test(cs.overflowX) && el.scrollWidth > el.clientWidth + 1 : /(auto|scroll)/.test(cs.overflowY) && el.scrollHeight > el.clientHeight + 1; if (ok) break; el = el.parentElement; }
    if (!el || el === scr || getComputedStyle(el).scrollSnapType !== 'none') return;
    e.preventDefault();
    let st = ST.get(el); if (!st) { st = { raf: 0 }; ST.set(el, st); }
    const pos = () => st.h ? el.scrollLeft : el.scrollTop, set = v => { if (st.h) el.scrollLeft = v; else el.scrollTop = v; };
    if (!st.raf || st.h !== horiz) { st.h = horiz; st.t = pos(); }
    const unit = e.deltaMode === 1 ? 36 : e.deltaMode === 2 ? (horiz ? el.clientWidth : el.clientHeight) : 1;
    const max = horiz ? el.scrollWidth - el.clientWidth : el.scrollHeight - el.clientHeight;
    st.t = clamp(st.t + (horiz ? e.deltaX : e.deltaY) * unit * 1.1, 0, max);
    if (!st.raf) { const step = () => { const c = pos(), d = st.t - c; if (Math.abs(d) < .6) { set(st.t); st.raf = 0; return; } set(c + d * .16); st.raf = requestAnimationFrame(step); }; st.raf = requestAnimationFrame(step); }
  }, { passive: false });
})();
/* expressive sliders */
scr.addEventListener('pointerdown', e => {
  const sl = e.target.closest('.xsl'); if (!sl) return; e.stopPropagation();
  const vert = sl.classList.contains('v');
  const set = ev => { const r = sl.getBoundingClientRect(); const v = clamp(vert ? (r.bottom - ev.clientY) / r.height : (ev.clientX - r.left) / r.width, 0, 1); sl.style.setProperty('--v', v); const pc = $('.pct', sl); if (pc) pc.textContent = Math.round(v * 100); if (sl.dataset.sl === 'bright') { D.bright = v; applyBright(); } else { D.vol = v; const ic2 = sl.querySelector(':scope > .ms'); if (ic2) ic2.textContent = ic(v < .02 ? 'volume_off' : 'volume_up'); } };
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
  if (el.matches('.ctile')) consoleSel(+el.dataset.ci);
  clearTimeout(ringTo.t); ringTo.t = setTimeout(() => { if (D.ringEl === el && document.contains(el)) ringPlace(el); }, SPD() + 60);
  const r = relRect(el); const cs = getComputedStyle(el); let rad = parseFloat(cs.borderTopLeftRadius) || 8; if (cs.borderTopLeftRadius.includes('%')) rad = Math.min(r.w, r.h) / 2;
  if (el.classList.contains('ib')) rad = Math.min(r.w, r.h) / 2;
  Object.assign(ring.style, { left: r.x - 3 + 'px', top: r.y - 3 + 'px', width: r.w + 6 + 'px', height: r.h + 6 + 'px', borderRadius: rad + 3 + 'px' });
  ring.classList.add('on');
  $$('.ringed', scr).forEach(x => x.classList.remove('ringed')); el.classList.add('ringed');
  const al = $('#navbar .alab'); if (al) al.textContent = el.matches('.ctile.g') ? 'Play' : el.matches('.fcard,.atile,.tb,.gw,.ctile') ? 'Open' : el.matches('.hcard') ? 'Read' : el.matches('.qt') ? 'Turn on or off' : el.matches('input,textarea') ? 'Type' : 'Select';
  const sc = el.closest('.scroll'); if (sc) { const a = el.getBoundingClientRect(), b = sc.getBoundingClientRect(); if (a.top < b.top + 8 || a.bottom > b.bottom - 8 || a.left < b.left + 8 || a.right > b.right - 8) { el.scrollIntoView({ block: 'nearest', inline: MX.hand ? 'center' : 'nearest', behavior: 'smooth' }); setTimeout(() => D.ringEl === el && ringTo(el), 320); } }
}
function placeRoot() {
  if (D.lock) return $('#lock');
  if ($('.pop.on')) return $('.pop.on');
  if (D.shade) return $('#shade'); if (D.cal) return $('#calpop'); if (D.launcher) return $('#apps');
  if (MX.size === 'compact') return D.app ? winById(D.app)?.el : [$('#hub'), D.recents ? $('#frames') : $('#home'), $('#apps')][D.page];
  if (D.app && MX.size === 'medium') return winById(D.app)?.el;
  return null;
}
function ringStart() {
  const root = placeRoot(); const all = focusables();
  const inRoot = root ? all.filter(e => root.contains(e)) : all;
  // the place may still be pouring in; wait for it rather than landing the ring somewhere off screen
  if (root && !inRoot.length && (ringStart.n = (ringStart.n || 0) + 1) < 6) { clearTimeout(ringStart.t); ringStart.t = setTimeout(ringStart, SPD() + 30); return; }
  ringStart.n = 0;
  const pref = inRoot.find(e => e.matches('.ctile.sel')) || inRoot.find(e => e.matches('.hcard,.fcard,.atile,.qt,.pk,.srow2,.cover')) || inRoot[0] || all[0];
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
function hubActive() { return (MX.size === 'compact' && !D.app && D.page === 0 && !D.recents) || (D.ringEl && $('#hub').contains(D.ringEl)) || (MX.size !== 'compact' && !D.app && !D.launcher && document.activeElement === document.body && hubHover); }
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
  if (MX.size === 'expanded' && lkH(k)) { ACT.hubsheet(); return true; }
  if (MX.size === 'medium' && (k === '[' || k === ']')) { const order = ['min', 'rail', 'open', 'wide']; const i = order.indexOf(D.hubMode); setHubMode(order[clamp(i + (k === ']' ? 1 : -1), 0, 3)]); return true; }
  if (MX.size === 'medium' && lkH(k) && D.hubMode === 'min' && !D.hubPeek) { ACT.hubpeek(); return true; }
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
  else if (b.dataset.wall) reveal(() => setWall(+b.dataset.wall).then(syncHarness), e);
  else if (b.dataset.variant) reveal(() => { S.variant = b.dataset.variant; store.set('variant', S.variant); applyScheme(); }, e);
  else if (b.dataset.mode) reveal(() => { S.mode = b.dataset.mode; store.set('mode', S.mode); applyScheme(); }, e);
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
  const t = { touch: 'Swipe right on home for the Hub, up for all apps, down for notifications and quick settings. Tap the bar at the bottom to go home; hold it for recent apps.',
    mouse: 'Drag a caption to move a window, to an edge to snap it. Hover maximise for layouts. Hover a Hub row for reply, flag, snooze, archive. Hold <kbd>Alt</kbd> and press <kbd>Tab</kbd> to switch windows (Super+Tab on Denial).',
    keys: 'Type anywhere to search. In the Hub: <kbd>R</kbd> reply, <kbd>A</kbd> archive, <kbd>N</kbd>/<kbd>P</kbd> next/previous, <kbd>C</kbd> compose. <kbd>★</kbd> then a letter opens an app. Slide over the keys to scroll.',
    pad: 'D-pad or arrows move; <kbd>A</kbd>/Enter selects; <kbd>B</kbd>/Esc goes back; <kbd>L1</kbd>/<kbd>R1</kbd> (Q/E) move between the Hub, Home and Library; <kbd>Y</kbd> Hub; ☰ (Tab) controls. A real controller works too.' }[D.input];
  $('#hint').innerHTML = t;
}

/* ---------------------------------------------------------------- the calls, for the person reading */
const CALLS = [
  ['water_drop', 'Tinted Glass', 'Shell surfaces are liquid lenses: the edge of every bar, pill, sheet and key bends what is behind it (real displacement, with a hint of colour split), and the glass is tinted by the wallpaper’s scheme. Content stays on opaque Material surfaces so text never sits on a busy picture.'],
  ['light_mode', 'Light that lives', 'Each lens has a rim light that turns to face your pointer. Leave it alone and the light drifts slowly around the room on its own. Presses squash on a spring; a dragged window leans into the drag and wobbles back.'],
  ['smartphone', 'A phone that works like a phone', 'Home has an at-a-glance line, two widgets, your icons, a search bar and four apps along the bottom. Swipe right for the Hub (everything that talks to you, in one list you can act on), up for all apps, down for notifications and quick settings. The bar at the bottom goes home with a tap and shows recent apps, live, when held.'],
  ['sports_esports', 'The handheld is a console', 'The chosen game fills the screen behind a big title with Continue and Options. Games and apps run along the bottom and grow when the focus lands on them; a running one wears a green light. System buttons sit top right, and L1 and R1 move between the Hub, Home and Library.'],
  ['view_agenda', 'Frames are live', 'Recents are live mini apps, not screenshots: the timer counts, the song plays, a copy fills, and a copy that needs you turns tertiary and asks right there. Tap a frame and the app grows out of it; leave and it shrinks back into it.'],
  ['devices', 'One layout, poured', 'Below 600 px the flow pages swipe. From 600 the Hub becomes a column beside your app and a taskbar appears. From 1000 the top bar arrives and it becomes a desktop. Same objects throughout, no mode switch.'],
  ['desktop_windows', 'On a desktop, the Hub is part of the shell', 'It stops being a column that eats a third of the screen. The clock and the Hub are one pill: the newest senders stack up beside the time, and a click opens the Hub as a sheet with the calendar at its foot, like a notification centre that can do the work. Something new shows as a toast you can reply to, accept or archive in place, then it folds into the pill as a bead. Pin the Hub beside your windows, or open it as an ordinary window, where it spreads into three panes. Right-click the wallpaper for a desktop menu; windows tile, snap and minimise as you expect.'],
  ['apps', 'Start, on glass you can see through', 'Start is translucent glass tinted by the wallpaper, with a heavy blur and a darkened backdrop, so the desktop shows through but text never fights it. Search sits on top, then your pinned apps (or all of them, A to Z), then what you touched recently. The footer carries your next event, Settings, Lock and Power. Full screen is the same glass across the whole desktop, with games.'],
  ['connected_tv', 'Convergence, on your real display', 'Connect a display opens the desktop shell on your actual second monitor, at its real size, and it powers up there. The phone asks once how to use it, then moves what you are doing across: the app leaves the phone by the edge your monitor is really on and arrives on the monitor from the matching edge. The phone becomes the touchpad for it, and it really drives the pointer over there.'],
  ['keyboard', 'Keyboard phones', 'Type anywhere to search, with instant actions (message it, note it). The Hub has single-key shortcuts, the speed key opens apps, the top-row keys type PIN digits, and sliding a finger over the keys scrolls.'],
  ['sports_esports', 'Handheld phones', 'A single focus ring flies between targets on a spring. A selects, B always goes back, L1 and R1 move between the Hub, frames and apps, Y jumps to the Hub, and the games row moves to the top. Button hints replace the home bar.'],
  ['lock', 'Lock and always-on', 'Huge Roboto Flex time (hours in the accent), Hub counts per account but never the text, and glass PIN keys. Always-on thins the same clock rather than swapping it out.'],
  ['tab', 'Switching windows', 'Tap Super+Tab and you are simply back in the last window, with nothing drawn. Hold it and your real windows fly into one row on a glass shelf, live, every card the same height and each labelled with its app; minimised ones come too and say so. One ring in the scheme’s primary marks the choice and pours from card to card. Tab and the arrows move, Q closes the chosen window (its card dies as a bead and the row closes up), Esc takes you back to where you were, and letting go opens it. Each window flies back from its card to its place. In this page, hold Alt and press Tab, or use Switch windows above.'],
  ['settings', 'Settings converges too', 'List and detail side by side when the window is wide, a pushed page when it is narrow. The Look page drives this whole mockup’s colours.'],
];
$('#calls').innerHTML = CALLS.map(([i, h, p]) => `<div class="call"><h3>${I(i)}${h}</h3><p>${p}</p></div>`).join('');

/* an embedded shell takes instructions from the page around it (the convergence scene) */
addEventListener('message', e => {
  const m = e.data; if (!m || !m.denial) return;
  if (m.wake) { scr.classList.remove('waking'); void scr.offsetWidth; scr.classList.add('waking'); setTimeout(() => scr.classList.remove('waking'), SPD() + 500); wave($('#desk'), '.wd,.dfi', 0, .7, 460); wave($('#topbar'), '.bp,.mt', 0, 0, 320); }
  if (m.open && m.from) { const h = D.h * .42, w = D.w * .22; m.r = { x: m.from === 'left' ? -w * .6 : D.w - w * .4, y: D.h * .3, w, h }; }
  if (m.move) remoteMove(m.move.dx, m.move.dy);
  if (m.click) remoteClick();
  if (m.scroll) remoteScroll(m.scroll);
  if (m.open) { const a = document.createElement('i'); a.style.cssText = `position:absolute;left:${m.r.x}px;top:${m.r.y}px;width:${m.r.w}px;height:${m.r.h}px;pointer-events:none`; scr.appendChild(a); openApp(m.open, a); setTimeout(() => a.remove(), 60); }
  if (m.home) goHome();
  if (m.act && ACT[m.act]) ACT[m.act](m.arg);
  if (m.cursor) { let c = $('#vcur'); if (!c) { c = document.createElement('div'); c.id = 'vcur'; c.innerHTML = '<svg viewBox="0 0 24 24" width="26" height="26"><path d="M5 3l14 9-6 1.5L10 20z" fill="#fff" stroke="#111" stroke-width="1.4" stroke-linejoin="round"/></svg>'; scr.appendChild(c); } c.style.transform = `translate(${m.cursor.x}px,${m.cursor.y}px)`; c.classList.toggle('on', m.cursor.on !== false); }
});

/* =====================================================================
   Boot
   ===================================================================== */
function bootParams() {
  const p = new URLSearchParams(location.hash.slice(1));
  if (p.get('form') && FORMS[p.get('form')]) { const F = FORMS[p.get('form')]; D.form = p.get('form'); D.w = F.w; D.h = F.h; D.input = F.input; }
  if (p.get('w')) D.w = +p.get('w'); if (p.get('h')) D.h = +p.get('h');
  if (p.get('fresh')) { WINS.splice(0); ZORDER = []; }
  if (p.get('display')) { D.w = innerWidth; D.h = innerHeight; D.input = 'mouse'; addEventListener('resize', () => { D.w = innerWidth; D.h = innerHeight; layout(false); }); } // an empty desk, as a display that has just been connected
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
  if (p.get('hubdesk') === 'dock') ACT.hubdock(); if (p.get('hubdesk') === 'window') openApp('hub');
  if (p.get('sheet')) showHub(p.get('sheet') === 'cal');
  if (p.get('toast')) setTimeout(() => { for (let i = 0; i < +p.get('toast'); i++) arrive(); }, 300);
  if (p.get('ctx')) deskMenu(D.w * .5, D.h * .55);
  if (p.get('tile')) ACT.desktile();
  if (p.get('qdet')) ACT.qdet(p.get('qdet')); if (p.get('recents')) ACT.recents();
  if (p.get('lall')) ACT.lall(); if (p.get('lf')) ACT.lfull(); if (p.get('nolens')) scr.dataset.nolens = '';
  // something new arrives now and then, so the toasts and the clock pill can be seen doing their job
  if (!p.get('toast') && !p.get('still')) { setTimeout(arrive, 9000); setInterval(arrive, 55000); }
  if (p.get('ring')) { D.ringOn = true; setTimeout(ringStart, 600); }
  if (p.get('q')) { ACT.search(); setTimeout(() => { const q = $('#aq'); q.value = p.get('q'); D.q = q.value; renderAppsBody(); }, 100); }
  setTimeout(() => { LG.refresh(); document.body.dataset.ready = '1'; document.body.dataset.missing = [...MISSING].join(','); }, 900);
})();

/* =====================================================================
   Convergence, for real. "Connect a display" opens the desktop shell on your actual second monitor
   (Window Management API; beside this window when there is only one screen). The phone in the stage
   asks how to use it, sends the open app across by the side the monitor is really on, and becomes a
   touchpad that drives the pointer over there.
   ===================================================================== */
const DISPLAY = /(^|[#&])display=1/.test(location.hash);
const CUR = { x: 0, y: 0, t: 0 };
function remoteCursor() {
  let c = $('#vcur'); if (!c) { c = document.createElement('div'); c.id = 'vcur'; c.innerHTML = '<svg viewBox="0 0 24 24" width="24" height="24"><path d="M5 3l14 9-6 1.5L10 20z" fill="#fff" stroke="#111" stroke-width="1.4" stroke-linejoin="round"/></svg>'; scr.appendChild(c); }
  c.style.transform = `translate(${CUR.x}px,${CUR.y}px)`; c.classList.add('on'); return c;
}
function remoteMove(dx, dy) {
  if (!CUR.t) { CUR.x = D.w / 2; CUR.y = D.h / 2; CUR.t = 1; }
  CUR.x = clamp(CUR.x + dx, 0, D.w - 2); CUR.y = clamp(CUR.y + dy, 0, D.h - 2); remoteCursor();
  const el = remoteHit(); $$('.rhover').forEach(x => x !== el && x.classList.remove('rhover')); el?.classList.add('rhover');
}
function remoteHit() { const r = scr.getBoundingClientRect(); const c = $('#vcur'); if (c) c.style.visibility = 'hidden'; const el = document.elementFromPoint(r.left + CUR.x * SC + 2, r.top + CUR.y * SC + 2); if (c) c.style.visibility = ''; return el?.closest('[data-act],button,input,.dfi,.cap'); }
function remoteClick() {
  const c = remoteCursor(); c.classList.remove('press'); void c.offsetWidth; c.classList.add('press');
  const el = remoteHit(); if (!el) return;
  if (el.matches('input')) { el.focus(); return; }
  if (el.matches('.dfi')) { el.dispatchEvent(new MouseEvent('dblclick', { bubbles: true })); return; }
  el.click();
}
function remoteScroll(dy) {
  const r = scr.getBoundingClientRect(); let el = document.elementFromPoint(r.left + CUR.x * SC, r.top + CUR.y * SC);
  while (el && el !== scr && !(el.scrollHeight > el.clientHeight + 1 && /(auto|scroll)/.test(getComputedStyle(el).overflowY))) el = el.parentElement;
  if (el && el !== scr) el.scrollBy({ top: dy, behavior: 'smooth' });
}
// the display side: power up, wake, offer to fill the screen, tell the phone it is here
if (DISPLAY) (async function displayBoot() {
  document.title = 'Denial · display';
  const b = document.createElement('div'); b.id = 'dboot'; b.innerHTML = '<i></i>'; document.body.appendChild(b);
  while (!BOOTED) await new Promise(r => setTimeout(r, 50));
  await new Promise(r => setTimeout(r, 400)); b.classList.add('on');
  await new Promise(r => setTimeout(r, 650));
  scr.classList.remove('waking'); void scr.offsetWidth; scr.classList.add('waking'); setTimeout(() => scr.classList.remove('waking'), SPD() + 500);
  wave($('#desk'), '.wd,.dfi', .5, .5, 520); wave($('#topbar'), '.bp,.mt', .5, 0, 360);
  setTimeout(() => b.remove(), 1400);
  const host = window.opener || (window.parent !== window ? window.parent : null);
  if (!window.opener) { host?.postMessage({ denial: 1, ready: 1, w: innerWidth, h: innerHeight }, '*'); return; }
  const f = document.createElement('button'); f.id = 'fschip'; f.className = 'glass lg'; f.innerHTML = `${I('fullscreen')}Fill this display`; document.body.appendChild(f);
  f.onclick = () => document.documentElement.requestFullscreen?.().catch(() => {});
  document.addEventListener('fullscreenchange', () => f.classList.toggle('gone', !!document.fullscreenElement));
  setTimeout(() => f.classList.add('say'), 1600);
  window.opener?.postMessage({ denial: 1, ready: 1, w: screen.width, h: screen.height }, '*');
})();
// the phone side
const CONV = { win: null, side: 'right', res: null, t: 0 };
function convLabel() { const on = !!(CONV.inpage || (CONV.win && !CONV.win.closed)); const l = $('#hconv .l'); if (l) l.textContent = on ? 'Disconnect display' : 'Connect a display'; $('#hconv')?.setAttribute('aria-pressed', String(on)); }
function convUI() { let u = $('#convui'); if (!u) { u = document.createElement('div'); u.id = 'convui'; scr.appendChild(u); } return u; }
async function convPlace(win) {
  if (!('getScreenDetails' in window)) return;
  try {
    const det = await getScreenDetails(), cur = det.currentScreen, others = det.screens.filter(x => x !== cur);
    if (!others.length) return;
    const t = others.sort((a, b) => b.width * b.height - a.width * a.height)[0];
    CONV.side = t.left + t.width / 2 < cur.left + cur.width / 2 ? 'left' : 'right'; CONV.res = [t.width, t.height]; CONV.name = t.label || '';
    win.moveTo(t.availLeft, t.availTop); win.resizeTo(t.availWidth, t.availHeight);
  } catch (e) { /* no permission: it stays beside this window */ }
}
function convHere() {
  // the display lives on this page, beside the phone: a second device running the shell in display mode
  const st = $('#stage'); let d2 = $('#dev2');
  if (!d2) {
    d2 = document.createElement('div'); d2.id = 'dev2';
    d2.innerHTML = `<div class="bz"><iframe title="Display" tabindex="-1"></iframe></div><div class="lbl"><span>${I('connected_tv')}Display · 1440 × 900</span>${'getScreenDetails' in window || screen.isExtended ? `<button class="tbtn" id="conv2real">${I('open_in_new')}Use my real second screen</button>` : ''}</div>`;
    st.appendChild(d2);
    $('#conv2real')?.addEventListener('click', () => { convOffHere(true); convConnect(); });
  }
  CONV.inpage = true; CONV.side = 'right'; CONV.res = [1440, 900]; D.conv2 = true;
  if (D.form !== 'phone') setForm('phone');
  if (D.lock) unlock();
  if (!D.app) openApp('music');
  const f = $('iframe', d2); f.src = location.href.split('#')[0] + '#form=desktop&input=mouse&embed=1&still=1&fresh=1&display=1&r=' + Date.now();
  CONV.win = f.contentWindow; f.onload = () => { CONV.win = f.contentWindow; };
  d2.classList.remove('on'); void d2.offsetWidth; d2.classList.add('on');
  fitStage(); setTimeout(fitStage, 60);
  convUI().innerHTML = `<div class="cvwait glass lg">${I('connected_tv')}<span>Connecting to the display…</span></div>`;
  convLabel();
}
function convOffHere(quiet) {
  const d2 = $('#dev2'); D.conv2 = false; CONV.inpage = false;
  if (d2) { d2.classList.add('off'); setTimeout(() => d2.remove(), SPD()); }
  CONV.win = null; const u = $('#convui'); if (u) u.remove(); fitStage(); convLabel();
  if (!quiet) snack('Display disconnected');
}
function convConnect() {
  const W = Math.round(screen.availWidth * .66), H = Math.round(screen.availHeight * .66);
  const url = location.href.split('#')[0] + '#form=desktop&input=mouse&embed=1&still=1&fresh=1&display=1';
  CONV.side = 'right'; CONV.res = null;
  const win = window.open(url, 'denial-display', `popup,width=${W},height=${H},left=${Math.round(screenX + outerWidth * .55)},top=${Math.round(screenY + 40)}`);
  if (!win) { snack('Allow pop-ups for this page, then connect again'); return; }
  CONV.win = win; convPlace(win);
  if (D.form !== 'phone') setForm('phone');
  if (D.lock) unlock();
  if (!D.app) openApp('music');
  clearInterval(CONV.t); CONV.t = setInterval(() => { if (win.closed) convGone(); }, 600);
  convUI().innerHTML = `<div class="cvwait glass lg">${I('connected_tv')}<span>Looking for the display…</span></div>`;
  convLabel();
}
function convGone(quiet) {
  clearInterval(CONV.t); CONV.win = null; const u = $('#convui'); if (u) u.remove(); convLabel();
  if (!quiet) snack('Display disconnected');
}
function convReady(m) {
  if (!CONV.res) CONV.res = [m.w, m.h];
  const [w, h] = CONV.res, u = convUI();
  u.innerHTML = `<div class="cvsheet"><i class="grab"></i><span class="ic">${I('connected_tv')}</span><b>Display connected</b><span class="sub">${w} × ${h}, to the ${CONV.side} of this screen</span>
    <button class="opt on" data-act="cvdesk">${I('desktop_windows')}<span><b>Use as a desktop</b><small>Windows, the bar and your apps, on the big screen</small></span></button>
    <button class="opt" data-act="cvlater">${I('phone_android')}<span><b>Not now</b><small>Keep using the phone on its own</small></span></button></div>`;
  (void u.offsetWidth, u.classList.add('ask'));
}
function convFly(w) {
  convUI().classList.remove('cvc');
  const el = w.el, app = w.app, r = el.getBoundingClientRect(), fr = $('#dev2 iframe').getBoundingClientRect(), K = D.k2;
  const land = { x: 56, y: 900 * .2, w: 1440 * .44, h: 900 * .6 };
  // a carrier with the shell's own context, so the window keeps its real styles while it travels between the two screens
  const car = document.createElement('div'); car.className = 'scr cvcar';
  for (const a of scr.attributes) if (a.name.startsWith('data-')) car.setAttribute(a.name, a.value);
  car.style.cssText = scr.style.cssText; Object.assign(car.style, { position: 'fixed', left: 0, top: 0, width: '0px', height: '0px', overflow: 'visible', background: 'none', transform: 'none', zIndex: 9999, pointerEvents: 'none' });
  const c = el.cloneNode(true); c.removeAttribute('data-w'); c.classList.remove('anim', 'going', 'gone', 'dying', 'focus'); c.classList.add('cvclone');
  Object.assign(c.style, { left: r.left + 'px', top: r.top + 'px', width: el.offsetWidth + 'px', height: el.offsetHeight + 'px', transform: `scale(${SC})`, transformOrigin: 'top left', borderRadius: '0px' });
  car.appendChild(c); document.body.appendChild(car); el.style.visibility = 'hidden';
  void c.offsetWidth; c.classList.add('go');
  Object.assign(c.style, { left: fr.left + land.x * K + 'px', top: fr.top + land.y * K + 'px', width: land.w + 'px', height: land.h + 'px', transform: `scale(${K})`, borderRadius: '14px' });
  setTimeout(() => { el.style.visibility = ''; closeWin(w, true); D.app = null; D.page = 1; layout(); }, 120);
  setTimeout(() => { CONV.win?.postMessage({ denial: 1, open: app, r: land }, '*'); }, SPD() * 1.6 - 40);
  setTimeout(() => { car.remove(); convPad(); }, SPD() * 1.6 + 120);
}
function convPad() {
  const u = convUI(), [w, h] = CONV.res || ['', ''];
  u.className = ''; u.innerHTML = `<div class="cvpad"><div class="pt">${I('touch_app')}<span><b>Touchpad</b><small>Drag to move, tap to click, two fingers or the wheel to scroll</small></span></div>
    <div class="pz"><i class="fing"></i></div>
    <div class="pb"><button data-act="cvshow">${I('select_window_2')}Show desktop</button><button data-act="cvoff">${I('link_off')}Disconnect</button></div></div>`;
  (void u.offsetWidth, u.classList.add('pad'));
  const z = $('.pz', u), fg = $('.fing', u); let s = null;
  const send = m => CONV.win && !CONV.win.closed && CONV.win.postMessage({ denial: 1, ...m }, '*');
  z.addEventListener('pointerdown', e => { s = { x: e.clientX, y: e.clientY, lx: e.clientX, ly: e.clientY, t: performance.now(), d: 0, id: e.pointerId }; z.setPointerCapture(e.pointerId); fg.classList.add('on'); });
  z.addEventListener('pointermove', e => {
    const r = z.getBoundingClientRect(); fg.style.left = (e.clientX - r.left) / SC + 'px'; fg.style.top = (e.clientY - r.top) / SC + 'px';
    if (!s || s.id !== e.pointerId) return; const dx = (e.clientX - s.lx) / SC, dy = (e.clientY - s.ly) / SC; s.lx = e.clientX; s.ly = e.clientY; s.d += Math.hypot(dx, dy);
    const v = Math.hypot(dx, dy), acc = 2.2 + Math.min(3, v * .12); send({ move: { dx: dx * acc, dy: dy * acc } });
  });
  const up = e => { if (!s || s.id !== e.pointerId) return; if (s.d < 6 && performance.now() - s.t < 320) { send({ click: 1 }); fg.classList.remove('tap'); void fg.offsetWidth; fg.classList.add('tap'); } s = null; fg.classList.remove('on'); };
  z.addEventListener('pointerup', up); z.addEventListener('pointercancel', up);
  z.addEventListener('wheel', e => { e.preventDefault(); e.stopPropagation(); send({ scroll: e.deltaY }); }, { passive: false });
  send({ move: { dx: 0, dy: 0 } });
}
Object.assign(ACT, {
  cvdesk: () => {
    const u = convUI(); u.classList.remove('ask');
    const w = D.app && winById(D.app);
    if (!w) { setTimeout(convPad, SPD()); return; }
    setTimeout(() => { u.innerHTML = `<button class="cvchip" data-act="cvmove">${I('move_item')}Move ${APPS[w.app].name} to the display</button>`; (void u.offsetWidth, u.classList.add('cvc')); }, SPD());
  },
  cvlater: () => { const u = convUI(); u.classList.remove('ask'); setTimeout(() => { u.innerHTML = ''; }, SPD()); },
  cvmove: () => {
    const w = D.app && winById(D.app); if (!w) return convPad();
    if (CONV.inpage) return convFly(w);
    const dir = CONV.side === 'left' ? -1 : 1, el = w.el, app = w.app;
    convUI().classList.remove('cvc');
    // the app leaves by the edge the monitor is really on, leaning into the throw
    el.classList.remove('anim'); el.style.transition = `transform var(--sp-d) var(--sp-e), border-radius var(--sp-d) var(--sp-e)`; el.style.borderRadius = '36px';
    void el.offsetWidth; el.style.transform = `translateX(${dir * 118}%) scale(.78) rotate(${dir * 5}deg)`;
    setTimeout(() => CONV.win?.postMessage({ denial: 1, open: app, from: dir > 0 ? 'left' : 'right' }, '*'), SPD() * .45);
    setTimeout(() => { el.style.transition = ''; el.style.transform = ''; el.style.borderRadius = ''; closeWin(w, true); D.app = null; D.page = 1; layout(); convPad(); }, SPD() + 40);
  },
  cvshow: () => CONV.win?.postMessage({ denial: 1, act: 'deskshow' }, '*'),
  cvoff: () => { if (CONV.inpage) return convOffHere(); CONV.win?.close(); convGone(); },
});
if (!EMBED) {
  addEventListener('message', e => { const m = e.data; if (m && m.denial && m.ready && CONV.win) convReady(m); });
  $('#hconv')?.addEventListener('click', () => { if (CONV.inpage) convOffHere(); else if (CONV.win && !CONV.win.closed) { CONV.win.close(); convGone(); } else convHere(); });
  addEventListener('beforeunload', () => CONV.win?.close());
}

/* =====================================================================
   Window switcher (Super+Tab; Alt+Tab in this mockup)
   A tap swaps straight to the last window with no chrome. A hold lays the
   real windows of this display out in one row on a glass shelf: each one
   flies from where it is into its card, and back again when you let go.
   One primary ring marks the choice and pours from card to card.
   ===================================================================== */
const SW = { on: false, open: false, ids: [], sel: 0, src: null, latched: false, t: 0, slots: {} };
const SW_HOLD = 190; // the same hold delay Denial uses before the view expands
function swCandidates() {
  // most recent first; minimised windows come too, after the visible ones that were used more lately
  return [...ZORDER].reverse().map(winById).filter(w => w && w.ws === D.ws);
}
function swBegin(dir, latched) {
  if (MX.size !== 'expanded' || D.lock) return false;
  const list = swCandidates(); if (list.length < (latched ? 1 : 2)) return false;
  closeAll(); hidePop(); layout(false);
  const src = list.find(w => !w.min);
  SW.on = true; SW.open = false; SW.latched = !!latched; SW.ids = list.map(w => w.id); SW.src = src?.id ?? null;
  SW.sel = dir < 0 ? list.length - 1 : src && list[0].id === src.id && list.length > 1 ? 1 : 0;
  clearTimeout(SW.t);
  if (latched) swExpand(); else SW.t = setTimeout(swExpand, SW_HOLD);
  return true;
}
function swStep(d) {
  if (!SW.on) return; const n = SW.ids.length; SW.sel = ((SW.sel + d) % n + n) % n;
  if (SW.open) swRing();
}
/* rows of equal height, centred, every card on the same baseline. Height is the largest that fits in at most three rows */
function swLayout() {
  const wa = workArea(), padX = Math.max(48, wa.w * .06), maxW = wa.w - padX * 2, gap = 24, lab = 36, shelfPad = 20;
  const wins = SW.ids.map(winById), asp = wins.map(w => { const r = floatRect(w); return r.w / r.h; });
  const maxH = Math.min(220, wa.h * .3);
  let H = maxH, rows;
  const pack = h => { const out = [[]]; let x = 0; asp.forEach((a, i) => { const cw = Math.min(a * h, maxW * .5); if (x && x + gap + cw > maxW) { out.push([]); x = 0; } out[out.length - 1].push(i); x += (x ? gap : 0) + cw; }); return out; };
  for (; H > 84; H -= 4) { rows = pack(H); const tall = rows.length * (H + lab) + (rows.length - 1) * gap; if (rows.length <= 3 && tall <= wa.h - 2 * shelfPad - 48) break; }
  rows = pack(H);
  const totalH = rows.length * (H + lab) + (rows.length - 1) * gap, y0 = wa.y + (wa.h - totalH) * .46;
  const slots = {}; let minX = Infinity, maxX = -Infinity;
  rows.forEach((row, ri) => {
    const ws = row.map(i => Math.min(asp[i] * H, maxW * .5)), rw = ws.reduce((s, v) => s + v, 0) + gap * (row.length - 1);
    let x = wa.x + (wa.w - rw) / 2; const y = y0 + ri * (H + lab + gap);
    row.forEach((i, k) => { const cw = ws[k], ch = cw / asp[i]; slots[SW.ids[i]] = { x, y: y + (H - ch), w: cw, h: ch, row: ri, cardH: H }; x += cw + gap; });
    minX = Math.min(minX, wa.x + (wa.w - rw) / 2); maxX = Math.max(maxX, wa.x + (wa.w + rw) / 2);
  });
  SW.slots = slots; SW.rows = rows.map(r => r.map(i => SW.ids[i]));
  SW.shelf = { x: minX - shelfPad, y: y0 - shelfPad, w: maxX - minX + shelfPad * 2, h: totalH + shelfPad * 2 - 8 };
  return slots;
}
function swEl() {
  let b = $('#swbg'), f = $('#swfg');
  if (!b) { $('#wins').insertAdjacentHTML('afterbegin', '<div id="swbg"><div class="swscrim"></div><div class="swshelf glass"></div></div>'); b = $('#swbg'); }
  if (!f) { $('#wins').insertAdjacentHTML('beforeend', '<div id="swfg"><div class="swring"></div><div class="swcards"></div></div>'); f = $('#swfg'); wireSwitcher(f); }
  return { b, f };
}
/* a window's live surface sits in its card: same window, uniformly scaled, nothing redrawn */
function swPut(w, s) {
  const r = floatRect(w), el = w.el, k = s.w / r.w;
  if (w.min && !w.vis) { el.classList.remove('anim', 'gone'); setRect(el, r); const a = awayRect(w), ka = a.w / r.w; el.style.transform = `translate(${a.x + a.w / 2 - r.x - r.w / 2}px,${a.y + a.h / 2 - r.y - r.h / 2}px) scale(${ka})`; void el.offsetWidth; w.swShown = true; w.vis = true; }
  el.classList.add('anim', 'swin'); el.classList.remove('going', 'gone');
  el.style.borderRadius = 14 / k + 'px';
  el.style.transform = `translate(${s.x + s.w / 2 - r.x - r.w / 2}px,${s.y + s.h / 2 - r.y - r.h / 2}px) scale(${k})`;
}
function swExpand() {
  if (!SW.on) return; SW.open = true;
  const { b, f } = swEl(); const slots = swLayout();
  SW.ids.forEach((id, i) => { const w = winById(id); w.el.style.zIndex = 100 + i; swPut(w, slots[id]); });
  // the shelf is born as a bead at the centre and springs out to hold the row
  const sh = $('.swshelf', b), S = SW.shelf, cx = S.x + S.w / 2, cy = S.y + S.h / 2;
  sh.style.transition = 'none'; Object.assign(sh.style, { left: cx - 12 + 'px', top: cy - 12 + 'px', width: '24px', height: '24px', borderRadius: '50%' });
  void sh.offsetWidth; sh.style.transition = '';
  Object.assign(sh.style, { left: S.x + 'px', top: S.y + 'px', width: S.w + 'px', height: S.h + 'px', borderRadius: '32px' });
  b.classList.add('on'); f.classList.add('on'); scr.dataset.switching = '';
  swCards(true); swRing(true);
}
function swCards(born) {
  const box = $('#swfg .swcards');
  box.innerHTML = SW.ids.map(id => {
    const w = winById(id), s = SW.slots[id];
    return `<div class="swc" data-sw="${id}" style="left:${s.x}px;top:${s.y + s.h - s.cardH}px;width:${s.w}px;height:${s.cardH + 36}px">
      <button class="swhit" data-swpick="${id}" style="height:${s.cardH}px" aria-label="Switch to ${APPS[w.app].name}"></button>
      <button class="ib swx" data-swclose="${id}" title="Close">${I('close')}</button>
      <span class="swl">${aic(w.app)}<span class="t">${APPS[w.app].name}</span>${w.min ? '<span class="swmin">Minimised</span>' : ''}</span></div>`;
  }).join('');
  if (born) wave(box, '.swl', .5, .5, 160);
}
let SW_RING = null;
function swRing(snap) {
  const id = SW.ids[SW.sel], s = SW.slots[id], ring = $('#swfg .swring'); if (!s || !ring) return;
  $$('#swfg .swc').forEach(c => c.classList.toggle('sel', c.dataset.sw === id));
  const to = { x: s.x - 6, y: s.y - 6, w: s.w + 12, h: s.h + 12 }, from = SW_RING;
  const rad = 20; // the card's 14 px corner plus the ring's 6 px stand-off
  const set = (r, tr) => { ring.style.transition = tr; Object.assign(ring.style, { left: r.x + 'px', top: r.y + 'px', width: r.w + 'px', height: r.h + 'px', borderRadius: rad + 'px' }); };
  clearTimeout(ring._t);
  if (snap || !from) { set(to, 'none'); ring.classList.remove('bead'); void ring.offsetWidth; ring.classList.add('bead'); }
  else if (from.y === to.y) {
    // the ring pours: its leading edge runs ahead and the trailing edge catches up, so it stretches over the gap and settles
    const span = { x: Math.min(from.x, to.x), y: to.y, w: Math.max(from.x + from.w, to.x + to.w) - Math.min(from.x, to.x), h: Math.min(from.h, to.h) };
    set(span, 'left var(--spf-d) var(--spf-e),width var(--spf-d) var(--spf-e),top var(--spf-d) var(--spf-e),height var(--spf-d) var(--spf-e)');
    ring._t = setTimeout(() => set(to, ''), 70);
  } else set(to, '');
  SW_RING = to;
  $('#swfg').setAttribute('aria-label', `${APPS[winById(id).app].name}, ${SW.sel + 1} of ${SW.ids.length}`);
}
function swEnd(commit) {
  if (!SW.on) return; clearTimeout(SW.t);
  const pick = commit ? winById(SW.ids[SW.sel]) : null, src = SW.src && winById(SW.src), wasOpen = SW.open;
  SW.on = false; SW.open = false; SW_RING = null; delete scr.dataset.switching;
  const target = pick || src;
  if (target) { target.min = false; ZORDER = ZORDER.filter(x => x !== target.id).concat(target.id); }
  if (wasOpen) {
    const { b, f } = swEl(), sh = $('.swshelf', b), ts = target && SW.slots[target.id];
    // the shelf dies as a bead where the choice was
    if (ts) Object.assign(sh.style, { left: ts.x + ts.w / 2 - 12 + 'px', top: ts.y + ts.h / 2 - 12 + 'px', width: '24px', height: '24px', borderRadius: '50%' });
    b.classList.remove('on'); f.classList.remove('on');
    for (const id of SW.ids) { const w = winById(id); if (!w) continue; const el = w.el; el.style.borderRadius = '';
      if (w.min) { el.style.transform = ''; w.vis = true; } // placeWins sends it home to its bar pill
      else el.style.transform = '';
      setTimeout(() => el.classList.remove('swin'), SPD()); }
  }
  SW.ids = []; placeWins(true); renderTopbar(); renderFrames();
}
function swClose(id) {
  const w = winById(id), s = SW.slots[id]; if (!w) return;
  const i = SW.ids.indexOf(id); SW.ids.splice(i, 1); if (SW.src === id) SW.src = null;
  // the card dies as a bead, and the row closes up on a spring
  const r = floatRect(w); w.el.style.transform = `translate(${s.x + s.w / 2 - r.x - r.w / 2}px,${s.y + s.h / 2 - r.y - r.h / 2}px) scale(.02)`; w.el.style.borderRadius = '50%';
  setTimeout(() => { w.el.style.transform = ''; closeWin(w, true); renderTopbar(); }, SPD());
  if (!SW.ids.length) return swEnd(false);
  SW.sel = Math.min(SW.sel, SW.ids.length - 1);
  const slots = swLayout(); SW.ids.forEach(x => swPut(winById(x), slots[x]));
  const S = SW.shelf; Object.assign($('#swbg .swshelf').style, { left: S.x + 'px', top: S.y + 'px', width: S.w + 'px', height: S.h + 'px' });
  swCards(false); SW_RING = null; swRing(true);
}
function swRowStep(d) {
  const id = SW.ids[SW.sel], s = SW.slots[id], row = SW.rows[s.row + d]; if (!row) return;
  const cx = s.x + s.w / 2; let best = row[0];
  for (const x of row) { const t = SW.slots[x]; if (Math.abs(t.x + t.w / 2 - cx) < Math.abs(SW.slots[best].x + SW.slots[best].w / 2 - cx)) best = x; }
  SW.sel = SW.ids.indexOf(best); swRing();
}
function wireSwitcher(f) {
  f.addEventListener('pointermove', e => { const c = e.target.closest('.swc'); if (!c || !SW.open) return; const i = SW.ids.indexOf(c.dataset.sw); if (i >= 0 && i !== SW.sel) { SW.sel = i; swRing(); } });
  f.addEventListener('click', e => {
    const x = e.target.closest('[data-swclose]'); if (x) { e.stopPropagation(); return swClose(x.dataset.swclose); }
    const p = e.target.closest('[data-swpick]'); if (p) { e.stopPropagation(); SW.sel = SW.ids.indexOf(p.dataset.swpick); return swEnd(true); }
    if (e.target === f) swEnd(false); // beside the cards: back where you were
  });
  f.addEventListener('auxclick', e => { const c = e.target.closest('.swc'); if (c && e.button === 1) swClose(c.dataset.sw); });
}
document.addEventListener('keydown', e => {
  if (e.target.closest?.('.harness')) return;
  if (e.key === 'Tab' && (e.altKey || e.metaKey)) {
    e.preventDefault(); e.stopImmediatePropagation();
    if (!SW.on) swBegin(e.shiftKey ? -1 : 1); else swStep(e.shiftKey ? -1 : 1);
    return;
  }
  if (!SW.on) return;
  e.preventDefault(); e.stopImmediatePropagation();
  const k = e.key;
  if (k === 'Escape') swEnd(false);
  else if (k === 'Enter' || k === ' ') swEnd(true);
  else if (k === 'ArrowRight' || (k === 'Tab' && !e.shiftKey)) swStep(1);
  else if (k === 'ArrowLeft' || k === 'Tab') swStep(-1);
  else if (k === 'ArrowDown') swRowStep(1);
  else if (k === 'ArrowUp') swRowStep(-1);
  else if ((k === 'q' || k === 'Q' || k === 'Delete') && SW.open) swClose(SW.ids[SW.sel]);
}, true);
document.addEventListener('keyup', e => { if (SW.on && !SW.latched && (e.key === 'Alt' || e.key === 'Meta' || e.key === 'OS')) { e.preventDefault(); swEnd(true); } }, true);
addEventListener('blur', () => { if (SW.on && !SW.latched) swEnd(true); });
$('#hswitch')?.addEventListener('click', e => { e.stopPropagation(); if (SW.on) swEnd(false); else if (MX.size !== 'expanded') snack('Switching windows is a desktop thing: widen the screen past 1000 px'); else swBegin(1, true); });
