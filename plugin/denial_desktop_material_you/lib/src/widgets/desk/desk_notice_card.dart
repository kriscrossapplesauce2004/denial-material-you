import 'dart:async';

import 'package:denial_flutter_sdk/input.dart';
import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/rendering.dart' show AppIconImage;
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../../state/desk_session.dart';
import '../../state/reference_shell_controller.dart';
import '../google/google_look.dart';
import '../google/google_motion.dart';
import '../overview/overview_card_label.dart' show windowApplicationProvider;
import 'desk_button.dart';
import 'desk_text.dart';

/// What the phone says when a monitor comes or goes: one card near the thumb,
/// with the two things wanted next. It leaves by itself, or by a swipe.
class DeskNoticeLayer extends ConsumerStatefulWidget {
  const DeskNoticeLayer({super.key});

  @override
  ConsumerState<DeskNoticeLayer> createState() => _DeskNoticeLayerState();
}

class _DeskNoticeLayerState extends ConsumerState<DeskNoticeLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shown = AnimationController.unbounded(
    vsync: this,
  );
  Timer? _leave;

  /// The card on screen, which outlives its notice by the way out.
  DeskNotice? _card;
  DeskMonitor? _monitor;
  double _drag = 0;

  /// A card about an app left on the desk is of no use hours later.
  static const Duration _stale = Duration(minutes: 10);

  @override
  void initState() {
    super.initState();
    _shown.addStatusListener((status) {
      if (status == AnimationStatus.completed && _shown.value < 0.5) {
        setState(() => _card = null);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _follow();
    });
  }

  @override
  void dispose() {
    _leave?.cancel();
    _shown.dispose();
    super.dispose();
  }

  /// Locked, or behind the shade, a card would come and go unseen.
  bool get _seen {
    final shell = ref.read(referenceShellProvider);
    return !shell.lockLayerVisible && !shell.quickSettingsEngaged;
  }

  void _follow() {
    final session = ref.read(deskSessionProvider);
    final notice = session.notice;
    if (notice == null || !_seen) {
      _leave?.cancel();
      if (_card != null) _spring(0);
      return;
    }
    if (identical(notice, _card) && _shown.value > 0) return;
    if (notice is DeskLeft &&
        DateTime.now().difference(notice.at) > _stale) {
      ref.read(deskSessionProvider.notifier).dismissNotice();
      return;
    }
    setState(() {
      _card = notice;
      _monitor = session.monitor;
      _drag = 0;
    });
    _spring(1);
    _leave?.cancel();
    _leave = Timer(
      Duration(seconds: notice is DeskConnected && notice.known ? 5 : 9),
      _dismiss,
    );
  }

  void _spring(double to) => springControllerTo(
    _shown,
    to,
    GoogleSprings.standard,
    still: MediaQuery.disableAnimationsOf(context),
  );

  void _dismiss() => ref.read(deskSessionProvider.notifier).dismissNotice();

  @override
  Widget build(BuildContext context) {
    ref.listen(deskSessionProvider, (_, _) => _follow());
    ref.listen(
      referenceShellProvider.select(
        (shell) => shell.lockLayerVisible || shell.quickSettingsEngaged,
      ),
      (_, _) => _follow(),
    );
    final card = _card;
    if (card == null) return const SizedBox.shrink();
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        // Clear of the gesture pill.
        padding: EdgeInsets.fromLTRB(12, 0, 12, bottom + 36),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: AnimatedBuilder(
            animation: _shown,
            builder: (context, child) {
              final t = _shown.value;
              return Transform.translate(
                offset: Offset(0, (1 - t) * 72 + _drag),
                child: Opacity(
                  opacity: (t * (1 - _drag / 160)).clamp(0.0, 1.0),
                  child: child,
                ),
              );
            },
            child: ShellInputRegion(
              debugLabel: 'Desk notice',
              child: GestureDetector(
                onVerticalDragUpdate: (details) => setState(
                  () => _drag = (_drag + details.delta.dy).clamp(0, 160),
                ),
                onVerticalDragEnd: (details) {
                  if (_drag > 40 || (details.primaryVelocity ?? 0) > 400) {
                    _dismiss();
                  } else {
                    setState(() => _drag = 0);
                  }
                },
                child: Semantics(
                  container: true,
                  liveRegion: true,
                  onDismiss: _dismiss,
                  child: switch (card) {
                    DeskConnected() => _Connected(
                      monitor: _monitor,
                      onDone: _dismiss,
                    ),
                    DeskLeft(:final window) => _Left(
                      window: window,
                      onDone: _dismiss,
                    ),
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.leading,
    required this.title,
    required this.note,
    required this.onDone,
    required this.actions,
  });

  final Widget leading;
  final String title;
  final String note;
  final VoidCallback onDone;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SizedBox.square(dimension: 44, child: leading),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: deskText(
                          context,
                          scheme.onSurface,
                          17,
                          weight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        note,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: deskText(context, scheme.onSurfaceVariant, 14),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                DeskButton(
                  label: context.l10n.polkitClose,
                  icon: Icons.close_rounded,
                  tone: DeskButtonTone.plain,
                  onTap: onDone,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              spacing: 8,
              children: [
                for (final action in actions) Expanded(child: action),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 24, color: scheme.onPrimaryContainer),
    );
  }
}

class _Connected extends ConsumerWidget {
  const _Connected({required this.monitor, required this.onDone});

  final DeskMonitor? monitor;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.read(deskSessionProvider.notifier);
    final app = ref.watch(
      referenceShellProvider.select((shell) => shell.foregroundWindow),
    );
    final devices = ref.watch(
      inputDeviceCapabilitiesProvider.select((state) => state.capabilities),
    );
    final pointer = devices.hasMouse || devices.hasTouchpad;
    return _Card(
      leading: const _Badge(Icons.desktop_windows_rounded),
      title: monitor?.name ?? 'Monitor connected',
      note: monitor?.name == null ? 'Your desktop is on it' : 'Your desktop is ready',
      onDone: onDone,
      actions: [
        if (app != null) _moveApp(context, ref, app),
        DeskButton(
          label: 'Use phone as trackpad',
          icon: Icons.touch_app_rounded,
          text: app == null ? 'Use phone as trackpad' : 'Trackpad',
          // With a mouse there, the app is the likelier wish.
          tone: pointer || app != null
              ? DeskButtonTone.tonal
              : DeskButtonTone.filled,
          onTap: session.openTrackpad,
        ),
      ],
    );
  }

  Widget _moveApp(BuildContext context, WidgetRef ref, DenialWindow app) {
    final name =
        ref.watch(windowApplicationProvider(app.appId)).name ??
        localizedWindowTitle(context, app);
    return DeskButton(
      label: '${context.l10n.moveToMonitor}, $name',
      icon: Icons.open_in_new_rounded,
      // Names of apps are too long for half a card.
      text: 'Move app',
      tone: DeskButtonTone.filled,
      onTap: () {
        onDone();
        ref.read(referenceShellProvider.notifier).moveToDesk(app);
      },
    );
  }
}

class _Left extends ConsumerWidget {
  const _Left({required this.window, required this.onDone});

  final DenialWindow window;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(windowApplicationProvider(window.appId));
    final name = app.name ?? localizedWindowTitle(context, window);
    return _Card(
      leading: app.icon != null
          ? _Badge(app.icon!)
          : AppIconImage(iconPath: app.iconPath),
      title: name,
      note: 'Pick up where you left off',
      onDone: onDone,
      actions: [
        DeskButton(
          label: 'Continue in $name',
          text: 'Continue on phone',
          icon: Icons.smartphone_rounded,
          tone: DeskButtonTone.filled,
          onTap: () {
            onDone();
            final controller = ref.read(referenceShellProvider.notifier);
            final now = ref
                .read(referenceShellProvider)
                .windowByObjectId(window.objectId);
            if (now != null) controller.focusWindow(now);
          },
        ),
      ],
    );
  }
}
