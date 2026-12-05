# Upstream Denial PR Series (`denialwm/denial`, base `upstream/dev` `f80a66be`)

All five PRs in Track B are exported as clean, self-contained `git format-patch` series against Denial's `upstream/dev` (`f80a66be`). Each PR preserves Denial's stock defaults 100% when no plugin overrides the extension point.

| PR | Directory | Scope | Verification |
|---|---|---|---|
| **PR 1** | `pr1-shell-palette/` | `@ExtensionPoint(zeroOrOne) ShellPalette`, `ShellThemeData.resolvedGeneratedColorScheme`, `denial_desktop` fallback wiring + companion `plugin/denial_material_you_palette/` | `dart analyze lib` PASS (0 issues) in `denial_flutter_sdk`, `denial_desktop`, and `denial_material_you_palette` |
| **PR 2** | `pr2-focus-follows-mouse/` | `focus_follows_mouse: bool = false` in `protocol/denial.fbs`, Rust/Dart wire codegen, compositor no-raise pointer-enter routing with grab/popup/layer/lock guards, Dart `DenialInputDeviceCapabilities` + `setMouseFocusFollowsMouse`, `denial-apps` `en` + `zh-CN` toggle spec | `cargo test --features kms --bin deniald mouse_update` PASS (2/2); `dart analyze lib` PASS (0 issues) in `denial_flutter_sdk` |
| **PR 3** | `pr3-window-frame-margins/` | `ShellWindowFrameEnvironment` + `ShellWindowFrame.marginsFor` / `maximizedMarginsFor`, `window_management.rs` / `handlers.rs` initial floating top clamp below `work_area.loc.y + frame.top`, `window_layout.rs` per-edge `FrameMargins { top, right, bottom, left }` | `cargo test --features kms --bin deniald frame_margins` PASS (1/1); `initial_floating_location` PASS (1/1); `dart analyze lib` PASS (0 issues) in `denial_flutter_sdk` & `denial_desktop` |
| **PR 4** | `pr4-window-preview/` | `ShellWindowServices.buildWindowPreview(BuildContext, int windowId, {BoxFit fit = BoxFit.contain})` backed by zero-copy `WindowSurfaceTree` engine textures | `dart analyze lib` PASS (0 issues) in `denial_flutter_sdk` & `denial_desktop` |
| **PR 5** | `pr5-mobile-convergence/` | `packages/denial_flutter_sdk/lib/mobile.dart` (`ShellMobileShade`, `ShellMobileHome`, `ShellHomeWidget`, `ShellRecentsCardChrome`, presentation-only `ShellLockFace` keeping PAM/polkit/fingerprint security 100% in core, and guarded `ShellTrackpadServices` on `ShellServices`) + `denial_desktop` fallback wiring | `dart analyze lib` PASS (0 issues) in `denial_flutter_sdk` & `denial_desktop` |

## Applying a Patch

```bash
git -C /path/to/denial checkout -b pr1-shell-palette upstream/dev
git -C /path/to/denial am /path/to/denial-material-you/upstream-prs/pr1-shell-palette/*.patch
```
