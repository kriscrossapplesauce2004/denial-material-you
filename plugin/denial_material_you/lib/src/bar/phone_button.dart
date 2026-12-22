import 'package:denial_flutter_sdk/applications.dart' show appLauncherProvider;
import 'package:denial_flutter_sdk/models.dart' show DenialWindow;
import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../apps/app_catalog.dart';
import '../apps/app_menu.dart';
import '../color/theme.dart';
import '../widgets/menu.dart';
import 'bar_math.dart';
import 'phone_link.dart';
import 'shelf.dart' show ShelfUtilityButton;

/// The phone button: what is open on the phone, one click from this screen;
/// the window here, one click from the phone; and the phone as a trackpad.
class ShelfPhoneButton extends ConsumerWidget {
  const ShelfPhoneButton({required this.monitorId, super.key});

  final int monitorId;

  /// More than this is what the phone's own recents are for.
  static const _most = 6;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sys = MaterialYouScope.of(context).sys;
    final link = ref.watch(phoneLinkProvider);
    // A menu lives in the root overlay and may outlast this button.
    final read = ProviderScope.containerOf(context).read;
    final beside = link?.monitorId != null;
    return ShellMenuAnchor(
      debugLabel: 'Phone menu',
      alignmentOffset: const Offset(0, -8),
      onOpen: () => ref.read(phoneLinkProvider.notifier).refresh(),
      menuChildren: [
        if (beside)
          ..._beside(context, ref, read, link!)
        else if (link?.phoneView ?? false)
          MenuEntry(
            'Switch to phone view',
            Icons.smartphone_rounded,
            () => read(phoneLinkProvider.notifier).showPhone(),
          )
        else
          // Nothing to press: say what it takes.
          const MenuHeading('With phone mode on, your phone shows up here'),
      ],
      builder: (context, menu, _) => ShelfUtilityButton(
        label: 'Phone',
        width: ShelfMetrics.phoneWidth,
        radius: ShelfMetrics.phoneRadius,
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
        child: Icon(Icons.phone_android_rounded, size: 22, color: sys.onShelf),
      ),
    );
  }

  List<Widget> _beside(
    BuildContext context,
    WidgetRef ref,
    T Function<T>(ProviderListenable<T>) read,
    PhoneLink link,
  ) {
    final phone = link.monitorId!;
    final apps = ref.watch(phoneAppsProvider);
    final desk = apps.desk;
    return [
      if (apps.phone.isNotEmpty) ...[
        const MenuHeading('Bring from phone'),
        for (final window in apps.phone.take(_most))
          _AppEntry(
            window: window,
            onPressed: () => moveWindowTo(read, window, monitorId),
          ),
        const Divider(),
      ],
      if (desk != null)
        MenuEntry(
          'Send ${windowAppName(ref, desk)} to phone',
          Icons.install_mobile_rounded,
          () => moveWindowTo(read, desk, phone),
        ),
      MenuEntry(
        link.trackpad ? 'Close the trackpad' : 'Use phone as trackpad',
        Icons.touch_app_rounded,
        () => read(phoneLinkProvider.notifier).toggleTrackpad(),
      ),
    ];
  }
}

/// What the app of [window] is called.
String windowAppName(WidgetRef ref, DenialWindow window) =>
    formatAppDisplayName(
      catalogName: findDesktopApp(
        ref.watch(desktopAppsProvider),
        ref.watch(appLauncherProvider).expectedWindowAppIds,
        window.appId,
      )?.name,
      appId: window.appId,
      windowTitle: window.title,
    );

/// "Send to phone" for the window menus; nothing without a phone.
class SendToPhoneItem extends ConsumerWidget {
  const SendToPhoneItem({required this.window, this.onRun, super.key});

  final DenialWindow? window;
  final VoidCallback? onRun;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = ref.watch(phoneLinkProvider.select((link) => link?.monitorId));
    final window = this.window;
    if (phone == null || window == null || window.monitorId == phone) {
      return const SizedBox.shrink();
    }
    final read = ProviderScope.containerOf(context).read;
    return MenuEntry('Send to phone', Icons.install_mobile_rounded, () {
      moveWindowTo(read, window, phone);
      onRun?.call();
    });
  }
}

class _AppEntry extends ConsumerWidget {
  const _AppEntry({required this.window, required this.onPressed});

  final DenialWindow window;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = windowAppName(ref, window);
    final title = window.title.trim();
    return MenuItemButton(
      leadingIcon: SizedBox.square(
        dimension: 18,
        child: ShellServicesScope.of(
          context,
        ).buildApplicationIcon(context, window.appId),
      ),
      onPressed: onPressed,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: Text(
          title.isEmpty || title == name ? name : '$name: $title',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}
