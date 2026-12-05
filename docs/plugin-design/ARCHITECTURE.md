# Denial Material You — Master Architecture & Implementation Blueprint

This document is the authoritative architectural specification and contract blueprint for building the **Denial Material You** ("Denial, one shell" / `design/converge`) plugin and its supporting Denial SDK & reference-desktop extension points.

---

## 1. Architectural Thesis: One Shell, Zero Monolith Fork

Denial's stock UI (`plugins/denial_desktop`, ~69k lines of Dart) owns Wayland surface composition, multi-output scene rendering, gesture physics, window management state, and native bridge lifecycles. Forking `denial_desktop` to reskin the shell is an anti-pattern that breaks upstream compatibility.

Instead, we achieve the complete **`design/converge` ("Denial, one shell")** Material 3 + Tinted Liquid Glass experience through a two-layer architecture:

```text
┌────────────────────────────────────────────────────────────────────────────┐
│                   plugin/denial_material_you (@Plugin)                     │
│                                                                            │
│  ┌──────────────────────┐  ┌──────────────────────┐  ┌──────────────────┐  │
│  │ MaterialYouBarSurface│  │MaterialYouLauncher   │  │MaterialYouWindow │  │
│  │ + MaterialYouWorkArea│  │ + OpenAppsAction     │  │CaptionProvider   │  │
│  │ (Top Bar, App Pills, │  │ (Popup & Full-Screen │  │(36/44px Android  │  │
│  │  Menu, Media, Status,│  │  M3 SearchBar, Grid, │  │ Desktop Caption, │  │
│  │  Clock+Hub Pill)     │  │  Pinned, Recents,    │  │ Snap Layout Pop, │  │
│  │                      │  │  PowerRow)           │  │ MenuAnchor)      │  │
│  └──────────┬───────────┘  └──────────┬───────────┘  └────────┬─────────┘  │
│             │                         │                       │            │
│  ┌──────────┴─────────────────────────┴───────────────────────┴─────────┐  │
│  │                Flyout & Hub Panels (lib/src/panels/)                 │  │
│  │  • QuickSettingsPanel (Split Wi-Fi/BT tiles, Liquid LevelBars,       │  │
│  │    Water-Reveal QsTiles, Subpages, Colour Style Picker)              │  │
│  │  • CalendarPanel / Hub Sheet (Filter Chips, Grouped Notifications,   │  │
│  │    Inline Reply / Actions, 6-Week Monday-First Calendar, DND)        │  │
│  └──────────┬───────────────────────────────────────────────────────────┘  │
│             │                                                              │
│  ┌──────────┴───────────────────────────────────────────────────────────┐  │
│  │      M3 + Tinted Glass + Liquid Motion Foundation (lib/src/color,    │  │
│  │                     lib/src/widgets, lib/src/preferences)            │  │
│  │  • MaterialYouPaletteProvider (@Provides(ShellPalette))              │  │
│  │  • MaterialYouTones (8 M3 DynamicScheme variants, WCAG glassFloor)   │  │
│  │  • MaterialYouScope / ThemeData (RobotoFlex, NoSplash, 2024 Slider)  │  │
│  │  • GlassBox (ShellBackdropBlur separateChild:true), BarFlyout (Bead) │  │
│  │  • LiquidSprings, SpringValue, Squash, SpringCurve, WavyProgress     │  │
│  └──────────┬───────────────────────────────────────────────────────────┘  │
└─────────────┼──────────────────────────────────────────────────────────────┘
              │ Compile-Time Static Composition (@Provides / @ExtensionPoint)
┌─────────────▼──────────────────────────────────────────────────────────────┐
│         denial-work (packages/denial_flutter_sdk + plugins/denial_desktop) │
│                                                                            │
│  • ShellSurface (zeroOrMore) & ShellWorkArea (zeroOrOne) [stock SDK]       │
│  • ShellLauncher (zeroOrOne) & ShellAction (zeroOrMore)  [stock SDK]       │
│  • ShellPalette (zeroOrOne)         [palette.dart — whole-shell M3 theme]  │
│  • ShellWindowCaption (zeroOrOne)   [window_caption.dart — SSD captions,   │
│                                      snap zones, workspace moves, menus]   │
└────────────────────────────────────────────────────────────────────────────┘
```

### Plugin Composition & `denial-plugins` Ergonomics
- **Single Cohesive Plugin Package (`denial_material_you`)**: Bundles all six `@Provides` contributions (`ShellSurface`, `ShellWorkArea`, `ShellLauncher`, `ShellAction`, `ShellPalette`, `ShellWindowCaption`) in one package with shared `MaterialYouPreferences` (`$XDG_CONFIG_HOME/denial/plugins/denial_material_you.json`) and a single `materialYouLookProvider` cache.
- **`ShellWorkArea` Exclusivity**: Because `ShellWorkArea` has `zeroOrOne` cardinality, enabling **Material You** in `denial-plugins` requires deselecting stock **Top Bar** (`denial_top_bar`) and **App Launcher** (`denial_launcher`).
- **Graceful Fallbacks**: When **Material You** is deselected, `ReferenceDesktop` falls back to `ShellColorScheme.dark`/`.light` neutrals and `DesktopDefaultWindowCaption`.

---

## 2. Reconciling `HANDOFF.md` and `design/converge/` (Architectural Decisions)

| Decision Area | Tension (`HANDOFF.md` vs `design/converge/`) | Resolution |
|---|---|---|
| **Form-Factor & Density Model** | `HANDOFF.md` specifies 36px mouse / 44px touch top bar and captions. `design/converge/` adds `compact (<600)`, `medium (600–999)`, `expanded (>=1000)`, and `handheld` metrics. | **Adopted**: `barThickness` and `WindowCaptionContext.height` use `36.0` for pointer/mouse and `44.0` for touch-first (`ReferenceShellProfile.mobile` or `systemBarThickness >= 44`). Responsive breakpoints (`compact < 600`, `medium 600..999`, `expanded >= 1000`) are exposed in `lib/src/widgets/` for convergent layouts. |
| **Top Bar & Clock/Hub Pill** | `HANDOFF.md` has Apps, Workspace dots, App pills, Media pill, Tray, Status pill, Clock pill. `design/converge/` merges unread Hub sender avatars + count badge into the Clock pill (`cpill`) and adds focused App/Window menu triggers. | **Adopted**: Keep the beloved top bar layout (`Apps`, `WorkspaceDots`, `AppPills`, `MediaPill`, `Tray`, `StatusPill`, `ClockPill`), and enrich `ClockPill` with unread notification sender badges/count and `CalendarPanel` with Hub notification filtering & inline actions. |
| **Quick Settings Layout** | `HANDOFF.md` describes level bars + water-reveal tiles; `design/converge/` refines connection tiles (split toggle + detail chevron), liquid level bars, and compact water-reveal toggles. | **Adopted**: `QuickSettingsPanel` uses `LevelBar` (spring pour + direct drag), split-action `QsTile` (left circular icon toggles, right body opens detail subpage for Wi-Fi, Bluetooth, Sound, Colours, Power), and spring-tightening corner radii (`32 -> 20`). |
| **Window Captions & Snap Layouts** | `HANDOFF.md` & `design/converge/` both specify 36px/44px server-side captions, round hover state layers (no squircle), spring squash on press, `MenuAnchor` caption menu, and hover/long-press on Maximise for a 4-layout Snap Popup. | **Adopted**: `ShellWindowCaption` in `denial-work` adds `onSnapZone`, `workspaceId`, `workspaceCount`, `onMoveToWorkspace`, and `buildAppIcon` so `MaterialYouWindowCaption` implements the leading app-menu pill, drag/double-tap move/maximise, round state-layer buttons (`errorContainer` hover on Close), and the 4-layout `SnapLayoutPopup`. |
| **Glass Readability Floor & Motion** | `HANDOFF.md` mandates WCAG contrast floor (`glassFloor`), springs only (`LiquidSprings`), bead birth/death, and zero opacity fades for shell popups. | **Adopted**: `glassFloor` binary-searches the minimum alpha over worst-case backdrops (`#FFFFFF`, `#000000`, `#808080`) for `4.5:1` text contrast. `GlassBox` uses `ShellBackdropBlur(separateChild: true)`. `BarFlyout` and popups birth/die as beads (`_BeadShape`) on `LiquidSprings.growIn`/`growOut`. |

---

## 3. Exact SDK & Core Contracts (`denial-work` — Owned by `@core-scout`)

`denial-work/` (branch `material-you`) unifies the `denial-captions` branch (`ce4c2ed` on `dev` `730fbae`) and the `ShellPalette` contract.

### 3.1 `package:denial_flutter_sdk/palette.dart`

```dart
@ExtensionPoint(cardinality: ContributionCardinality.zeroOrOne)
abstract interface class ShellPalette {
  ShellPaletteColors resolve({
    required Color seed,
    required Brightness brightness,
    required ShellColorScheme base,
  });
}

@immutable
class ShellPaletteColors {
  const ShellPaletteColors({required this.colors, this.materialScheme});

  final ShellColorScheme colors;
  final ColorScheme? materialScheme;
}
```

**Core Wiring Fixes Required in `denial-work`**:
1. In `packages/denial_flutter_sdk/lib/src/theme/shell_theme.dart`:
   - Make `resolvedGeneratedColorScheme` a public named parameter on `ShellThemeData` (stored in `_resolvedGeneratedColorScheme`), and preserve `_resolvedGeneratedColorScheme` across `copyWith`, `==`, and `hashCode`.
2. In `plugins/denial_desktop/pubspec.yaml`:
   - Declare `package:denial_flutter_sdk/palette.dart#ShellPalette` (`min: 0, max: 1`) under `denial_plugin.requires`.

### 3.2 `package:denial_flutter_sdk/window_caption.dart`

```dart
@ExtensionPoint(cardinality: ContributionCardinality.zeroOrOne)
abstract interface class ShellWindowCaption {
  Widget build(BuildContext context, {required WindowCaptionContext caption});
}

@immutable
class WindowCaptionContext {
  const WindowCaptionContext({
    required this.windowId,
    required this.title,
    required this.appId,
    required this.active,
    required this.maximized,
    required this.touchFirst,
    required this.height,
    required this.onMinimize,
    required this.onToggleMaximize,
    required this.onClose,
    required this.onMoveStart,
    required this.onMoveUpdate,
    required this.onMoveEnd,
    required this.onOpenWindowMenu,
    this.workspaceId = 1,
    this.workspaceCount = 1,
    this.onSnapZone,
    this.onMoveToWorkspace,
    this.buildAppIcon,
  });

  final int windowId;
  final String title;
  final String appId;
  final bool active;
  final bool maximized;
  final bool touchFirst;
  final double height;

  final VoidCallback onMinimize;
  final VoidCallback onToggleMaximize;
  final VoidCallback onClose;

  final VoidCallback onMoveStart;
  final ValueChanged<Offset> onMoveUpdate;
  final VoidCallback onMoveEnd;
  final ValueChanged<Offset> onOpenWindowMenu;

  /// Current 1-based workspace index and total workspace count on this monitor.
  final int workspaceId;
  final int workspaceCount;

  /// Snaps the window to a normalized zone (0..1 fractions of the monitor's
  /// work area, e.g. `Rect.fromLTWH(0, 0, 0.5, 1)` for left half).
  final ValueChanged<Rect>? onSnapZone;

  /// Moves the window to target 1-based workspace ID.
  final ValueChanged<int>? onMoveToWorkspace;

  /// Builds the application's icon at [size] logical pixels.
  final Widget Function(BuildContext context, double size)? buildAppIcon;
}
```

**Core Wiring in `DesktopWorkspaceController` & `DesktopWindowCaptionHost`**:
- `DesktopWorkspaceController.snapWindowToZone(int objectId, Rect normalizedZone)`:
  - Resolves `_maximizedFrame(placement.monitorId, state.viewSize)` as `workArea`.
  - If `placement.maximized`, restores first. Saves `_captionRestoreFrames.putIfAbsent(objectId, () => placement.frame)`.
  - Computes target frame:
    ```dart
    final target = _clampFrame(
      Rect.fromLTWH(
        workArea.left + normalizedZone.left * workArea.width,
        workArea.top + normalizedZone.top * workArea.height,
        normalizedZone.width * workArea.width,
        normalizedZone.height * workArea.height,
      ),
      state.viewSize,
      bounds: workArea,
    );
    ```
  - Updates `placement.copyWith(frame: target, dragging: false)` and `_pendingFlutterProposedFrames[objectId] = target`.
- `DesktopWindowCaptionHost` populates `workspaceId: placement.workspaceId`, `workspaceCount: workspaceState.workspacesEnabled ? workspaceState.workspaceCount : 1`, `onSnapZone: (zone) { focus(); workspace.snapWindowToZone(objectId, zone); }`, `onMoveToWorkspace: (ws) => ref.read(denialBridgeProvider).moveWindowToWorkspace(window, ws)`, and `buildAppIcon`.

---

## 4. Plugin Module Contracts (`plugin/denial_material_you`)

### 4.1 Root Wiring (`lib/denial_material_you.dart` & `pubspec.yaml` — Owned by `@argon-architect`)

`lib/denial_material_you.dart` exports and wires all 6 `@Provides` classes:
1. `MaterialYouBarSurface` (`@Provides(ShellSurface)`)
2. `MaterialYouWorkArea` (`@Provides(ShellWorkArea)`)
3. `MaterialYouLauncherProvider` (`@Provides(ShellLauncher)`)
4. `OpenAppsAction` (`@Provides(ShellAction)`)
5. `MaterialYouPaletteProvider` (`@Provides(ShellPalette)`)
6. `MaterialYouWindowCaptionProvider` (`@Provides(ShellWindowCaption)`)

### 4.2 Color, Theme, M3E Design System, Glass, Motion & Preferences (`lib/src/color/`, `lib/src/widgets/`, `lib/src/preferences*.dart` — Owned by `@neon-craft`)

**Material 3 Expressive (`m3e_collection: ^0.3.7`, `m3e_design: ^0.2.1`, `material_new_shapes: ^1.0.0`)** is resolved in `pubspec.yaml`.
Every surface wrapped in `MaterialYouScope` automatically receives `M3ETheme` via `withM3ETheme(...)` in `materialYouThemeData(ColorScheme scheme)`.

Verified M3E component exports from `package:m3e_collection/m3e_collection.dart`:
- **`M3ETheme` & `withM3ETheme(ThemeData base, {M3ETheme? override})`**: Installs `M3EColors`, `M3ETypography`, `M3EShapes.expressive()`, `M3ESpacing`, `M3EMotion.expressive()` on `ThemeData` (accessible via `context.m3e` or `Theme.of(context).m3e`).
- **`IconButtonM3E`**: `IconButtonM3E({required Widget icon, VoidCallback? onPressed, String? tooltip, String? semanticLabel, IconButtonM3EVariant variant = IconButtonM3EVariant.standard, IconButtonM3ESize size = IconButtonM3ESize.sm, IconButtonM3EShapeVariant shape = IconButtonM3EShapeVariant.round, IconButtonM3EWidth width = IconButtonM3EWidth.defaultWidth, bool? isSelected, Widget? selectedIcon, Object? badgeValue})`. Morphs round↔square on toggle/press and supports `badgeValue` (count or label).
- **`ButtonM3E`**: `ButtonM3E({required VoidCallback? onPressed, required Widget label, Widget? icon, ButtonM3EStyle style = ButtonM3EStyle.filled, ButtonM3ESize size = ButtonM3ESize.sm, ButtonM3EShape shape = ButtonM3EShape.round, bool selected = false, bool toggleable = false, ValueChanged<bool>? onSelectedChange, bool enabled = true})`.
- **`ButtonGroupM3E` & `ButtonGroupM3EAction`**: Connected or standard expressive button groups (`ButtonGroupM3EType.connected`, `selection: true`, `overflow: ButtonGroupM3EOverflow.none`) for filter chips, segmented actions, power actions, and quick toggles.
- **`SplitButtonM3E<T>` & `SplitButtonM3EItem<T>`**: Expressive two-segment split buttons (`leadingIcon`, `label`, `onPressed`, trailing chevron menu or details trigger).
- **`SliderM3E`**: Expressive M3E slider (`SliderM3ESize`, `SliderM3EEmphasis`, `SliderM3EShapeFamily.round`/`square`, `startIcon`, `endIcon`).
- **`LinearProgressIndicatorM3E` & `CircularProgressIndicatorM3E`**: `LinearProgressIndicatorM3E(value: v, size: LinearProgressM3ESize.m, shape: ProgressM3EShape.wavy, phase: phase)` plus Flutter 3.47.5's `year2023: false` `SliderThemeData` and `ProgressIndicatorThemeData`.
- **`MaterialShapes`** (`package:material_new_shapes/material_new_shapes.dart`): Official normalized `RoundedPolygon` shapes (`MaterialShapes.cookie9Sided`, `cookie12Sided`, `clover4Leaf`, `sunny`, `flower`, `square`, `circle`, `pill`, `softBurst`) with `.toPath()` and `Morph(start, end).toPath(progress)` for expressive avatars, badges, and morphing icons matching `design/converge`!
- **`LoadingIndicatorM3E`**, **`ToolbarM3E`**, **`FabM3E`**, **`NavigationBarM3E`**, **`NavigationRailM3E`**.

Must export and maintain these exact public contracts:
- **`lib/src/color/scheme.dart`**:
  - `enum ColorStyle` (`tonalSpot`, `vibrant`, `expressive`, `fidelity`, `neutral`, `monochrome`, `rainbow`, `fruitSalad`)
  - `class MaterialYouTones` with `factory MaterialYouTones.from(int seedArgb, {ColorStyle style, bool dark, double contrast})`
  - `double relativeLuminance(int argb)`, `double contrastRatio(int a, int b)`, `int composite(int fill, int backdrop, double alpha)`
  - `double glassFloor({required int fill, required List<int> text, double minContrast = 4.5, List<int> backdrops = glassWorstBackdrops})`
  - `double glassOpacity({required double userOpacity, required double floor})`
- **`lib/src/color/theme.dart`**:
  - `ColorScheme colorSchemeFromTones(MaterialYouTones t)`
  - `ShellColorScheme shellColorSchemeFromTones(MaterialYouTones t, ShellColorScheme base)` — maps M3 tonal surface/text/outline/track roles onto Denial's `ShellColorScheme` while keeping contrast-safe glass floors and semantic status colors (`performanceGood`, `performanceWarning`, `performanceBad`).
  - `ShellPaletteColors resolveMaterialYouPalette({required Color seed, required Brightness brightness, required ShellColorScheme base, ColorStyle style = ColorStyle.tonalSpot, double contrast = 0})`
  - `ThemeData materialYouThemeData(ColorScheme scheme, {bool touch = false})` — Roboto Flex (`package: 'denial_flutter_sdk'`), `NoSplash.splashFactory`, M3 component themes (`MenuThemeData`, 2024 `SliderThemeData`, `ProgressIndicatorThemeData`, `SearchBarThemeData`, `ChipThemeData`, `SwitchThemeData`, `SegmentedButtonThemeData`) + `withM3ETheme`.
  - `class MaterialYouLook` & `materialYouLookProvider` & `class MaterialYouScope`
- **`lib/src/widgets/glass.dart`**:
  - `class GlassBox` (uses `ShellBackdropBlur(separateChild: true)`, `glassOpacity`, subtle rim border)
- **`lib/src/widgets/motion.dart`**:
  - `abstract final class LiquidSprings` (`growIn`, `growOut`, `level`, `stretch`, `grab`, `slide`)
  - `class SpringValue`, `class Squash`, `class SpringCurve`, `double smoothstep(double a, double b, double t)`
- **`lib/src/widgets/flyout.dart`**:
  - `class FlyoutHandle`, `class BarFlyout` (bead birth/death clipper `_BeadShape` on `LiquidSprings.growIn`/`growOut`, `ShellInputRegion` fullScene capture)
- **`lib/src/widgets/wavy_progress.dart`**:
  - `class WavyProgress` (animated M3 sine wave up to playhead + gap + flat track)
- **`lib/src/widgets/menu.dart`**:
  - `List<Widget> shellMenu(String debugLabel, List<Widget> children)`

### 4.3 Top Bar & Hub/Quick Settings Panels (`lib/src/bar/`, `lib/src/panels/` — Owned by `@mockup-scout`)

Must export and maintain:
- **`lib/src/bar/bar.dart`**:
  - `double barThickness(ShellLayoutSettings layout)`
  - `class BarMetrics`
  - `class MaterialYouBar`
- **`lib/src/bar/bar_button.dart`**, **`workspaces.dart`**, **`app_signals.dart`**, **`app_pills.dart`**, **`media_pill.dart`**, **`status_pill.dart`**, **`clock_pill.dart`**
- **`lib/src/panels/quick_settings.dart`**:
  - `class QuickSettingsPanel({required int monitorId, required FlyoutHandle handle, Key? key})`
  - `class LevelBar`, `class QsTile` (with water-reveal / spring corner radius morphing)
- **`lib/src/panels/calendar_panel.dart`**:
  - `class CalendarPanel({required FlyoutHandle handle, Key? key})` (Monday-first 6-week calendar + Hub notification filter chips, grouped notification cards, action buttons & inline reply composer when supported, DND toggle, Clear all)

### 4.4 Launcher & Server-Side Window Captions (`lib/src/launcher/`, `lib/src/caption/` — Owned by `@sdk-scout`)

Must export and maintain:
- **`lib/src/launcher/launcher.dart`**:
  - `VoidCallback? showHostLauncher;`
  - `class MaterialYouLauncher({required LauncherContext launcher, Key? key})`
- **`lib/src/launcher/launcher_body.dart`** & **`power_row.dart`**:
  - `List<LauncherApplication> searchApplications(List<LauncherApplication> apps, String query)`
  - `class LauncherData`, `class LauncherBody`, `class PowerRow`
- **`lib/src/caption/window_caption.dart`**:
  - `class MaterialYouWindowCaption extends StatelessWidget`
  - Constructor: `const MaterialYouWindowCaption({required this.caption, super.key}); final WindowCaptionContext caption;`
  - Features:
    - 36px mouse / 44px touch height (`caption.height`), colored with `scheme.surfaceContainerHigh` (focused) or `scheme.surfaceContainer` (unfocused) wrapped in `MaterialYouScope`.
    - Left `capapp` pill button with app icon (`caption.buildAppIcon`), title, and chevron opening a `MenuAnchor` (`shellMenu`) with:
      - Snap Left (`Rect.fromLTWH(0, 0, 0.5, 1)`), Snap Right (`Rect.fromLTWH(0.5, 0, 0.5, 1)`)
      - Maximise / Restore (`caption.onToggleMaximize`)
      - Move to Workspace `1..caption.workspaceCount` (when `caption.workspaceCount > 1` and ` caption.onMoveToWorkspace != null`)
      - Minimise (`caption.onMinimize`), Close (`caption.onClose`)
    - Drag to move (`onMoveStart`, `onMoveUpdate`, `onMoveEnd`), double-click to toggle maximize (`onToggleMaximize`), secondary-click opens window menu.
    - Right window control buttons (Minimise, Maximise/Restore, Close): circular hover state layer (`BoxShape.circle`, no squircle), `Squash` spring on press, `errorContainer` / `onErrorContainer` hover state on Close.
    - Hovering (520ms mouse) or long-pressing (450ms touch) the Maximise button opens `SnapLayoutPopup` (`lib/src/caption/snap_layout_popup.dart`) with the 4 `design/converge` layouts:
      1. 50 / 50 Left-Right split
      2. 67 / 33 Wide-Narrow split
      3. Left top/bottom stack + Right full-height 3-pane
      4. 2×2 Quad grid
      Clicking any zone invokes `caption.onSnapZone?.call(zone)` and closes the popup.

---

## 5. Verification, Build & Apply Protocol

1. **Static Analysis & Formatting**:
   - In `denial-work`: `dart analyze packages/denial_flutter_sdk plugins/denial_desktop`
   - In `plugin/denial_material_you`: `dart format --output=none --set-exit-if-changed lib test && dart analyze lib test`
2. **Automated Tests**:
   - Pure-Dart and widget tests in `plugin/denial_material_you/test/`:
     - `test/scheme_test.dart` (M3 tones, `glassFloor`, `shellColorSchemeFromTones`, preferences serialization)
     - `test/bar_panels_test.dart` (app signals normalization, workspace dots, bar metrics, quick settings & calendar/hub widgets)
     - `test/launcher_caption_test.dart` (`searchApplications`, launcher modes, `MaterialYouWindowCaption` buttons, `MenuAnchor`, and `SnapLayoutPopup` zone callbacks)
3. **Strict Safety Invariants**:
   - Never touch the user's live graphical session.
   - Never run `denial-plugins apply` or restart `deniald`.
   - Leave 4 logical CPUs free (`nproc - 4`) on any heavy compile.
   - Zero forbidden vendor names and zero personal paths/usernames in shipped code or copy.
