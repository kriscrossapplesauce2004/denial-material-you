import 'package:flutter/widgets.dart';

import 'global_menu_bar.dart';

export 'global_menu_bar.dart';

/// Backwards-compatible alias delegating to [GlobalMenuBar].
class FocusedAppMenuBar extends StatelessWidget {
  const FocusedAppMenuBar({required this.monitorId, super.key});

  final int monitorId;

  @override
  Widget build(BuildContext context) => GlobalMenuBar(monitorId: monitorId);
}
