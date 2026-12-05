# 02 — Quick Settings: converged, liquid glass

Handoff for rebuilding the Quick Settings shade in `plugin/denial_material_you`. This
records the design settled with the user on 2026-11-26. Where it disagrees with
`HANDOFF.md` on Quick Settings, this document wins; everything else in
`HANDOFF.md` still stands.

## Sources

| What | Where |
|---|---|
| Live prototype (the reference) | `design/quick-settings/prototype.html` (+ `ember.jpg`). Also published at https://claude.ai/artifact/SqMVqhacZ9ScvVsghRprDJ (private to the owner). The file has no `<!doctype>` (the artifact host adds one); it still opens directly in Chromium. |
| Motion recipe | `denial-dev/docs/LIQUID_MOTION.md` (spring table below is copied from it) |
| Glass rules | `denial-dev/docs/GLASS_UI_DESIGN_SKILL.md`, and the Tinted Glass lens in `design/converge/app.js` (`const LG`) |
| Current implementation | `lib/src/panels/quick_settings.dart`, `qs_hero.dart`, `qs_tiles.dart`, `qs_media.dart`, `qs_details.dart`, `qs_math.dart` (`QsLayoutMetrics`); `lib/src/widgets/liquid_physics.dart`, `liquid_slider.dart`, `water_reveal.dart`, `glass.dart`, `motion.dart`, `wavy_progress.dart` |

The prototype is HTML, CSS and JS. Every number below is taken from it. Port
behaviour and numbers, not code.

## What the user decided

1. **Keep the current layout.** The user likes the shipped shade and how it
   mixes macOS Control Center with Material: two wide connection tiles on the
   left, two tall liquid sliders on the right, a 3×2 grid of icon-over-label
   toggles, the media card at the bottom. Earlier redesigns (even tiles, round
   buttons, "on now" strip, bento) were rejected.
2. **Converge.** One panel on phone, tablet, desktop and handheld. Only its
   size, entry point, corner treatment and input change. The contents and their
   order never change.
3. **Liquid motion everywhere.** Springs only, born and gone as a bead, values
   pour, input tugs the body, no opacity fades.
4. **Real liquid glass on the surface.** Refraction at the edges, scheme tint,
   a rim light that follows the pointer, glass-on-glass modules, glossy fills.
5. **Pull-out, and a smooth two-step pull.** The shade can be dragged out of its
   trigger. With two-step on (phone, tablet), dragging moves the panel smoothly and
   continuously between compact and expanded, both directions, following the
   finger. Nothing may cross or overlap during that drag, and the buttons must
   not be squashed much.
6. **Android borrows are optional flags**, not defaults: status lines under
   toggle labels, a tinted media player, and two-step pull.

## Layout per device

Same anatomy everywhere. Numbers are logical px.

| | Desktop | Tablet | Phone | Handheld |
|---|---|---|---|---|
| Opens from | status pill in the top bar | right half of the status bar | right half of the status bar | menu button, or a drag in from the right edge |
| Panel | flyout, `top 44`, `right 8` | sheet attached to the top, `right 16` | full width sheet attached to the top | side panel attached to the right edge, full height |
| Width | 384 in the prototype; keep `QsLayoutMetrics.panelWidth` (392) | 420 | screen width (390) | 380 |
| Max height | screen − bar − 8 (548 at 600) | 584 | 740 | full (scrolls) |
| Corners (TL TR BR BL) | 28 28 28 28 | 0 0 32 32 | 0 0 32 32 | 28 0 0 28 |
| Connection tile height | 64 | 74 | 74 | 74 |
| Toggle tile min height | 76 | 86 | 86 | 86 |
| Slider width | 60 | 64 | 64 | 64 |
| Input | mouse: hover layers | touch | touch | pad: one glass focus drop |
| Bead anchor | centre of the status pill | centre of the status icons | centre of the status icons | middle of the right edge |

Measure the anchor from the right and top edges, not the left. The trigger
keeps those distances while the frame resizes.

### Anatomy (top to bottom)

- **Header.** Title is the profile name (`Desktop`, `Tablet`, `Handheld`),
  26 px, weight 500, width 92%. The subtitle is the power mode (`Power saver` or
  `Balanced`). Settings, Lock and Power icon buttons sit on the right.
  On the phone the title is the clock (52 px, weight 300, width 60%,
  tabular) with `date · power mode` under it; the status bar clock grows into
  it.
- **Top block.** A grid `1fr | slider | slider`, two rows of tile height, gap 10.
  Wi-Fi tile on row 1 and Bluetooth tile on row 2, both in column 1. Each tile
  has a separate toggle area and chevron area (38 px, divided by a hairline).
  Brightness and volume are tall vertical sliders spanning both rows, with the
  percentage at the top and the icon at the bottom.
- **Toggles.** A 3×2 grid, gap 10: Do not disturb, Dark theme, Appearance /
  Touch mode, Power saver, Sound output. Each has a 38 px icon bubble above
  a 12 px label. Appearance is a launcher, not a toggle; Sound output cycles the
  output device.
- **Media card.** 56 px art, title, artist, a 3 px progress line, and
  prev / play / next. Play is 48 px.
- **Handle** (phone and tablet only). It is a grip used to put the panel away.
  With two-step pull on, it becomes `More` / `Less`.

## Liquid glass surface

The shade is a shell surface: glass. Text sits on modules, not straight on a
busy backdrop.

- **Body.** The background is primary at 9% over glass `#2a1a14` at 58%. The
  backdrop gets the lens, then blur 12, saturate 1.8 and brightness 1.02. Light
  theme (when Dark theme is off) uses glass `#fff6f1` at 74%. Never let text
  contrast drop below the readability floor from `HANDOFF.md`.
- **Inner light.** An inset top highlight (1 px, white 24%), an inset bottom
  shade (2 px, black 22%) and an inner glow (26 px, primary 12%). The outer
  shadow is `0 22 48 −14`, black 65%.
- **Lens (refraction).** A displacement map per shape. Inside a bevel of
  `clamp(min(r·1.1, min(w,h)/2), 8, 40)` px from the edge, displace inward
  along the edge normal by `(1 − depth/bevel)^2.2`. The scale is
  `clamp(min(r, min(w,h)/2)·1.5, 18, 64)`. Colour split: red and green at
  that scale, blue at 1.12×, screen-blended. Corners use their own radius, so
  attached sheets refract on their free edges. Regenerate the map when the size
  changes. While animating, quantise the size to 12 px and cache it. In
  Flutter this needs a fragment shader on the backdrop. Check what the SDK's
  Flutter and Impeller versions support before committing. Fall back to blur
  only.
- **Rim light.** A 1.3 px ring with a conic gradient: bright at its angle, faint
  at ±50%, clear between. The angle points from the panel centre to the
  pointer, with intensity `clamp(1.1 − dist/900, .35, 1)`. With no pointer for
  2.5 s, or on handheld, it drifts at 14°/s with intensity .55. Updates at
  about 30 fps are enough. `_SpecularRimPainter` in `glass.dart` is the place.
- **Modules on the glass.** Tiles, toggle tiles, slider tracks and the media
  card are white at 8% (13% on hover; 52% and 68% in light theme), with a
  1 px top highlight. This is glass on glass, not opaque brown.
- **Gloss on fills.** Every filled shape gets a specular gradient: white 30% at
  the top, clear at 46%, a faint dark at the bottom. Add an inset top
  highlight (1 px, white 60%) and an inset bottom shade (6 px). This covers lit
  tiles, lit icon bubbles, play and the selected row in lists.
- **Slider fill.** A vertical gradient `#FFD9BF → #FFB68A (28%) → #F29A63`.
  Horizontal sliders get the same gradient, brightest at the leading edge.

## Motion

Springs only. Stiffness k and damping ratio ζ, from `LIQUID_MOTION.md`. Use
`LiquidSpring` from `liquid_physics.dart`. A retarget keeps velocity.

| Spring | k | ζ | Used for |
|---|---|---|---|
| slideIn | 520 | 0.74 | device frame resize; leading edges of the switcher and focus drop; two-step release |
| growIn | 230 | 0.6 | bead to shape; contents growing in; detail page; trailing edges |
| growOut | 420 | 1 | shape back to bead; contents leaving |
| level | 300 | 0.8 | slider pour; water reveal; panel height |
| surface | 340 | 0.2 | slider slosh |
| stretch | 520 | 0.42 | press tug; slider step kick; play button shape; wave amplitude |
| grab | 620 | 0.82 | slider widening under the finger |

### Open and close

- **Body geometry (not a clip).** The real shape changes, so the lens and rim
  follow it. Start as a 44 px bead at the anchor. Let `g` be the grow spring.
  - **Desktop, tablet and phone:** width reaches full early
    (`smoothstep(0, .38, g)`), while height tracks `g`, so the bottom edge leads
    like a curtain.
  - **Handheld:** the same with the axes swapped, so the left edge leads.
  - **Corners:** each radius goes from 22 to its final value.
  - **Overshoot** (`g > 1`) stretches the body along the pull: height ×0.3 for
    sheets, width ×0.35 on handheld, plus a few px across.
- **Contents stay put.** They are laid out at their final positions and are
  never scaled with the body. The body reveals them.
- **Contents are revealed by the edge.** Each block (header, tiles, sliders,
  toggles, media, handle) grows as the leading edge passes over it: target
  `smoothstep(top, bottom + 6, edgeY)` on growIn, scale `0.6 → 1`, and it
  drops 16 px into place (on handheld it slides 18 px from the right). It is
  invisible below 2%. Once `g` reaches 1, everything targets 1.
- **Close.** Contents go first: every block shrinks to its bead on growOut.
  110 ms later the body shrinks back into the 44 px bead at the anchor. Hide the
  bead when `g < .01`.

### Pull-out gesture

- **Zones.**
  - **Phone and tablet:** the status bar. Once the panel is open, also its handle
    or grip.
  - **Desktop:** press on the status pill.
  - **Handheld:** the last 36 px of the right edge while the panel is closed.
- **Finger is direct.** `g = g0 + drag / pullLength`, where pullLength is 420
  on phone, 380 on tablet and 300 on desktop and handheld. It moves on the
  first sample; there is no slop. Velocity is blended 0.6 old + 0.4 new.
- **Past full:** rubber band, `28 · (1 − 1/(1 + p/60))` px for a pull of `p`
  px past the end.
- **Release.**
  - **Decision:** if `g > .5`, open unless velocity < −2.2/s. If `g ≤ .5`,
    open only if velocity > 2.2/s. Open uses growIn and close uses growOut,
    both keeping the finger's velocity.
- **Tap** (moved < 4 px): toggles open/closed with the normal open/close motion.
  After a real drag, swallow the click that follows. Prevent text selection and
  page scroll on these zones.

### Two-step pull (phone and tablet, when enabled)

An accordion. Nothing changes order, so nothing can cross. An earlier version
morphed a row of round toggles into the grid, and the elements collided
mid-drag. Do not go back to that.

- **Expansion `E`.** `0` is compact and `1` is expanded.
- **Compact.** Header; the top block with tile rows at 90% height (on touch,
  74 → 67, so the sliders shorten to match); the media card; `More`. The toggle
  grid has height 0.
- **Driving `E`.**
  - **Top block:** row height = `lerp(0.9·h, h, E)`. It grows in place.
  - **Toggle grid:** height = `naturalHeight · E` and top margin
    `lerp(−10, 0, E)`, clipped while `E < 1`.
  - **Toggle rows:** each row grows into the opening gap, one after the other.
    Row `i` uses `s = smoothstep(.42i, .42i + .58, E)`, scale `lerp(.86, 1, s)`
    from its top edge, and is invisible below 2%. Do not squash further than
    0.86; the user asked for this.
  - **Media and handle:** they only move down, as normal layout follows.
  - **Panel height:** the content height, plus rubber past either end. Span =
    `toggleGridHeight + 10 + 2·(h − 0.9h)`.
- **Drag.**
  - **Where:** on the handle, the header (not its buttons) or empty panel
    space. `E = E0 + dy / span` with the rubber band past 0 and 1, so the
    bottom edge stays under the finger in both directions.
  - **Release:** if `E > .5`, go to 1 unless velocity < −1.6/s. If `E ≤ .5`, go
    to 1 only if velocity > 1.6/s. Use slideIn.
- **One swipe from closed.** Opening from the status bar starts at `E = 0`.
  Once `g` hits 1, any further drag drives `E`, so one long swipe opens and then
  expands.
- **Tap** on `More` or `Less` toggles `E` on slideIn.
- **Ownership.** The toggles are driven by `E` alone. Do not also run the
  open/close reveal or the bead cascade on them. In the prototype, both systems
  wrote the same scale, the "gone" state stuck, and the rows stayed invisible.

### Sliders (values pour)

Extend `liquid_slider.dart`, which already follows the recipe.

- **Level.** The level spring pours from the old value to the new one. The
  minimum fill is the slider's thickness, so the icon always sits in liquid.
- **Surface.** The surface spring targets `clamp(levelSpeedPx · 0.05, ±14)`
  px, so the middle bulges while moving. A tilt ripple of `0.4 · bulge ·
  sin(26t)` rides on it. A glint (2 px, white 75%) follows the surface curve
  3.5 px inside it.
- **Finger.** The finger sets the value directly and the springs take over at
  release. Finger velocity decays by `pow(0.02, dt)` while the finger rests,
  so the surface rings when it stops.
- **Hold.** Width +14% on the grab spring, and the rim brightens to a 1.5 px
  ring.
- **Rubber past the ends.** Same formula as the pull. The body stretches along
  the slider, thinning 3% per 10 px of stretch, up to 4.5%.
- **Step input** (keys, pad). ±0.10 per step, with a stretch kick of 240 px/s
  toward the change, or 520 px/s at either end.
- **Text painted twice.** Ink colour over the track, and the on-primary colour
  clipped to the fill. No opacity layers.

### Toggles (water reveal)

- **Fill.** Toggling floods the primary fill from the press point: a circle
  grows to cover the tile (150% of the box) on the level spring. Turning off
  drains it back to the same point. For keys and pad, flood from the centre.
- **Text painted twice.** The lit layer is a copy of the content in on-colours,
  clipped by the same circle.
- **Shape.** Toggle icon bubbles morph from radius 19 to 12 as they fill. The
  connection-tile bubble goes from 20 to 14.
- **Existing code.** `WaterFillSurface` (`water_reveal.dart`) pours from the
  bottom or blooms from the centre. Add a press-origin mode.

### Everything else

- **Tug on press.** Kick the stretch spring at 320 px/s; scale X by
  `1 + x·0.0016` and Y by `1 − x·0.0028`. It applies to tiles, toggles, icon
  buttons, play, the handle, list rows and the trigger. `Squash` in `motion.dart`
  is the place.
- **Play button.** Radius 24 when paused and 14 when playing, on stretch.
- **Detail pages** (Wi-Fi, Bluetooth).
  - **Open:** the page grows as a circle from the chevron's centre (growIn,
    up to 150%) over a frosted layer (glass at 62%, blur 22). Its rows then grow
    in from beads, delayed by `60 ms + 0.55 ms` per px of distance from the
    chevron.
  - **Back:** rows leave first; 90 ms later the circle shrinks back into the
    chevron (growOut).
- **Device change** (switcher, or a real profile change).
  1. The panel closes into its bead.
  2. After 260 ms the frame resizes on slideIn.
  3. 300 ms later the new panel opens from the new anchor.
- **Handheld focus.**
  - **Shape:** one glass drop, not a ring. It uses the lens, brightness 1.12,
    a 2 px primary rim and a top highlight, with 4 px padding around the target
    and radius `min(24, h/2)`.
  - **Movement:** each of its four edges is a spring. The edge moving toward the
    target uses slideIn and the trailing edge uses growIn, so it stretches
    while travelling.
  - **Controls:** arrows move it to the nearest control in that direction (score
    = distance along + 2.2 × distance across). A selects; on a slider, A grabs
    it and the arrows then step it. B goes back, then closes.
- **Media wave** (tinted player only). Amplitude springs (stretch) to 3.2 px
  while playing and to 0 when paused. Phase 7 rad/s, wavelength about 31 px.
  `WavyProgress` already exists.

## Android borrows (settings, off by default)

- **Status lines.** A second 11 px line under each toggle label, primary when
  on. The texts are:
  - Do not disturb: `Until 08:00` or `Off`.
  - Dark theme: `On` or `Off`.
  - Appearance: `Wallpaper colours`.
  - Touch mode: `Bigger targets` or `Off`.
  - Power saver: `About 6 h left` or `Off`.
  - Sound output: the current device name.
  When switched on, the lines grow in from beads.
- **Tinted player.**
  - **Card:** takes its gradient from the album art (prototype: `#2b2f6e →
    #5a4aa8 → #a8668f` with a pink glow at the top right). Primary becomes the
    art's light tone.
  - **Output chip:** at the top right, showing the output device; tapping it
    cycles devices.
  - **Bottom row:** elapsed time, wavy progress, total time, play.
- **Two-step pull.** As described above. On desktop and handheld it has no
  effect.

## Must not regress

- No opacity fades anywhere. Things grow, drain, pour or morph.
- Nothing overlaps another control mid-transition.
- Contents never shrink with the glass body and are never cut off on the
  left. The body grows in a way that reveals them.
- A drag must not end with a click that undoes it.
- A pull must not select text or scroll the page behind it.
- Reduced motion settles every spring at once.

## Open questions for the user

1. The header title is the profile name. Is that what `Desktop` in the current
   build means, or should it be the battery level?
2. The brightness bar is empty with no number in the current build (no
   backlight?). Hide brightness where it can't be set, or show it disabled?
3. Which Android borrows should ship on by default, if any?
4. Touch mode is in the toggle grid on every device. On phone and handheld,
   touch-sized targets are always on. Should that slot show something else
   there?

## Done when

- [ ] Each device opens from its own anchor and follows the table above.
- [ ] The glass refracts its edges, the rim light follows the pointer, and
      modules are translucent with gloss on fills (or the blur-only fallback is
      documented).
- [ ] The pull-out follows the finger, rubber-bands past full, and settles by
      position and flick.
- [ ] Two-step pull drags continuously both ways with no overlap, and the tiles
      are never squashed below 0.86.
- [ ] Sliders pour and slosh and are drawn twice; toggles flood from the press
      point.
- [ ] Device change, detail pages and open/close all follow the bead order.
- [ ] Golden or widget tests cover the springs' end states and the two-step
      `E = 0`, `0.5`, `1` layouts (no overlapping rects at 0.5).
