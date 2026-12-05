# `denial-apps` Companion Patch Spec — Localized Mouse Page Toggle (`en` + `zh-CN`)

`denial-apps` is maintained in a separate repository pinned by `settings/SOURCE_LOCK.json` (`denialwm/denial-apps`). This companion specification pairs with `0001-deniald-wire-sdk-complete-focus-follows-mouse-end-to.patch` so the GPUI Settings app exposes the **Focus follows mouse** toggle alongside pointer speed, acceleration, and natural scrolling.

## 1. Settings Model & Wire Client (`denial-apps`)

- Read `focus_follows_mouse` from `MouseConfiguration` in the settings snapshot (`mouse.focus_follows_mouse`).
- Forward `focus_follows_mouse` when sending `SettingsRequestKind::ConfigureMouse` so toggling speed, acceleration, or natural scrolling never clobbers the user's choice.

## 2. Mouse Page Row (GPUI Settings)

Add a standard switch row under the Mouse section:

- **Placement:** Below `Natural scrolling` on the Mouse page.
- **Behaviour:** Toggles `mouse.focus_follows_mouse` via `ConfigureMouse` with optimistic revision-checked update.
- **No-raise semantics & safety guards (compositor-enforced):**
  - Moving the pointer onto an app window transfers keyboard focus without raising the window.
  - Ignored while any pointer grab is active, a button is held, a drag/move/resize is running, a shell popup or exclusive layer-shell surface holds keyboard focus, the cursor is hidden after touch input, or the session is locked.

## 3. Localization Entries

### `en`
- **Title:** `Focus follows mouse`
- **Subtitle:** `Move keyboard focus to the window under the pointer without raising it`

### `zh-CN`
- **Title:** `焦点跟随鼠标`
- **Subtitle:** `将键盘焦点移至指针所在的窗口，但不将其置顶`
