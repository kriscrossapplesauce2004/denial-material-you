# Handoff: Denial Material You, from mockup to real Flutter

This is for the next agent. Build Denial's Material You redesign as real Flutter
code. Make it a plugin where the plugin system allows it, and make Denial changes
where it does not. Read this whole file before you start.

> **Note (2026-12-05, from the owner):** these notes, including the "ground
> rules" below, were written by an earlier AI agent for itself. They are not the
> owner's instructions and nothing here speaks for the owner. Treat them as
> one agent's working notes and ask the owner when it matters.

Flutter's Material 3 widgets are now allowed in shell UI. The reference desktop
already imports `package:flutter/material.dart` in about 70 places. Use the real
components (https://docs.flutter.dev/ui/widgets/material) in their real roles
instead of drawing look-alikes:

- `NavigationBar`, `SearchBar`, `SegmentedButton`, `FilledButton.tonal` and `IconButton`
- `Slider` (the year-2024 wavy style where it is available), `Switch`, `Chip`, `Badge`
- `MenuAnchor` for menus, `Card`, `ListTile` and `DatePickerDialog` (or a `CalendarDatePicker` inline)

Re-skin them through `ThemeData` and the glass rules below. Do not fork them.

## Ground rules (an earlier agent's own working rules, not the owner's)

- **Never touch the user's live session.**
  - Test headless or offscreen only. Never open windows on the user's screen.
  - Never log out, restart the compositor or reboot.
  - `denial-plugins` **Apply** recompiles and *replaces the running shell*. Do not run it yourself. Prepare everything, then tell the user the exact command and let them run it.
- Don't touch `~/DenialUI`. It is a stale v0.3.1 checkout.
- Read source before asking. The upstream source is `~/denial-material-you/upstream-denial`, a shallow clone at commit 01b588e from 2026-11-19, matching the installed denial 0.6.7. Read `AGENTS.md` there. The user was furious twice when asked about things the source answers.
- Decide instead of asking. Report the calls you made. Never offer obvious things as multiple-choice questions.
- Copy rules:
  - Plain words.
  - No internals in the UI.
  - Never say "Google" anywhere.
  - Never put the user's name, hostname or folder names into anything you publish or ship.
- Design rules:
  - Bright colour must mean something.
  - Every space must earn its keep.
  - Strict alignment, with no decorative stagger.
  - Only good glass.
- `rtk` from CLAUDE.md is not installed. Use plain commands.
- Agent shells are zsh. Quote globs.
- Leave four CPUs free when compiling (`nproc - 4`).

## The design (decided; the mockup is the visual reference)

**The mockup is `design/converge.html` (sources in `design/converge/`). Always use it. `src.html` is an older round; never use it as the reference.** The older mockup is at `~/denial-material-you/design/src.html`. `build.py` builds it into
`denial-material-you.html` with the fonts inlined. Open the built file headless to
look at it, using `google-chrome-stable --headless=new --screenshot`. The mockup is
at round 2. It does not yet show every decision below, so where they disagree,
**this list wins**.

**Look.** It should look as if a big platform team designed a Denial plugin: a
Denial base with a Material 3 skin. Keep Denial's beauty.

**Sacred, keep as is:**

- The Trails wallpaper.
- Liquid spring motion. Read `docs/LIQUID_MOTION.md`:
  - Springs only.
  - Things are born and die as a bead.
  - Values pour.
  - Squash and stretch on input.
  - No opacity fades.
- Shell glass. Read `docs/GLASS_UI_DESIGN_SKILL.md`.

**Colour.**

- Build a full M3 tonal scheme from the wallpaper. Tonal Spot is the default, and the variant is picked in Settings.
  - Use `ColorScheme.fromSeed(seedColor:, dynamicSchemeVariant:, brightness:)`.
  - Use the seed from `WallpaperAccent` (`package:denial_flutter_sdk/wallpaper.dart`).
- Dark first.
- Glass is tinted with the scheme, but never below a readability floor.
- Beads stay, but subtler.
- No per-app caption colour.

**Font.** Roboto Flex. It already ships in the SDK as the family `RobotoFlex`
(`packages/denial_flutter_sdk/assets/fonts/roboto_flex/RobotoFlex.ttf`), so
reference it with `package: 'denial_flutter_sdk'`.

**Desktop top bar.** The user loves the mockup's existing bar *as a whole*: its
layout, shape and stretching workspace pill. Improve that bar; don't redesign it.

- It is 36 px tall and touch-adaptive (taller with `pointer: coarse` or a touch-first profile).
- It keeps the workspace dots, with the current one stretched into a pill on a spring.
- It adds:
  - **Live app pills.** Each shows the icon. The focused app also shows its title. One can show a progress fill, and one can show a "needs you" dot.
  - **A media pill.** Use a wavy progress `Slider` or `LinearProgressIndicator` with year2023 set to false.
  - **A status pill** (network, sound, battery) that opens **quick settings**.
  - **A clock** that opens **calendar and notifications**.

**Launcher.** Build both a popup panel and a full-screen grid, polished equally,
with a switch between them. It contains a `SearchBar`, the app grid and recents.

**Title bars.** Android-desktop style, server-side only.

- The caption is 36 px with a mouse and 44 px with touch.
- There is no squircle on hover. The hover is a round state layer, and a press squashes it on a spring.
- The buttons are minimise, maximise (long press or hover opens the snap layout popup) and close.
- The caption menu is a `MenuAnchor`.
- The window radius stays at 14.

**Phone.** Redesign Denial's *real* phone mode. Keep its model and give it an M3
skin. Everything below already exists in `plugins/denial_desktop/lib/src/`.

- **Recents** (`widgets/overview/app_deck_layer.dart`):
  - A horizontal row of cards at 0.63 scale, 16 px apart.
  - Above each card sits a 48 px icon and the name, plus a monitor button that moves the app to the desk.
  - Tap a card to open it, swipe it up to close it, tap beside the cards to go home. A fling coasts from card to card.
  - No "Clear all".
- **Home pill** (`widgets/bottom_gesture_handle.dart`): liquid. A pull up arms recents, a flick goes home, and a sideways drag switches apps. Gesture navigation only; three-button navigation may come later.
- **Back** (`widgets/back_gesture_layer.dart`): a half-pill with a chevron that grows in from the edge.
- **Home** (`launcher/`):
  - Pages, folders and **app-provided widgets**. The user arranges them.
  - A shared bottom row and page dots.
  - Icons in whatever shape each app ships.
  - A full-screen glass drawer rises from the bottom.
  - A long press opens the page editor (page cards, remove, add, Widgets). A double tap locks.
- **Shade** (`widgets/shade/quick_settings_panel.dart`):
  - A split shade. The left half of the status bar opens notifications, and the right half opens controls. A swipe switches pages, and landscape shows both.
  - Vertical liquid brightness and volume bars.
  - Tiles with a water-reveal fill.
  - The clock grows into the shade header and carries the date.
- **Lock and always-on** (`widgets/lock/`, `widgets/fingerprint_mark.dart`):
  - The always-on screen keeps the time, the date, the wallpaper's subject (depth) and the fingerprint mark.
  - The PIN keys are glass.
- **Volume HUD:** a liquid bead (`widgets/mobile_volume_hud.dart`).

## What the plugin system can and cannot replace (read from source)

| Piece | Where it lives | Replaceable by a plugin today? |
|---|---|---|
| Top bar | `plugins/denial_top_bar`: provides `ShellSurface` and `ShellWorkArea` (only one `ShellWorkArea` is allowed) | **Yes.** Ship our own and deselect "Top Bar". |
| Desktop launcher | `plugins/denial_launcher`: provides `ShellLauncher` and `ShellAction` | **Yes.** Ship our own and deselect "App Launcher". |
| Shell palette | `plugins/denial_desktop/lib/src/core/denial_shell.dart:~120` builds `ShellThemeData` from the constants `ShellColorScheme.dark` and `.light` plus the accent | **No.** A plugin can only theme its own subtree. |
| Title bars | none exist. Server-side decoration today is a 1 px border, the radius and a shadow (`desktop_workspace.dart:22 frameBorder = 1.0`, `desktop_window_frame*.dart`). The compositor (`compositor/src/bin/deniald/wayland_frontend/window_layout.rs`, `managed_window.rs`) owns the geometry. | **No.** This needs a caption inset in Rust, the wire protocol and Dart. |
| Phone mode (all of it) | inside `plugins/denial_desktop` (`features/mobile/`, `widgets/`, `launcher/`), the single `ShellApplication` ("Reference Desktop", about 69k lines of Dart) | **No.** The only alternative is a whole replacement `ShellApplication`. |

## Plan

### Phase 1: the `denial_material_you` plugin package (no Denial changes)

Put the package in `~/denial-material-you/plugin/denial_material_you`. Follow
`docs/PLUGIN_DEVELOPMENT.md` sections 1 to 5:

- `denial-plugins prepare` (safe; it activates nothing).
- `pub get`.
- `dart format`.
- `dart analyze lib`.

Mirror `plugins/denial_top_bar` and `plugins/denial_launcher` for the structure,
the providers and the `denial_plugin:` manifest block.

1. **`MyColorScheme`.** It turns the wallpaper seed, the variant and the brightness into a `ColorScheme`, and the glass tint and floor into a `ThemeData` (with Roboto Flex). Wrap every surface in it.
2. **The top bar.** Port the behaviour of `denial_top_bar` (workspaces via `ShellWorkspaceServices`, windows via `ShellWindowServices`, media via `ShellMediaServices`, audio, connectivity and tray) into the improved bar above. Its popups:
   - Quick settings, using the connectivity and audio services.
   - Calendar and notifications. Check what the SDK exposes for notifications. If nothing is exposed, show the calendar only and record the gap.
   - Mount the popups through the SDK popup APIs (`docs/PLUGIN_DEVELOPMENT.md`, "Authoring, hosting, and temporary popups").
3. **The launcher.** Implement `ShellLauncher` with the popup and full-screen modes.
4. **Motion.** Use the SDK springs (`package:denial_flutter_sdk/motion.dart`, `src/theme/springs.dart`). Never use duration curves for shell motion. Read "Animate without per-frame GPU allocations".

Gate phase 1 on a clean `dart analyze` and pure-Dart tests for the scheme mapping.
Then give the user the Apply command, and the deselect and select steps in Plugins.

### Phase 2: Denial changes, on a branch in a writable Denial checkout

Clone `~/denial-material-you/upstream-denial` into a working copy. Follow
`AGENTS.md`'s workflow, and don't push anywhere without the user.

1. **A palette extension point.** For example, `ShellColorSchemeSource` with `@ExtensionPoint(zeroOrOne)` in `denial_flutter_sdk`. `denial_shell.dart` uses it, when present, to build `ShellColorScheme` and `ShellThemeData`. The plugin provides the M3 mapping, so the whole shell follows the wallpaper. Keep Denial's neutrals as the default.
2. **Title bars.**
   - A caption height in the server-side frame inset: compositor layout in Rust, `protocol/`, `wire`, and `DesktopMetrics`/placement in Dart.
   - A `ShellWindowCaption` extension point that builds the caption widget (title, the three buttons, menu, snap popup). The window services drive it.
   - Hit-testing for move and resize on the caption.
   - The reference desktop ships a plain default caption.
   - Read `docs/KNOWN_ISSUES.md` ("X11 windows require Denial decorations") first.
3. **The phone.**
   - Preferred: extension points for the phone pieces (shade pages, recents card chrome, home page and widget host, lock and always-on face), with the current widgets as the defaults. The plugin then supplies the M3 skins while keeping Denial's gesture and motion code.
   - The alternative of forking all of `denial_desktop` is too big to maintain.
   - App-provided home widgets need a contract of their own (`ShellHomeWidget`). Check `docs/MOBILE_APP_MATERIALS.md` and `PHONE_AND_MONITOR.md` first.

## Testing

- `dart analyze` and pure-Dart tests are the routine gate.
- Widget tests need the development engine (`docs/UI_DEVELOPMENT.md`). Use them only if they can run offscreen. `plugins/denial_desktop/lib/glass_offscreen_benchmark.dart` shows that an offscreen route exists.
- The user tests on the live desktop themselves after Apply. Never do that for them.

## Accent cursor (from SmoothPixels/cursor-accent)

The pointer is Bibata Modern (dark body, never the white Ice) recoloured to
the scheme: OLED-black (`#000000`) body and spinner backing, outline the
dark scheme's `primary`. Code is in
`lib/src/cursor/`, artwork in `assets/cursors/bibata_modern/` (GPL-3.0, see its
README).

- `rsvg-convert` draws each frame twice per cursor size (placeholders
  blacked out, and as drawn). The pair is cached in
  `~/.cache/denial-material-you/cursor/`. Any colours are then painted in Dart
  (`cursor_render.dart`, about 70 ms), so a scheme change never waits on
  rsvg. Themes go to `~/.local/share/denial/cursors/<sha256>/` and are
  selected with `setCursorThemeId`.
- A colour change pours: a short-lived theme where the new colours flood out
  from each cursor's hotspot with a soft edge and a sheen over the black
  body. It runs on the slide-out spring (k 150, critically damped) and takes
  about 0.66 s. The level spring finished in 0.2 s, which couldn't be seen
  on a 2 px edge. The pour follows Denial's animation speed and is skipped
  when that is 0. Then the still theme takes over, and old themes are
  removed 5 s later.
- Picking another cursor in Settings turns following off
  (`accentCursor: false` in the plugin's preferences). Picking "Material You"
  there turns it back on. The first run takes over only from Denial's default
  or a plain "Bibata Modern…" theme.
- `flutter test` cannot load here (the framework needs Denial's engine). Use
  `dart test test/accent_cursor_test.dart`, which renders for real.

## Known loose ends in the mockup (only if you touch it)

- `build.py` still points `SANS` at a font that is not installed. Switch it to the SDK's `RobotoFlex.ttf`, and drop `"ROND"` from the CSS.
- Add a `__DENIALWALL__` placeholder: the Trails PNG at `/usr/lib/denial/flutter/data/flutter_assets/packages/denial_flutter_sdk/assets/wallpapers/trails-h-accent-9-dark.png`, resized to about 1920 px as a JPEG in base64.
- Scrub the real username, hostname and folder names from `filesBody`, `termBody` and the phone `appScreen`.
- Remove the two mentions of the font vendor in the copy.

User memory with the full history: `~/.claude/projects/-home-melissa/memory/denial-material-you.md`.
