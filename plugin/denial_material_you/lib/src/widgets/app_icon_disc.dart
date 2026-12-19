import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'google_icon_pack.dart';
import 'icon_shape.dart';

/// An app icon cut to a circle, as on Googlebook: square and round icons fill
/// the whole disc, other shapes sit on a white one.
///
/// The shape is read once from the painted icon and remembered for the
/// session, so it works for every icon format Denial can draw.
class AppIconDisc extends StatefulWidget {
  const AppIconDisc({
    required this.id,
    required this.size,
    required this.icon,
    this.plateShape = 'circle',
    this.tintPlateColor,
    super.key,
  });

  /// What the shape is remembered under; one per distinct icon.
  final String id;
  final double size;
  final Widget icon;

  /// Plate style: `circle`, `squircle`, `rounded`, `bare`, or `tinted`.
  final String plateShape;

  /// Backing fill used when [plateShape] is `tinted`.
  final Color? tintPlateColor;

  @override
  State<AppIconDisc> createState() => _AppIconDiscState();
}

class _AppIconDiscState extends State<AppIconDisc> {
  static final _shapes = <String, IconShape>{};
  static const _sample = 48;
  static const _retry = Duration(milliseconds: 80);

  /// Looks at a painted icon before giving up on it. Icons load after their
  /// tile's first frame, and ones scrolled out of view aren't painted yet.
  static const _maxBlankReads = 40;

  final _picture = GlobalKey();
  Timer? _timer;
  var _blankReads = 0;
  IconShape? _lastRead;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(covariant AppIconDisc oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) {
      _blankReads = 0;
      _lastRead = null;
      _schedule();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _schedule() {
    _timer?.cancel();
    if (_shapes.containsKey(widget.id) ||
        matchGoogleIconRole(widget.id) != null) {
      return;
    }
    _timer = Timer(_retry, () => unawaited(_read()));
  }

  Future<void> _read() async {
    final id = widget.id;
    IconShape? shape;
    ui.Image? image;
    try {
      final boundary = _picture.currentContext?.findRenderObject();
      if (boundary is RenderRepaintBoundary) {
        image = await boundary
            .toImage(pixelRatio: _sample / widget.size)
            .timeout(const Duration(seconds: 1));
        final data = await image.toByteData();
        if (data != null && image.width == image.height) {
          shape = readIconShape(data.buffer.asUint8List(), image.width);
        }
      }
    } on Object {
      // Not painted yet.
    } finally {
      image?.dispose();
    }
    if (!mounted || id != widget.id) return;
    // Believe a picture once two reads in a row agree: an icon that is still
    // decoding shows a stand-in first.
    final settled =
        shape != null &&
        shape.background == _lastRead?.background &&
        shape.scale == _lastRead?.scale;
    _lastRead = shape;
    if (!settled && ++_blankReads < _maxBlankReads) return _schedule();
    setState(() => _shapes[id] = shape ?? IconShape.fallback);
  }

  @override
  Widget build(BuildContext context) {
    final packIcon = buildGooglePackIcon(id: widget.id, size: widget.size);
    if (packIcon != null) {
      final Widget clippedPack = switch (widget.plateShape) {
        'bare' => ClipOval(child: packIcon),
        'squircle' => ClipPath(
          clipper: ShapeBorderClipper(
            shape: ContinuousRectangleBorder(
              borderRadius: BorderRadius.circular(widget.size * 0.44),
            ),
          ),
          child: packIcon,
        ),
        'rounded' => ClipRRect(
          borderRadius: BorderRadius.circular(widget.size * 0.24),
          child: packIcon,
        ),
        _ => ClipOval(child: packIcon),
      };
      return SizedBox.square(dimension: widget.size, child: clippedPack);
    }

    if (widget.plateShape == 'bare') {
      return SizedBox.square(
        dimension: widget.size,
        child: Padding(
          padding: EdgeInsets.all(widget.size * 0.04),
          child: widget.icon,
        ),
      );
    }

    final known = _shapes[widget.id];
    final shape = known ?? IconShape.fallback;
    final tinted = widget.plateShape == 'tinted';
    final bg = tinted
        ? (widget.tintPlateColor ??
              Theme.of(context).colorScheme.primaryContainer)
        : Color(shape.background);
    final inner = ColoredBox(
      color: bg,
      child: Transform.scale(
        scale: tinted ? (shape.scale * 0.88).clamp(0.55, 1.0) : shape.scale,
        child: Transform.translate(
          offset: Offset(shape.dx, shape.dy) * widget.size,
          child: RepaintBoundary(key: _picture, child: widget.icon),
        ),
      ),
    );

    final Widget clipped = switch (widget.plateShape) {
      'squircle' => ClipPath(
        clipper: ShapeBorderClipper(
          shape: ContinuousRectangleBorder(
            borderRadius: BorderRadius.circular(widget.size * 0.44),
          ),
        ),
        child: inner,
      ),
      'rounded' => ClipRRect(
        borderRadius: BorderRadius.circular(widget.size * 0.24),
        child: inner,
      ),
      _ => ClipOval(child: inner),
    };

    return SizedBox.square(dimension: widget.size, child: clipped);
  }
}
