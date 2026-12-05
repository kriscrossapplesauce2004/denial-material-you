# Denial Material You — The Master Endgame Roadmap

> **Thesis:** Build the definitive Linux desktop and convergent phone experience on top of **Denial** — uniting Denial's unmistakable optical Liquid Glass, damped spring physics, and spatial windowing discipline with wallpaper-driven Material 3 colour science, a zero-jank Rust companion daemon (`dmy-daemon`), whole-system live application theming, a Raycast-tier Omnibox, real D-Bus Global Menus, hardware DDC/CI brightness, an integrated Glass Capture/OCR suite, and seamless Phone-to-Monitor handoff.
>
> **Soul Check:** **Denial comes first. Zero generic Material 3 slop.** Material 3 supplies tonal colour harmony, variable `RobotoFlex` typography, and tasteful state transitions; **Denial** supplies the physical world — obsidian/charcoal optical glass, refractive bevels, living specular rims, bead birth/death, pouring liquid values, strict geometric alignment, and tactile restraint.

---

## Table of Contents

- [0. Design Constitution, Scope Locks & Anti-Slop Laws](#0-design-constitution-scope-locks--anti-slop-laws)
- [1. Brutally Honest Baseline Audit (Where the Codebase Stands Today)](#1-brutally-honest-baseline-audit-where-the-codebase-stands-today)
- [2. Dual-Track System Architecture (`denial_material_you` + `dmy-daemon` + `dmyctl` + Upstream PRs)](#2-dual-track-system-architecture-denial_material_you--dmy-daemon--dmyctl--upstream-prs)
- [3. Pillar I — Physical Liquid Glass, Impeller Optics & Spring Choreography](#3-pillar-i--physical-liquid-glass-impeller-optics--spring-choreography)
- [4. Pillar II — Whole-System Material You Chameleon Sync](#4-pillar-ii--whole-system-material-you-chameleon-sync)
- [5. Pillar III — Raycast-Tier Liquid Glass Omnibox Launcher](#5-pillar-iii--raycast-tier-liquid-glass-omnibox-launcher)
- [6. Pillar IV — 3-Zone Global-Menu Bar, Clean Notifications/Toasts & Windowing Mastery](#6-pillar-iv--3-zone-global-menu-bar-clean-notificationstoasts--windowing-mastery)
- [7. Pillar V — Converged Quick Settings, Desktop Layer & Glass Capture/OCR Suite](#7-pillar-v--converged-quick-settings-desktop-layer--glass-captureocr-suite)
- [8. Pillar VI — Phone Mode (Denial Soul + Pixel Discipline) & Live Display Handoff](#8-pillar-vi--phone-mode-denial-soul--pixel-discipline--live-display-handoff)
- [9. Upstream Denial Compositor & SDK PR Specifications](#9-upstream-denial-compositor--sdk-pr-specifications)
- [10. Master Phased Execution Plan, Parallel Workstreams & Verification Gates](#10-master-phased-execution-plan-parallel-workstreams--verification-gates)

---

## 0. Design Constitution, Scope Locks & Anti-Slop Laws

Every line of Dart and Rust written from this roadmap obeys these hard rules. Where older mockups or stale docs (`HANDOFF.md`, `design/src.html`, `design/converge.html`, `docs/plugin-design/*`) disagree with this section, **this constitution wins**.

### 0.1 What Makes It Denial (Sacred, Non-Negotiable)

1. **Glass Over Pastel Slabs:** Navigation bars, flyouts, launchers, shades, menus, toasts, HUD beads, and overlays are **optical Liquid Glass** (`ImageFilterConfig.glass` + scheme tint + WCAG readability floor), never flat opaque M3 `surfaceContainer` pastel cards. Modules *inside* a glass sheet are **glass-on-glass** (`onSurface @ 8–13%` with a `1 px` top sheen hairline, zero nested blurs), never muddy brown/grey boxes.
2. **Springs Only (`LIQUID_MOTION.md`):** Every moving quantity is a damped spring stepped with semi-implicit Euler (`<= 1/480 s` sub-steps) or `springTo` preserving velocity on retarget. **Zero duration/easing curves** for shell layout or surface transitions. Reduced motion settles every spring instantaneously.
3. **Born and Gone as a Bead (Real Geometry, Never a Clip):** Surfaces enter as a round bead (`36–44 px`) at their physical anchor/edge and stretch into their target rounded rectangle; on close, contents leave first, then the body shrinks back into the bead. **Never slice a `GlassBox` with `ClipPath`** — animate the actual layout bounds and corner radii so Impeller's edge refraction lens and specular rim hug the live moving edge at every frame.
4. **Values Pour, Fingers Are Direct, Inputs Tug:**
   - Range controls (`LiquidSlider`, OSD beads) pour to new values on `level` (`k=300, ζ=0.8`) with a sloshing `surface` (`k=340, ζ=0.2`) and specular glint.
   - Held touch/mouse drags set the value **directly on sample 1** (zero slop, zero spring lag) and rubber-band past range ends (`28 * (1 - 1 / (1 + |p| / 60))` px), handing velocity back to springs on release.
   - Presses kick `stretch` (`k=520, ζ=0.42`) for tactile squash-and-stretch.
5. **Zero Opacity Fades, Zero Material Ink Ripples:** Never wrap glass surfaces in `Opacity` or `FadeTransition` (which allocate offscreen saveLayers and break backdrop sampling). Text crossing a liquid fill is **painted twice** (ink over track, `onPrimary` clipped to the fill path). `NoSplash.splashFactory` everywhere.
6. **Tactile Restraint:**
   - Bright colour **must mean something** (active state, live level, unread/urgent signal, primary CTA).
   - Every pixel of space must earn its keep.
   - Strict geometric alignment — **zero decorative shape stagger** (app grids use uniform icons or uniform user-chosen themed circles, never alternating `cookie12` / `sunny` / `square` novelty shapes).
   - **Trails** (`trails-h-accent-9-dark.png`) remains the flagship default wallpaper.
   - **Roboto Flex** (`package: 'denial_flutter_sdk'`, family `RobotoFlex`) is the sole UI typeface, using optical size (`opsz`), width (`wdth`), weight (`wght`), and `tabular-nums` for live metrics.

### 0.2 Hard Scope Cuts (Killed Forever — Do Not Build)

| Cut Item | Status | Replacement |
|---|---|---|
| **BlackBerry-style Hub** (`#hub`, unified mail/chat/calls/invites inbox, sender discs in clock pill, Hub page 0, Hub dock, 3-pane Hub window) | **KILLED** | Crisp, fast **Notifications + Calendar** flyout (`ClockPanel`) + inline-actionable **Glass Notification Toasts** that fold into `ClockPill`, plus Denial's left-half **Split Shade** notifications on Phone. |
| **Handheld Console Mode** (`data-hand`, PS5 tile row, L1/R1 shoulder bar, controller hints bar) | **KILLED** | Out of scope. Focus 100% of engineering polish on **Desktop/Laptop**, **Phone**, and **Live External-Display Handoff**. |
| **Keyboard Phone Niche** (`480×480` `kbd` square Passport chrome, Alt-PIN keymap) | **KILLED** | Out of scope. Desktop keyboard navigation and Omnibox shortcuts cover power-keyboard workflows natively. |
| **Standalone "Material You Studio" GUI Window** | **KILLED** | All tuning lives in **inline Quick Settings subpages**, the **`dmyctl` CLI**, and hot-reloaded **`$XDG_CONFIG_HOME/denial/material-you.toml`**. |
| **Monolith Fork of `plugins/denial_desktop`** | **FORBIDDEN** | Dual-track only: stock-compatible `denial_material_you` plugin + `dmy-daemon` companion + surgical, upstreamable Denial SDK & `deniald` PRs. |

### 0.3 Operational & Safety Invariants

- **Never touch the user's live graphical session:** Never run `denial-plugins apply`, never restart `deniald`, never log out, and never open test windows on the live display. Prepare builds, verify headless/offscreen, and hand the exact `apply` command to the user.
- **CPU budget during builds:** Always cap parallel build jobs at `$(($(nproc) - 4))` (leaving 4 logical cores free).
- **Copy & Hygiene:** Plain, human words in UI. Zero internal class/protocol names in user-facing copy. Zero forbidden third-party brand names. Zero personal usernames, hostnames, or home paths in code, tests, assets, or docs.

---

## 1. Brutally Honest Baseline Audit (Where the Codebase Stands Today)

The workspace currently holds **18,195 lines of Dart** across 44 files in `plugin/denial_material_you/lib/`, plus experimental Denial branches (`denial-captions`, `denial-work`, `denial-dev`, and the `focus-follows-mouse` worktree). Before adding features, we must account for what works and fix the architectural shortcuts already present.

### 1.1 What Already Exists and Works on Stock Denial `0.6.10+`

| Subsystem | Current Files (`plugin/denial_material_you/lib/`) | Current State |
|---|---|---|
| **Plugin Root & Actions** | `denial_material_you.dart`, `desktop_watch.dart`, `widgets/dismiss_all.dart` | Provides `ShellSurface` (top bar), `ShellWorkArea`, `ShellLauncher`, 3 `ShellAction`s (`openApps`, `quickSettings`, `notifications`), and `ShellWindowFrame`. `DesktopWatch` auto-closes popups when exclusive layer-shell overlays appear and publishes `$XDG_RUNTIME_DIR/denial-windows.json`. |
| **Colour & M3E Theme** | `color/scheme.dart`, `color/theme.dart`, `preferences*.dart` | `MaterialYouTones` (8 M3 `DynamicScheme` styles, contrast modes, WCAG binary-searched `glassFloor`), `MaterialYouScope`, `RobotoFlex` typography, `m3e_collection` integration. |
| **Accent Cursor** | `cursor/accent_cursor.dart`, `cursor_artwork.dart`, `cursor_render.dart`, `png.dart` | Recolours Bibata Modern (`#000000` body + dark `primary` outline) in ~70 ms pure Dart from cached rsvg masks; animates a 0.66 s hotspot colour pour on palette change. |
| **Top Bar** | `bar/bar.dart`, `app_menu_bar.dart`, `app_pills.dart`, `workspaces.dart`, `media_pill.dart`, `status_pill.dart`, `clock_pill.dart` | 3-zone layout (`36 px` mouse / `44+ px` touch), stretching workspace pill, centered app pills, wavy media pill, tray host, status pill, clock pill. |
| **Panels** | `panels/quick_settings.dart`, `qs_hero.dart`, `qs_tiles.dart`, `qs_details.dart`, `qs_media.dart`, `clock_panel.dart` | `392 px` Quick Settings with split Wi-Fi/BT tiles, vertical `LiquidSlider`s, 3×2 `WaterReveal` grid, media card, pushed detail pages; `ClockPanel` with notifications, Monday-first month grid, DND row. |
| **Launcher** | `launcher/launcher.dart`, `launcher_body.dart`, `launcher_math.dart`, `power_row.dart`, `power_fab_menu.dart` | Popup (`546 px`) and full-screen launcher modes, `SearchBar`, suggestions, pinned/all/recent views, power controls. |
| **Window Captions** | `caption/window_frame.dart`, `window_caption.dart`, `snap_layout_popup.dart`, `snap_layout_math.dart` | Built on stock `ShellWindowFrame`: `36 px` top margin, `8 px` outer resize reach, app menu `MenuAnchor`, round state-layer buttons with `Squash`, 4-layout `SnapLayoutPopup`. |

### 1.2 Concrete Flaws, Regressions & Gaps to Fix

1. **Clipped Glass Bug (`widgets/flyout.dart:299`):** `BarFlyout` wraps `GlassBox` inside `ClipPath(clipper: BeadShape(...))`. While opening or closing, Impeller computes `ImageFilterConfig.glass` refraction and `_SpecularRimPainter` on the **full unclipped rectangle** and `ClipPath` slices the edges off — destroying edge refraction and rim catchlights during the entire spring motion.
2. **Static Dead Rim Light (`widgets/glass.dart:300, 499`):** `_SpecularRimPainter` hardcodes `-3 * math.pi / 4` and `_EngineGlass` uses a static `g.lightAngle`. Neither tracks the pointer nor drifts at `14°/s` when idle as specified in `02-quick-settings-converged.md`.
3. **Opacity Fade Violation in Top Bar (`bar/bar.dart:91`):** Uses `FadeTransition(opacity: fade, ...)` on bar content instead of colour/alpha multiplication or bead/slide choreography.
4. **Decorative M3 Slop in Launcher (`launcher/launcher_body.dart:105`):** `_tileShapes` cycles pinned app tiles through `cookie12`, `square`, `circle`, `cookie9`, `sunny` — directly violating strict alignment and Denial's aesthetic restraint.
5. **Leftover Hub Cruft (`preferences_model.dart:14`, `panels/hub_helpers.dart`, `bar/clock_pill.dart`):** Dead `hubDocked` preference and Hub-era naming/helpers need clean removal.
6. **Synthetic-Only App Menu (`bar/app_menu_bar.dart`):** Left-bar `[App Name ▾]` only shows generic shell window items rather than real D-Bus `com.canonical.dbusmenu` / `org.gtk.Menus` application menus, and does not auto-collapse to a clean `Window` chip when an app exports no menu.
7. **Fake/Inert App Signals (`bar/app_signals.dart`):** `AppPills` supports progress fills and attention dots visually, but nothing bridges real `com.canonical.Unity.LauncherEntry` D-Bus signals or portal job progress into it yet.
8. **Dead Desktop Monitor Brightness (`panels/qs_hero.dart`):** On desktop monitors without `/sys/class/backlight`, the brightness `LiquidSlider` cannot control hardware monitor brightness (needs DDC/CI `/dev/i2c-*`).
9. **Static Startup Caption Height (`caption/window_frame.dart:19`):** `captionHeight = 36` is hardcoded with `touchFirst: false`, ignoring touch-first/44px profiles.
10. **Launcher App-Only Search (`launcher/launcher_body.dart`):** Only filters `.desktop` entries — zero math/unit evaluation, zero clipboard history, zero file search, zero emoji/glyphs, zero window switching or `dmyctl` quick commands.
11. **Zero Whole-System App Sync:** Changing wallpaper updates only the plugin's own Flutter subtrees; Denial's core surfaces, GTK3/4, `libadwaita`, Qt5/6, terminals, editors, and portals stay stuck on static colours.
12. **Zero Desktop Toast Overlay, OSD Beads, Desktop Layer, Capture/OCR Suite, Phone Mode Skin, or External-Display Handoff.**

---

## 2. Dual-Track System Architecture (`denial_material_you` + `dmy-daemon` + `dmyctl` + Upstream PRs)

To deliver desktop-OS depth **without ever dropping a frame in the compositor's Flutter UI thread** and **without breaking `denial-plugins apply` on stock Denial upgrades**, the system splits cleanly across two tracks and four artifacts:

```mermaid
flowchart TB
  subgraph Config["Declarative State & CLI"]
    TOML["$XDG_CONFIG_HOME/denial/material-you.toml<br/>(Hot-reloaded single source of truth)"]
    CLI["dmyctl (Rust CLI)<br/>theme · qs · omnibox · clip · capture · ddc · status"]
  end

  subgraph Daemon["dmy-daemon (Rust User Service · Zero UI Thread Cost)"]
    IPC["Unix Socket Server<br/>$XDG_RUNTIME_DIR/denial-material-you.sock"]
    CHAMELEON["Chameleon Theme Engine<br/>GTK3/4 · libadwaita · Qt5/6 · Portal · Kitty · Foot<br/>Ghostty · Alacritty · Code-OSS · Neovim · Firefox · Vesktop"]
    APPMENU["D-Bus Global Menu & Unity Signals<br/>com.canonical.AppMenu.Registrar · dbusmenu<br/>org.gtk.Menus · Unity.LauncherEntry"]
    CLIP["Wayland Clipboard & Snippet Vault<br/>ext-data-control-v1 · SQLite FTS5 · Image Cache"]
    SEARCH["Instant File Index & Math/Unit Core<br/>inotify/walk · SQLite FTS5 · numbat/rink-core"]
    DDC["Hardware Display & Audio Extras<br/>DDC/CI (/dev/i2c-*) · Per-Output Brightness · Night Light"]
    CAP["Capture, PipeWire Recorder & Local OCR<br/>screencopy · Vulkan/VA-API MP4/WebM · Eyedropper · OCR"]
  end

  subgraph Plugin["plugin/denial_material_you (Stock-Compatible Dart Plugin)"]
    BAR["ShellSurface (desktopControls)<br/>3-Zone Global-Menu Top Bar"]
    DESK["ShellSurface (desktop)<br/>Glass Widgets · Sticky Notes · Wallpaper Menu"]
    ABOVE["ShellSurface (aboveWindows)<br/>Folding Toasts · Liquid Bead OSDs · Capture Loupe<br/>Drag-Snap Ghosts · Circular Theme Reveal"]
    LAUNCH["ShellLauncher + ShellAction (x8)<br/>Raycast-Tier Liquid Glass Omnibox"]
    FRAME["ShellWindowFrame<br/>36/44px Captions · Snap Picker · Mosaic Tiler"]
  end

  subgraph Upstream["Track B: Surgical Upstream Denial PRs (denialwm/denial)"]
    PR_PAL["PR 1: ShellPalette (@ExtensionPoint)<br/>Whole-shell M3 neutral/accent mapping"]
    PR_FFM["PR 2: focus-follows-mouse<br/>deniald + FlatBuffers wire + GPUI Settings"]
    PR_TILE["PR 3: Caption-Aware Tiling & Top Clamp<br/>window_layout.rs + window_management.rs"]
    PR_PREV["PR 4: ShellWindowPreview Texture API<br/>Zero-copy live window thumbnails"]
    PR_PHONE["PR 5: Modular Phone & Display Handoff Hooks<br/>Split Shade · Home/Widgets · Recents · Lock/AOD · Trackpad"]
  end

  CLI <-->|JSON-RPC| IPC
  TOML <-->|inotify + atomic write| IPC
  IPC <-->|Async Stream over Unix Socket| Plugin
  Plugin ==>|@Provides compile-time composition| Upstream
```

### 2.1 Repository Layout (Target Structure)

```text
denial-material-you/
├── ROADMAP.md                          # This master blueprint
├── Cargo.toml                          # Rust workspace for daemon + CLI + shared protocol
├── crates/
│   ├── dmy-proto/                      # Typed serde messages, TOML config schema & validation
│   ├── dmy-color/                      # Pure Rust HCT / Material dynamic scheme + ANSI-16 generator
│   ├── dmy-daemon/                     # Companion user systemd daemon (tokio + zbus + wayland-client + rusqlite)
│   │   └── src/
│   │       ├── config.rs               # Atomic TOML loader, defaults, schema migration & file watcher
│   │       ├── theme/                  # Managed-block adapters (gtk, qt, portal, kitty, foot, ghostty, alacritty, vscode, nvim, firefox, discord, icons)
│   │       ├── appmenu.rs              # com.canonical.AppMenu.Registrar + dbusmenu + org.gtk.Menus parser
│   │       ├── launcher_signals.rs     # com.canonical.Unity.LauncherEntry progress/count/urgent bridge
│   │       ├── clipboard.rs            # ext-data-control-v1 / zwlr-data-control + SQLite FTS5 + image store
│   │       ├── files.rs                # Incremental home file indexer + FTS5 trigram matcher
│   │       ├── calc.rs                 # Deterministic math, unit, base, color & timezone evaluator
│   │       ├── ddc.rs                  # /dev/i2c-* DDC/CI VCP 0x10 monitor brightness worker
│   │       ├── capture.rs              # Wayland screencopy, PipeWire VA-API recorder, pixel picker, OCR
│   │       └── depth.rs                # Lightweight wallpaper foreground/subject alpha matte cache for AOD
│   └── dmyctl/                         # Fast single-binary CLI talking to dmy-daemon (and offline config edits)
├── packaging/
│   └── systemd/dmy-daemon.service      # User systemd unit (`PartOf=graphical-session.target`)
├── plugin/
│   └── denial_material_you/            # Stock-Denial-compatible Flutter shell plugin
│       ├── lib/
│       │   ├── denial_material_you.dart
│       │   └── src/
│       │       ├── ipc/                # Reconnecting zero-allocation Unix socket client + Riverpod streams
│       │       ├── color/              # MaterialYouTones, WCAG glassFloor, ANSI/semantic tokens
│       │       ├── widgets/            # True-geometry GlassBox, GlassLightField, BeadBody, LiquidSlider, WaterReveal
│       │       ├── bar/                # 3-Zone Top Bar, D-Bus Global Menu, Live Preview AppPills, Media, Status, Clock
│       │       ├── panels/             # Converged QuickSettings (+ inline config subpages), ClockPanel (Notifs+Cal)
│       │       ├── overlays/           # ToastOverlay, LiquidOsdBeads, SnapPreviewGhost, ThemeRevealOverlay, CaptureOverlay
│       │       ├── desktop/            # DesktopSurface (optional Glass Widgets, Sticky Notes, Wallpaper Menu)
│       │       ├── omnibox/            # Unified Omnibox router, AppGrid, WindowList, CalcCard, ClipVault, EmojiGrid, FileHits
│       │       ├── caption/            # Adaptive 36/44px Caption, SnapLayoutPopup, MosaicTiler
│       │       ├── cursor/             # Bibata OLED dynamic cursor + hotspot spring pour
│       │       └── mobile/             # Optional Phase 8 providers once Track B Phone hooks land
│       └── test/                       # Pure-Dart + offscreen shader/layout/golden tests
└── upstream-prs/                       # Clean, isolated git patch series / branches against denialwm/denial
```

### 2.2 Declarative Configuration (`$XDG_CONFIG_HOME/denial/material-you.toml`)

One human-readable, comment-preserving (`toml_edit`) config file replaces `denial_material_you.json` (automatically migrating existing keys on first run). Editing the file in Neovim, running `dmyctl`, or tapping an inline Quick Settings subpage updates the exact same file atomically and broadcasts the diff to all listeners in `<5 ms`.

```toml
schema = 1

[palette]
style = "tonal-spot"          # tonal-spot | vibrant | expressive | fidelity | neutral | monochrome | rainbow | fruit-salad
contrast = "standard"         # standard | medium | high
seed_override = ""            # Optional "#RRGGBB" override; empty = live wallpaper seed
themed_icons = false          # Monochrome Material-tinted app icons in Launcher & Phone Home

[glass]
refraction_scale = 1.0        # Multiplier on Impeller bevel refraction (0.0..1.5)
rim_tracking = true           # 30fps pointer-following + 14 deg/s idle drift specular rim
tint_strength = 0.09          # Primary tint ratio above WCAG readability floor
theme_reveal_ripple = true    # Expanding refractive circle when switching dark/light/wallpaper

[bar]
global_menu = true            # Show real D-Bus AppMenu on left; collapses to Window chip if none
hover_window_previews = true  # Live window thumbnail flyout on AppPill hover
show_media_wave = true

[quick_settings]
status_subtitles = false      # Optional 11px status line under 3x2 toggle labels
tinted_media_card = false     # Optional album-art-tinted media player
phone_two_step_pull = true    # Two-step compact -> expanded accordion pull on Phone
ddc_external_monitors = true  # Drive HDMI/DP monitor hardware brightness via DDC/CI

[omnibox]
default_mode = "panel"        # panel | full-screen
pinned_apps = ["org.mozilla.firefox", "kitty", "org.gnome.Nautilus"]
enable_calculator = true
enable_clipboard = true
enable_files = true
enable_emoji = true
clipboard_max_items = 500
clipboard_retention_days = 30

[desktop]
widgets_enabled = false       # Clean desktop by default; opt-in glass widgets
active_widgets = ["glance", "media"]
wallpaper_context_menu = true

[windowing]
drag_edge_snap_ghosts = true
default_tile_layout = "mosaic" # mosaic | master-stack | columns
minimize_to_pill = true

[sync]
enabled = true
targets = [
  "portal", "gtk3", "gtk4", "qt",
  "kitty", "foot", "ghostty", "alacritty",
  "vscode", "neovim", "vesktop"
]

[cursor]
accent_cursor = true
pour_animation = true
```

### 2.3 `dmyctl` Command-Line Interface

Power users and keyboard shortcuts (`shortcuts.json` / Hyprland-ported Opal binds) can drive every feature without touching a mouse:

```text
dmyctl status                              # Print daemon health, active seed, style, connected socket clients
dmyctl theme set --style vibrant           # Switch M3 style (triggers circular reveal + <50ms system-wide sync)
dmyctl theme seed "#D0BCFF" | --wallpaper  # Override or reset wallpaper seed extraction
dmyctl theme sync [--target kitty,gtk4]    # Force re-apply managed theme blocks
dmyctl theme rollback [--all | --target X] # Cleanly strip # BEGIN Denial Material You blocks & restore backups
dmyctl ddc list | set <output> <0..100>    # Inspect or set external monitor DDC/CI brightness
dmyctl clip list | search <q> | wipe       # Query or clear the Wayland clipboard vault
dmyctl capture region | window | output    # Trigger the Glass Capture overlay
dmyctl capture ocr                         # Freeze screen -> drag box -> copy recognized text to clipboard
dmyctl capture pick-color                  # Launch 8x glass pixel magnifier -> copy HEX/OKLCH
dmyctl record toggle [--audio sys+mic]     # Start/stop hardware PipeWire screen recording
dmyctl tile [mosaic|master|columns]        # Auto-tile visible windows on the active workspace
dmyctl config get <key> | set <key> <val>  # Scriptable TOML config reads/writes
```

### 2.4 Zero-Jank IPC Wire Protocol (`dmy-daemon` ↔ `denial_material_you`)

- **Transport:** `$XDG_RUNTIME_DIR/denial-material-you.sock`, newline-delimited UTF-8 JSON frames (`NDJSON`) for human debuggability (`socat - UNIX-CONNECT:...`), with binary blobs (clipboard images, screencopy thumbnails, OCR crops) passed via **`memfd` file descriptors (`SCM_RIGHTS`) or `$XDG_RUNTIME_DIR/dmy-shm/` mmap paths** — zero base64 megabyte strings ever cross JSON!
- **Graceful Degradation:** If `dmy-daemon` is stopped or not yet installed, `plugin/denial_material_you` **still boots and runs 100% cleanly** using local TOML/JSON fallback, stock SDK services, window-only top bar menu, and app-only launcher search. Never crash or block the shell on daemon absence.

---

## 3. Pillar I — Physical Liquid Glass, Impeller Optics & Spring Choreography

This pillar eradicates every visual shortcut in `widgets/glass.dart`, `widgets/flyout.dart`, and `widgets/motion.dart` so every surface feels made of real, weighty optical matter.

### 3.1 True Body-Geometry Bead Growth (`BeadBody` Replacing `ClipPath`)

**Problem today:** `BarFlyout` (`widgets/flyout.dart:299`) lays out `GlassBox` at its final `392 × H` size and clips it with `ClipPath(clipper: BeadShape)`. During growth (`0 < g < 1`), the glass shader's edge bevels and specular rim lie outside the clip and are invisible.

**Target Engineering (`lib/src/widgets/bead_body.dart`):**
1. **Unclipped Outer Shell Geometry:**
   - Start from a `44 × 44 px` circular bead anchored at `(anchorX, anchorY)` (measured from the top/right monitor edges so live resizes never drift).
   - Let `g` be the unbounded `LiquidSprings.growIn` (`k=230, ζ=0.60`) / `growOut` (`k=420, ζ=1.0`) value:
     - `width(g)  = lerp(44, targetW, smoothstep(0.0, 0.38, g))` (reaches full width early like a liquid curtain)
     - `height(g) = lerp(44, targetH, g.clamp(0.0, 1.0)) + overshootStretch(g)` where `overshootStretch(g) = max(0, g - 1.0) * targetH * 0.28`
     - `radius(g) = BorderRadius.lerp(BorderRadius.circular(22), targetCorners, smoothstep(0.15, 0.85, g))`
   - Pass `width(g)`, `height(g)`, and `radius(g)` **directly** to `SizedBox` + `GlassBox(borderRadius: radius(g))`!
   - Because `ImageFilterConfig.glass` receives the live `width(g) × height(g)` bounds and live per-corner `topLeft..bottomLeft` radii, **Impeller bends the wallpaper along the moving bead border in real time** and `_SpecularRimPainter` traces the live perimeter!
2. **Stationary Content Reveal (Zero Content Squashing):**
   - Inside `GlassBox`, wrap the child in an `OverflowBox(alignment: Alignment.topRight, minWidth: targetW, maxWidth: targetW)` clipped only to the inner glass RRect so child text and grids **never reflow or squish horizontally** while `width(g)` expands!
   - Each logical section (`Header`, `Hero`, `Toggles`, `Media`, `Footer`) wraps in `EdgeWaveReveal`: as the leading curtain edge `edgeY = height(g)` passes `[sectionTop, sectionBottom + 6]`, the section springs on `growIn` from `scale: 0.68 -> 1.0` and `dy: -14 -> 0` (hidden completely below `0.02`, zero opacity fade).
   - **Close choreography:** Trigger child `growOut` beads first; `100 ms` later trigger body `growOut` back into the `44 px` anchor bead; unmount portal when `g < 0.01`.

### 3.2 Living 30fps Specular Rim & Impeller Refraction Field (`GlassLightField`)

**Target Engineering (`lib/src/widgets/glass_light_field.dart` + `glass.dart`):**
- Create one shell-wide `GlassLightField` `ChangeNotifier` driven by a passive `Listener(behavior: HitTestBehavior.translucent)` at the surface root + a throttled `30 Hz` (`33 ms`) `Ticker` that **auto-sleeps whenever all glass panels are closed or pointer-tracking is disabled**.
- For each active `GlassBox` with global center `C` and pointer position `P`:
  - **Active pointer (`idle < 2.5 s`):**
    - `angle = atan2(P.dy - C.dy, P.dx - C.dx)`
    - `dist  = (P - C).distance`
    - `intensity = (1.1 - dist / 900.0).clamp(0.35, 1.0)`
  - **Ambient drift (`idle >= 2.5 s` or touch-only with finger lifted):**
    - `angle` advances smoothly at `14° / s` (`0.244 rad/s`), `intensity` springs to `0.55`.
- Feed `(angle, intensity)` into:
  1. `ImageFilterConfig.glass(lightAngle: angle, lightIntensity: g.lightIntensity * intensity)` when engine glass is active.
  2. `_SpecularRimPainter` (`1.3 px` `SweepGradient` rotated by `angle`: bright peak at `0°`, soft falloff, counter-bounce at `180°`, plus `1 px` top inner sheen and `1.5 px` bottom dark bevel).
- **Glass-on-Glass Specular Fills (`GlossyFillDecoration`):**
  - Every lit control inside a glass sheet (active Wi-Fi/BT split tile, lit quick-toggle icon bubble, `ExpressivePlayButton`, selected list pill) paints Denial's tactile gloss: vertical highlight overlay (`white @ 24% -> transparent @ 46% -> black @ 8%`), `1 px` `white @ 50%` top inner arc, and subtle bottom shade — killing flat M3 sticker fills.

### 3.3 Circular Refractive Theme & Wallpaper Reveal (`ThemeRevealOverlay`)

When the user switches Dark ↔ Light mode, picks a new `ColorStyle`, or changes wallpaper:
1. Capture the outgoing scene texture via a lightweight `RepaintBoundary` / screencopy frame before committing the new palette, or paint an expanding refractive ring on `ShellSurfaceLayer.aboveWindows` (`denial_material_you.theme_reveal`) centered at the exact click/tap global coordinate `(cx, cy)`.
2. Spring radius `r` from `0` to `maxCornerDistance(outputRect, (cx, cy))` on `LiquidSprings.slideIn` (`k=520, ζ=0.74`) with a `16 px` chromatic-dispersed glass wavefront leading the new palette across the monitor.

### 3.4 Window Choreography & Liquid Bead OSDs

1. **Minimize-to-Pill & Launch-from-Origin:**
   - Expose each top-bar `_AppPill`'s screen-space `Rect` in a lightweight `AppPillGeometryRegistry` keyed by `(monitorId, normalizedAppId)`.
   - On minimize/restore (via plugin caption, `AppPill` click, or `Window` menu) and upstream `DesktopWindowPlacement` hook, animate window transform scale + translation + corner radius (`14 px -> 999 px` bead) directly into/out of its `AppPill` center on `LiquidSprings.growOut` / `growIn`.
   - During interactive caption drag (when Flutter-driven move or preview overlay is active), apply subtle velocity-coupled spring tilt/scale (`±3.5°` max skew damped on `stretch`).
2. **Desktop Liquid Bead OSDs (`lib/src/overlays/liquid_osd_overlay.dart`):**
   - Mounted on `ShellSurfaceLayer.aboveWindows`, zero input theft (`HitTestBehavior.translucent` except direct drag on the pill itself):
     - **Volume & Mic OSD**, **Display Brightness OSD** (laptop backlight + DDC/CI external monitor!), **Keyboard Backlight OSD**, and **Caps/Num Lock Pill**.
   - Follows `LIQUID_MOTION.md` to the letter:
     - Enters from top-center (just below the `36 px` top bar) or screen edge as a round bead on `slideIn` (`k=520, ζ=0.74`) -> stretches on `growIn` (`k=230, ζ=0.60`) into a `220 × 44 px` glass capsule.
     - Rapid volume/brightness key steps retarget `level` (`k=300, ζ=0.80`) keeping velocity, kick `stretch` (`240 px/s` normal, `520 px/s` at `0%` or `100%`), slosh `surface` (`k=340, ζ=0.20`), and swing speaker/sun rays in at `0.01 / 0.34 / 0.67`.
     - Percentage and glyph are **painted twice** (`onSurface` on track, `onPrimary` clipped to the sloshing liquid path). Auto-retracts into its bead `1.5 s` after last input.
3. **OLED Bibata Cursor Endgame (`lib/src/cursor/`):**
   - Expand `assets/cursors/bibata_modern/` coverage from the base pointer/resize/watch set to the full Xcursor/Wayland cursor spec (`text`/`xterm`, `grab`/`grabbing`, `dnd-move`/`dnd-copy`/`dnd-none`, `col-resize`/`row-resize`, `nesw-resize`/`nwse-resize`, `zoom-in`/`zoom-out`, `context-menu`, `help`, `cell`), multi-size (`24, 32, 48, 64` px) for crisp fractional HiDPI, keeping `<90 ms` pure-Dart recolouring and the `0.66 s` hotspot pour.

---

## 4. Pillar II — Whole-System Material You Chameleon Sync

On Linux, shell themes almost always stop at the top bar — leaving GTK4 apps, Qt apps, terminals, editors, and browsers mismatched. `dmy-daemon` turns the entire desktop session into a single cohesive organism that shifts colour in **under 50 ms** on wallpaper, style, or dark/light change, while staying **100% non-destructive and reversible**.

### 4.1 Colour Science & Harmonized Terminal Palette (`crates/dmy-color`)

Given `(seed_argb, style, dark, contrast)`:
1. Compute the exact 30 Material 3 dynamic colour roles matching `package:material_color_utilities` `0.13.0` byte-for-byte so Rust (`dmy-daemon`) and Dart (`plugin/denial_material_you`) produce **identical HEX values**.
2. Compute **Denial Obsidian Surface Overrides** for apps:
   - Keep app backgrounds grounded in deep warm obsidian/charcoal (`neutralPalette.tone(6)` dark / `tone(98)` light) rather than washed-out purple/pastel M3 surfaces — preserving Denial's dark-room contrast while tinting accents, selections, borders, and active indicators with `primary`, `secondaryContainer`, and `tertiary`.
3. Compute a **Harmonized 16-Colour ANSI Terminal Palette**:
   - Start from perceptual HCT base hues for ANSI Red (`25°`), Green (`142°`), Yellow (`88°`), Blue (`258°`), Magenta (`318°`), Cyan (`206°`).
   - Apply `Blend.harmonize(ansiHue, seedArgb)` (`18%` max hue shift toward the wallpaper seed) and lock HCT tone (`tone 74` normal / `tone 84` bright in dark mode; `tone 38` normal / `tone 28` bright in light mode) so terminal syntax highlighting, `git diff`, and TUI apps **never lose legibility** on any wallpaper!

### 4.2 Atomic Managed-Block Engine & Instant Rollback (`crates/dmy-daemon/src/theme/`)

Following Denial's own `application_theming.rs` discipline:
- **Never clobber user config files.** Every file-based adapter injects or replaces a fenced block:
  ```ini
  # BEGIN Denial Material You: v1-<sha256_16>
  # Managed by dmy-daemon — run `dmyctl theme rollback` to remove cleanly.
  ...
  # END Denial Material You
  ```
- **Idempotent Skip:** If `v1-<sha256_16>` already matches on disk, skip the write completely (zero unnecessary `inotify` churn).
- **Atomic Write:** Write to `.dmy-tmp-<pid>` in the same directory, preserve mode and symlink target, `fsync`, and `rename()`.
- **Backup & Rollback Ledger (`$XDG_STATE_HOME/denial-material-you/theme-ledger.json`):** First touch snapshots any pre-existing unmanaged value so `dmyctl theme rollback` restores the user's exact pre-Material-You setup.

### 4.3 Live Target Adapters (Zero App Restarts)

| Target | Files / IPC Written | Live Hot-Reload Mechanism |
|---|---|---|
| **1. Denial Core (`ShellPalette`)** | Track B `ShellPalette` contract + `$XDG_CONFIG_HOME/denial/settings.json` accent sync | Immediate Riverpod rebuild across `ReferenceDesktop`, Lock screen, Overview, Switcher, and Polkit prompt. |
| **2. XDG Desktop Portal** | D-Bus `org.freedesktop.impl.portal.Settings` (`org.freedesktop.appearance.color-scheme` + `accent-color` `(r,g,b)` tuple) | Emits `SettingChanged` D-Bus signal -> Electron, Chromium, GTK4.16+, and Flatpak apps re-tint immediately. |
| **3. GTK 4 & `libadwaita`** | `$XDG_CONFIG_HOME/gtk-4.0/gtk.css` (`@define-color accent_bg_color`, `accent_color`, `window_bg_color`, `view_bg_color`, `headerbar_bg_color`, `card_bg_color`, `popover_bg_color`) | Toggles `org.gnome.desktop.interface` `gtk-theme` / `color-scheme` transaction on D-Bus `dconf` so running GTK4/`libadwaita` windows reload CSS in place. |
| **4. GTK 3** | `$XDG_CONFIG_HOME/gtk-3.0/gtk.css` (`adw-gtk3` named `@define-color` overrides) + XSettings | Broadcasts update via `xsettingsd` / GSettings so Thunar, GIMP, Inkscape, and GTK3 apps refresh live. |
| **5. Qt 5 / Qt 6 & KDE Apps** | `$XDG_CONFIG_HOME/kdeglobals` (`[Colors:Window]`, `[Colors:View]`, `[Colors:Button]`, `[Colors:Selection]`) + `$XDG_CONFIG_HOME/qt6ct/colors/DenialMaterialYou.conf` | Emits `org.kde.KGlobalSettings.notifyChange(0, 0)` over D-Bus -> Dolphin, Okular, OBS, and Qt6 apps repaint live without restarting. |
| **6. Kitty** | `$XDG_CONFIG_HOME/kitty/kitty.conf` (`include denial-material-you.conf` + Denial glass `background_opacity`) | Sends `SIGUSR1` to all `kitty` PIDs owned by `$UID` -> instant zero-flicker palette pour across open tabs. |
| **7. Foot** | `$XDG_CONFIG_HOME/foot/denial-material-you.ini` + writes `OSC 10 / 11 / 12 / 4;<idx>` escape sequences | Writes non-blocking `OSC` palette sequences to active `/dev/pts/*` owned by `foot` processes -> instant live terminal recolouring! |
| **8. Ghostty & Alacritty** | `$XDG_CONFIG_HOME/ghostty/themes/denial-material-you` & `$XDG_CONFIG_HOME/alacritty/denial-material-you.toml` | Both Alacritty (`live_config_reload = true`) and Ghostty watch included theme files via `inotify` and update open windows automatically. |
| **9. Code-OSS / VS Code** | `$XDG_CONFIG_HOME/Code - OSS/User/settings.json` & `Code/User/settings.json` (`workbench.colorCustomizations` + `editor.tokenColorCustomizations` JSON key surgical patch) | VS Code watches `settings.json` and smoothly transitions the activity bar, editor gutter, status bar, and tabs in `<30 ms`. |
| **10. Neovim** | `$XDG_DATA_HOME/denial-material-you/nvim/palette.lua` | Scans `$XDG_RUNTIME_DIR/nvim.*.0` msgpack-RPC sockets and invokes `lua pcall(require('denial_my').reload)` on every live Neovim instance. |
| **11. Firefox / Zen & Vesktop** | `$XDG_DATA_HOME/denial-material-you/browser-theme.json` (native messaging / `userChrome.css` variables) + `$XDG_CONFIG_HOME/vesktop/settings/quickCss.css` | Vesktop watches `quickCss.css` live; Firefox/Zen updates via lightweight native-messaging bridge or CSS custom properties. |
| **12. Monochrome / Accent Icons** | Generates `$XDG_DATA_HOME/icons/denial-material-you/` SVG symbolic stylesheet override (Papirus/Adwaita folder & symbolic accent fill) | Optional (`palette.themed_icons`); updates folder icons and launcher monochrome badges to `primary` / `secondaryContainer`. |

---

## 5. Pillar III — Raycast-Tier Liquid Glass Omnibox Launcher

The launcher (`lib/src/omnibox/`, replacing `lib/src/launcher/`) becomes the fastest, cleanest command surface on Wayland — built on Denial's liquid glass with zero decorative shape-slop.

### 5.1 Anti-Slop Visual & Host Overhaul

1. **Purge Decorative Tile Shapes:** Delete `_tileShapes` (`cookie12`, `sunny`, `cookie9`, `square`) from `launcher_body.dart`. App tiles sit on a razor-strict `5-column` (popup) / `8–10-column` (full-screen) grid with crisp native icons (or uniform monochrome M3 round badges when `palette.themed_icons = true`). Running apps show a subtle `6 × 3 px` `primary` indicator bar beneath the icon (`14 × 3 px` if focused on the current workspace).
2. **Fix Double-Glass & Placement Jitter (`launcher.dart`):**
   - Stock Denial's launcher host draws its own container frame unless configured cleanly. Coordinate `overlays.launcher` placement with true `BeadBody` internal reveal, `560 × 640 px` popup dimensions (`topLeft`, `8 px` from left, `barThickness + 8 px` from top), and smooth spring morph into centered `1040 px` full-screen mode **without unmounting `TextEditingController` or losing query state**.
3. **Zero-Latency Keyboard Ergonomics:**
   - `Up`/`Down` / `Ctrl+N`/`Ctrl+P` / `Tab` navigate results with a liquid spring selection pill (`GlassSurfaceCard` sliding behind the active row on `slideIn` `k=520, ζ=0.74`).
   - `Enter` executes primary action; `Ctrl+Enter` opens secondary action menu (`Launch on discrete GPU`, `Move here`, `Pin to Launcher`, `Open desktop file`, `Copy path`, `Quit app`); `Ctrl+1..9` fires the Nth result instantly.

### 5.2 Unified Sub-Millisecond Omnibox Router (`lib/src/omnibox/omnibox_router.dart`)

Typing into the `SearchBar` queries both in-memory Dart providers (apps, open windows, shell actions, settings) and `dmy-daemon` over the warm Unix socket (`<2 ms` round-trip). Prefixless queries rank smartly across providers; explicit prefixes isolate one mode:

| Mode & Trigger | Backing Engine | Capabilities & Inline UI |
|---|---|---|
| **Default (Prefixless)** | Blended scorer (`fzy`-style contiguous bonus + frecency decay `halfLife = 7d`) | Ranks **Top Answer Card** (math/unit/conversion if query parses!) -> **Open Windows** -> **Applications** -> **Quick Commands** -> **Recent Files**. |
| **Calculator, Units, Hex, Color & Time (`=` or auto-detected)** | `dmy-daemon` `calc.rs` (`rink` / deterministic expression engine) | Live answer card directly below `SearchBar`: `480 * 1.19`, `145 usd to eur` (cached daily ECB feed, offline-safe), `256 MiB in MB`, `0xff8f7fd8` (renders colour swatch + RGB + OKLCH + nearest M3 token!), `17:00 pst in tokyo`, `unix 1796428800`. `Enter` copies result and closes into a bead. |
| **Windows & Workspaces (`w ` or `Tab`)** | `userAppWindowsProvider` + `$XDG_RUNTIME_DIR/denial-windows.json` | Fuzzy match by window title, `appId`, or workspace (`ws:2`). Shows app icon, title, workspace badge; `Enter` focuses & switches workspace; `Ctrl+W` closes window inline; `Ctrl+S` snaps left/right. |
| **Clipboard & Snippet Vault (`cb ` or `Super+V` action)** | `dmy-daemon` `clipboard.rs` (`ext-data-control-v1` + SQLite FTS5 + `$XDG_DATA_HOME/denial-material-you/clips/`) | Split two-column view inside the Omnibox: left list of copied text, code, URLs, colors, and images; right pane shows **live syntax/text preview or image thumbnail + pixel dimensions + OCR'd text inside screenshots!** Automatically ignores `x-kde-passwordManagerHint` / `1Password` / `Bitwarden` / `KeePassXC` secrets. Supports **Pin snippet**, **Paste directly** (re-seeds Wayland selection + optional `virtual-keyboard` `Ctrl+V`), **Delete**, and **Wipe history**. |
| **File & Folder Search (`f ` or `/`, `~`)** | `dmy-daemon` `files.rs` (incremental home walker + `inotify` + SQLite FTS5, respecting `.gitignore` & hidden rules) | Sub-5ms search across `~`: shows file-type icon, breadcrumb path, modified time, size. `Enter` opens via XDG default; `Ctrl+R` reveals in file manager; `Ctrl+C` copies file URI; **supports dragging a file row straight out of the Omnibox into a browser or chat window!** |
| **Emoji, Symbols & NerdFont (`:` or `Super+.` action)** | Bundled compressed Unicode 16 + NerdFont + LaTeX math table (`\alpha`, `->`, `:sparkles:`) | High-density `8-column` grid with skin-tone memory and recent bar; `Enter` copies/inserts glyph. |
| **System, Audio, BT & `dmyctl` Actions (`>`)** | `ShellAction` catalog + `ShellServices` + `dmy-daemon` | `Lock`, `Sleep`, `Reboot`, `Shut down`, `Toggle Dark Theme`, `Style: Vibrant`, `Switch Audio -> Headphones`, `Connect AirPods`, `Tile Workspace: Mosaic`, `Capture Region`, `OCR Screen`, `Reload Config`. |

### 5.3 Dedicated `ShellAction`s Registered with Denial (`denial_material_you.dart`)

Expand `@Provides(ShellAction)` from 3 to **8 first-class shortcut targets** (discoverable in Denial Settings -> Shortcuts and bindable in `shortcuts.json`):
1. `denial_material_you.openApps` — Toggle Omnibox Launcher
2. `denial_material_you.clipboard` — Open Omnibox directly in **Clipboard Vault** (`Super+V`)
3. `denial_material_you.emoji` — Open Omnibox directly in **Emoji & Symbol Picker** (`Super+Period`)
4. `denial_material_you.windowSwitcher` — Open Omnibox directly in **Window Switcher**
5. `denial_material_you.quickSettings` — Toggle Quick Settings flyout (`Super+X`)
6. `denial_material_you.notifications` — Toggle Notifications & Calendar flyout (`Super+N`)
7. `denial_material_you.captureRegion` — Launch Glass Region Capture / OCR (`Print` / `Super+Shift+S`)
8. `denial_material_you.tileWorkspace` — Mosaic Auto-Tile active workspace (`Super+T`)

---

## 6. Pillar IV — 3-Zone Global-Menu Bar, Clean Notifications/Toasts & Windowing Mastery

### 6.1 3-Zone Top Bar (`lib/src/bar/`) — Every Element Real

Height: `36 px` with mouse/trackpad, `44 px` on touch-first profiles (`barThickness`). Full-bleed `GlassBox(tier: GlassTier.bar, bottomHairlineOnly: true)` with **zero `FadeTransition`** (bar visibility transitions via vertical `slideIn`/`growOut` translation or per-paint alpha multiplication so backdrop blur never breaks).

```text
┌──────────────────────────────────────────────────────────────────────────────────────────────┐
│ [∷] [Firefox ▾] File Edit View History   │  [🦊 Docs — …] [>_] [📁 42%]  │  [••━] [♫ ~ ▶] [🛜🔊🔋] [Fri 5 Dec 00:15 •2] │
│ ─── Left Zone (Apps + Real Global Menu) ─┴─ Center Zone (Live AppPills) ─┴── Right Zone (WS · Media · Tray · QS · Clock) ┘
```

1. **Left Zone — `Apps` Button + Real D-Bus Global Menu (`bar/global_menu_bar.dart`):**
   - `dmy-daemon` (`appmenu.rs`) claims `com.canonical.AppMenu.Registrar` on the session bus and speaks both `com.canonical.dbusmenu` (Qt5/6, Electron, VS Code, LibreOffice, Chromium) and `org.gtk.Menus` / `org.gtk.Actions` (GTK3/4).
   - Correlates the focused `DenialWindow` (`pid` / `appId` / X11 window ID) to its registered D-Bus menu tree:
     - **When the focused app exports a menu:** Displays `[App Icon + App Name ▾]` (window/app lifecycle actions: `New Window`, `Snap…`, `Move to Workspace…`, `Hide`, `Quit`) followed by top-level menu triggers (`File`, `Edit`, `View`, …) clipped gracefully with an overflow `»` button if center pills need width. Moving the pointer horizontally across open top-level menus scrubs instantaneously between glass `MenuAnchor` popups (`0 ms` re-open delay) and supports `Alt` mnemonic underlining!
     - **When the focused app exports NO menu (e.g. Kitty, native Wayland games) or `bar.global_menu = false`:** Smoothly collapses on `LiquidSprings.layout` to `[App Icon + Name ▾] [Window ▾]` — zero fake placeholder menus!
     - **When no window is focused on that monitor:** Collapses cleanly to just `[∷ Apps]` + optional subtle `Desktop ▾` chip (`Tile Windows`, `Capture`, `Appearance`).
2. **Center Zone — Live `AppPills` with Window Hover Thumbnails & Real Unity Signals (`bar/app_pills.dart`):**
   - Truly centered via `_BarThreeZoneDelegate` (never colliding with Left or Right zones).
   - **Real Progress & Attention Signals:** `dmy-daemon` (`launcher_signals.rs`) listens for `com.canonical.Unity.LauncherEntry.Update` D-Bus signals (emitted natively by Firefox, Chromium, Nautilus, Dolphin, Thunar, Telegram, Slack, Discord, Archive Manager!). Maps `progress-visible` + `progress` (`0.0..1.0`) directly to the pill's pouring `primary @ 26%` background bar, `count-visible` + `count` to a crisp pill badge, and `urgent` (plus Wayland `xdg_activation_v1` attention requests) to the `tertiary` indicator dot!
   - **Live Window Hover Preview (`bar/app_pill_preview.dart`):** Hovering an `AppPill` for `380 ms` sprouts a compact glass preview card (`BeadBody` from the pill's bottom center) showing live window thumbnail(s) (via Track B `ShellWindowPreview` texture or `dmy-daemon` screencopy fallback for multi-window groups), window title, `Close (×)` hover button, and click-to-focus / hover-to-peek!
   - **Interactions:** Click unfocused/minimized -> focus/restore; click focused single window -> minimize into pill; click multi-window group -> cycle or pick from preview row; middle-click -> close; scroll wheel over pill -> cycle that app's windows.
3. **Right Zone — `WorkspaceDots` · `MediaPill` · `Tray` · `StatusPill` · `ClockPill`:**
   - **`WorkspaceDots`:** Empty (`35%`), occupied (`65%`), active stretches to `28 px` `primary` capsule on `stretch` spring. Click active dot -> toggle Denial Overview; click other dot -> switch workspace; scroll wheel -> step workspaces; **drag an `AppPill` onto a workspace dot -> move that window to that workspace!**
   - **`MediaPill`:** Rounded album-art squircle, scrolling/ellipsized track title, `72 × 14 px` live `WavyProgress` (`3.2 px` amplitude while playing, settles flat on `stretch` spring when paused, **scrubbable** via horizontal drag!), `24 px` morphing play/pause button, scroll wheel adjusts media volume or skips tracks.
   - **`Tray`:** Compact horizontal host with optional symbolic monochrome recolouring and collapsible `‹` drawer when `> 4` tray icons exist so tray spam never crowds the bar.
   - **`StatusPill`:** Network strength, volume state, battery `%` / charging bolt; supports **both tap and direct downward finger pull-out** (`02-quick-settings-converged.md`) to pull Quick Settings out like a curtain.
   - **`ClockPill`:** Tabular `EEE d MMM  HH:mm` + subtle unread notification count badge (`• N` in `primary` pill when `unread > 0`, hidden when `0` — **zero Hub sender avatars**). Plays a tactile spring `Squash` ping whenever a desktop toast folds into it!

### 6.2 Clean Notifications, Calendar & Folding Glass Toasts (Hub Purged)

1. **Purge All Hub Remnants:** Remove `hubDocked` from `preferences_model.dart`, delete Hub-specific helpers, and keep notification copy crisp and standard.
2. **Desktop Folding Glass Toasts (`lib/src/overlays/toast_overlay.dart` on `ShellSurfaceLayer.aboveWindows`):**
   - Renders up to `3` stacked `372 px` `GlassBox` notification toasts at `(right: 8, top: barThickness + 8)`, suppressed automatically when `doNotDisturb` is on, session is locked, a fullscreen exclusive game/video is active, or `ClockPanel` is already open.
   - Supports **app icon**, **title + timestamp**, **2–3 line body**, **notification image attachment**, **freedesktop action buttons**, and **inline text reply** (`inline-reply` action capability)!
   - **Bead Fold Into `ClockPill`:**
     - Swiping right dismisses/clears the notification; clicking `×` or auto-timeout (`6.5 s`, paused on pointer hover or active reply input) **folds** the toast into history without losing it:
     - Animates the toast's real geometry (`BeadBody`) along the exact vector `(dx, dy)` to `ClockPill`'s center, shrinking to a `16 px` round bead on `growOut`, collapsing its stack slot height on `LiquidSprings.layout`, and firing `ClockPill.ping()` on impact!
3. **`ClockPanel` (`lib/src/panels/clock_panel.dart`):**
   - Left/Top: Large variable `RobotoFlex` Day + Date header, `Do Not Disturb` pill toggle, `Clear all` button.
   - **Grouped Notification Stack:** Joined outer/inner corner radii (`24 px` outer / `8 px` inner), expandable per-app stacks (`+N more` springs open inline), swipe-to-dismiss, inline action buttons & inline reply field.
   - **6-Week Monday-First Calendar & Local Agenda:** Month navigation (`‹` / `Today` / `›`), today highlight pill, plus optional zero-config agenda dots read by `dmy-daemon` from `$XDG_DATA_HOME/calendars/**/*.ics` / `~/.local/share/evolution/calendar/` (pure local `.ics` parser — zero cloud account bloat!).

### 6.3 Server-Side Captions & Advanced Windowing (`lib/src/caption/` + Overlays)

1. **Touch-Adaptive `MaterialYouWindowFrame` (`caption/window_frame.dart`):**
   - Dynamically select `36 px` (mouse) or `44 px` (touch profile / `touchDensity == true`) margins.
   - Left `[App Icon + Window Title ▾]` pill (`MenuAnchor` with `Snap Left`, `Snap Right`, `Snap Picker…`, `Maximise/Restore`, `Always on Top` when supported, `Move to Workspace 1..N`, `Minimise`, `Close`).
   - Right circular state-layer buttons (`Minimise`, `Maximise` with `520 ms` hover / `450 ms` touch hold opening the 4-layout `SnapLayoutPopup`, `Close` with `errorContainer` hover fill and `Squash` press spring).
   - Double-click toggles maximize; middle-click on caption optionally lowers or closes (configurable); scroll wheel on caption optionally shades/switches tabs.
2. **Interactive Drag-to-Edge Glass Snap Ghosts (`overlays/snap_preview_overlay.dart`):**
   - While dragging a window near screen edges/corners (`left <= 12 px` -> Left 50%; `right >= W - 12 px` -> Right 50%; `top <= bar + 8 px` -> Maximize; corners -> 25% Quadrants; `top-center` hover -> drop-down 4-layout `SnapBar`!), sprout a translucent **Liquid Glass preview rectangle** (`BeadBody` growing from the cursor to the target snap rect on `slideIn`)! Releasing snaps the window into that exact zone.
3. **1-Click & Shortcut Workspace Mosaic Auto-Tiling (`caption/mosaic_tiler.dart`):**
   - Invocable from `Super+T` (`denial_material_you.tileWorkspace`), `Window ▾ -> Tile All Windows`, wallpaper context menu, or `dmyctl tile`:
   - Supports **Smart Mosaic** (1 window = padded fill; 2 = 50/50; 3 = Master left 55% + 2 stacked right 45%; 4 = 2×2 grid; 5+ = spiral/grid with `8 px` inner gaps and `8 px` outer breathing room), **Master-Stack**, and **Equal Columns** — animating every visible window smoothly into place!

---

## 7. Pillar V — Converged Quick Settings, Desktop Layer & Glass Capture/OCR Suite

### 7.1 Converged Quick Settings (`02-quick-settings-converged.md` Completed 100%)

`lib/src/panels/quick_settings.dart` becomes the **single converged control & configuration hub** across Desktop and Phone (zero separate Studio GUI window!):

1. **Exact Geometry & Pull-Out Physics:**
   - **Desktop:** `392 px` wide flyout (`top: barThickness + 8, right: 8`), `28 px` corners, `BeadBody` anchored at `StatusPill` center, opens on click, `Super+X`, or **direct downward drag from `StatusPill`** (`pullLength = 300 px`, zero slop, rubber-band `28 * (1 - 1/(1 + p/60))` past full, settles on `growIn`/`growOut` at `±2.2 /s` flick threshold).
   - **Phone (Right Half of Split Shade):** Full-width top sheet (`0 0 32 32` corners), `BeadBody` anchored at status-bar icon cluster, `pullLength = 420 px`, plus continuous **Two-Step Accordion Pull** (`E = 0..1` on `slideIn`: `E=0` shows Clock/Date header + `90%`-height Wi-Fi/BT & Sliders + Media + `More`; dragging down drives `E -> 1` revealing the 3×2 toggle rows from scale `0.86 -> 1.0` with **zero element overlap and zero `<0.86` squashing**!).
2. **Real Hardware Per-Monitor Brightness (`ddc.rs` + `qs_hero.dart`):**
   - Laptop internal panel (`eDP-*` / `DSI-*`): uses Denial's `displayBrightness` backlight service.
   - Desktop external monitor (`DP-*` / `HDMI-*`): `dmy-daemon` probes `/dev/i2c-*` EDID + VCP feature `0x10` (Luminance), coalescing slider drags at `12 Hz` on a background worker thread so the vertical `LiquidSlider` stays **butter-smooth at 120/144 Hz** while physically dimming your external DisplayPort/HDMI monitor! If a display supports neither backlight nor DDC/CI, falls back cleanly to software gamma dim or hides the brightness column without empty dead bars.
3. **Press-Origin `WaterFillSurface` & Double-Painted `LiquidSlider`s:**
   - Tapping Wi-Fi, Bluetooth, or any 3×2 toggle floods `primary` fill as an expanding circle **originating from the exact tap `(x, y)` coordinate** (`WaterFillSurface.pressOrigin`) on `level` (`k=300, ζ=0.80`), draining back to the tap coordinate when turned off, with text/icons **painted twice** (`onSurface` outside, `onPrimary` clipped inside) and bubble corner morphing (`19 -> 12 px` toggles, `20 -> 14 px` hero tiles).
4. **Rich Inline Quick Settings Subpages (Replacing Any Separate Settings Studio):**
   - Every subpage blooms from its chevron center (`growIn` circle over frosted inner layer, staggered bead row cascade `60 ms + 0.55 ms/px`, `Backspace`/`Esc` returns):
     - **`Wi-Fi`:** Saved & scanned networks, signal bars, lock badge, inline password prompt, quick disconnect/forget.
     - **`Bluetooth`:** Paired & discovered devices, battery `%` badges, 1-tap connect/disconnect.
     - **`Sound & Per-App Mixer`:** Output & input device selector + **live per-application PipeWire stream volume sliders** (`Firefox`, `Spotify`, `Game` each on mini `LiquidSlider`s!).
     - **`Appearance, Glass & System Sync`:**
       - 8 Material `ColorStyle` swatches (live preview on click with circular reveal!), `Contrast` (`Standard / Medium / High`), Dark/Light toggle, optional custom HEX seed input.
       - Glass tuning sliders (`Tint`, `Refraction`, `Living Rim Light` toggle).
       - **System Chameleon Sync** master switch + quick checklist (`GTK`, `Qt`, `Terminals`, `Editors`, `Portal`, `Themed Icons`, `Accent Cursor`).
     - **`Night Light / Eye Comfort`:** Warm colour temperature slider (`2700K – 6500K`) + Sunset-to-Sunrise schedule.

### 7.2 Optional Denial-Glass Desktop Layer (`lib/src/desktop/desktop_surface.dart`)

Mounted on stock Denial's **`ShellSurfaceLayer.desktop`** (sits behind all windows, zero interference with window focus):
1. **Wallpaper Right-Click Context Menu (`desktop.wallpaper_context_menu = true`):**
   - Secondary-clicking empty wallpaper opens a crisp glass `MenuAnchor` at cursor: `Tile Windows` (`Mosaic` / `Master-Stack` / `Columns`), `Show Desktop`, `Capture Region`, `OCR Region`, `New Sticky Note`, `Next Wallpaper`, `Appearance…`, `Display Settings`.
2. **Opt-In Snap-Grid Glass Widgets (`desktop.widgets_enabled`, off by default for pure clean Trails):**
   - Strict `24 px` grid-snapped, translucent `GlassBox` cards (`--ctint: 9%`, living rim light):
     - **At-a-Glance:** Variable `RobotoFlex` date, next `.ics` agenda item, local weather summary.
     - **Now Playing:** Album art + live `WavyProgress` + transport controls.
     - **System Pulse:** Minimalist CPU / GPU / RAM / NVMe pouring liquid bars (sampled every `2 s` by `dmy-daemon` from `/proc` & `/sys/class/drm`, zero shell polling!).
     - **Glass Sticky Notes:** Markdown-lite scratchpad persisted in `$XDG_DATA_HOME/denial-material-you/notes/`.
3. **Procedural Palette Wallpapers Alongside Sacred Trails:**
   - Keep **Trails** as the sacred default; ship the 5 high-bit-depth ribbon wallpapers (`Ember`, `Tide`, `Bloom`, `Moss`, `Slate`) plus an optional slow-drifting `1 fps` idle / static GPU ribbon generator that exports real PNGs into Denial's wallpaper directory.

### 7.3 Built-In Glass Capture, PipeWire Recorder, Eyedropper & Offline OCR Suite

Mounted on `ShellSurfaceLayer.aboveWindows` (`lib/src/overlays/capture_overlay.dart`) backed by `dmy-daemon` (`capture.rs`) — making external screenshot scripts unnecessary while staying 100% polite to external tools like `rishot`:

1. **Zero-Latency Frozen-Frame Capture Overlay (`dmyctl capture region` / `Super+Shift+S`):**
   - `dmy-daemon` grabs every output frame instantaneously via Wayland screencopy into shared `memfd` memory **before** the overlay opens, so transient menus, tooltips, and animations are frozen in place at full native pixel resolution!
   - Dragging draws a sharp cut-out through a subtly dimmed glass veil, accompanied by an **8× pixel-grid glass magnifier loupe** showing live `(X, Y)` coordinates and `(W × H)` dimensions on `tabular-nums`.
   - Clicking a window snaps the selection to that exact window's geometry (from `denial-windows.json`) with rounded `14 px` alpha corners and optional clean drop shadow!
   - **Floating Glass Action Pill** below selection:
     - **Copy to Clipboard** (`Enter`), **Save to `~/Pictures/Screenshots/`** (`Ctrl+S`), **Pin as Floating Reference Card**, **Extract Text (OCR)** (`T`), and **Inline Markup** (Arrow, Rounded Rect, Highlighter, Pixelate/Blur sensitive text).
2. **Instant Offline Region OCR (`dmyctl capture ocr`):**
   - Runs `leptess` / `ocrs` (pure-Rust lightweight ONNX text detection + recognition models cached in `$XDG_DATA_HOME/denial-material-you/ocr/`, `<18 MB` total, zero cloud!) on the selected crop in `<120 ms`.
   - Highlights detected text lines right inside the glass selection box so you can copy all or drag-select specific lines straight into the Wayland clipboard with a liquid bead confirmation toast!
3. **8× Glass Eyedropper Color Picker (`dmyctl capture pick-color`):**
   - Circular refractive loupe following the cursor at pixel accuracy; `Click` copies `HEX` (`Shift+Click` copies `OKLCH(...)`, `Ctrl+Click` copies `rgb(...)`) and records the swatch in the Clipboard Vault.
4. **Hardware-Accelerated PipeWire Screen & Region Recorder (`dmyctl record toggle`):**
   - Uses XDG Desktop Portal / PipeWire + Vulkan/VA-API (`ffmpeg`/`gstreamer` hardware pipeline in `dmy-daemon`) to record `60/120 fps` MP4/WebM of a region, window, or monitor with optional **System Audio + Microphone** mix.
   - While recording, a compact **Live Recording Pill** sprouts in the Top Bar (`tertiary`/`error` pulsing dot + elapsed `MM:SS` + live audio level wave + 1-click Stop, opening the saved clip or copying file URI for instant drag-and-drop into chat!).

---

## 8. Pillar VI — Phone Mode (Denial Soul + Pixel Discipline) & Live Display Handoff

Phone mode in Denial (`plugins/denial_desktop/lib/src/features/mobile/`, `widgets/`, `launcher/`) already nails physical Wayland mobile windowing, gestures, and liquid motion. Rather than forking 69k lines of `denial_desktop` or burying Denial's ergonomics under generic Android slop, we introduce **surgical upstream skinning contracts** (Section 9.5) and supply a cohesive **Denial Glass + Pixel Material You** mobile experience with **real multi-screen convergence**.

### 8.1 Denial's Signature Split Shade + Converged Liquid Control Centre

We explicitly **keep Denial's Split Shade ergonomics** (`widgets/shade/quick_settings_panel.dart`):
- **Left Half of Status Bar (`0..50%` width):** Pulls down the **Glass Notifications Sheet**:
  - Status-bar clock grows continuously into the large variable `RobotoFlex` header (`52 px`, `wght: 300`, `wdth: 60%`, `tabular-nums`) carrying `EEE d MMM` underneath.
  - Grouped glass notification stacks (`24 px` outer / `8 px` inner joined corners), swipe-to-dismiss, 1-tap actions, inline reply composer, `Do Not Disturb` badge, and bottom `Clear all` pill.
- **Right Half of Status Bar (`50..100%` width):** Pulls down the **Converged Liquid Glass Control Centre** (`02-quick-settings-converged.md` §Layout — Phone):
  - Exact same module order and muscle memory as Desktop (`Wi-Fi` & `Bluetooth` split tiles on left, tall vertical pouring `Brightness` & `Volume` `LiquidSlider`s on right, `3×2` press-origin `WaterReveal` toggles, `QsMediaCard`, bottom grip handle).
  - Supports **Two-Step Accordion Pull** (`quick_settings.phone_two_step_pull = true`): single swipe from status bar opens compact `E = 0` and seamlessly continues driving `E -> 1` into expanded mode with zero element collisions.
- **Horizontal Swipe & Landscape:** Swiping horizontally anywhere on the open shade springs smoothly between Notifications and Controls; in landscape (`width >= 680 px`), renders **both sheets side-by-side** (`Notifications` left, `Quick Settings` right).

### 8.2 Fused Denial + Pixel Home, Glass Drawer & `ShellHomeWidget`s

1. **Thumb-Friendly Multi-Page Home (`mobile/phone_home.dart`):**
   - **Top-Left At-a-Glance:** Crisp Day + Date, next `.ics` calendar event (`in 25 min`), and weather summary — clean typography directly over wallpaper with subtle legibility shadow, zero boxed bloat.
   - **Thumb-Low Multi-Page Grid & Glass Folders:** User-arranged pages, spring-opening glass folders (`BeadBody` expanding from folder icon rect, never full-screen blur replacement), and **live App Widgets (`ShellHomeWidget`)** snapped cleanly onto grid spans (`2×1`, `2×2`, `4×2`).
   - **Icon Treatment Toggle (`palette.themed_icons`):**
     - `false` (default Denial fidelity): renders each app's native icon silhouette cleanly aligned on the grid.
     - `true` (Pixel Material You mode): renders uniform `54 px` circular `secondaryContainer` / dark-glass medallions with `primary` monochrome vector glyphs (resolved from symbolic `.svg` icons + automatic luminance/alpha silhouette extraction for apps lacking a monochrome icon!).
   - **Bottom Chrome:** Page indicator dots (active dot stretches into a pill on `stretch` spring, matching the desktop top bar!), persistent `4–5` icon dock, and a `52 px` **Liquid Glass Search Pill** at the bottom that opens the **Unified Omnibox** (apps, contacts/windows, math/units, clipboard, files, quick toggles) with instant on-screen keyboard focus.
   - **Long-Press Page Editor & Double-Tap Lock:** Long-pressing wallpaper enters the tactile page-card editor (reorder pages, add/remove widgets, jump to Appearance/Wallpapers); double-tapping empty home space locks the phone immediately.
2. **Rising Liquid Glass App Drawer:**
   - Swiping up on Home lifts a **real `GlassBox` (`28 28 0 0` top corners, refractive top bevel, living rim light)** — fixing `converge.html`'s opaque `--sc-low` regression!
   - Contains top `SearchBar`, pinned/suggested top row, and fast A–Z thumb-scrubber rails with haptic tick per letter.

### 8.3 Denial 0.63× Recents Deck, Liquid Gestures, Depth AOD & Lock Screen

1. **Recents Deck (`app_deck_layer.dart` Chrome):**
   - Preserves Denial's exact spatial model: horizontal coasting cards at `0.63` scale, `16 px` spacing, **no "Clear all" button** (`HANDOFF.md` rule!).
   - Above each card: `48 px` icon + app title + **1-tap `Move to Monitor` glass button** (visible whenever an external display is connected!).
   - Tap card -> spring expand into full screen; swipe up -> fling off and close; tap beside cards -> return Home; return-to-home plays icon `catch` squash (`scale(1.16, 0.86)`) on the app's home icon!
2. **Navigation & Edge Chrome:**
   - **Bottom Liquid Gesture Handle (`bottom_gesture_handle.dart`):** Direct-tracked pill (`118 × 5 px -> 140 × 6 px` on hold), pull-up & hold arms Recents, flick up goes Home, horizontal drag scrubs directly between adjacent apps on an arc.
   - **Edge Back Half-Pill (`back_gesture_layer.dart`):** Grows organically out of the left/right bezel as a dark-glass bead with a `primary` chevron that ticks haptically at commit threshold.
   - **Edge Volume & Brightness Bead (`mobile_volume_hud.dart`):** Denial's canonical `LIQUID_MOTION.md` edge bead tinted with `primary`.
3. **Variable-Font Depth AOD & Glass PIN Lock (`mobile/phone_lock.dart`):**
   - **Lock Face:** Large two-line stacked `RobotoFlex` clock (`wght: 800`, `wdth: 32%`, `opsz: 144`, hours in `primaryFixedDim`, minutes in crisp white), subtle **Wallpaper Subject Depth Layer** (`dmy-daemon` `depth.rs` computes a cached foreground alpha matte whenever a photo wallpaper is set so the wallpaper's foreground subject subtly overlaps the lower edge of the clock digits!), compact frosted notification-icon count pills (privacy-safe: icons + counts only until unlocked), frosted media pill, and `fingerprint_mark`.
   - **Always-On Display (AOD) Transition:** Zero face swap! Background dims smoothly while the **exact same `RobotoFlex` clock interpolates `wght: 800 -> 150`** (`LiquidSprings.layout`), subject depth silhouette dims to a soft ember rim, notification pills become `1 px` hairlines, and `fingerprint_mark` rests ready.
   - **Glass PIN Pad:** `3 × 4` circular `72 px` `GlassBox` keys that morph into `24 px` squircles with `Squash` on press; progress beads shake horizontally on wrong PIN.

### 8.4 Live External-Display Convergence & Glass Haptic Trackpad

When a Denial phone connects to an external USB-C / DisplayPort / HDMI monitor (`DisplayOutput` hotplug where internal panel is mobile/input-capable and external output is desktop-sized):

1. **Instant Desktop Session on External Monitor:**
   - The external monitor immediately boots the full **Desktop Material You** shell (`MaterialYouBar`, `MaterialYouWindowFrame`, `DesktopSurface`, `Omnibox`, full mouse/keyboard support) — zero manual mode-switch reboot!
2. **Phone Handshake & Directional Window Throw:**
   - On hotplug, the phone slides up a crisp **Display Connected** glass sheet (`<Monitor Name> · <W×H>@<Hz> · Left/Right`), plus a floating **`Move <Active App> to Display`** glass pill above the gesture bar whenever an app is open on the phone.
   - Tapping `Move to Display` (or tapping the monitor button above any card in Recents, or flinging a card toward the external display's physical edge) **throws the live Wayland window (`moveWindowToOutput` / workspace handoff)** off the phone screen with a `4°` velocity lean while the external monitor catches and expands it into a captioned desktop window!
3. **Glass Haptic Trackpad Mode on Phone (`mobile/convergence_trackpad.dart`):**
   - Tapping `Use Phone as Trackpad` blooms a full-screen obsidian **Glass Trackpad Surface** (`inputOnly` / virtual pointer bridge):
     - **1-finger glide:** Velocity-accelerated sub-pixel cursor movement (`acc = 2.0 + min(3.2, v * 0.12)`) with a subtle glowing radial touch halo under the thumb and living rim light around the phone bezel.
     - **1-finger tap / 2-finger tap:** Left click / Right click; double-tap-and-drag for window moves & text selection.
     - **2-finger drag:** Inertial pixel-precise vertical & horizontal scrolling.
     - **3-finger swipe:** Left/Right switches desktop workspaces; Up opens Desktop Overview; Down shows Desktop (`haptic` click on each threshold!).
     - **Top Edge Bar:** `Open Omnibox on Monitor` (auto-opens phone keyboard to type directly into the desktop Omnibox!), `Show Desktop`, `Pull App Back to Phone`, and `Exit Trackpad`.

---

## 9. Upstream Denial Compositor & SDK PR Specifications

Every upstream change in **Track B** is designed as a **small, self-contained, test-backed PR** against `denialwm/denial` (`dev` branch) that preserves Denial's defaults 100% when no plugin overrides them.

### 9.1 PR 1 — `ShellPalette`: Whole-Shell Dynamic Colour Extension Point

- **Why:** Today `plugins/denial_desktop/lib/src/core/denial_shell.dart` hardcodes `ShellColorScheme.dark` / `.light` neutrals, so plugins cannot tint Denial's native Overview, Window Switcher, Lock screen, or Polkit dialogs.
- **SDK Contract (`packages/denial_flutter_sdk/lib/palette.dart`):**
  ```dart
  @ExtensionPoint(cardinality: ContributionCardinality.zeroOrOne)
  abstract interface class ShellPalette {
    ShellPaletteColors resolve({
      required Color seed,
      required Brightness brightness,
      required ShellColorScheme base,
    });
  }
  ```
- **Core Wiring:**
  - Expose `resolvedGeneratedColorScheme` cleanly on `ShellThemeData` (`copyWith`, `==`, `hashCode`).
  - Add `package:denial_flutter_sdk/palette.dart#ShellPalette` (`min: 0, max: 1`) to `plugins/denial_desktop/pubspec.yaml`.
  - When absent, `ReferenceDesktop` behaves byte-for-byte identically to stock Denial.
- **Plugin Side:** Keep `denial_material_you` compatible with stock Denial until PR 1 ships in an installed release, or split the tiny `@Provides(ShellPalette)` bridge into an optional companion package (`denial_material_you_palette`) so the main plugin **never** fails `denial-plugins apply` on older stock kits!

### 9.2 PR 2 — `focus-follows-mouse` End-to-End Completion

- **Base:** Complete the existing `focus-follows-mouse` work (`window_management.rs` `focus_window_under_pointer` + `flutter_route.rs` `route_pointer_motion`, 748 passing `deniald` tests).
- **Remaining Pieces to Finish for Upstream Merge:**
  1. Add `focus_follows_mouse: bool = false;` to `MouseConfiguration` in `protocol/denial.fbs` and run `tools/generate-denial-wire`.
  2. Wire Dart `MouseSettings` model + wire decoder/encoder in `packages/denial_flutter_sdk` and `dart_shell`.
  3. Add localized **Focus follows mouse** toggle row to the Mouse page in `denial-apps` (`en` + `zh-CN`), preserving no-raise semantics and guards for active pointer grabs, open shell popups, exclusive layer-shell surfaces, and locked sessions.

### 9.3 PR 3 — Dynamic `ShellWindowFrame` Margins, Tiling Insets & Top Placement Clamp

- **Fixes three real compositor/SDK paper cuts discovered in `CAPTIONS.md` & `window_frame.dart`:**
  1. **Touch-Adaptive Frame Margins:** Allow `ShellWindowFrame.marginsFor(ShellWindowFrameEnvironment)` (with default forwarding to `.margins`) so `36 px` mouse vs `44 px` touch-profile captions update dynamically when switching profiles or touch density without restarting `deniald`.
  2. **Initial Window Top Clamp (`window_management.rs`):** Account for server-side top frame margins when placing newly mapped floating windows so a new window's `36 px` caption is never placed above `workArea.top` under the top bar.
  3. **Managed/Tiled Layout Frame Inset (`window_layout.rs`):** Generalize `SHELL_FRAME_BORDER` (`1 px` uniform) to per-edge `FrameMargins { top, right, bottom, left }` so native tiled/scrolling layouts optionally keep captions cleanly without overlapping neighbor tiles.

### 9.4 PR 4 — `ShellWindowPreview`: Zero-Copy Window Surface Thumbnails

- **Why:** `ReferenceDesktop`'s Overview already renders live Wayland client textures via `WindowPlane`, but plugins (`ShellSurface` / `AppPills`) cannot mount a read-only scaled window texture for taskbar hover previews.
- **SDK Addition (`packages/denial_flutter_sdk/lib/window_frames.dart` or `surfaces.dart`):**
  - Expose `ShellWindowServices.buildWindowPreview(BuildContext, int windowId, {BoxFit fit})` backed by the existing engine texture ID — zero GPU-to-CPU readback, zero screencopy overhead, `120 fps` live video/animation inside `AppPill` hover cards!

### 9.5 PR 5 — Modular Phone & Convergence Extension Points (Zero `denial_desktop` Fork)

Add optional `@ExtensionPoint(cardinality: ContributionCardinality.zeroOrOne)` hooks in `packages/denial_flutter_sdk/lib/mobile.dart` consumed by `plugins/denial_desktop` (falling back to stock Denial widgets when unset):
1. **`ShellMobileShade`** — customizes the left (Notifications) and right (Quick Settings) split-shade bodies while keeping Denial's status-bar pull gesture & velocity physics.
2. **`ShellMobileHome` & `ShellHomeWidget`** (`zeroOrMore` for widgets) — lets plugins supply the fused Pixel+Denial Home grid, liquid glass app drawer, and live home-screen widgets.
3. **`ShellRecentsCardChrome`** — skins the header/chrome above each `0.63×` `app_deck_layer` card (48px icon, title, 1-tap Monitor throw button).
4. **`ShellLockFace`** — skins the Lock & AOD clock/depth/PIN presentation while **Denial's secure session lock state machine, PAM/polkit/fingerprint verification (`denial-user-verify-v1`), and input barriers remain 100% owned by Denial core** (never weaken or bypass lock security!).
5. **Virtual Trackpad Injection API on `ShellServices`** — guarded capability allowing the phone's `inputOnly` / companion screen to drive relative pointer motion, button clicks, smooth scroll axes, and 3-finger workspace gestures on an attached external desktop `DisplayOutput`.

---

## 10. Master Phased Execution Plan, Parallel Workstreams & Verification Gates

Each phase ends in a **shippable, verifiable milestone** where `plugin/denial_material_you` remains 100% buildable and ready for the user to run `denial-plugins apply` whenever they choose.

```mermaid
flowchart LR
  P0["Phase 0<br/>Anti-Slop & Hub Purge"] --> P1["Phase 1<br/>True Bead Glass & Living Rim"]
  P0 --> P2["Phase 2<br/>dmy-daemon + dmyctl + TOML"]
  P1 --> P4["Phase 4<br/>3-Zone Global Menu Bar,<br/>Toasts, OSDs & Converged QS"]
  P2 --> P3["Phase 3<br/>Whole-System Chameleon Sync"]
  P2 --> P4
  P2 --> P5["Phase 5<br/>Raycast-Tier Omnibox"]
  P4 --> P6["Phase 6<br/>Desktop Layer, Mosaic Tiler<br/>& Glass Capture/OCR Suite"]
  P5 --> P6
  P1 --> P7["Phase 7<br/>Upstream Denial PRs 1–4"]
  P6 --> P8["Phase 8<br/>Upstream PR 5 + Phone Mode<br/>& Live Display Handoff"]
  P7 --> P8
```

### Phase 0 — Hygiene, Anti-Slop Cleanup & Complete Hub Purge
**Goal:** Strip every piece of M3 decorative slop, opacity violations, and dead Hub code so the existing 18.2k-LOC plugin starts from a rock-solid Denial-authentic baseline.
- [ ] Purge `_tileShapes` (`cookie12`, `sunny`, `cookie9`, `square`) from `plugin/denial_material_you/lib/src/launcher/launcher_body.dart`; align app grids strictly with running-indicator bars.
- [ ] Remove `hubDocked` from `preferences_model.dart` and delete/rename Hub remnants in `panels/hub_helpers.dart` and `bar/clock_pill.dart`.
- [ ] Replace `FadeTransition` in `bar/bar.dart` with zero-saveLayer slide/paint transitions so top-bar backdrop blur never drops out.
- [ ] Scrub any remaining loose ends in `design/` (`build.py` / `build2.py`) if touched: zero personal paths, zero vendor names.
- **Gate:** `dart format --set-exit-if-changed lib test && dart analyze lib test` + all existing pure-Dart tests green.

### Phase 1 — Physical Liquid Glass, `BeadBody` & Living Rim Engine
**Goal:** Make every shell surface look and move like real optical glass (`02-quick-settings-converged.md` + `LIQUID_MOTION.md`).
- [ ] Build `BeadBody` & `EdgeWaveReveal` (`lib/src/widgets/bead_body.dart`) — replace `ClipPath(clipper: BeadShape)` in `flyout.dart`, `launcher.dart`, and menus so `ImageFilterConfig.glass` refracts along the live growing/shrinking edge without squishing child layout.
- [ ] Build `GlassLightField` (`lib/src/widgets/glass_light_field.dart`) — 30fps pointer-tracking + `14°/s` idle drift feeding both `ImageFilterConfig.glass(lightAngle:)` and `_SpecularRimPainter`, auto-sleeping when idle/hidden.
- [ ] Add `GlossyFillDecoration` to lit Quick Settings tiles, bubbles, and `ExpressivePlayButton`.
- [ ] Build `WaterFillSurface.pressOrigin` so toggles flood radially from the exact tap/click `(x, y)` coordinate and paint text/icons twice.
- [ ] Build `ThemeRevealOverlay` (`ShellSurfaceLayer.aboveWindows`) for circular refractive palette/dark-mode transitions.
- [ ] Expand OLED Bibata cursor assets (`assets/cursors/bibata_modern/`) to cover all standard Wayland/Xcursor shapes (`xterm`, `grab`, `grabbing`, `dnd-*`, diagonal/split resizes, `zoom-*`) across HiDPI sizes.
- **Gate:** Zero per-frame heap/GPU layer allocations verified via offscreen benchmark; pure-Dart math tests for `BeadBody` trajectories, `GlassLightField` angles, and cursor rendering.

### Phase 2 — `dmy-daemon` Core, `dmyctl` CLI & Hot-Reloaded `material-you.toml`
**Goal:** Stand up the Rust workspace (`crates/dmy-proto`, `dmy-color`, `dmy-daemon`, `dmyctl`) and the non-blocking Dart IPC client.
- [ ] Initialize Cargo workspace at repo root (`edition = "2024"` / pinned toolchain); implement `material-you.toml` schema, comment-preserving `toml_edit` writer, `inotify` watcher, and automatic one-time migration from `denial_material_you.json`.
- [ ] Implement `dmy-color` matching `material_color_utilities` `0.13.0` (all 8 `ColorStyle`s, 3 contrast levels, Denial obsidian app surfaces, harmonized 16-ANSI terminal palette) verified against Dart `scheme_test.dart` golden vectors!
- [ ] Implement Unix socket server (`$XDG_RUNTIME_DIR/denial-material-you.sock`, NDJSON + `memfd` attachments), `dmyctl` subcommands (`status`, `config`, `theme`), and `packaging/systemd/dmy-daemon.service`.
- [ ] Implement `lib/src/ipc/daemon_client.dart` in the plugin with automatic exponential-backoff reconnect and 100% graceful offline fallback when `dmy-daemon` isn't running.
- **Gate:** `cargo test --workspace -j $(($(nproc) - 4))`, `cargo clippy -- -D warnings`, cross-language Rust ↔ Dart colour parity test (0-bit delta across 100 random seeds), socket reconnect stress test.

### Phase 3 — Whole-System Material You Chameleon Sync
**Goal:** Sub-50ms live recolouring across every toolkit, terminal, editor, and portal on the machine with atomic `# BEGIN Denial Material You` rollback safety.
- [ ] Build the idempotent managed-block writer & `theme-ledger.json` rollback engine in `crates/dmy-daemon/src/theme/`.
- [ ] Ship live hot-reloading adapters for:
  - [ ] XDG Desktop Portal (`accent-color` + `color-scheme`)
  - [ ] GTK 4 / `libadwaita` & GTK 3 (`gtk.css` + GSettings/dconf live reload)
  - [ ] Qt 5 / Qt 6 / KDE (`kdeglobals` + `qt6ct` + `KGlobalSettings` D-Bus signal)
  - [ ] Terminals: `Kitty` (`SIGUSR1`), `Foot` (`OSC` PTY broadcast + ini), `Ghostty`, `Alacritty`
  - [ ] Editors & Apps: `Code-OSS` / `VS Code`, `Neovim` (msgpack-RPC live broadcast), `Firefox` / `Zen`, `Vesktop`
  - [ ] Optional monochrome/symbolic icon accent stylesheet (`palette.themed_icons`).
- **Gate:** Temp-dir integration tests verifying byte-exact round-trip apply -> idempotent skip -> `dmyctl theme rollback` restoration across symlinks, read-only edge cases, and malformed user configs; end-to-end sync benchmark `< 50 ms`.

### Phase 4 — 3-Zone Global-Menu Bar, Folding Toasts, Liquid OSDs & Converged Quick Settings
**Goal:** Bring every desktop shell chrome surface to unassailable daily-driver polish.
- [ ] **`dmy-daemon` D-Bus Bridges:** Implement `appmenu.rs` (`com.canonical.AppMenu.Registrar` + `dbusmenu` + `org.gtk.Menus`) and `launcher_signals.rs` (`com.canonical.Unity.LauncherEntry` progress/count/urgent) + `ddc.rs` (`/dev/i2c-*` VCP `0x10` external monitor brightness).
- [ ] **3-Zone Top Bar Upgrade:** Wire real Global Menu in `bar/global_menu_bar.dart` (pointer-hover scrub + `Alt` mnemonics + spring collapse when app exports no menu); wire live Unity progress/urgent signals + hover window preview cards into `AppPills`; add scrubbable `MediaPill` wave & drag-pill-to-workspace-dot!
- [ ] **Clean Notifications & Folding Glass Toasts:** Build `ToastOverlay` (`ShellSurfaceLayer.aboveWindows`, max 3 stacked glass toasts, inline `inline-reply`, vector bead-fold into `ClockPill` + spring `ping`); add local `.ics` calendar agenda dots to `ClockPanel`.
- [ ] **Liquid Bead OSDs:** Build `LiquidOsdOverlay` (`Volume`, `Mic`, `Brightness` incl. DDC/CI, `Keyboard Backlight`, `Caps Lock`) following `LIQUID_MOTION.md` (double-painted ink, slosh + glint, auto-retract).
- [ ] **Converged Quick Settings Completion:** Add direct finger pull-out with rubber-band from `StatusPill`, hardware DDC/CI brightness binding, PipeWire per-app audio mixer subpage, Appearance/Glass/Chameleon-Sync inline subpage, and Night Light subpage.
- **Gate:** Pure-Dart & offscreen layout tests confirming zero overlapping rects across all subpages, D-Bus mock bus tests for `dbusmenu` & `Unity.LauncherEntry`, DDC/CI coalescing rate tests.

### Phase 5 — Raycast-Tier Liquid Glass Omnibox Launcher
**Goal:** Turn `Super` into an instantaneous universal command, clipboard, file, math, and emoji workstation.
- [ ] **`dmy-daemon` Backends:** Build `clipboard.rs` (`ext-data-control-v1`, SQLite FTS5, password-manager exclusion, image + OCR indexing), `files.rs` (`inotify` + FTS5 home file search), and `calc.rs` (math, units, hex/bitwise, colour conversions, timezones).
- [ ] **Unified `Omnibox` UI (`lib/src/omnibox/`):** Blended fzy+frecency router, live Top Answer math/unit/colour card, 2-pane Clipboard Vault (`Super+V`), drag-out File Search (`f `), Emoji/NerdFont grid (`Super+.`), Window Switcher (`w `), and `>` System/Daemon commands.
- [ ] Register all 8 `ShellAction`s in `denial_material_you.dart` & `pubspec.yaml` (`count: 8`).
- **Gate:** Query latency `< 2 ms` p99 across 100k indexed file paths and 500 clipboard items; password-manager secret exclusion unit tests; smooth popup ↔ full-screen morph test preserving query & selection.

### Phase 6 — Desktop Layer, Windowing Mastery & Glass Capture/OCR Suite
**Goal:** Complete the desktop power-user environment on stock Denial `0.6.10+`.
- [ ] **Desktop Surface (`ShellSurfaceLayer.desktop`):** Wallpaper right-click glass context menu + opt-in grid-snapped Glass Widgets (`At-a-Glance`, `Now Playing`, `System Pulse`, `Sticky Notes`) + procedural ribbon wallpaper pack alongside **Trails**.
- [ ] **Advanced Windowing:** Interactive drag-to-edge/corner Liquid Glass snap preview ghosts (`SnapPreviewOverlay`), 1-click/shortcut `MosaicTiler` (`Mosaic`, `Master-Stack`, `Columns`), and minimize-to-`AppPill` bead geometry registry.
- [ ] **Glass Capture, PipeWire Recorder & Offline OCR (`capture.rs` + `CaptureOverlay`):** Frozen-frame screencopy, 8× pixel loupe, window-snap cut-out, inline arrow/blur/highlight markup, `ocrs` offline region OCR (`< 120 ms`), 8× Eyedropper (`HEX`/`OKLCH`), and hardware PipeWire VA-API recorder with live top-bar recording pill.
- **Gate:** Verify `DesktopWatch` releases keyboard capture cleanly when external tools (`rishot`) map exclusive layer surfaces; OCR accuracy & latency benchmark; zero memory leak across 50 consecutive captures.

### Phase 7 — Track B: Surgical Upstream Denial PRs 1–4 (Desktop Core Polish)
**Goal:** Land clean, upstream-worthy PRs in `denialwm/denial` unlocking deep native integration without ever maintaining a fork.
- [ ] **PR 1 (`ShellPalette`):** Whole-shell M3 dynamic palette contract + optional `denial_material_you_palette` bridge package.
- [ ] **PR 2 (`focus-follows-mouse`):** Complete FlatBuffers wire field, Dart settings model, and GPUI Mouse page toggle + l10n (`en`, `zh-CN`).
- [ ] **PR 3 (Dynamic `ShellWindowFrame` & Tiling Insets):** Touch-adaptive `marginsFor`, top-of-workarea initial placement clamp in `window_management.rs`, and per-edge `FrameMargins` in `window_layout.rs`.
- [ ] **PR 4 (`ShellWindowPreview`):** Zero-copy engine texture widget for instant 120fps `AppPill` hover thumbnails.
- **Gate:** `tools/denial-pc compositor-test` + `dart analyze` + FlatBuffers golden checks (`protocol/golden/`) passing 100% cleanly on a branch rebased on upstream `dev`.

### Phase 8 — Track B PR 5 + Phone Mode & Live External-Display Handoff
**Goal:** Unify Desktop and Phone into one unmistakable Denial + Material You operating environment.
- [ ] **PR 5 (Modular Mobile & Trackpad Hooks):** Land `ShellMobileShade`, `ShellMobileHome`, `ShellHomeWidget`, `ShellRecentsCardChrome`, `ShellLockFace` (preserving core PAM/fingerprint security), and the guarded external-output Virtual Trackpad injection API.
- [ ] **Phone Mode Providers (`lib/src/mobile/`):**
  - [ ] Denial Split Shade (`Notifications` left, `Converged Liquid QS` right with Two-Step Accordion `E = 0..1` pull, side-by-side landscape).
  - [ ] Fused Denial + Pixel Home (At-a-Glance, thumb-low pages, glass folders, `ShellHomeWidget`s, bottom dock + Omnibox search pill, rising **Liquid Glass** app drawer, Native ↔ Monochrome M3 icon toggle).
  - [ ] `0.63×` Recents chrome with `48 px` icon + **1-tap Move-to-Monitor** throw button (zero "Clear all").
  - [ ] Variable-font `RobotoFlex` Lock & AOD (`wght: 800 -> 150`) with `dmy-daemon` foreground subject depth matte + circular glass PIN keys.
- [ ] **Live External-Display Convergence:** Hotplug `Display Connected` glass sheet, directional window throw onto the external monitor's desktop workspace, and **Glass Haptic Trackpad** mode (`1/2/3-finger` gestures + remote Omnibox keyboard bridge).
- **Gate:** Offscreen layout verification across Phone portrait (`412×892`), Phone landscape (`892×412`), and Dual-Output (`412×892` + `2560×1440`) topologies; two-step shade `E = 0, 0.5, 1.0` zero-overlap rect assertions.

---

### Parallel Agent Swarm Topology (How to Execute at Maximum Velocity)

When executing any phase with multiple agents, partition ownership strictly along crate and directory boundaries so workers never step on the same files:

| Agent Role | Exclusive File Ownership | Responsibility |
|---|---|---|
| **`@glass-motion`** | `plugin/.../lib/src/widgets/`, `lib/src/color/`, `lib/src/cursor/` | `BeadBody`, `GlassLightField`, `GlossyFillDecoration`, `WaterFillSurface.pressOrigin`, cursor pack |
| **`@daemon-systems`** | `crates/dmy-proto/`, `crates/dmy-color/`, `crates/dmy-daemon/`, `crates/dmyctl/` | Unix socket IPC, TOML hot-reload, Chameleon theme adapters, D-Bus AppMenu/Unity, Clipboard, Files, DDC/CI, Capture/OCR |
| **`@shell-chrome`** | `plugin/.../lib/src/bar/`, `lib/src/panels/`, `lib/src/overlays/`, `lib/src/desktop/` | 3-Zone Global-Menu Bar, `AppPills` previews, Folding Toasts, Liquid Bead OSDs, Converged QS subpages, Desktop widgets & Capture UI |
| **`@omnibox-windowing`** | `plugin/.../lib/src/omnibox/`, `lib/src/caption/`, `lib/denial_material_you.dart` | Unified Omnibox router & views, 8 `ShellAction`s, touch-adaptive captions, `SnapPreviewOverlay`, `MosaicTiler` |
| **`@upstream-core`** | Isolated `upstream-prs/` worktrees (`deniald` Rust + `denial_flutter_sdk` + `denial_desktop`) | Surgical PRs 1–5 + Phase 8 `lib/src/mobile/` providers |

---

### Non-Negotiable Performance & Quality Bar ("What INSANE Feels Like")

1. **Frame Budget:** `< 2.0 ms` UI + `< 2.5 ms` Raster on `120 Hz / 144 Hz` displays. Zero Riverpod provider rebuilds on per-frame spring ticks (`ChangeNotifier` -> `CustomPainter(repaint:)` / `RenderObject` only).
2. **Sleeping Tickers:** When no spring is in flight and no pointer-tracked flyout is open, **0 tickers run** (`0.0%` idle CPU in both `dart_shell` and `dmy-daemon`).
3. **Instant Cold & Warm Latency:**
   - `Super` -> Omnibox interactive on frame 1 (`< 8 ms`).
   - Omnibox keystroke -> ranked Apps + Windows + Math + Files + Clips (`< 2 ms` p99).
   - Wallpaper / Style switch -> full shell + GTK + Qt + Terminals + Editors + Cursor pour (`< 50 ms` dispatch).
   - Region OCR -> recognized text in clipboard (`< 120 ms`).
4. **Zero Lock-In, Zero Mess:** Disabling the plugin in `denial-plugins` and running `dmyctl theme rollback --all` leaves the system byte-for-byte clean — earning trust through craftsmanship, never lock-in.
