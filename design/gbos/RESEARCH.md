# Googlebook OS shell field notes

[Open the single-file interactive study](../showcase.html) · [Native-size render](preview.png) · [Laptop render](laptop.png) · [Earlier palette studies](../palette-studies.html)

## Which shell is in the reference?

The supplied 1543 × 1600 image matches the **May 2026 Aluminium OS preview**. The strongest identifiers are the four folder positions, the 6:38 clock on Monday May 11, the 87% charging badge, the muted volume slider and the single contrast tile on the last row. All occur together in [Android Authority’s fifth screenshot](https://www.androidauthority.com/wp-content/uploads/2026/05/Aluminium-OS-Early-hands-on-leak-5.jpg). [9to5Google published another copy](https://9to5google.com/wp-content/uploads/sites/4/2026/05/aluminium-os-leak-2.jpg). Both reports cover the same leak, so they count as one visual source. [Android Authority’s report](https://www.androidauthority.com/google-aluminium-os-leak-3665979/) identifies an emulated build. The almost square display is a property of this capture.

The first pass mixed ChromeOS shelf conventions, Pixel phone controls and a guessed desktop layout. The reference has three distinct regions. The transparent strip at the top holds status and transient controls. The home surface owns the date, search widget, files and shortcuts. The opaque bottom strip is for launching and switching apps. The search widget is separate from the launcher. A large search field in the launcher alone cannot reproduce the desktop.

## What the neighbouring frames establish

These are individual frames from the [May gallery](https://www.androidauthority.com/google-aluminium-os-leak-3665979/). I compared them directly, including the empty desktop under the open panels. I did not infer animation timing from stills.

| Frame | Observation | Design decision |
| --- | --- | --- |
| [Home](https://www.androidauthority.com/wp-content/uploads/2026/05/Aluminium-OS-Early-hands-on-leak-1.jpg) | Date and search live in the left portion of the home grid. Folders and app groups have white labels with a fine dark shadow. | Keep the middle open. Lay out the home screen independently of the status controls. |
| [Widget picker](https://www.androidauthority.com/wp-content/uploads/2026/05/Aluminium-OS-Early-hands-on-leak-2.jpg) | A wide, two-pane sheet sits above the taskbar over a darkened desktop. | Reserve large sheets for browsing content. Quick Settings needs no full-screen scrim. |
| [Volume](https://www.androidauthority.com/wp-content/uploads/2026/05/Aluminium-OS-Early-hands-on-leak-3.jpg) | The sound page replaces the tile panel in the same corner, with a back arrow, output, input and effects. | Keep the current slider value when navigating back. |
| [Windows](https://www.androidauthority.com/wp-content/uploads/2026/05/Aluminium-OS-Early-hands-on-leak-4.jpg) | Window controls live in the window header and the background window retains its frame. | Keep the desktop status strip light. Preserve a separate app surface. |
| [Quick Settings](https://www.androidauthority.com/wp-content/uploads/2026/05/Aluminium-OS-Early-hands-on-leak-5.jpg) | Two level controls, mixed-width grid, contrasting tile states and no separate media or battery header. | Start on this state. Edit and Settings sit on the left. The power control sits on the right. |
| [Notifications](https://www.androidauthority.com/wp-content/uploads/2026/05/Aluminium-OS-Early-hands-on-leak-6.jpg) | The bell is selected independently. Stacked alerts and a silent section occupy the same right edge as Quick Settings. | Separate the bell and calendar. Give the notification panel its own height. |

## Dimensions and tones

These measurements are estimates in **source pixels** from the user’s image, with the origin in the top left. They are not Google specifications or Android density-independent pixels. The browser study uses this scale at native size. At smaller sizes the controls scale together while remaining attached to the appropriate screen edges.

| Element | Reference | Implementation target |
| --- | --- | --- |
| Status | Time starts near x 28. Status centres sit near y 51. Battery ends 28 px from the right. | White glyphs over a short top gradient. One small dark charging capsule. |
| Date and search | Date near (70, 172). Search from (45, 358) to (659, 414). | 56 px search pill with muted mark, microphone and visual-search glyphs. No prompt text at rest. |
| Folders | Centres near x 604 and 772 at y 158, then x 100 and 268 at y 572. | A repeatable column pitch near 168 px. |
| Quick Settings | x 1078–1515, y 101–682, corner radius about 41. | Width 437, height driven by content, horizontal inset 19. |
| Sliders | Tracks 38 high with the handles extending about 5 px past each side vertically. Brightness near 40%, volume at 0%. | Thin 4 px thumb with a clear gap on both sides. Keep the volume menu outside the track. |
| Settings grid | Top y 298. Four columns near 92 px with 10 px gaps. Each row about 65 px high. | A wide tile spans two cells and their gutter. Six wide tiles, four compact controls and one compact control on its own row. |
| Taskbar | Top near y 1534. Icons about 48 px on centres separated by 75 px. | The revised full-width shelf is 76 px tall. Icons stay 48 px wide on 70 px centres. A thin divider precedes unpinned apps. |
| Colours | Sampled from flat interior regions away from edges. | Panel #B8CBD9, inactive #DAE5EE, active #306681, shelf #F8F9FE. The plugin draws equivalent roles from its current colour scheme. |

The wallpaper matters. A straight diagonal gradient leaves the bottom right blue and erases the glass edge. The [vector study](prism.svg) uses two separate curves, a clipped colour field, an edge highlight and an independent grey-blue background. The wallpaper has no UI baked into it. The mockup uses Google Sans and Material Symbols, with each button, app and folder laid out separately.

## Where Material 3 applies

[Google’s Material 3 guide](https://developer.android.com/develop/ui/compose/designsystems/material3) defines the roles of colour, typography and shape. Dynamic colour derives light and dark schemes from a seed such as the wallpaper. In the plug-in, the tinted panel uses the current surface and primary colours. Active tiles pair the primary fill with its matching foreground colour. The web study fixes the colours for repeatable comparisons with the capture.

The [Material slider specification](https://m3.material.io/components/sliders/specs) is the component reference. The oversized tracks, end glyphs, handle gaps and the placement of the audio menu come from the May image. The tile shape also conveys state. Active tiles have visibly tighter corners than inactive pills, which leaves a cue when their tones are hard to distinguish.

[Android recommends a minimum 48 dp touch target](https://developer.android.com/develop/ui/compose/accessibility/api-defaults). The plug-in reserves 52 logical pixels for the radio icon, a separate label area and a 48-pixel row for each slider. The screenshot study scales the entire desktop and some small toolbar buttons with it. Its CSS dimensions should not be used as mobile touch guidance.

## What changed after the preview

* [September hands-on](https://9to5google.com/2026/09/21/googlebook-os-hands-on/) describes a Pixel-like drawer, top-right system controls and desktop widgets. The [October review](https://9to5google.com/2026/10/12/googlebook-os-review/) includes a [full desktop](https://9to5google.com/wp-content/uploads/sites/4/2026/10/Googlebook-OS-review-6.jpg), [dark controls](https://9to5google.com/wp-content/uploads/sites/4/2026/10/Googlebook-OS-review-1.jpg) and [tile editor](https://9to5google.com/wp-content/uploads/sites/4/2026/10/Googlebook-OS-review-2.jpg). The review device uses an Action button, a taskbar phone entry, a media indicator near the status icons and a denser grid. The layout is configurable. The screenshots do not establish a universal default tile order.
* [Google’s December update](https://blog.google/products-and-platforms/devices/googlebook/december-2026-update/) adds desk switching from the taskbar and drag between desks. The [release notes](https://support.google.com/product-documentation/answer/19021010?hl=en) provide a version check. This study retains the May visual target. It does not introduce a desks switcher just because the later version offers one.

## Behaviour checked against Google documentation

| Surface | Evidence | Consequence |
| --- | --- | --- |
| Settings | [Quick Settings help](https://support.google.com/googlebook/answer/16981128?hl=en) | Select the icon to toggle. Select the text for details. Edit supports adding, removing, reordering, resizing, undo and reset. Lock belongs in the power choices. |
| Taskbar | [Taskbar help](https://support.google.com/googlebook/answer/16976881?hl=en) and [Android desktop system bars](https://developer.android.com/design/ui/desktop/guides/system/system-bars) | Pins survive closing a window. Unpinned running apps follow the divider. Multiple windows share a chooser. The context menu is also available when an app is closed. |
| Home | [Home screen help](https://support.google.com/googlebook/answer/16976259?hl=en) | Users place widgets, files and app groups. The sample folder positions come from one setup. Shipping those folders on a user’s desktop would be wrong. |
| Alerts | [Notification help](https://support.google.com/googlebook/answer/17051558?hl=en) | A top-right target opens alerts. Dismiss individual items or clear the group. |
| Input | [Keyboard shortcuts](https://support.google.com/googlebook/answer/17200887?hl=en) and [pointer design](https://developer.android.com/design/ui/desktop/guides/interaction/pointer-interactions) | Action opens app search. Action + Q and Action + N address distinct panels. Right-click and dragging deserve independent tests. |
| Windowing | [Multitasking help](https://support.google.com/googlebook/answer/18265149?hl=en) and [Android desktop multitasking](https://developer.android.com/design/ui/desktop/guides/system/multi-task) | Distinguish maximised windows that respect the taskbar from immersive windows that cover it. Window controls remain separate from the taskbar. |

## Try the study

Open [showcase.html](../showcase.html) in a browser. It works offline as a single file. The editable [source page](index.html) loads the CSS, JavaScript, SVG and assets separately. Rebuild the standalone copy with `python3 design/gbos/build.py` from the repository root. Escape dismisses the panel or returns from a detail view. Q, N and / are local shortcuts for controls, notifications and search. The prototype uses plain keys to avoid intercepting OS shortcuts. Try changing volume and opening the three-dot menu, switching the theme using the final tile, or selecting the pencil and changing tile widths. Drag pinned icons to reorder them. Right-click a pinned icon to unpin it.

The page uses sample data. Settings, recording, power, notifications and app launches are in-memory demonstrations. Device access, authentication, actual recording, system power actions, the widget catalogue, virtual desk management and window management are outside the browser study. The Flutter plugin uses Denial services and native app identities. The visual target does not require pretending unsupported Google services exist.

## Revised taskbar

The extra 10 px of height gives the running marks and corner badges room without squeezing the icons. A focused application has a tinted background and a 23 px underline. Other open apps have an 8 px mark. The badge overlays the top corner so its count never moves the adjacent icon. On narrow screens the launcher stays put and the arrow buttons page through the apps.

In the web study, use the left and right arrow keys to move focus along the shelf. Hold Shift with either arrow to move a pinned app. Right-click an icon for its menu and middle-click to close an open sample app. The study starts with Chrome selected, Files and Notes open and a sample Gmail count.

## Differences in Denial

The Flutter shelf uses installed applications. Pin or unpin from the app menu, or drag a pin onto a different slot. A grouped app opens its window list and the scroll wheel cycles through its windows. Dragging running windows to a workspace still uses the window IDs. Pin order uses launcher IDs so a desktop entry and its window alias share one shelf slot.

The plug-in keeps Wi-Fi and Bluetooth in the first row. The pencil edits nine additional shortcuts backed by Denial services. Their order and compact sizes persist as `tiles` and `compact_tiles` in the `[quick_settings]` section of `material-you.toml`. The study allows editing the entire sample grid. The browser’s folders, Google app icons, fixed date, search widget and wallpaper are illustrative.

## Asset provenance

[Google Sans](https://github.com/google/fonts/tree/main/ofl/googlesans) is a Latin subset with its [SIL licence](assets/OFL-sans.txt). [Material Symbols Rounded](https://github.com/google/material-design-icons) is subset from the local typeface with [Apache 2.0](assets/Apache-2.0.txt). Run `python subset.py` here after adding icon names. Google app marks identify the sample apps in the study only, sourced from [Google’s product icon host](https://www.gstatic.com/images/branding/product/2x/calendar_2020q4_48dp.png). No publisher screenshots are bundled.
