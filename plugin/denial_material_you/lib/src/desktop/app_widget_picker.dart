import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:denial_flutter_sdk/applications.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/theme.dart';
import '../widgets/symbols.dart';

/// Every widget the installed apps offer, by app. A click adds one.
class AppWidgetPicker extends ConsumerStatefulWidget {
  const AppWidgetPicker({
    required this.onAdd,
    required this.onClose,
    this.full = false,
    super.key,
  });

  static const double width = 392;

  final ValueChanged<WidgetCatalogEntry> onAdd;
  final VoidCallback onClose;

  /// The last one picked found no room.
  final bool full;

  @override
  ConsumerState<AppWidgetPicker> createState() => _AppWidgetPickerState();
}

class _AppWidgetPickerState extends ConsumerState<AppWidgetPicker> {
  final _starting = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // An app may have been installed since.
      if (mounted) unawaited(ref.read(widgetCatalogProvider.notifier).reload());
    });
  }

  Future<void> _start(String providerId) async {
    if (!_starting.add(providerId)) return;
    setState(() {});
    try {
      await ref
          .read(homeWidgetsControllerProvider)
          .startProviderOnDemand(providerId);
    } finally {
      _starting.remove(providerId);
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final look = MaterialYouScope.of(context);
    final sys = look.sys;
    final text = look.theme.textTheme;
    final catalog = ref.watch(widgetCatalogProvider);
    final state = catalog.asData?.value;
    final groups = <String, List<WidgetCatalogEntry>>{};
    final idle = <WidgetProviderDescriptor>[];
    for (final provider
        in state?.snapshot.providers ?? const <WidgetProviderDescriptor>[]) {
      final entries = provider.widgets.where((entry) => entry.inPicker);
      if (entries.isEmpty && provider.launch != null) idle.add(provider);
      for (final entry in entries) {
        (groups[entry.appName] ??= []).add(entry);
      }
    }
    final names = groups.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return Material(
      color: sys.panel,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(24, 16, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Widgets',
                    style: text.titleLarge!.copyWith(color: sys.onPanel),
                  ),
                ),
                IconButton(
                  tooltip: null,
                  color: sys.onPanel,
                  onPressed: () =>
                      ref.read(homeWidgetsControllerProvider).refreshCatalog(),
                  icon: const Icon(
                    Symbols.refresh,
                    size: 20,
                    semanticLabel: 'Refresh',
                  ),
                ),
                IconButton(
                  tooltip: null,
                  color: sys.onPanel,
                  onPressed: widget.onClose,
                  icon: const Icon(
                    Symbols.close,
                    size: 20,
                    semanticLabel: 'Close',
                  ),
                ),
              ],
            ),
          ),
          if (widget.full)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Text(
                'No room left for that one. Move or remove a widget first.',
                style: text.bodyMedium!.copyWith(color: sys.onPanelVariant),
              ),
            ),
          Expanded(
            child: names.isEmpty && idle.isEmpty
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                    child: Text(
                      catalog.isLoading
                          ? 'Loading…'
                          : 'No app here offers widgets yet. Android apps do '
                                'once Droidloom is set up.',
                      style: text.bodyMedium!.copyWith(
                        color: sys.onPanelVariant,
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    children: [
                      for (final name in names)
                        _AppGroup(
                          name: name,
                          entries: groups[name]!,
                          state: state!,
                          onAdd: widget.onAdd,
                        ),
                      for (final provider in idle)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _StartCard(
                            name:
                                provider.providerId.toLowerCase().contains(
                                  'droidloom',
                                )
                                ? 'Android'
                                : provider.providerId,
                            starting: _starting.contains(provider.providerId),
                            onStart: () => _start(provider.providerId),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _StartCard extends StatelessWidget {
  const _StartCard({
    required this.name,
    required this.starting,
    required this.onStart,
  });

  final String name;
  final bool starting;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final look = MaterialYouScope.of(context);
    final sys = look.sys;
    return Material(
      color: sys.control,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: starting ? null : onStart,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  starting ? 'Starting $name…' : 'Start $name for its widgets',
                  style: look.theme.textTheme.bodyMedium!.copyWith(
                    color: sys.onPanel,
                  ),
                ),
              ),
              Icon(Symbols.playArrowFilled, color: sys.onPanel),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppGroup extends StatelessWidget {
  const _AppGroup({
    required this.name,
    required this.entries,
    required this.state,
    required this.onAdd,
  });

  final String name;
  final List<WidgetCatalogEntry> entries;
  final WidgetCatalogState state;
  final ValueChanged<WidgetCatalogEntry> onAdd;

  @override
  Widget build(BuildContext context) {
    final look = MaterialYouScope.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              spacing: 10,
              children: [
                AppWidgetIcon(
                  path: entries.map((e) => e.iconPath).nonNulls.firstOrNull,
                  size: 24,
                ),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: look.theme.textTheme.titleSmall!.copyWith(
                      color: look.sys.onPanel,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in entries)
                _EntryCard(
                  key: ValueKey(entry.catalogKey),
                  entry: entry,
                  revision: state.previewRevisions[entry.catalogKey] ?? 0,
                  failed: state.failedPreviews.contains(entry.catalogKey),
                  onTap: () => onAdd(entry),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EntryCard extends ConsumerStatefulWidget {
  const _EntryCard({
    required this.entry,
    required this.revision,
    required this.failed,
    required this.onTap,
    super.key,
  });

  final WidgetCatalogEntry entry;
  final int revision;
  final bool failed;
  final VoidCallback onTap;

  @override
  ConsumerState<_EntryCard> createState() => _EntryCardState();
}

Future<String?> _findPreview(
  WidgetCatalogRepository repository,
  WidgetCatalogEntry entry,
  int width,
  int height,
) => Isolate.run(
  () => repository.existingPreviewPathFor(entry, width, height),
  debugName: 'material-you-widget-preview',
);

class _EntryCardState extends ConsumerState<_EntryCard> {
  // The size the phone's picker asks for, so both share the saved pictures.
  static const _width = 220;
  static const _height = 128;

  String? _preview;
  var _lookups = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_look()));
  }

  @override
  void didUpdateWidget(_EntryCard old) {
    super.didUpdateWidget(old);
    if (old.entry.previewKey != widget.entry.previewKey ||
        old.revision != widget.revision) {
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_look()));
    }
  }

  Future<void> _look() async {
    if (!mounted) return;
    final lookup = ++_lookups;
    final scale120 = math.max(
      120,
      (MediaQuery.devicePixelRatioOf(context) * 120).round(),
    );
    final found = await _findPreview(
      ref.read(widgetCatalogRepositoryProvider),
      widget.entry,
      _width,
      _height,
    );
    if (!mounted || lookup != _lookups) return;
    if (found != _preview) setState(() => _preview = found);
    if (found == null && !widget.failed) {
      unawaited(
        ref
            .read(homeWidgetsControllerProvider)
            .requestPreviewIfNeeded(
              widget.entry,
              width: _width,
              height: _height,
              scale120: scale120,
              alreadyVerifiedMissing: true,
            ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final look = MaterialYouScope.of(context);
    final sys = look.sys;
    final entry = widget.entry;
    final fallback = Center(
      child: AppWidgetIcon(path: entry.iconPath, size: 40),
    );
    return Semantics(
      container: true,
      button: true,
      label: 'Add ${entry.label}',
      onTap: widget.onTap,
      excludeSemantics: true,
      child: Material(
        color: sys.control,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          child: SizedBox(
            width: 176,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  SizedBox(
                    height: 88,
                    width: double.infinity,
                    child: _preview == null
                        ? fallback
                        : Image.file(
                            File(_preview!),
                            key: ValueKey((_preview, widget.revision)),
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.medium,
                            errorBuilder: (_, _, _) => fallback,
                          ),
                  ),
                  Text(
                    entry.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: look.theme.textTheme.bodyMedium!.copyWith(
                      color: sys.onPanel,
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

class AppWidgetIcon extends StatelessWidget {
  const AppWidgetIcon({required this.path, required this.size, super.key});

  final String? path;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = Icon(Symbols.widgets, size: size * 0.85);
    final path = this.path;
    if (path == null) return SizedBox.square(dimension: size, child: fallback);
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.28),
      child: Image.file(
        File(path),
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}
