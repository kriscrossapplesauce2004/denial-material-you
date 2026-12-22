import 'package:denial_flutter_sdk/dashboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/theme.dart';
import '../preferences.dart';
import 'qs_math.dart';

/// Cards other plugins add to Denial's dashboard. Denial injects them when it
/// builds the shell; the bar surface hands them over here.
List<ShellDashboardCard> shellDashboardCards = const [];

/// The name Edit tiles gives a card, which only has an ID: what follows the
/// package, in words.
String qsCardLabel(String id) {
  final words = id
      .split('.')
      .last
      .replaceAllMapped(RegExp('([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}')
      .replaceAll(RegExp('[_-]+'), ' ')
      .trim()
      .toLowerCase();
  return words.isEmpty ? id : words[0].toUpperCase() + words.substring(1);
}

/// The widgets of plugins, full width under the tiles. Each is as tall as it
/// wants to be; Edit tiles takes them out and puts them back.
class QsPluginCards extends ConsumerWidget {
  const QsPluginCards({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (shellDashboardCards.isEmpty) return const SizedBox.shrink();
    final hidden = ref.watch(
      materialYouPreferencesProvider.select((p) => p.hiddenTiles),
    );
    final sys = MaterialYouScope.of(context).sys;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final card in shellDashboardCards)
          if (!hidden.contains(card.id))
            Padding(
              key: ValueKey(card.id),
              padding: const EdgeInsets.only(top: QsLayoutMetrics.gridGap),
              child: Material(
                color: sys.control,
                borderRadius: BorderRadius.circular(26),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: DefaultTextStyle.merge(
                    style: TextStyle(color: sys.onPanel),
                    child: IconTheme.merge(
                      data: IconThemeData(color: sys.onPanel),
                      child: Builder(builder: card.build),
                    ),
                  ),
                ),
              ),
            ),
      ],
    );
  }
}
