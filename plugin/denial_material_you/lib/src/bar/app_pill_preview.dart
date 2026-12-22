import 'dart:typed_data';

import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/scheme.dart' show GlassTier;
import '../color/theme.dart';
import '../widgets/glass.dart';
import '../widgets/motion.dart';

/// Pluggable live window preview builder (e.g. Track B `ShellWindowPreview`
/// zero-copy texture or `dmy-daemon` screencopy thumbnail). When null, the
/// hover card renders a clean glass thumbnail placeholder with the app icon.
typedef WindowPreviewWidgetBuilder = Widget Function(
  BuildContext context,
  int windowId,
);

final windowPreviewBuilderProvider = Provider<WindowPreviewWidgetBuilder?>(
  (_) => null,
);

/// Optional screencopy PNG/JPEG thumbnail bytes indexed by `windowId`,
/// populated by `dmy-daemon` (`capture.rs`) when connected.
final windowThumbnailBytesProvider = Provider<Map<int, Uint8List>>(
  (_) => const {},
);

/// Compact glass hover preview card that sprouts beneath an `AppPill` after
/// `380 ms` of hover, listing each window in the app group with live thumbnail,
/// title, `Close (×)` button, click-to-focus/minimize, and hover-to-peek.
class AppPillPreviewCard extends ConsumerWidget {
  const AppPillPreviewCard({
    required this.windows,
    required this.appName,
    required this.onActivate,
    required this.onMinimize,
    required this.onCloseWindow,
    required this.onPeekWindow,
    required this.onExitCard,
    required this.onEnterCard,
    super.key,
  });

  final List<ApplicationWindow> windows;
  final String appName;
  final ValueChanged<ApplicationWindow> onActivate;
  final ValueChanged<ApplicationWindow> onMinimize;
  final ValueChanged<ApplicationWindow> onCloseWindow;
  final ValueChanged<ApplicationWindow?> onPeekWindow;
  final VoidCallback onEnterCard;
  final VoidCallback onExitCard;

  static const double tileWidth = 196.0;
  static const double thumbnailHeight = 110.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final previewBuilder = ref.watch(windowPreviewBuilderProvider);
    final thumbnails = ref.watch(windowThumbnailBytesProvider);
    final shown = windows.take(4).toList(growable: false);

    return MouseRegion(
      onEnter: (_) => onEnterCard(),
      onExit: (_) {
        onPeekWindow(null);
        onExitCard();
      },
      child: SpringValue(
        from: 0.86,
        value: 1.0,
        spring: LiquidSprings.growIn,
        builder: (context, scale, child) => Transform.scale(
          scale: scale.clamp(0.75, 1.08),
          alignment: Alignment.topCenter,
          child: child,
        ),
        child: GlassBox(
          tier: GlassTier.panel,
          solidFill: MaterialYouScope.of(context).sys.panel,
          radius: 22,
          shadow: true,
          padding: const EdgeInsets.all(10),
          child: Material(
            type: MaterialType.transparency,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < shown.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  _WindowPreviewTile(
                    window: shown[i],
                    appName: appName,
                    previewBuilder: previewBuilder,
                    thumbnailBytes: thumbnails[shown[i].id],
                    onTap: () {
                      if (shown[i].active && !shown[i].minimized) {
                        onMinimize(shown[i]);
                      } else {
                        onActivate(shown[i]);
                      }
                    },
                    onClose: () => onCloseWindow(shown[i]),
                    onHoverChanged: (hover) =>
                        onPeekWindow(hover ? shown[i] : null),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WindowPreviewTile extends StatefulWidget {
  const _WindowPreviewTile({
    required this.window,
    required this.appName,
    required this.previewBuilder,
    required this.thumbnailBytes,
    required this.onTap,
    required this.onClose,
    required this.onHoverChanged,
  });

  final ApplicationWindow window;
  final String appName;
  final WindowPreviewWidgetBuilder? previewBuilder;
  final Uint8List? thumbnailBytes;
  final VoidCallback onTap;
  final VoidCallback onClose;
  final ValueChanged<bool> onHoverChanged;

  @override
  State<_WindowPreviewTile> createState() => _WindowPreviewTileState();
}

class _WindowPreviewTileState extends State<_WindowPreviewTile> {
  var _hover = false;

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final dark = scheme.brightness == Brightness.dark;
    final w = widget.window;
    final title = w.title.trim().isEmpty ? widget.appName : w.title.trim();

    Widget preview;
    if (widget.previewBuilder case final builder?) {
      preview = builder(context, w.id);
    } else if (widget.thumbnailBytes case final bytes?) {
      preview = Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true);
    } else {
      preview = DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              scheme.onSurface.withValues(alpha: dark ? 0.12 : 0.08),
              scheme.primary.withValues(alpha: dark ? 0.10 : 0.07),
            ],
          ),
        ),
        child: Center(
          child: SizedBox.square(
            dimension: 36,
            child: services.buildApplicationIcon(context, w.appId),
          ),
        ),
      );
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) {
        setState(() => _hover = true);
        widget.onHoverChanged(true);
      },
      onExit: (_) {
        setState(() => _hover = false);
        widget.onHoverChanged(false);
      },
      child: Squash(
        scaleX: 0.025,
        scaleY: 0.035,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Container(
            width: AppPillPreviewCard.tileWidth,
            decoration: BoxDecoration(
              color: scheme.onSurface.withValues(
                alpha: _hover ? (dark ? 0.14 : 0.11) : (dark ? 0.08 : 0.06),
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: w.active
                    ? scheme.primary.withValues(alpha: 0.55)
                    : scheme.onSurface.withValues(alpha: 0.10),
                width: w.active ? 1.2 : 0.75,
              ),
            ),
            padding: const EdgeInsets.all(8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    SizedBox.square(
                      dimension: 16,
                      child: services.buildApplicationIcon(context, w.appId),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelMedium?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: w.active
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                    if (_hover)
                      InkWell(
                        onTap: widget.onClose,
                        splashFactory: NoSplash.splashFactory,
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: scheme.errorContainer.withValues(
                              alpha: 0.85,
                            ),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.close_rounded,
                            size: 13,
                            color: scheme.onErrorContainer,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    height: AppPillPreviewCard.thumbnailHeight,
                    child: preview,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
