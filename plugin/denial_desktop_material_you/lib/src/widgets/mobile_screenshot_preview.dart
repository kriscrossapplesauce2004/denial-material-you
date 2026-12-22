import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ColorScheme, Icons;

import 'package:denial_flutter_sdk/environment.dart';
import 'package:denial_flutter_sdk/input.dart';
import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/platform.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/tokens.dart';

import '../state/reference_shell_controller.dart';
import 'edge_panel_layer.dart';
import 'google/google_look.dart';
import 'google/google_motion.dart';

/// The files deniald writes screenshots to.
final screenshotFilesProvider = Provider<ScreenshotFiles>((ref) {
  final environment = ref.watch(startupEnvironmentProvider);
  final chosen = environment['DENIAL_SCREENSHOT_DIR'] ?? '';
  final home = environment['HOME'] ?? '';
  return ScreenshotFiles(
    chosen.isNotEmpty
        ? chosen
        : home.isEmpty
        ? null
        : '$home/Pictures/Screenshots',
  );
});

class ScreenshotFiles {
  const ScreenshotFiles(this.directory);

  /// Null when it cannot be known.
  final String? directory;

  static final RegExp _name = RegExp(r'^Screenshot-(\d+)-(\d{3})(-\d+)?\.png$');

  /// The last bytes of a finished PNG.
  static const List<int> _end = [
    0x49,
    0x45,
    0x4E,
    0x44,
    0xAE,
    0x42,
    0x60,
    0x82,
  ];

  /// The screenshot taken at [since] or after, once deniald has written all
  /// of it: it is still being encoded when the shell hears of it. Null when
  /// none comes.
  Future<File?> taken(
    DateTime since, {
    Duration limit = const Duration(seconds: 6),
    Duration every = const Duration(milliseconds: 120),
  }) async {
    final directory = this.directory;
    if (directory == null) return null;
    for (var waited = Duration.zero; waited <= limit; waited += every) {
      final file = await _newest(directory, since);
      if (file != null && await _finished(file)) return file;
      await Future<void>.delayed(every);
    }
    return null;
  }

  Future<File?> _newest(String directory, DateTime since) async {
    File? newest;
    var latest = since.millisecondsSinceEpoch;
    try {
      await for (final entry in Directory(directory).list()) {
        final match = _name.firstMatch(entry.uri.pathSegments.last);
        if (entry is! File || match == null) continue;
        final at = int.parse(match[1]!) * 1000 + int.parse(match[2]!);
        if (at >= latest) {
          latest = at;
          newest = entry;
        }
      }
    } on FileSystemException {
      return null;
    }
    return newest;
  }

  Future<bool> _finished(File file) async {
    try {
      final length = await file.length();
      if (length <= _end.length) return false;
      final opened = await file.open();
      try {
        await opened.setPosition(length - _end.length);
        final tail = await opened.read(_end.length);
        for (var i = 0; i < _end.length; i++) {
          if (tail[i] != _end[i]) return false;
        }
        return true;
      } finally {
        await opened.close();
      }
    } on FileSystemException {
      return false;
    }
  }

  Future<bool> delete(File file) async {
    try {
      await file.delete();
      return true;
    } on FileSystemException {
      return false;
    }
  }
}

/// The screenshot just taken, in the corner for a few seconds: a tap enlarges
/// it, a swipe puts it away, and one taken by accident can go at once. It
/// never shows over the lock screen.
class MobileScreenshotPreview extends ConsumerStatefulWidget {
  const MobileScreenshotPreview({super.key});

  @override
  ConsumerState<MobileScreenshotPreview> createState() =>
      _MobileScreenshotPreviewState();
}

class _MobileScreenshotPreviewState
    extends ConsumerState<MobileScreenshotPreview>
    with TickerProviderStateMixin {
  static const Duration _stay = Duration(seconds: 5);
  static const double _margin = 16;
  static const double _bottom = 72;
  static const double _button = 48;

  /// 0 away past the left edge, 1 in its corner.
  late final AnimationController _shown = AnimationController.unbounded(
    vsync: this,
  );

  /// 0 in the corner, 1 enlarged.
  late final AnimationController _large = AnimationController.unbounded(
    vsync: this,
  );
  late final Listenable _motion = Listenable.merge([_shown, _large]);
  late final StreamSubscription<DenialShellActionEvent> _actions;
  Timer? _leave;

  File? _file;
  ImageProvider? _image;
  double _aspect = 0.45;
  bool _open = false;
  bool _enlarged = false;

  /// Counts the screenshots, so a slow one never replaces a later one.
  int _taken = 0;

  @override
  void initState() {
    super.initState();
    _actions = ref.read(denialBridgeProvider).shellActions.listen((event) {
      if (event.action == DenialShellAction.screenshotCaptured) {
        unawaited(_captured());
      }
    });
  }

  @override
  void dispose() {
    unawaited(_actions.cancel());
    _leave?.cancel();
    _shown.dispose();
    _large.dispose();
    super.dispose();
  }

  bool get _still => MediaQuery.disableAnimationsOf(context);

  Future<void> _captured() async {
    final turn = ++_taken;
    _forget();
    if (ref.read(referenceShellProvider).locked) return;
    final files = ref.read(screenshotFilesProvider);
    // The name's clock was read a moment before the shell heard of it.
    final file = await files.taken(
      DateTime.now().subtract(const Duration(seconds: 1)),
    );
    if (file == null || !mounted || turn != _taken) return;
    final size = MediaQuery.sizeOf(context);
    final image = ResizeImage(
      FileImage(file),
      width: (size.width * 0.8 * MediaQuery.devicePixelRatioOf(context))
          .round(),
      policy: ResizeImagePolicy.fit,
    );
    double? aspect;
    final stream = image.resolve(createLocalImageConfiguration(context));
    final decoded = Completer<void>();
    final listener = ImageStreamListener(
      (info, _) {
        aspect = info.image.width / info.image.height;
        info.dispose();
        if (!decoded.isCompleted) decoded.complete();
      },
      onError: (_, _) {
        if (!decoded.isCompleted) decoded.complete();
      },
    );
    stream.addListener(listener);
    await decoded.future;
    stream.removeListener(listener);
    if (!mounted ||
        turn != _taken ||
        aspect == null ||
        ref.read(referenceShellProvider).locked) {
      return;
    }
    setState(() {
      _file = file;
      _image = image;
      _aspect = aspect!;
      _open = true;
      _enlarged = false;
    });
    _shown.value = 0;
    _large.value = 0;
    springControllerTo(_shown, 1, GoogleSprings.standard, still: _still);
    _waitToLeave();
  }

  void _waitToLeave() {
    _leave?.cancel();
    _leave = Timer(_stay, _dismiss);
  }

  /// Gone at once, as when another screenshot is taken or the phone locks.
  void _forget() {
    _leave?.cancel();
    _shown.stop();
    _large.stop();
    if (_file == null) return;
    setState(() {
      _file = null;
      _image = null;
      _open = false;
      _enlarged = false;
    });
  }

  void _dismiss() {
    _leave?.cancel();
    if (!mounted || !_open) return;
    setState(() => _open = false);
    if (_still) {
      _forget();
      return;
    }
    _shown
        .animateTo(
          0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeInCubic,
        )
        .whenComplete(() {
          if (mounted && !_open) _forget();
        });
  }

  void _enlarge(bool large) {
    setState(() => _enlarged = large);
    springControllerTo(
      _large,
      large ? 1 : 0,
      GoogleSprings.standard,
      still: _still,
    );
    large ? _leave?.cancel() : _waitToLeave();
  }

  Future<void> _delete() async {
    final file = _file;
    if (file == null) return;
    await ref.read(screenshotFilesProvider).delete(file);
    _dismiss();
  }

  void _drag(DragUpdateDetails details, double width) {
    _leave?.cancel();
    _shown.stop();
    _shown.value = math.min(1, _shown.value + details.delta.dx / width);
  }

  void _dragEnd(DragEndDetails details) {
    if (_shown.value < 0.7 || details.velocity.pixelsPerSecond.dx < -500) {
      _dismiss();
      return;
    }
    springControllerTo(_shown, 1, GoogleSprings.standard, still: _still);
    _waitToLeave();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(referenceShellProvider.select((state) => state.locked), (
      _,
      locked,
    ) {
      if (!locked) return;
      _taken++;
      _forget();
    });
    final image = _image;
    if (image == null) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final insets = MediaQuery.paddingOf(context);
        // As wide as a thumb and never taller than a third of the screen.
        final smallWidth = math.min(
          size.shortestSide * 0.24,
          size.height * 0.32 * _aspect,
        );
        final largeWidth = math.min(
          size.width * 0.8,
          size.height * 0.72 * _aspect,
        );
        final small = Rect.fromLTWH(
          _margin,
          size.height -
              insets.bottom -
              _bottom -
              _button -
              8 -
              smallWidth / _aspect,
          smallWidth,
          smallWidth / _aspect,
        );
        final large = Rect.fromCenter(
          center: Offset(size.width / 2, size.height * 0.46),
          width: largeWidth,
          height: largeWidth / _aspect,
        );
        final tones = GoogleLook.of(context);
        return KeyboardRide(
          clearance: _enlarged ? double.maxFinite : _bottom,
          child: AnimatedBuilder(
            animation: _motion,
            builder: (context, picture) {
              final grown = _large.value;
              final rect = Rect.lerp(small, large, grown)!;
              final away = (1 - _shown.value) * -(small.right + _margin);
              final scrim =
                  grown.clamp(0.0, 1.0) * _shown.value.clamp(0.0, 1.0);
              return Stack(
                children: [
                  if (scrim > 0)
                    Positioned.fill(
                      child: ShellInputRegion(
                        debugLabel: 'Screenshot, enlarged',
                        active: _enlarged && _open,
                        pointerPolicy: ShellPointerPolicy.fullScene,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _enlarge(false),
                          child: ColoredBox(
                            color: ShellMediaColors.darkness.withValues(
                              alpha: 0.72 * scrim,
                            ),
                          ),
                        ),
                      ),
                    ),
                  Positioned.fromRect(
                    rect: rect.shift(Offset(away, 0)),
                    child: ShellInputRegion(
                      debugLabel: 'Screenshot preview',
                      active: _open,
                      pointerPolicy: ShellPointerPolicy.childBounds,
                      child: Semantics(
                        button: true,
                        image: true,
                        label: 'Screenshot',
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _enlarge(!_enlarged),
                          onHorizontalDragUpdate: _enlarged
                              ? null
                              : (details) =>
                                    _drag(details, small.right + _margin),
                          onHorizontalDragEnd: _enlarged ? null : _dragEnd,
                          child: DecoratedBox(
                            position: DecorationPosition.foreground,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                16 + 12 * grown,
                              ),
                              border: Border.all(
                                width: 3,
                                color: tones.surfaceContainerHighest,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(
                                16 + 12 * grown,
                              ),
                              child: picture,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: rect.left + away,
                    top: rect.bottom + 8,
                    child: ShellInputRegion(
                      debugLabel: 'Screenshot delete',
                      active: _open,
                      pointerPolicy: ShellPointerPolicy.childBounds,
                      child: _DeleteButton(tones: tones, onPressed: _delete),
                    ),
                  ),
                ],
              );
            },
            child: Image(
              image: image,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              gaplessPlayback: true,
            ),
          ),
        );
      },
    );
  }
}

class _DeleteButton extends StatelessWidget {
  const _DeleteButton({required this.tones, required this.onPressed});

  final ColorScheme tones;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final label = context.l10n.clipboardDelete;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: tones.surfaceContainerHighest,
            shape: const StadiumBorder(),
          ),
          child: SizedBox(
            height: 48,
            child: Padding(
              padding: const EdgeInsets.only(left: 14, right: 18),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: tones.onSurface,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: ShellText.base.copyWith(
                      color: tones.onSurface,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
