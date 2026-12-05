/// The Bibata Modern cursor recoloured to the Material You scheme, as plain
/// data: which artwork each Denial cursor role uses, how its colours are
/// swapped, and the manifest Denial reads. Free of Flutter so it can be
/// tested.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';

import '../widgets/liquid_physics.dart';

/// Bumped whenever the artwork, the role table or the manifest layout
/// changes, so an installed theme with unchanged colours is still rebuilt.
const accentCursorFormat = 2;

/// How Denial lists the theme. Label and author together mark it as ours.
const accentCursorLabel = 'Material You';
const accentCursorAuthor = 'Bibata Modern by Abdulkaiz Khatri';

/// Bundled with this plugin; see `assets/cursors/bibata_modern/README.md`.
const accentCursorAssetRoot =
    'packages/denial_material_you/assets/cursors/bibata_modern';

/// Bibata's own frame delay for its animated cursors (`x11_delay`).
const accentCursorFrameDuration = Duration(milliseconds: 40);

/// A still cursor has one frame; Denial still wants a positive duration.
const _stillFrameDuration = Duration(seconds: 1);

/// Bibata draws on a 256 × 256 canvas; hotspots are given on that canvas.
const _canvas = 256;

/// One Denial cursor role drawn from Bibata Modern artwork.
final class AccentCursorRole {
  const AccentCursorRole(
    this.role,
    this.artwork, {
    required this.hotspotX,
    required this.hotspotY,
    this.frames = 1,
  });

  /// The `ShellCursorKind` name Denial's manifest uses.
  final String role;

  /// Bibata's cursor name: `name.svg`, or `name/name-01.svg`… when animated.
  final String artwork;

  /// Hotspot on Bibata's 256 px canvas.
  final int hotspotX, hotspotY;
  final int frames;

  bool get animated => frames > 1;

  String assetFor(int frame) => animated
      ? '$accentCursorAssetRoot/$artwork/$artwork-${_two(frame + 1)}.svg'
      : '$accentCursorAssetRoot/$artwork.svg';

  /// Where a rendered frame sits inside the installed theme.
  String pathFor(int frame) => '$role/${_two(frame)}.png';

  /// The hotspot in a [pixels]-wide rendering, always inside the image.
  ({int x, int y}) hotspotAt(int pixels) =>
      (x: _scale(hotspotX, pixels), y: _scale(hotspotY, pixels));
}

int _scale(int value, int pixels) =>
    (value * pixels / _canvas).floor().clamp(0, pixels - 1);

String _two(int value) => value.toString().padLeft(2, '0');

/// Every role Denial draws, with the same Bibata cursor Denial's own bundled
/// theme uses for it (`BIBATA_MODERN_ICE.md`), and Bibata's hotspots
/// (`config/build.toml`).
const accentCursorRoles = <AccentCursorRole>[
  AccentCursorRole('normal', 'left_ptr', hotspotX: 55, hotspotY: 17),
  AccentCursorRole('help', 'question_arrow', hotspotX: 42, hotspotY: 86),
  AccentCursorRole(
    'working',
    'left_ptr_watch',
    hotspotX: 55,
    hotspotY: 17,
    frames: 54,
  ),
  AccentCursorRole('text', 'xterm', hotspotX: 128, hotspotY: 128),
  AccentCursorRole('link', 'hand2', hotspotX: 114, hotspotY: 18),
  AccentCursorRole('busy', 'wait', hotspotX: 128, hotspotY: 128, frames: 54),
  AccentCursorRole('precision', 'crosshair', hotspotX: 128, hotspotY: 128),
  AccentCursorRole('handwriting', 'pencil', hotspotX: 46, hotspotY: 211),
  AccentCursorRole(
    'unavailable',
    'crossed_circle',
    hotspotX: 128,
    hotspotY: 128,
  ),
  AccentCursorRole(
    'verticalResize',
    'sb_v_double_arrow',
    hotspotX: 128,
    hotspotY: 128,
  ),
  AccentCursorRole(
    'horizontalResize',
    'sb_h_double_arrow',
    hotspotX: 128,
    hotspotY: 128,
  ),
  AccentCursorRole(
    'diagonalNwSeResize',
    'bd_double_arrow',
    hotspotX: 128,
    hotspotY: 128,
  ),
  AccentCursorRole(
    'diagonalNeSwResize',
    'fd_double_arrow',
    hotspotX: 128,
    hotspotY: 128,
  ),
  AccentCursorRole('move', 'move', hotspotX: 128, hotspotY: 128),
  AccentCursorRole('alternate', 'dnd-link', hotspotX: 100, hotspotY: 65),
  AccentCursorRole('person', 'person', hotspotX: 55, hotspotY: 17),
  AccentCursorRole('pin', 'pin', hotspotX: 55, hotspotY: 17),
];

/// Extended Xcursor / Wayland `cursor-shape-v1` roles bundled alongside
/// Denial's 17 core `ShellCursorKind` roles (ROADMAP §3.4 #3).
const accentCursorExtendedRoles = <AccentCursorRole>[
  AccentCursorRole('grab', 'grab', hotspotX: 128, hotspotY: 128),
  AccentCursorRole('grabbing', 'grabbing', hotspotX: 128, hotspotY: 128),
  AccentCursorRole('dnd-move', 'dnd-move', hotspotX: 55, hotspotY: 24),
  AccentCursorRole('dnd-copy', 'dnd-copy', hotspotX: 55, hotspotY: 24),
  AccentCursorRole('dnd-none', 'dnd-none', hotspotX: 55, hotspotY: 24),
  AccentCursorRole('col-resize', 'col-resize', hotspotX: 128, hotspotY: 128),
  AccentCursorRole('row-resize', 'row-resize', hotspotX: 128, hotspotY: 128),
  AccentCursorRole('zoom-in', 'zoom-in', hotspotX: 106, hotspotY: 106),
  AccentCursorRole('zoom-out', 'zoom-out', hotspotX: 106, hotspotY: 106),
  AccentCursorRole('context-menu', 'context-menu', hotspotX: 55, hotspotY: 24),
  AccentCursorRole('cell', 'cell', hotspotX: 128, hotspotY: 128),
];

/// Full cursor set combining Denial's 17 core roles with the 11 extended
/// Wayland/Xcursor shapes (28 roles total).
const accentCursorAllRoles = <AccentCursorRole>[
  ...accentCursorRoles,
  ...accentCursorExtendedRoles,
];

/// Canonical HiDPI physical pixel sizes for crisp fractional scaling (`1x`,
/// `1.33x`, `2x`, `2.67x` at 24 px logical).
const accentCursorHiDpiSizes = <int>[24, 32, 48, 64];

/// Maps standard Wayland `wp-cursor-shape-v1` / Xcursor shape names to their
/// bundled [AccentCursorRole].
AccentCursorRole? accentCursorRoleForWaylandName(String name) {
  final canonical = switch (name) {
    'default' || 'left_ptr' => 'normal',
    'xterm' => 'text',
    'pointer' || 'hand2' => 'link',
    'progress' || 'left_ptr_watch' => 'working',
    'wait' => 'busy',
    'crosshair' => 'precision',
    'not-allowed' || 'no-drop' || 'crossed_circle' => 'unavailable',
    'ns-resize' || 'sb_v_double_arrow' => 'verticalResize',
    'ew-resize' || 'sb_h_double_arrow' => 'horizontalResize',
    'nwse-resize' || 'bd_double_arrow' => 'diagonalNwSeResize',
    'nesw-resize' || 'fd_double_arrow' => 'diagonalNeSwResize',
    'all-scroll' || 'fleur' => 'move',
    'alias' || 'dnd-link' => 'alternate',
    'question_arrow' => 'help',
    _ => name,
  };
  for (final role in accentCursorAllRoles) {
    if (role.role == canonical) return role;
  }
  return null;
}

/// The colours and size one installed theme is drawn with. Colours are ARGB;
/// alpha is ignored.
final class AccentCursorSpec {
  const AccentCursorSpec({
    required this.body,
    required this.outline,
    required this.spinner,
    required this.pixels,
  });

  /// OLED-black body and spinner backing with the dark scheme's primary
  /// as the edge: it reads on light and dark windows alike.
  factory AccentCursorSpec.fromPrimary({
    required int primary,
    required int pixels,
  }) => AccentCursorSpec(
    body: oledBlack,
    outline: primary,
    spinner: oledBlack,
    pixels: pixels,
  );

  /// Generates [AccentCursorSpec]s across all [accentCursorHiDpiSizes]
  /// (`24, 32, 48, 64` px) for fractional HiDPI displays.
  static List<AccentCursorSpec> hiDpiSpecs({required int primary}) => [
    for (final px in accentCursorHiDpiSizes)
      AccentCursorSpec.fromPrimary(primary: primary, pixels: px),
  ];

  static const oledBlack = 0xFF000000;

  /// [a]'s colours mixed toward [b]'s; the size is [b]'s.
  static AccentCursorSpec lerp(
    AccentCursorSpec a,
    AccentCursorSpec b,
    double t,
  ) => AccentCursorSpec(
    body: lerpOklab(a.body, b.body, t),
    outline: lerpOklab(a.outline, b.outline, t),
    spinner: lerpOklab(a.spinner, b.spinner, t),
    pixels: b.pixels,
  );

  final int body, outline, spinner;

  /// Longest edge of every frame, in physical pixels.
  final int pixels;

  /// Names the theme's directory: Denial requires a SHA-256 there.
  String get digest => sha256
      .convert(
        utf8.encode(
          jsonEncode([
            accentCursorFormat,
            hex(body),
            hex(outline),
            hex(spinner),
            pixels,
          ]),
        ),
      )
      .toString();

  String get themeId => 'imported:$digest';

  /// Swaps Bibata's placeholder fills for this spec's colours in one pass,
  /// so a colour that happens to equal another placeholder is left alone.
  String recolor(String svg) => svg.replaceAllMapped(_placeholder, (match) {
    return switch (match[0]!.toUpperCase()) {
      '#00FF00' => hex(body),
      '#0000FF' => hex(outline),
      _ => hex(spinner),
    };
  });

  @override
  bool operator ==(Object other) =>
      other is AccentCursorSpec &&
      other.body & 0xFFFFFF == body & 0xFFFFFF &&
      other.outline & 0xFFFFFF == outline & 0xFFFFFF &&
      other.spinner & 0xFFFFFF == spinner & 0xFFFFFF &&
      other.pixels == pixels;

  @override
  int get hashCode => Object.hash(
    body & 0xFFFFFF,
    outline & 0xFFFFFF,
    spinner & 0xFFFFFF,
    pixels,
  );
}

final _placeholder = RegExp('#(?:00FF00|0000FF|FF0000)', caseSensitive: false);

/// `#RRGGBB` for an ARGB colour.
String hex(int argb) =>
    '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// One frame of an installed theme: which artwork frame of its role, in
/// which colours, shown for how long.
///
/// While [from] is set, [colours] is pouring in over it: they cover the
/// artwork within [front] pixels of the role's hotspot, [from] the rest,
/// with a soft edge and a sheen riding it.
typedef AccentCursorFrame = ({
  int artwork,
  AccentCursorSpec colours,
  AccentCursorSpec? from,
  double front,
  Duration duration,
});

/// A theme to install: its folder name and every role's frames, in
/// [accentCursorRoles] order.
final class AccentCursorPlan {
  AccentCursorPlan._(this.digest, this.pixels, this.frames, this.length);

  /// The settled cursor: one still frame per role, the spinners spinning.
  factory AccentCursorPlan.still(AccentCursorSpec spec) =>
      AccentCursorPlan._(spec.digest, spec.pixels, [
        for (final role in accentCursorRoles)
          [
            for (var frame = 0; frame < role.frames; frame++)
              (
                artwork: frame,
                colours: spec,
                from: null,
                front: 0.0,
                duration: role.animated
                    ? accentCursorFrameDuration
                    : _stillFrameDuration,
              ),
          ],
      ], Duration.zero);

  /// The new colours pouring out from each cursor's hotspot over the old
  /// ones, the front driven by a critically damped spring so it is seen to
  /// travel and settles without a snap. Every still role plays the pour once
  /// and holds the last frame; the spinners keep spinning while it pours.
  /// [timeScale] is Denial's animation speed setting.
  factory AccentCursorPlan.pour(
    AccentCursorSpec from,
    AccentCursorSpec to, {
    double timeScale = 1,
  }) {
    assert(from.pixels == to.pixels);
    final progress = pourProgress();
    final step = _pourStep * timeScale;
    double progressAt(Duration time) {
      final index = time.inMicroseconds / step.inMicroseconds;
      final i = index.floor();
      if (i >= progress.length - 1) return 1;
      return progress[i] + (progress[i + 1] - progress[i]) * (index - i);
    }

    AccentCursorFrame frame(
      AccentCursorRole role,
      int artwork,
      double t,
      Duration duration,
    ) => (
      artwork: artwork,
      colours: to,
      from: t >= 1 ? null : from,
      front: t >= 1 ? 0.0 : t * pourReach(role, to.pixels),
      duration: duration,
    );

    final frames = [
      for (final role in accentCursorRoles)
        if (role.animated)
          [
            for (var f = 0; f < role.frames; f++)
              frame(
                role,
                f,
                progressAt(accentCursorFrameDuration * f),
                accentCursorFrameDuration,
              ),
          ]
        else
          [
            for (var i = 1; i < progress.length; i++)
              // The last frame holds as long as Denial allows; the settled
              // theme replaces this one long before it loops.
              frame(
                role,
                0,
                progress[i],
                i == progress.length - 1 ? _holdDuration : step,
              ),
          ],
    ];
    final digest = sha256
        .convert(
          utf8.encode(
            jsonEncode([
              'pour-front',
              accentCursorFormat,
              from.digest,
              to.digest,
              timeScale.toStringAsFixed(3),
            ]),
          ),
        )
        .toString();
    return AccentCursorPlan._(
      digest,
      to.pixels,
      frames,
      step * (progress.length - 1),
    );
  }

  /// Names the theme's folder: Denial requires a SHA-256 there.
  final String digest;
  final int pixels;
  final List<List<AccentCursorFrame>> frames;

  /// How long the pour runs before the still theme should take over.
  final Duration length;

  String get themeId => 'imported:$digest';

  /// Where a frame sits inside the installed theme.
  String pathFor(int role, int frame) =>
      '${accentCursorRoles[role].role}/${_two(frame)}.png';

  /// Denial's version-1 cursor manifest (`theme.json`).
  Map<String, Object> manifest() => {
    'version': 1,
    'id': themeId,
    'label': accentCursorLabel,
    'author': accentCursorAuthor,
    'sourceFormat': 'svg',
    'roles': {
      for (var r = 0; r < accentCursorRoles.length; r++)
        accentCursorRoles[r].role: {
          'size': {'width': pixels, 'height': pixels},
          'frames': [
            for (var f = 0; f < frames[r].length; f++)
              {
                'path': pathFor(r, f),
                'durationMicroseconds': frames[r][f].duration.inMicroseconds,
                'hotspot': {
                  'x': accentCursorRoles[r].hotspotAt(pixels).x,
                  'y': accentCursorRoles[r].hotspotAt(pixels).y,
                },
              },
          ],
        },
    },
  };
}

/// Sampling step of the pour: 50 frames a second.
const _pourStep = Duration(milliseconds: 20);

/// Just under Denial's one-minute limit for a frame.
const _holdDuration = Duration(seconds: 59);

/// The pour front's progress from 0 to 1: a critically damped spring
/// (Denial's slide-out tuning), sampled every [_pourStep] until it rests.
/// Ends on exactly 1. The level spring Denial uses for bar fills settles in
/// a fifth of a second, too quick to see on a 2 px cursor edge.
List<double> pourProgress() {
  final spring = LiquidTuning.slideOut()..target = 1;
  final dt = _pourStep.inMicroseconds / Duration.microsecondsPerSecond;
  final samples = <double>[0];
  while (!spring.resting(0.004) && samples.length < 100) {
    spring.step(dt);
    // Only ever forward: the colour never runs past its target or back.
    samples.add(math.max(samples.last, spring.value.clamp(0.0, 1.0)));
  }
  samples[samples.length - 1] = 1;
  return samples;
}

/// Width of the pour front's soft edge, in pixels.
double pourSoftness(int pixels) => pixels * 0.3;

/// How far the front travels from [role]'s hotspot: past the farthest
/// corner by the soft edge, so the last of the old colour is gone.
double pourReach(AccentCursorRole role, int pixels) {
  final h = role.hotspotAt(pixels);
  final x = math.max(h.x + 0.5, pixels - h.x - 0.5);
  final y = math.max(h.y + 0.5, pixels - h.y - 0.5);
  return math.sqrt(x * x + y * y) + pourSoftness(pixels);
}

/// Denial's version-1 cursor manifest (`theme.json`) for the settled
/// cursor in [spec]'s colours.
Map<String, Object> accentCursorManifest(AccentCursorSpec spec) =>
    AccentCursorPlan.still(spec).manifest();

/// Mixes two sRGB colours in Oklab, so a pour between opposite hues passes
/// through a living colour instead of grey mud.
int lerpOklab(int a, int b, double t) {
  if (t <= 0) return a | 0xFF000000;
  if (t >= 1) return b | 0xFF000000;
  final x = _toOklab(a), y = _toOklab(b);
  return _fromOklab([for (var i = 0; i < 3; i++) x[i] + (y[i] - x[i]) * t]);
}

double _toLinear(int channel) {
  final c = channel / 255;
  return c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4) * 1.0;
}

int _fromLinear(double c) {
  final v = c <= 0.0031308 ? c * 12.92 : 1.055 * math.pow(c, 1 / 2.4) - 0.055;
  return (v * 255).round().clamp(0, 255);
}

List<double> _toOklab(int argb) {
  final r = _toLinear(argb >> 16 & 0xFF);
  final g = _toLinear(argb >> 8 & 0xFF);
  final b = _toLinear(argb & 0xFF);
  final l = _cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
  final m = _cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
  final s = _cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  return [
    0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
    1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
    0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
  ];
}

int _fromOklab(List<double> lab) {
  final l = math.pow(lab[0] + 0.3963377774 * lab[1] + 0.2158037573 * lab[2], 3);
  final m = math.pow(lab[0] - 0.1055613458 * lab[1] - 0.0638541728 * lab[2], 3);
  final s = math.pow(lab[0] - 0.0894841775 * lab[1] - 1.2914855480 * lab[2], 3);
  final r = 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s;
  final g = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s;
  final b = -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s;
  return 0xFF000000 |
      _fromLinear(r.clamp(0.0, 1.0)) << 16 |
      _fromLinear(g.clamp(0.0, 1.0)) << 8 |
      _fromLinear(b.clamp(0.0, 1.0));
}

double _cbrt(double x) =>
    x < 0 ? -math.pow(-x, 1 / 3).toDouble() : math.pow(x, 1 / 3).toDouble();
