# 01 — Mockup Specification Inventory

Comprehensive dissection of the newer convergent mockup ([`design/converge/`](file:///home/melissa/denial-material-you/design/converge/page.html) + [`design/build2.py`](file:///home/melissa/denial-material-you/design/build2.py)) compared against [`HANDOFF.md`](file:///home/melissa/denial-material-you/HANDOFF.md) and the earlier round-2 mockup ([`design/src.html`](file:///home/melissa/denial-material-you/design/src.html) + [`design/build.py`](file:///home/melissa/denial-material-you/design/build.py)).

> **Path note:** `build2.py` lives at [`design/build2.py`](file:///home/melissa/denial-material-you/design/build2.py) (parent directory of `design/converge/`), alongside [`design/converge/page.html`](file:///home/melissa/denial-material-you/design/converge/page.html), [`design/converge/style.css`](file:///home/melissa/denial-material-you/design/converge/style.css), and [`design/converge/app.js`](file:///home/melissa/denial-material-you/design/converge/app.js).

---

## 1. Evolution & Reconciliation

### 1.1 Kept Decisions Across `src.html` → `HANDOFF.md` → `design/converge/`

| Area | Kept Decision |
|---|---|
| **Wallpaper & Dynamic Colour** | Trails wallpaper (`trails-h-accent-9-dark.png`) plus 5 procedural ribbon-bezier wallpapers (`Ember`, `Tide`, `Bloom`, `Moss`, `Slate`); live extraction of 1 seed colour (`QuantizerCelebi` + `Score.score`); 6 M3 `DynamicSchemeVariant` modes (`tonalSpot` default, `vibrant`, `expressive`, `content`, `fidelity`, `monochrome`); dark-first default with light mode and contrast boost. |
| **Motion Philosophy** | Springs only (no ease/duration curves for layout/shell motion); elements are born and die as beads (`scale` + `999px` radius), never opacity-faded; values pour (`hsl`/`xsl` fill bars); squash-and-stretch on press/drag. |
| **Desktop Top Bar Core** | `36 px` height on mouse (`44 px` touch-adaptive); workspace dots where active dot stretches into a pill on a spring; live app pills (icon, focused app expands title, background progress fill, "needs you" indicator dot); media pill with live wavy progress & play/pause; status pill opening Quick Settings; clock pill opening calendar/notifications/Hub. |
| **Server-Side Window Captions** | Server-side only (no per-app caption colour); `36 px` mouse / `44 px` touch height; `14 px` window corner radius on desktop; round icon button state layers (no squircle on hover) with spring squash on press; Minimise, Maximise (click toggles, hover or long-press opens snap layout picker), Close (hover turns `error-container`); app caption menu. |
| **Launcher / Start** | Both popup panel and full-screen grid modes with toggle button; `SearchBar` on top; pinned/all app grids; recents section. |
| **Quick Settings** | Expandable connection tiles, vertical/liquid sliders, water-reveal toggles, media card with wavy progress, settings/lock/power footer actions. |
| **Lock & Always-On** | Large vertical variable-font clock (hours in accent, minutes neutral); AOD thins the same clock rather than swapping faces; circular glass PIN keys. |

### 1.2 Major Evolutions in `design/converge/` ("Denial, one shell")

1. **Single Pouring Shell Across 7 Form Factors & 3 Size Classes:** Replaces `src.html`'s two isolated fixed stages (`1280×800` desktop + `392×850` phone) with one responsive shell (`compact < 600 px`, `medium 600–999 px`, `expanded >= 1000 px`, plus `handheld` console override).
2. **The Hub (`#hub`):** Replaces isolated phone notification cards with a unified inbox (`Messages`, `Personal` mail, `Work` mail, `Calls`, `Invites`, `Updates`). Morphs from a swipeable phone page (`page 0`) → resizable tablet/foldable left column (`wide` 3-pane / `open` column / `rail` 84 px icon strip / `min` hidden edge peek tab) → desktop clock-pill flyout sheet (with collapsible calendar card `.hcal`), pinnable right dock (`400 px`), or 3-pane desktop window (`inwin`).
3. **Desktop Toasts Folding Into Clock Pill:** New Hub items on desktop appear as up to 3 stacked glass toasts (`#toasts`) with inline reply / RSVP / call-back / archive, then collapse as beads directly into `.cpill .hz` (`toast.folding`), squashing the clock pill on impact (`.cpill.ping`).
4. **Desktop Hybrid Menu Bar + Centered Window Pills (`style.css` L1002–1021, L1212–1230):** Top bar becomes a full-bleed subtle glass strip; `.mbar` adds a focused app menu chip (`App` dropdown) + `Window` dropdown menu (with pointer-hover menu switching); `.apills` center between menus and right-hand extras.
5. **Desktop Widgets & File Icons (`#desk`):** Adds translucent glass widgets on left (Calendar agenda, Weather, Sticky note) and selectable desktop file icons on right, plus a desktop wallpaper right-click context menu (`New note`, `Hub`, `Tile windows`, `Show desktop`, `Change wallpaper`, `Settings`).
6. **Active Frames (`#frames`):** Recents cards are live interactive mini-apps (ticking timer, playing music wave, live file-copy % turning tertiary "Needs you" with inline action, Hub unread preview, Calendar next event, Notes preview, Photos 2×2 grid, Terminal uptime, Game paused state). Serves as resting multi-column grid background on `medium`, carousel overlay on `compact`, and workspace Overview on `expanded`.
7. **Handheld Console Mode (`data-hand`) & Keyboard Phone (`kbd`) + Spatial Focus Ring (`#ring`):**
   - Handheld (`900×412` pad): Top capsule tabs (`L1` / `Hub | Home | Library` / `R1`), full-bleed hero artwork behind a PS5-style top tile row, controller button hints bar, slide-over right quick menu, gamepad API polling.
   - Keyboard phone (`480×480` `kbd`): Type-anywhere-to-search with instant actions (`Message "…"`, `New note: …`), single-key Hub shortcuts, `★` Speed-key app launcher, capacitive scroll over physical keys, top-row Alt-mapped PIN digits.
8. **Clearer Glass & Living Rim Light Engine (`LG`):** Replaces `src.html`'s opaque/82% surface blur with a low-tint translucent recipe (`--ctint: 9%`, `--gblur: 18px`, `saturate(1.4)`, contrast/brightness readability floor), simulated SVG `<feDisplacementMap>` edge refraction with subtle chromatic split, and pointer-tracking / ambiently-drifting `conic-gradient` rim lights.
9. **Expressive Morphing Shapes (`shape()`):** 72-point equal-vertex `polygon()` `clip-path`s (`cookie9`, `cookie12`, `clover`, `sunny`, `flower`, `squircle`, `square`, `circle`) so avatars, icons, and the Hub FAB (`sunny`) morph smoothly.
10. **Real Dual-Screen Convergence (`Connect a display`):** Live side-by-side display preview (`#dev2` `1440×900` iframe) or real second monitor via Window Management API (`getScreenDetails()`), directional app throw/fly handoff across physical screen edges, and a phone touchpad (`#convui.pad`) driving a remote cursor (`#vcur`) on the desktop display.
11. **Typography Fix:** [`design/build2.py`](file:///home/melissa/denial-material-you/design/build2.py) switches from unavailable `GoogleSansFlex` to SDK `RobotoFlex.ttf` and drops invalid `"ROND"` axis settings.

### 1.3 Tensions & Reconciliations Needed

These are concrete conflicts between [`HANDOFF.md`](file:///home/melissa/denial-material-you/HANDOFF.md) (which documents real `denial_desktop` capabilities and user rulings from round 2) and [`design/converge/`](file:///home/melissa/denial-material-you/design/converge/page.html) that the architecture & visual specs must resolve explicitly:

| # | Tension | `HANDOFF.md` / Real `denial_desktop` | `design/converge/` Mockup | Reconciliation Needed |
|---|---|---|---|---|
| 1 | **Phone Shade vs Hub** | **Split shade**: left half of status bar pulls down notifications; right half pulls down controls; swipe switches pages; landscape shows both. | **Unified combined shade** (`#shade`) containing QS + media + `phoneNotifs()`, while Hub (`page 0`) holds all messages/mail/calls/invites/updates. Both status bar halves exist (`sbhub` / `shade`), but `sbhub` routes to `ACT.shade()` on traditional phone (`app.js:1453`). | Decide whether left-half pull opens Hub/notifications and right-half opens QS (split shade), or whether unified shade + Hub page 0 replaces split shade. |
| 2 | **Phone Home Launcher** | User-arranged pages, folders, **app-provided widgets** (`ShellHomeWidget`), shared bottom row + page dots, **icons in whatever shape each app ships**, **full-screen glass drawer** rising from bottom, long-press page editor, double-tap lock. | Traditional phone (`data-trad`) has **no pages, no folders, no widgets** (dead `.hwids` CSS left unused), forces **all home & drawer icons to uniform `54 px` `primary-container` circles** (`style.css:1446`), and makes the drawer **opaque `--sc-low`** (`style.css:1462`, `backdrop-filter: none`). | Real phone plugin/skin must preserve `HANDOFF.md`'s pages, folders, widgets, page editor, native/varied icon shapes, and glass drawer, while integrating Hub on page 0. |
| 3 | **Phone Recents (`app_deck_layer`)** | `0.63` scale, `16 px` gap, `48 px` icon + name + **monitor handoff button** above each card, swipe-up card to close, **no "Clear all"**. | `66cqw` cards, `24 px` icon pill chip + close `X` (no monitor button), **re-adds "Clear all"** button (`app.js:873`), and individual swipe-up-to-close is not wired in `converge/` (unlike `src.html:1145`). | Follow `HANDOFF.md` (no "Clear all", `48 px` icon, monitor handoff button, swipe-up-to-close), optionally adopting live frame rendering. |
| 4 | **Back Gesture & Home Handle** | Liquid home handle (`bottom_gesture_handle.dart`) + **Back gesture half-pill** with growing chevron (`back_gesture_layer.dart`). | Implements `.gbar` home pill, **completely omits Back gesture half-pill** (uses `.abar .back` arrow / `Esc` / `B`). Also leaves dead 3-tab `.tabcap` (`mode === 'flow'`) CSS/JS unused. | Keep `denial_desktop`'s edge Back gesture half-pill; drop dead `flow` tabcap code. |
| 5 | **Desktop Top Bar Layout** | Keep `src.html` bar layout/shape (left-aligned Start + workspace pill + live app pills + media + status + clock), "improve, don't redesign". | Evolves to flat full-bleed menu bar (`style.css:1002`), adds Mac-style `.mbar` (`App` chip + `Window` menu) and centers `.apills` (`style.css:1214–1220`). | Most Linux/Wayland apps do not export app menus; keep `.mbar` window/shell menu only if shell-backed, and decide between left-aligned pill cluster vs centered `.apills`. |
| 6 | **Clock Flyout vs Hub Sheet** | Clock opens **calendar and notifications** (fallback to calendar only if SDK lacks notifications). | On desktop, clock+Hub pill (`cpill`) opens Hub sheet with embedded collapsible calendar (`.hcal`), leaving `#calpop` only for `medium` / fallback. | Align desktop clock popup contract so Calendar + Notifications/Hub work seamlessly even before full Hub account backends exist. |
| 7 | **Desktop Widgets & Files (`#desk`)** | Not requested in `HANDOFF.md` or `src.html`. | Adds `.dwid` (Calendar/Weather/Note) + `.dfiles` + wallpaper right-click menu. | Scope whether `#desk` widgets/files/context menu are Phase 2+ `ShellWorkArea` / `ShellDesktop` features or out-of-scope for Phase 1. |
| 8 | **AOD Wallpaper Depth & Lock Shortcuts** | AOD keeps time, date, **wallpaper's subject (depth)**, and **fingerprint mark**. `src.html` also had lock-screen Flashlight + Camera buttons. | `converge/` adds `.fp` fingerprint mark (for `touch`/`pad`) and glass PIN pad, but `lbg` goes pure black (`brightness(0)`) with **no wallpaper subject depth**, and **omits** lock quick buttons. | Reconcile AOD depth layer support in `denial_desktop` and whether lock-screen quick affordances return. |
| 9 | **Volume HUD Bead** | Liquid bead on edge (`mobile_volume_hud.dart` / `src.html` `.vhud`). | **Omitted** in `converge/` (volume lives only in Shade QS slider & Settings). | Retain `mobile_volume_hud.dart` liquid bead per `HANDOFF.md`. |
| 10 | **Internal CSS Glass Override** | `HANDOFF.md` cites `GLASS_UI_DESIGN_SKILL.md`. | `style.css` defines `.glass,.lg` at L122 (`--glass: 56%` `var(--sc)`) and **completely overrides** it at L1180 (`--ctint: 9%` + `--gcon` / `--gdim` / `--gwhite` readability floor). | Use only the final L1180–L1188 "clearer glass" recipe as the canonical mockup glass target. |

---

## 2. Form Factors & Convergence Model

### 2.1 Device Presets & Interactive Bounds

Defined in `FORMS` (`app.js:154–162`), `#scrub` (`page.html:21`), and `grip()` (`app.js:2114–2122`):

| Preset Key | Label | Default W × H (px) | Aspect | Default Input | Hardware Chrome in Mockup |
|---|---|---|---|---|---|
| `phone` | Phone | `412 × 892` | `1 : 2.165` | `touch` | Rounded pill bezel (`54 px` outer / `44 px` screen radius). |
| `kbd` | Keyboard phone | `480 × 480` | `1 : 1` | `keys` | Square `14 px` screen + 4-row physical backlit QWERTY keyboard (`.hw-kbd`) below. |
| `pad` | Handheld | `900 × 412` | `2.18 : 1` | `pad` | Left/right `170 px` grips (`.hw-l`, `.hw-r`) with L1/R1 shoulders, dual sticks, D-pad, ABXY, Select, Start (`☰`), Home. |
| `fold` | Foldable | `760 × 840` | `1 : 1.105` | `touch` | `20 px` screen radius + center top hinge notch (`::after`). |
| `tablet` | Tablet | `1194 × 834` | `1.43 : 1` | `touch` | `20 px` screen radius. |
| `laptop` | Laptop | `1440 × 900` | `16 : 10` | `mouse` | `8 px` screen radius + bottom base lip (`::after`). |
| `desktop` | Desktop | `1920 × 1080` | `16 : 9` | `mouse` | `8 px` screen radius. |

- **Continuous Resize Range:** Width scrubber `360–1920 px`; corner resize grip `360–1920 px` (W) × `360–1200 px` (H).

### 2.2 Size Classes & Input Modes (`metrics()`, `app.js:306–324`)

- **Input Modes (`INPUTS`):** `touch`, `mouse`, `keys`, `pad`.
  - `touch = input !== 'mouse'`: `touch`, `keys`, and `pad` share touch-sized hit targets; `mouse` uses denser desktop metrics.
- **Size Classification Rules:**
  - `hand` (Handheld Console): `input === 'pad' && h < 560 && w >= 600 && w < 1300` → forces `size = 'compact'` (with `data-hand`).
  - `compact`: `hand || w < 600`. Sub-divided into `trad` (`!hand`, traditional phone) and `hand`.
  - `medium`: `600 <= w < 1000` (when not `hand`).
  - `expanded`: `w >= 1000` (when not `hand`).
  - `short` flag: `h < 520` (active on `kbd` `480×480` and `pad` `900×412`).

| Metric / Variable | `compact (trad)` | `compact (hand)` | `medium` | `expanded` |
|---|---|---|---|---|
| `--sth` (Status Bar) | `30 px` (`24 px` if `short`) | `42 px` | `30 px` (`24 px` if `short`) | `0 px` (hidden `-120%`) |
| `--barh` (Desktop Top Bar) | `0 px` (hidden `-120%`) | `0 px` (hidden `-120%`) | `0 px` (hidden `-120%`) | `36 px` (`mouse`) / `44 px` (`touch`) |
| `--navh` (Bottom Nav / Taskbar) | `26 px` (`20 px` if `short`) | `34 px` (pad hints) | `64 px` (`34 px` if `pad`) | `0 px` (none) |
| `--caph` (Window Caption) | `0 px` (hidden) | `0 px` (hidden) | `0 px` (hidden; `22 px` `.handle`) | `36 px` (`mouse`) / `44 px` (`touch`) |
| `--tap` (Icon Button Size) | `48 px` (`40 px` if `mouse`) | `48 px` | `48 px` (`40 px` if `mouse`) | `40 px` (`mouse`) / `48 px` (`touch`) |
| `--hubw` (Hub Width) | `100%` | `100%` | `wide`: `100%`; `open`: `clamp(0.42w, 300, 380)`; `rail`: `84 px`; `min`: `0 px` (peek `openw`) | `dock`: `400 px`; `sheet`/`window`: `0 px` |

### 2.3 How Every Pane Morphs Across Size Classes

| Surface | `compact (trad)` | `compact (hand)` | `medium` | `expanded` |
|---|---|---|---|---|
| **Hub (`#hub`)** | Swipe page `0` (left of Home); full-screen glass list + pushed detail. | Swipe/L1 page `0`; full-screen glass list + pushed detail. | Persistent left pane; edge-draggable across `wide` (3-pane `>=900px`), `open` (column), `rail` (`84 px`), `min` (hidden + `.hubtab` edge peek). | `sheet` (`404 px` top-right glass flyout w/ `.hcal`), `dock` (`400 px` pinned right column), or `window` (`inwin` opaque 3-pane window). |
| **Home (`#home`)** | Swipe page `1`: At-a-glance, 4×2 grid, dots, 4-icon dock, Search pill. | Swipe/L1-R1 page `1`: Console hero art + top tile row + `A`/`☰` CTAs + `.csys`. | Absent (`frames` is resting background). | Absent (`#desk` widgets + desktop files behind windows). |
| **Frames (`#frames`)** | Recents overlay (`data-ph="recents"`), `66cqw` horizontal snap carousel + `Clear all`. | Hidden (`display: none` in `style.css:1385`). | Resting background grid (`2–5` cols, wide newest hero + hole-free packing). | Workspace Overview overlay (`data-overview`) toggled via active workspace dot. |
| **Apps / Launcher (`#apps`)** | Swipe-up opaque drawer (`data-ph="drawer"`), Search + A–Z 4-col grid. | Swipe/R1 page `2` (`Library`): Search, Glance, Apps grid, Games moved to top. | Popup panel (`border-radius: 28px`) or full-pane (`data-lfull`), `clip-path` circle from bottom-left Apps button. | `640×660 px` glass Start popup (top-left scale-born) or centered `1040 px` full-screen Start (`data-lfull`) with category chips & footer. |
| **Windows (`#wins`)** | 1 full-bleed app (`D.w × (D.h - sth - navh)`), `0 px` radius, launches from/returns to Home icon rect. | 1 full-bleed app, launches from/returns to Frame rect. | Full-pane (`x: hubw + 8`) or 50/50 split (`D.app` + `D.split`), `20 px` radius, `22 px` `.handle` pill bar. | Free-floating, resizable, snappable, multi-workspace (`1–3`) windows (`14 px` radius, `.cap` title bar). |
| **Status / Top Bar** | `#statusbar` (`24–30 px`). | `#statusbar` (`42 px`) shared with `#handtabs` capsule (`L1 | Hub/Home/Library | R1`). | `#statusbar` (`24–30 px`). | `#topbar` (`36–44 px`), `#statusbar` hidden. |
| **Navbar (`#navbar`)** | `.gbar` home gesture bar (`26 px` / `20 px`). | `.hints` pad button legend (`34 px`). | Floating `.taskbar` glass pill (`64 px`) with pinned + running apps. | Hidden (`0 px`). |
| **Shade / QS (`#shade`)** | Full-width top pull-down (`0 0 32 32`), includes `phoneNotifs()`. | `360 px` right-side console drawer (`28 0 0 28`), no notifications. | `420 px` top-right dropdown (`0 0 32 32`) + scrim. | `392 px` top-right floating panel (`28 px` radius), no scrim, `84%` battery header. |
| **Lock / AOD (`#lock`)** | Full-screen; `aod` -> `face` -> `pin` (vertical stack). | Full-screen; `pad` hint `"Press A to unlock"`. | Full-screen; `pin` switches to side-by-side when `aspect >= 1:1`. | Full-screen; `mouse` hint `"Click or type to unlock"`, hides `.fp` fingerprint mark. |

### 2.4 External Display Connect / Convergence Flow (`app.js:2208–2384`)

1. **Trigger:** Clicking `Connect a display` (`#hconv`) calls `convHere()` (renders `#dev2` `1440×900` display iframe beside phone scaled to `0.74 × phone_height`, with optional `"Use my real second screen"` button if `getScreenDetails()` or `screen.isExtended` is available) or `convConnect()` (opens real popup window placed on external monitor via `getScreenDetails()` and records `CONV.side` `'left'|'right'`).
2. **Display Boot:** `#dboot` radial backlight fade-in from black → `.waking` scale-from-1.18 + staggered wave entrance on `#desk` and `#topbar` → `#fschip` (`Fill this display` fullscreen prompt).
3. **Phone Handshake (`#convui`):**
   - `.cvwait` glass pill (`Connecting to the display…`).
   - `.cvsheet` bottom sheet (`Display connected` · resolution & physical side) with `Use as a desktop` (`.opt.on`) and `Not now`.
   - If an app is open on the phone, `.cvchip` FAB (`Move <App> to the display`) appears above the nav bar (`bottom: calc(navh + 26px)`).
   - **Window Handoff:** In-page (`convFly`) clones the live window DOM into a fixed carrier `.cvclone` and flies it across the page with a `2°` lean (`lean` keyframes) into its desktop window rect; real-monitor mode throws the phone window off the matching physical edge (`translateX(±118%) scale(.78) rotate(±5deg)`) while the display opens the app from the opposite edge.
   - **Touchpad Mode (`.cvpad`):** Circular clip-path reveal from bottom center into a dark touchpad (`.pz`) with glowing radial touch point (`.fing`), velocity-accelerated pointer tracking (`acc = 2.2 + min(3, v * 0.12)`), tap-to-click (`d < 6 px, t < 320 ms`), wheel/two-finger scroll, `Show desktop`, and `Disconnect`.

---

## 3. Complete Surface & Component Inventory

### 3.1 Status Bar & Desktop Top Bar

- **Mobile/Tablet Status Bar (`#statusbar`, `style.css:168–177`, `app.js:621–625`):**
  - Split into two `<button class="half">` halves:
    - Left (`sbhub`): bold `HH:MM` + `.hubct` unread pill (`inbox` icon + unread count when `> 0`).
    - Right (`shade`): `do_not_disturb_on` (if DND), `airplanemode_active` or `signal_cellular_alt` + `wifi` (if Wi-Fi on), `battery_5_bar` + `84`.
  - Over wallpaper/home: `#fff` with `0 1px 6px rgba(0,0,0,.35)` shadow. Over open compact app (`data-size="compact"][data-app]`): switches to `var(--on-surface)` on `var(--surface)` (`text-shadow: none`). Hidden when Shade is open on non-expanded sizes.
- **Desktop Top Bar (`#topbar`, `style.css:179–213, 1002–1021, 1212–1230`, `app.js:626–680`):**
  - Full-bleed `.glass.lg` strip (`--glass: 38%`, `--gblur: 28px`, `--tintp: 6%`, `--gdim: 0.62` dark, `box-shadow` `1 px` top/bottom hairlines, `no ::after` rim). Height `36 px` (`mouse`) / `44 px` (`touch`).
  - **Left:**
    - `.appsbtn` (`(barh - 8) px` circle/pill, `apps` icon): toggles Start (`#apps`).
    - `.mbar`: Focused app chip `.mt.app` (`22 px` shaped app icon or plain `desktop_windows` icon for `Desktop` + bold app name + rotating chevron) opening `app` menu (`New window`, `New note`, `<App> settings`, `Hide`, `Close`; or `New note`, `Open Files`, `Settings`, `Lock` for Desktop), plus `Window` button opening `window` menu (`Minimise`, `Full size` / `Leave full size`, `Tile left`, `Tile right`, `Move to workspace N`, `Tile all windows`, `Show the desktop`). Pointer hover slides seamlessly between open bar menus (`pointerover`).
  - **Center:**
    - `.apills` (`justify-content: center`): One `.apill` per window on current workspace (`min-width: barh - 8`, `max-width: 220 px`, `22 px` shaped icon).
      - **Focused state (`.focus`):** `background: color-mix(in srgb, var(--on-surface) 14%, transparent)`, reveals title `.t` (`max-width: 160 px`, weight `650`). Music shows `Music · <Track>`.
      - **Minimised state (`.min`):** Icon opacity `0.6`.
      - **Progress fill (`.fill`):** Left-to-right `color-mix(in srgb, var(--primary) 26%, transparent)` fill (`--p` %, e.g. Files copy progress).
      - **Attention / Unread dots:** `.need` (`8×8 px` `var(--tertiary)` dot with `2 px` `var(--sc)` halo when Files copy hits conflict); `.unr` (`7×7 px` `var(--primary)` dot when app/Hub has unread items).
      - **Click behaviour:** Focused window → minimise; unfocused or minimised → focus/restore.
  - **Right:**
    - **Workspaces Pill (`.wsd`):** Dots for workspaces `1, 2, 3` (`8×8 px`, `border-radius: 4 px`). Empty = `35%` `onSurface`; occupied (`.has`) = `60%` `onSurface`; active (`.on`) stretches to `28 px` `var(--primary)` on `spb` spring. Clicking active workspace toggles Overview (`#frames`); clicking another slides windows horizontally across workspaces (`wsSlide`).
    - **Media Pill (`.mpill`):** `(barh - 16) px` circular `--art` swatch, track title (`max-width: 140 px`), `72×14 px` live wavy `<canvas>` (`lw: 3`, `wl: 14`), `24 px` play/pause button (`.pp`). Clicking pill opens Music; `.pp` toggles playback.
    - **Status Pill (`.spill`):** `wifi`, `volume_up`, `battery_5_bar`, `84%`. Opens `#shade`.
    - **Clock + Hub Pill (`.cpill`):** Short date + `HH:MM`, plus `.hz` divider (`1 px` left hairline), `.avs` (up to 3 newest unread Hub senders as stacked `22 px` overlapping `-5 px` solid discs in `primary`, `tertiary`, `secondary`, or `inbox` icon if 0 unread), and `.hn` primary unread count badge. Triggers `.ping` squash animation on new arrival/toast fold. Opens Hub sheet (or focuses dock/window Hub).

### 3.2 The Hub, Notifications, Toasts, Quick Settings & Calendar

- **The Hub (`#hub`, `style.css:264–379, 863–892, 928–970`, `app.js:880–1069`):**
  - **Container Breakpoints (`@container hub`):**
    - `<= 130 px` (`rail`): `84 px` `.hrail` only (no labels, no list/detail).
    - `131–579 px`: `.hlist` only with `.hchips` horizontal account filter chips (`All`, `Messages`, `Personal`, `Work`, `Calls`, `Invites`, `Updates` with unread badges).
    - `>= 580 px`: `.hrail` (with labels) + `.hlist` (hides `.hchips`).
    - `>= 900 px`: 3-pane split — `.hrail` + `380 px` `.hlist` + persistent `.hdetail` (`back` button hidden).
  - **Header (`.hhead`):** `Hub` (`30 px` desktop-sheet `26 px`, `wght: 760`, `wdth: 125%`), subtitle (`<N> new` or `All caught up` + active account), unread-only filter toggle (`mark_email_unread`), plus size/mode buttons:
    - `medium`: Size menu (`Wide, three panes` `]`, `Column`, `Sidebar, icons only` `[`, `Hidden, peek from the edge` `H`), or `Keep open` when peeking.
    - `expanded`: Compose (`edit`), Open in window (`open_in_new`), Pin/Unpin beside windows (`keep` / `keep_off`).
  - **Rows (`.hi` / `.hcard`):** Avatar (`cookie9` unread / `circle` read, initials or `update`/`call` icon, hashed across primary/tertiary/secondary containers), bold sender if unread, flag icon, account icon, `HH:MM` or weekday timestamp (primary bold if unread), optional subject, 2-line preview.
    - **Actions:** Inline buttons for Invites (`Accept`, `Maybe`, `Decline` updating `EVENTS` live), Missed Calls (`Call back`, `Message`), File conflicts (`Keep both`, `Replace`), App updates (`Play`).
    - **Mouse Hover Quick Bar (`.hquick`):** Floating pill top-right with `Reply`, `Flag`, `Snooze` (menu: `Later today`, `Tomorrow morning`, `Next week`), `Archive`.
    - **Touch/Pointer Swipe:** Swipe right `>30%` width reveals `Archive` (`primary-container` `.under.arch`); swipe left `>30%` reveals `Snooze` (`tertiary-container` `.under.snz`). Both collapse row height to `0` and trigger `Undo` snackbar.
    - **Inline Reply (`.hreply`):** Smooth `grid-template-rows: 0fr -> 1fr` expansion containing pill `.composer` (`Reply to <First>` + primary circular Send button).
  - **Detail & Compose (`.hdetail`):** Slides from right (`translateX(102%)`) on narrow widths; shows chat bubbles (grouped radii `20 px` outer / `6 px` adjacent inner), full email + inline sent bubbles + reply composer, call card, or invite RSVP card. Compose mode includes `.sendvia` channel selector (`Message`, `Personal mail`, `Work mail`), `To`, conditional `Subject`, body textarea.
  - **Desktop Sheet Calendar Footer (`.hcal`):** At foot of desktop `sheet`/`dock` Hub: shows `dateLong()` + next event summary; clicking expands `monthGrid()` + `agenda()` (`grid-template-rows: 0fr -> 1fr`).
  - **Medium Edge Handle & Peek Tab:** `.hubedge` (`12 px` right-edge drag handle growing to `4×48 px` bar on hover/drag) snaps between `min` (`<42`), `rail` (`<200`), `open` (`<0.62w`), `wide` (`>=0.62w`). When `min`, `#hubtab` (`48 px` left-edge glass pill with badge) peeks on hover (`220 ms` delay) or left-edge swipe (`<14 px` start, `>60 px` drag).
- **Desktop Toasts (`#toasts`, `style.css:978–1000`, `app.js:1348–1410`):**
  - Positioned `right: 8px; top: calc(barh + 8px)`, `380 px` wide, max 3 visible; suppressed if DND, locked, or Hub already visible/focused.
  - Same avatar/header/preview structure as Hub row + top-right `X` (folds into Hub without archiving) + `.tacts` (`Reply` / `Accept`+`Decline` / `Call back`+`Message` + `Archive`) + expandable `.treply` inline composer.
  - Auto-folds after `7000 ms` (`2600 ms` after hover leave; deferred while reply input focused).
  - **Fold Animation:** Computes vector (`--fx`, `--fy`) to `.cpill .hz` center, transforms to `scale(.04)` + `border-radius: 999px` (`.toast.folding`) while `.tslot.closing` collapses height (`grid-template-rows: 1fr -> 0fr`), then pings `.cpill`.
- **Shade / Quick Settings (`#shade`, `style.css:656–708, 1109–1210`, `app.js:1170–1218`):**
  - Header: `52 px` light clock + date + `84%, about 9 h` (`compact`/`medium`), or `30 px` `84%` / `Saving battery` + `About 9 h left` (`expanded`), plus Settings, Lock, Power (`Sleep`/`Restart`/`Shut down` menu) buttons.
  - `.qtop` (`1fr 64px 64px` × `72px 72px`):
    - Left column: Wi-Fi & Bluetooth split tiles (`.qbig`, `border-radius: 24px -> 20px` when on). Main tap toggles with radial `::before` water-reveal fill originating from pointer coordinates (`--x, --y`); right `40 px` `.qmore` chevron slides pushed `.qdet` subpage (networks list / paired BT devices).
    - Right two columns: Vertical liquid sliders (`.xsl.v` spanning 2 rows) for Brightness & Volume. Value pours from bottom (`height: calc(--v * 100%)`, `min-height: 48 px`, `border-radius: 20px -> 16px` when dragging), `22×4 px` top grab bar, bottom icon, top `%` readout visible on hover/drag.
  - `.qsmall` (`3×2` grid): `Do not disturb`, `Dark theme` (triggers View Transition circular reveal!), `Torch`, `Auto-rotate`, `Battery saver`, `Aeroplane`. Icon container `.qi` (`48×40 px`) fills bottom-up like rising water (`::before` `border-radius: 40% 40% 0 0 -> 0` as `height: 0 -> 100%`) and morphs from `20 px` pill to `14 px` squircle.
  - `.qmedia`: `52×52 px` art, title/artist, `16 px` wavy progress canvas, prev/play-pause/next.
  - Compact-only `phoneNotifs()`: lists unread Hub items with 1-tap `Accept`/`Decline`/`Call back`/`Reply` and `X` dismiss.
- **Calendar Flyout (`#calpop`, `style.css:709–722`, `app.js:1219–1225`):**
  - `360 px` top-right glass panel: Month + year header, 7-column Monday-first `.cal` grid, `Up next` agenda (tentative invites shown with dashed outline & striped bar), `In the Hub` top 3 unread items + `Open Hub`.

### 3.3 Frames / Recents / Window Management

- **Window Frame & Server-Side Caption (`.win`, `style.css:458–494`, `app.js:463–485, 1639–1689`):**
  - `expanded`: `border-radius: 14 px`, `1 px` outline + drop shadow; `.cap` (`36 px` mouse / `44 px` touch) uses `--sc` unfocused / `--sc-high` focused.
    - `.capapp` pill button: `22 px` shaped app icon + title + `expand_more` → opens `capmenu` (`Snap left`, `Snap right`, `Maximise/Restore`, `Move to workspace 1..3`, `Minimise`, `Close Alt F4`).
    - Dragging `.cap`: un-maximizes/unsnaps cleanly around pointer ratio, leans window with pointer velocity (`skew(±6deg, ±2deg) scale(1 - 0.04)`), triggers `.ghost` snap zone overlay near edges (`x < wa.x + 10` left half, `x > wa.x + wa.w - 10` right half, `y < wa.y + 6` maximise).
    - Double-click `.cap` toggles maximize.
    - Caption buttons (`.ib`, `tap = caph - 4`): round state layer (no squircle on hover), squash on press (`scale(.86, .8)`): Minimise (`remove`), Maximise (`crop_square` / `filter_none`; mouse hover `520 ms` or touch hold `450 ms` opens `#snappop` 4-layout snap picker: 2-col 50/50, 2/3+1/3, left-stack+right-half, 2×2 grid), Close (`close`, turns `error-container` on hover, shrinks window via `.windie` squash-then-bead animation).
    - Bottom-right `18×18 px` `.rsz` resize corner (`min 300×220 px`).
  - `medium`: `border-radius: 20 px`; `.cap` hidden (`height: 0`); top `22 px` `.handle` bar (`36×4 px` pill widening to `48 px` on hover) opens `handlemenu` (`Full screen`, `Side by side with <other>`, `Back to frames`, `Close`). Supports 50/50 2-window split (`D.app` + `D.split`, `8 px` gap).
  - `compact`: `0 px` radius (`24 px` while animating), fills `D.w × (D.h - sth - navh)`, launches from and shrinks back to Home icon (`trad`) or Frame card (`hand`).
- **Active Frames (`#frames`, `style.css:381–405, 1102–1105, 1319–1327`, `app.js:824–875`):**
  - Header `.fhd`: `24 px` shaped icon + app name + close button (`frameclose` shrinks frame as bead).
  - Card `.fcard`: `24 px` radius (`28 px` on `trad`), `3 px` primary ring when focused on `medium`/`expanded`.
  - Live app bodies (`frameBody`): Music (art bg, wavy canvas, live time, play/pause), Clock (countdown + linear bar + Pause/Start), Files (live `%` + linear bar, or `tertiary-container` "Needs you" conflict with `Keep both`), Notes (sticky preview), Settings (current section), Calc (current result), Terminal (uptime), Starlane (art + progress), Hub (`<N> new` + top 3 avatars), Calendar (next event), Photos (2×2 thumbnail grid).
  - Packing (`packFrames`): On `medium`, newest card is `wide` (`grid-column: span 2`, `2/1` or `8/3` if `short`), remaining cards are `1/1` (`4/3` if `short`), and trailing cards are widened to close any partial final row across `2/3/4/5` container-query columns (`<520 / 520 / 820 / 1250 px`).
- **Desktop Context Menu (`deskMenu`, `app.js:1413–1434`):**
  - Right-clicking desktop wallpaper/free area opens `#menu`: `New note`, `Hub (H)`, `-`, `Tile windows` (auto grid across visible workspace windows) + `Show the desktop` (or `Bring windows back`), `-`, `Change wallpaper`, `Settings`.

### 3.4 Launcher, Apps Pane, Home & Console

- **Desktop Start (`expanded` `#apps`, `style.css:1026–1099, 1272–1296`, `app.js:1074–1156`):**
  - Popup (`min(640px, 100%-16px) × min(660px, 100%-barh-14px)`, `28 px` radius, no `clip-path` so backdrop-filter works!) OR Full-screen (`data-lfull`, centered `1040 px` content measure).
  - `SearchBar` (`48 px` popup / `52 px` full): Instant grouped search (`Apps`, `Files`, `People and messages`, `Settings`, `Do it now` instant Hub message or Note with `Enter` badge on first row).
  - Default view:
    - Proactive `.sugg` cards (`2×2` popup / `4-col` full): unread message reply, pending invite RSVP, Music play/resume, recent file.
    - `Pinned` 5-col grid (`50 px` icons, `68 px` full-screen; `.runs` `5 px` running indicator dot) + `All apps` toggle (A–Z grouped list with letter headers) OR full-screen category chips (`All`, `Work`, `Media`, `Tools`, `Games`) + `auto-fill(104px)` / `10-col` grid.
    - `Recent` (`2-col` popup / `4-col` full) files/notes.
    - Full-screen `Games` (`4-col` `16:9` covers).
  - Footer (`.sfoot`): Next calendar event button (opens Hub calendar), Settings, Lock, Power menu (`Sleep`, `Restart`, `Shut down`).
- **Medium Apps (`medium` `#apps`):** `28 px` popup (or full pane via `.lmodes` toggle), SearchBar + 3-card `.glance` (Clock, Next event, Now Playing), `Open` running window chips, 4–8 col App grid, 4-col portrait `3:4` Games covers.
- **Compact Traditional Phone (`data-trad` `#home` + `#apps`, `style.css:1312–1364, 1444–1470`, `app.js:768–786, 1157`):**
  - `#home`: `.hglance` (`Day N` + event icon/time + `·` + weather `11°`), flex spacer pushing content low for thumb reach, `4×2` `.hgrid`, `.hdots` (`inbox` icon w/ unread dot + active home dot), 4-icon `.hdock` (no labels; `Hub` carries unread badge), `56 px` `.hsearch` pill (`Search` + primary circular `Mic` button). Icons forced to `54 px` `primary-container` circles.
  - `#apps` (Drawer): Rises `translateY(104% -> 0)`, opaque `--sc-low` sheet (`28 28 0 0` radius), `36×4 px` grab handle, `52 px` SearchBar, `All apps` 4-col A–Z grid.
- **Handheld Console (`data-hand`, `style.css:895–926, 1383–1416, 1479–1506`, `app.js:712–723, 788–822`):**
  - `#handtabs` top capsule inside `42 px` status row (`L1`, `Hub | Home | Library` sliding-blob capsule, `R1`).
  - `#home` (`.con`): PS5-order top horizontal `.crow` (`80×80 px` tiles, selected scales `1.18x` with `3 px` white ring, `.crun` `#7CF29A` green dot if running), full-bleed `.cbg` hero art cross-fading via radial clip-path wipe, `.chero` text wipe (`k` status + `34 px` title + metadata + `A <Action>` / `☰ Options`), bottom-right `.csys` round glass system buttons (Hub w/ badge, Album, Settings, Power).

### 3.5 Lock, AOD, Navigation Chrome & Focus Ring

- **Lock & AOD (`#lock`, `style.css:746–811`, `app.js:1227–1262`):**
  - `lface`: `dateLong()`, vertical two-line `.lclock` (`90–240 px`, `wght: 800`, `wdth: 30%`, `opsz: 144`, `YTFI: 788`, hours in `--primary-fixed-dim`, minutes `#fff`), `.lcounts` (frosted `rgba(0,0,0,.28)` `16 px` blur pills showing unread counts per account icon, never text), `.lmedia` (`240+ px` frosted pill with art, title/artist, white circular pause/play).
  - `aod` (`data-st="aod"`): `.lbg` `brightness(0)`, clock thins to `wght: 150` (hours `70%` primary + `#888`, minutes `#ddd`), `.lcounts` becomes `1 px solid #333` outline-only pills, `.lmedia` hidden, `.fp` (`56×56 px`) dimmed `#666` with no outline/hint text.
  - `pin` (`data-st="pin"`): `.lbg` `blur(22px) brightness(.55) scale(1.06)`, clock `wght: 500`; if `aspect <= 1/1` collapses clock to horizontal `64 px` row and hides `.lcounts`/`.lmedia`; 4 progress dots (shake on error) + 3×4 `.pk` circular glass keys (`72×72 px` `rgba(255,255,255,.12)` `20 px` blur, `52×52 px` if `max-height: 520px`; squircle `26 px` + `scale(.9)` on press) + `Cancel` / `Backspace`.
  - `.lhint`: `.fp` fingerprint mark shown for `touch` and `pad` only, plus input-appropriate hint (`Swipe up to unlock` / `Press A to unlock` / `Type your PIN` / `Click or type to unlock`).
  - **Missing vs `HANDOFF.md`:** No Back gesture half-pill, no Volume HUD bead, no AOD wallpaper depth subject layer.
- **Gesture Home Pill (`.gbar` on `trad`, `style.css:1366–1369`, `app.js:724–737`):** `180 px` hit box, `118×5 px` white pill growing to `140×6 px` while held; follows pointer (`dx * 0.4`, `min(0, dy) * 0.5`, horizontal scale stretch).
- **Pad Hints Bar (`.hints` on `pad`, `style.css:238–241, 918–923`, `app.js:749`):** `A` (context-aware: `Play/Open/Read/Turn on or off/Type/Select`), `B Back`, `Y Hub`, `X Search`, `L1/R1 Move between` (or `Home` on handheld), `☰ Quick menu`.
- **Medium Taskbar (`.taskbar` on `medium`, `style.css:229–237, 842–844`, `app.js:758–764`):** Centered floating glass pill (`height: calc(100% - 12px)`, `22 px` radius), Apps button + divider + pinned & running app icons (`44×44 px` target, `34 px` shaped icon, `6×3 px` running bar expanding to `16×3 px` when focused).
- **Focus Ring (`#ring`, `style.css:812–815, 851`, `app.js:1722–1803`):** Spatial 2D navigator for `keys` and `pad`; `3 px` `--secondary` (`--primary` on handheld) + soft halo, springs smoothly between bounding boxes (`r ± 3 px`) matching target `border-radius + 3 px`, auto-scrolls parent `.scroll`.
- **Snackbar (`#snack`, `style.css:741–744`, `app.js:1341–1346`):** Bottom-centered `var(--inverse-surface)` pill (`min-height: 48 px`, `24 px` radius), bead scale-in from `0.2`, `4200 ms` timeout, optional `Undo` / `Restart` text button.

---

## 4. Visual Tokens & Theming

### 4.1 Dynamic Colour & Seeding (`app.js:56–151`)

- **Seed Extraction:** Canvas sampled at `128×80 px` → `QuantizerCelebi.quantize(px, 128)` → `Score.score(q, { desired: 1, fallbackColorARGB: 0xff4285f4, filter: true })[0]`. Initial Trails fallback seed: `0xff8f7fd8`.
- **M3 `DynamicSchemeVariant` Choices:** `tonalSpot` (`SchemeTonalSpot`, default), `vibrant` (`SchemeVibrant`), `expressive` (`SchemeExpressive`), `content` (`SchemeContent`), `fidelity` (`SchemeFidelity`), `monochrome` (`SchemeMonochrome`).
- **Brightness & Contrast:** Dark-first (`S.mode = 'dark'`); light mode supported; `S.contrast` (`0` standard, `0.5` medium).
- **Roles Exposed:** All 30 standard M3 roles (`primary`..`primaryFixedDim`, `surfaceContainerLowest`..`Highest`), plus derived terminal `--t-bg` (`neutralPalette.tone(6 dark / 98 light)`) & `--t-fg` (`tone(90 dark / 15 light)`), and generative album `--art` gradient from `tertiaryPalette`, `secondaryPalette`, `primaryPalette`.
- **No Per-App Caption Colour:** Captions use `--sc` (unfocused) and `--sc-high` (focused) uniformly.

### 4.2 Clearer Glass Recipe & Readability Floors

Ignore the early `.glass,.lg` block at `style.css:122–127` (which is overridden at `style.css:1180–1188` and component blocks):

| Surface | Tint / Opacity (`background`) | Backdrop Blur & Filter | Readability Floor & Notes |
|---|---|---|---|
| **Base `.glass, .lg`** (`L1180–1188`) | `9%` `var(--primary)` + `0%` white (dark) / `40%` white (light) | `blur(18px) saturate(1.4) contrast(var(--gcon)) brightness(var(--gdim))` + `--lens` | **Dark:** `contrast(0.6) brightness(0.55)`<br>**Light:** `contrast(0.45) brightness(1.45)` + `40%` white. |
| **Desktop Top Bar (`.topbar.lg`)** | `--tintp: 6%` (dark override `--gdim: 0.62`) | `blur(28px)` (L1005) / L1181 filter | Subtle `1 px` top/bottom inner white hairlines; no `::after` conic rim. |
| **Desktop Start (`.appsin.lg`)** (`L1093–1096`) | `9%` `var(--primary)` + `0%`/`40%` white | `blur(16px) saturate(1.4) contrast(var(--gcon)) brightness(var(--gdim))` | Inner dark/light text uses subtle drop shadow (`0 1px 3px rgba(0,0,0,.45)` dark / white light). |
| **Shade (`.shade.glass`)** (`L1109–1110`) | `9%` `var(--primary)` + `0%`/`40%` white | `blur(18px) saturate(1.4)` + floor | Inner inactive tiles/sliders/media use `10%` `onSurface`. |
| **Hub (`.hubin.lg`)** | Desktop sheet/dock/open uses clearer glass; `inwin` switches to opaque `--surface`. | `blur(26–30px)` | Unread/selected/composer inner elements use `8%–11%` `onSurface` or `secondary-container`; `compact` hides `::after` rim & shadow. |
| **Compact Phone Drawer (`.appsin`)** | **Opaque** `var(--sc-low)` (`L1462`) | None | Contradicts `HANDOFF.md` "glass drawer"; handheld drawer uses `8%` primary + `blur(18px) saturate(1.5) brightness(.5)`. |
| **Living Rim Light (`::after`)** | `1.3 px` `conic-gradient` mask border | N/A | `--la` (angle) & `--li` (intensity `0.35–1.0` by pointer distance, `0.55` when idle) updated at ~30 fps by `LG.light()`. |

### 4.3 Typography, Shapes, Radii & Spacing

- **Font:** `RobotoFlex.ttf` (`--sans`), variable axes:
  - Titles/display: `title-l` (`28 px`, `wght: 700`, `wdth: 120%`, `opsz: 40`), `title-m` (`20 px`, `650`, `112%`, `opsz: 28`), Hub heading (`30 px` / `26 px`, `760`, `125%`, `opsz: 48`), Frame hero numerals (`clamp(34px,11cqi,64px)`, `300`, `60%`).
  - Lock clock: `90–240 px`, `wght: 800` (face) / `500` (PIN) / `150` (AOD), `wdth: 30%`, `opsz: 144`, `YTFI: 788`.
  - Numeric alignment: `font-variant-numeric: tabular-nums` on all clocks, timers, badges, `%` readouts, and calendar dates.
- **Icons:** `MaterialSymbolsRounded` (`20 px` base, `18 px` inside topbar/captions/menus, `16 px` inside statusbar; `FILL: 1` for active nav/QS/media/app glyphs).
- **Corner Radii & Shapes:**
  - `14 px` desktop windows; `20 px` medium windows; `28 px` panels/flyouts/sheets/drawers/recents cards; `24 px` cards/widgets/toasts/frames; `20–22 px` list items & sub-tiles; `999 px` / `50%` pills/buttons/beads.
  - Active shape morphing (`clip-path: polygon(...)`, 72 points): `cookie9`, `cookie12`, `clover`, `sunny`, `flower`, `squircle`, `square`, `circle`.
- **Spacing Grid:** `4 px` / `6 px` / `8 px` gaps in bars, QS, and grids; `12–16 px` container padding; `22–28 px` overview/desktop outer padding.

---

## 5. Interaction & Motion Catalog

### 5.1 Calibrated Springs (`app.js:20–34`)

| Token | Stiffness `k` | Damping `ζ` | Role |
|---|---|---|---|
| `--sp` | `560` | `0.84` | Standard layout, pane slides, sheets, window open/snap/workspace transitions, inline reply/calendar accordion (`grid-template-rows`). |
| `--spf` | `1300` | `0.86` | Fast micro-motion: chip/tile corner-radius morphs, slider fill tracking, popups (`.pop`), hover quick-bar (`.hquick`). |
| `--spb` | `400` | `0.60` | Bouncy expressive motion: press squash (`scale(.86,.8)`), `born` / `wv` / `rise` bead waves, `catch` icon bounce, workspace pill stretch, `.cpill.ping`, switch thumb stretch, FAB `30°` spin. |
| `--fx` | `1700` | `1.00` | Critically damped hover fills, backgrounds, text/theme colour transitions. |

### 5.2 Key Motion Choreography

- **No Opacity Fades:** Surfaces appear via `.born` (`scale(.08)` + `999px` radius) or directional slide/clip-path, and vanish via `.dying` / `.windie` (`scale(1.04,.94)` squash then `scale(.04,.05)` + `999px` radius + `brightness(1.6)`).
- **Staggered Wave (`wave()`):** Children measure Euclidean distance from origin (`(fx, fy)`, e.g. Start button `(0,0)`, Shade `(1,0)`, Drawer `(.5,1)`), setting `--wd` delay up to `220–520 ms` and springing from `translateY(22px) scale(.3)`.
- **Circular Colour Reveal (`reveal()`):** Wallpaper, variant, and Dark/Light switches run `document.startViewTransition` expanding a `circle(0 -> r)` from click coordinates over `900 ms` with `--sp-e`.
- **Window & App Transitions:**
  - Compact launch/exit scales from/to the exact Home icon or Frame card rect (`awayRect`), morphing `border-radius` from `50%` to `0`. Upon returning home, icons rise (`rise`) and the closed app's icon plays `catch` (`scale(1.18, .86)`).
  - Desktop minimize/restore shrinks/grows directly to/from its `.apill` rect in `#topbar`.
  - Window drag applies live velocity-coupled `skew` & `scale`; workspace switch slides windows off horizontally (`±(D.w + 40)`).
- **Unlock Wake (`.waking`):** Lock screen slides up on `--spb` while wallpaper, desktop widgets/files, and top bar scale down from `scale(1.18)` + `wave()`.

### 5.3 Gestures & Input Bindings

- **Touch / Pointer Gestures:**
  - Compact home: swipe horizontal (`>22%` width or `v > 0.5`) between Hub (`0`) and Home (`1`); swipe up (`>60 px`) opens Drawer (`2`); swipe down opens Shade; swipe down in Drawer (`scrollTop < 4`) returns Home.
  - Bottom `.gbar`: tap/flick up → Home; hold `>380 ms` (or tap on Home) → Recents; sideways drag `>50 px` in app → cycle `ZORDER` apps.
  - Hub row: horizontal swipe `>30%` right = Archive, left = Snooze.
  - Medium Hub edge: drag `.hubedge` to snap `min / rail / open / wide`; swipe from left screen edge (`<14 px`) when `min` to peek.
  - Window caption: drag to move, drag to left/right/top screen edge (`<10 px` / `<6 px`) to snap/maximise with `.ghost` preview, double-click to maximise, hover/hold Maximise for `#snappop`.
  - Lock screen: tap/click or swipe up `>60 px` to advance `aod -> face -> pin`.
- **Keyboard Shortcuts (`key()`, `app.js:1829–1881`):**
  - Global: `Arrow*` (move spatial focus ring), `Enter` (activate ring), `Esc` / `Backspace` (context-aware `back()`), `Meta`/`OS` (toggle Launcher), `Alt+<letter>` or `★` Speed key + letter (`h: hub, f: files, m: music, n: notes, c: clock, s: settings, k: calendar, t: terminal, p: photos, a: calc`).
  - Expanded: `H` toggles Hub sheet.
  - Medium: `[` / `]` steps Hub mode (`min / rail / open / wide`), `H` peeks Hub if hidden.
  - Hub active: `N`/`J` next, `P`/`K` prev, `T`/`B` top/bottom, `R` open & focus reply, `A` archive, `U` toggle unread, `F` flag, `C` compose, `S` search.
  - Type-anywhere-to-search (compact / launcher open / `keys` mode): `[a-z0-9]` opens Search/Launcher and appends keystroke.
  - Lock screen: `0–9` (or `BBNUM` top-row `q w e r s d f z x c` on `kbd`) enters PIN; `Backspace` deletes; any other key advances to `pin`.
  - Keyboard phone hardware: sliding vertically over `.hwk` keys scrolls the active pane.
- **Gamepad / Handheld (`pad()`, `app.js:1804–1819, 1930–1944`):**
  - D-pad / Left stick = move focus ring (or switch compact pages at edge); `A` = activate / unlock; `B` = `back()`; `Y` = Hub / peek; `X` = Search; `L1`/`R1` (`Q`/`E`) = cycle Hub / Window / Topbar (or compact pages); `Start`/`☰` (`Tab`) = Shade / Quick menu; `Select` (`G`) = Home / Overview; `Home` (`H`) = Home.

### 5.4 Stateful End-to-End Workflows Demonstrated

1. **Toast → Inline Reply → Pill Fold:** `arrive()` creates Hub item + toast → `treply` opens inline `.composer` → `Enter`/Send pushes to thread, marks read, closes toast, folds bead into `.cpill .hz`, updates Hub list & badges (`hubChanged()`).
2. **Invite RSVP Sync:** Accepting/declining a Hub invite (`rsvp`) updates the Hub item, removes tentative stripe or removes event from `EVENTS`, and immediately refreshes `#desk` Calendar widget, `#hub .hcal`, `#calpop`, and the `Calendar` app.
3. **Live File Copy Conflict:** `setInterval` ticks `L.copy.pct` across Files window, Files Active Frame, and Topbar Files `.apill` fill bar; at `100%`, triggers conflict state (`L.copy.need = true`), switches Topbar pill to tertiary `.need` dot, switches Active Frame to tertiary action card, and pushes a Hub update card; resolving (`Keep both` / `Replace`) clears all four surfaces.
4. **Live Theme/Wallpaper Propagation:** Changing wallpaper, `DynamicSchemeVariant`, Dark/Light mode, or Contrast in Settings `Look` (or harness) triggers a circular View Transition reveal and re-tones every shell surface, window, frame, and lock screen live.

---

## 6. Copy & Hygiene Issues (Must Never Enter Real Plugins)

### 6.1 Issues in `design/src.html` & `design/build.py` (Legacy Mockup)

- **Leaked Personal Username / Hostname:** `melissa` (`src.html:829`), `melissa@cachyos` (`src.html:834, 838, 842, 846`), `melissa@phone` (`src.html:1114, 1116, 1118`).
- **Leaked Personal Folders & System Strings:** `~/DenialUI`, `3DPrinting`, `claudephone`, `kicad-projects`, `terra`, `web-business`, `quest2-mainline` (`src.html:827, 830, 834, 838, 1112`), `7.3.3-1-cachyos-bore`, `det-presenter.png`, `convergence-design-spec.md`, `Openworld-linux-x64.tar.gz`.
- **Forbidden Vendor & Font Names:** `"Google's Material colour library"` (`src.html:494`), `"Google Sans Flex"` (`src.html:10, 631`), [`design/build.py:14`](file:///home/melissa/denial-material-you/design/build.py#L14) referencing `GoogleSansFlex_VariableFont_GRAD,ROND,opsz,slnt,wdth,wght.ttf` and invalid `"ROND" 100` CSS axis.

### 6.2 Issues in `design/converge/`

Personal paths/usernames and the forbidden vendor name were scrubbed in `converge/` (`you@denial`, `RobotoFlex.ttf`, `"ROND"` removed), **except** for the following items to exclude from real plugins:

- **Mockup/Demo-Only Copy:**
  - `'This is a mockup, so it stays on'` / `'This is a mockup, so nothing restarts'` ([`app.js:1139`](file:///home/melissa/denial-material-you/design/converge/app.js#L1139))
  - `'Any four digits unlock this demo'` ([`app.js:1243`](file:///home/melissa/denial-material-you/design/converge/app.js#L1243))
  - `'The calls I made'` architectural notes (`CALLS`, `app.js:2132–2147`)
  - Hardcoded version `'0.6.7'` (`app.js:585, 604`), hardcoded battery `'84%'` / `'About 9 h'`, hardcoded weather `'Riverside' / '11°' / 'Light rain'`, hardcoded sample contacts/events/tracks.
- **Internal Comments & Icon Identifier Strings (do not surface in UI copy):**
  - Comments mentioning `"Mac"` (`app.js:678`, `style.css:1212`), `"PS5"` (`style.css:1500`), `"Android"` (`app.js:355`, `style.css:1507`), `"BBNUM"` (`app.js:1821`).
  - Material Symbol glyph names `laptop_mac` (`app.js:160`) and `phone_android` (`app.js:2319`) — internal icon ligature names only, never user-facing text.
  - Fallback seed constant `0xff4285f4` (`app.js:136`) and CDN import of `@material/material-color-utilities` (`app.js:2184`) — real Dart plugins must use `WallpaperAccent` + Flutter `ColorScheme.fromSeed` offline.
- **Dead / Leftover Code in `converge/` to Ignore:**
  - `mode === 'flow'` (`tabcap` 3-tab bottom bar in `style.css:823–839`, `app.js:743–757, 1617–1638`) is unreachable because `renderNav()` routes `compact` to `'gest'` or `'pad'`.
  - `.glance` / `.gw` CSS (`style.css:418–424`) and `.hwids` (`style.css:1333–1347`) on traditional phone home are unused by `renderHome()` (`app.js:773–786`), which only renders `.hglance`.
