import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter/material.dart';

import '../color/theme.dart';
import '../widgets/motion.dart';
import '../widgets/symbols.dart';

/// The windows of one app, live, over its place on the taskbar: point at one
/// to look at it on the desktop, click to go there, or close it from here.
class AppPillPreviewCard extends StatelessWidget {
  const AppPillPreviewCard({
    required this.windows,
    required this.appName,
    required this.reveal,
    required this.maxWidth,
    required this.originX,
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

  /// 0 hidden, 1 open.
  final Animation<double> reveal;

  /// More windows than fit in this scroll sideways.
  final double maxWidth;

  /// Where on the card's width, -1 to 1, the app's icon is: it grows from
  /// there.
  final double originX;
  final ValueChanged<ApplicationWindow> onActivate;
  final ValueChanged<ApplicationWindow> onMinimize;
  final ValueChanged<ApplicationWindow> onCloseWindow;
  final ValueChanged<ApplicationWindow?> onPeekWindow;
  final VoidCallback onEnterCard;
  final VoidCallback onExitCard;

  static const double tileWidth = 208;
  static const double thumbnailHeight = 118;
  static const double gap = 6;
  static const double padding = 8;
  static const double radius = 24;

  /// The card's width with [count] windows, before it has to scroll.
  static double widthOf(int count) =>
      count * tileWidth + (count - 1) * gap + 2 * padding;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return MouseRegion(
      onEnter: (_) => onEnterCard(),
      onExit: (_) {
        onPeekWindow(null);
        onExitCard();
      },
      child: AnimatedBuilder(
        animation: reveal,
        builder: (context, child) {
          final t = reveal.value;
          return Opacity(
            opacity: (t * 1.6).clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, 10 * (1 - t)),
              child: Transform.scale(
                scale: 0.9 + 0.1 * t,
                alignment: Alignment(originX, 1),
                child: child,
              ),
            ),
          );
        },
        child: Material(
          color: sys.panel,
          elevation: 6,
          shadowColor: Colors.black.withValues(alpha: 0.5),
          surfaceTintColor: Colors.transparent,
          borderRadius: BorderRadius.circular(radius),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(padding),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (i, window) in windows.indexed)
                    Padding(
                      key: ValueKey(window.id),
                      padding: EdgeInsets.only(left: i > 0 ? gap : 0),
                      child: _WindowPreviewTile(
                        window: window,
                        appName: appName,
                        onTap: () => window.active && !window.minimized
                            ? onMinimize(window)
                            : onActivate(window),
                        onClose: () => onCloseWindow(window),
                        onHoverChanged: (hover) =>
                            onPeekWindow(hover ? window : null),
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

class _WindowPreviewTile extends StatefulWidget {
  const _WindowPreviewTile({
    required this.window,
    required this.appName,
    required this.onTap,
    required this.onClose,
    required this.onHoverChanged,
  });

  final ApplicationWindow window;
  final String appName;
  final VoidCallback onTap;
  final VoidCallback onClose;
  final ValueChanged<bool> onHoverChanged;

  @override
  State<_WindowPreviewTile> createState() => _WindowPreviewTileState();
}

class _WindowPreviewTileState extends State<_WindowPreviewTile> {
  var _hover = false;

  void _hovered(bool hover) {
    setState(() => _hover = hover);
    widget.onHoverChanged(hover);
  }

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final sys = MaterialYouScope.of(context).sys;
    final window = widget.window;
    final title = window.title.trim().isEmpty
        ? widget.appName
        : window.title.trim();
    final corners = BorderRadius.circular(
      AppPillPreviewCard.radius - AppPillPreviewCard.padding,
    );

    return MouseRegion(
      cursor: services.linkCursor,
      onEnter: (_) => _hovered(true),
      onExit: (_) => _hovered(false),
      child: Semantics(
        button: true,
        selected: window.active,
        label: window.minimized ? '$title, minimized' : title,
        child: SpringValue(
          value: _hover ? 1 : 0,
          builder: (context, t, child) => Material(
            color: Color.alphaBlend(
              sys.onPanel.withValues(alpha: 0.1 * t.clamp(0.0, 1.0)),
              sys.control,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: corners,
              side: window.active && !window.minimized
                  ? BorderSide(color: sys.controlOn, width: 1.5)
                  : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: child,
          ),
          child: InkWell(
            splashFactory: NoSplash.splashFactory,
            hoverColor: Colors.transparent,
            onTap: widget.onTap,
            child: SizedBox(
              width: AppPillPreviewCard.tileWidth,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
                    child: Row(
                      children: [
                        SizedBox.square(
                          dimension: 16,
                          child: services.buildApplicationIcon(
                            context,
                            window.appId,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ExcludeSemantics(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.2,
                                color: sys.onPanel,
                                fontVariations: [
                                  FontVariation(
                                    'wght',
                                    window.active ? 620 : 500,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close window',
                          onPressed: widget.onClose,
                          style: IconButton.styleFrom(
                            fixedSize: const Size.square(28),
                            minimumSize: const Size.square(28),
                            padding: EdgeInsets.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            foregroundColor: sys.onPanel,
                          ),
                          icon: const Icon(Symbols.close, size: 16),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        height: AppPillPreviewCard.thumbnailHeight,
                        child: Opacity(
                          opacity: window.minimized ? 0.6 : 1,
                          child: IgnorePointer(
                            child: services.buildWindowPreview(
                              context,
                              window.id,
                            ),
                          ),
                        ),
                      ),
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
