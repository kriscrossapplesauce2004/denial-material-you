import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/system_services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../../state/clipboard_tray.dart';
import '../google/google_look.dart';
import 'osk_tools.dart';

bool oskClipIsImage(ClipboardHistoryEntry entry) =>
    clipboardImageMimeType(entry) != null;

IconData oskClipIcon(ClipboardHistoryEntry entry) => oskClipIsImage(entry)
    ? Icons.image_outlined
    : clipboardFileMimeType(entry) != null
    ? Icons.insert_drive_file_outlined
    : Icons.content_paste_rounded;

/// [entry]'s text, or the names of the files it stands for.
String oskClipText(BuildContext context, ClipboardHistoryEntry entry) {
  if (clipboardFileMimeType(entry) == null) return entry.preview;
  final names = [
    for (final uri in clipboardFileUris(entry.preview))
      uri.pathSegments.lastWhere((part) => part.isNotEmpty, orElse: () => ''),
  ];
  return names.isEmpty ? context.l10n.clipboardFileSelection : names.join(', ');
}

String? _textMimeType(ClipboardHistoryEntry entry) {
  if (oskClipIsImage(entry) || clipboardFileMimeType(entry) != null) {
    return null;
  }
  for (final type in entry.mimeTypes) {
    final name = type.toLowerCase();
    if (name.startsWith('text/plain') ||
        name == 'utf8_string' ||
        name == 'string') {
      return type;
    }
  }
  return null;
}

/// Pastes [entry] into the focused application.
Future<bool> pasteOskClip(
  WidgetRef ref,
  ClipboardHistoryEntry entry, {
  required bool terminal,
}) async {
  final controller = ref.read(clipboardHistoryProvider.notifier);
  final mimeType = terminal ? _textMimeType(entry) : null;
  if (mimeType == null) return controller.activate(entry.id);
  // The compositor pastes with Ctrl+V, which a terminal takes for a control
  // character of its own.
  final service = ref.read(clipboardHistoryServiceProvider);
  final bridge = ref.read(denialBridgeProvider);
  try {
    if (!entry.active) {
      final data = await service.readData(entry.id, mimeType);
      await service.setText(utf8.decode(data.bytes, allowMalformed: true));
    }
    bridge.sendKeyboardKey('V', ctrl: true);
    return true;
  } on Object {
    return false;
  }
}

/// The clipboard's history as cards: a tap pastes one, a hold offers to pin
/// or delete it.
class OskClipboardTray extends ConsumerStatefulWidget {
  const OskClipboardTray({required this.typing, super.key});

  final OskTyping typing;

  @override
  ConsumerState<OskClipboardTray> createState() => _OskClipboardTrayState();
}

class _OskClipboardTrayState extends ConsumerState<OskClipboardTray> {
  int? _held;

  Future<void> _paste(ClipboardHistoryEntry entry) async {
    final pasted = await pasteOskClip(
      ref,
      entry,
      terminal: widget.typing.terminal,
    );
    if (pasted && mounted) widget.typing.close();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final history = ref.watch(clipboardHistoryProvider);
    final controller = ref.read(clipboardHistoryProvider.notifier);
    final entries = [
      ...history.entries.where((entry) => entry.pinned),
      ...history.entries.where((entry) => !entry.pinned),
    ];
    final loose = history.entries.any((entry) => !entry.pinned);
    final Widget body;
    if (history.snapshot?.locked ?? false) {
      body = _Message(
        icon: Icons.lock_outline_rounded,
        title: l10n.clipboardHistoryLockedTitle,
        text: l10n.clipboardHistoryLockedDescription,
      );
    } else if (entries.isEmpty && history.error != null) {
      body = _Message(
        icon: Icons.sync_problem_rounded,
        title: l10n.clipboardUnavailableTitle,
        text: l10n.clipboardUnavailableDescription,
        action: l10n.commonRetry,
        onAction: controller.refresh,
      );
    } else if (entries.isEmpty) {
      body = history.loading
          ? const SizedBox.expand()
          : _Message(
              icon: Icons.content_paste_rounded,
              title: l10n.clipboardEmptyTitle,
              text: l10n.clipboardEmptyDescription,
            );
    } else {
      body = LayoutBuilder(
        builder: (context, constraints) =>
            _cards(entries, columns: math.max(2, constraints.maxWidth ~/ 240)),
      );
    }
    return OskTrayFrame(
      typing: widget.typing,
      trailing: OskTrayKey(
        label: l10n.clipboardClearAll,
        onTap: loose && !history.clearing ? controller.clear : null,
        child: Text(l10n.clipboardClearAll),
      ),
      child: body,
    );
  }

  /// Cards of their own height in [columns], each new one under the
  /// shortest column.
  Widget _cards(List<ClipboardHistoryEntry> entries, {required int columns}) {
    final stacks = List.generate(columns, (_) => <Widget>[]);
    final heights = List.filled(columns, 0.0);
    final controller = ref.read(clipboardHistoryProvider.notifier);
    for (final entry in entries) {
      var column = 0;
      for (var index = 1; index < columns; index++) {
        if (heights[index] < heights[column] - 1) column = index;
      }
      heights[column] += oskClipIsImage(entry)
          ? 104
          : 34 + 21.0 * (entry.preview.length / 28).ceil().clamp(1, 4);
      stacks[column].add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _ClipCard(
            key: ValueKey(entry.id),
            entry: entry,
            secret: widget.typing.secret,
            held: _held == entry.id,
            onTap: () => _held == null
                ? unawaited(_paste(entry))
                : setState(() => _held = null),
            onHold: () => setState(() => _held = entry.id),
            onPin: () {
              setState(() => _held = null);
              unawaited(controller.setPinned(entry.id, pinned: !entry.pinned));
            },
            onDelete: () {
              setState(() => _held = null);
              unawaited(controller.delete(entry.id));
            },
          ),
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (index, stack) in stacks.indexed) ...[
            if (index > 0) const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: stack,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ClipCard extends ConsumerWidget {
  const _ClipCard({
    required this.entry,
    required this.secret,
    required this.held,
    required this.onTap,
    required this.onHold,
    required this.onPin,
    required this.onDelete,
    super.key,
  });

  final ClipboardHistoryEntry entry;
  final bool secret;
  final bool held;
  final VoidCallback onTap;
  final VoidCallback onHold;
  final VoidCallback onPin;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = GoogleLook.of(context);
    final l10n = context.l10n;
    final image = clipboardImageMimeType(entry);
    final file = clipboardFileMimeType(entry) != null;
    final text = oskClipText(context, entry).trim();
    final light = scheme.brightness == Brightness.light;
    Widget content;
    if (held) {
      content = SizedBox(
        height: 56,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            OskToolButton(
              icon: entry.pinned
                  ? Icons.push_pin_rounded
                  : Icons.push_pin_outlined,
              label: entry.pinned
                  ? l10n.clipboardUnpinItem
                  : l10n.clipboardPinItem,
              onTap: onPin,
            ),
            OskToolButton(
              icon: Icons.delete_outline_rounded,
              label: l10n.clipboardDeleteItem,
              onTap: onDelete,
            ),
          ],
        ),
      );
    } else if (image != null) {
      final data = ref.watch(
        clipboardEntryDataProvider(ClipboardDataKey(entry.id, image)),
      );
      final bytes = data.value?.bytes;
      content = SizedBox(
        height: 96,
        child: bytes == null
            ? Icon(
                Icons.image_outlined,
                size: 28,
                color: scheme.onSurfaceVariant,
              )
            : Image.memory(
                bytes,
                fit: BoxFit.cover,
                width: double.infinity,
                cacheHeight: (192 * MediaQuery.devicePixelRatioOf(context) / 2)
                    .ceil(),
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => Icon(
                  Icons.broken_image_outlined,
                  size: 28,
                  color: scheme.onSurfaceVariant,
                ),
              ),
      );
    } else {
      content = Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (file) ...[
              Icon(
                Icons.insert_drive_file_outlined,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                text.isEmpty ? ' ' : text,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 15,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Semantics(
      button: true,
      label: held
          ? null
          : l10n.clipboardItemSemantics(
              image != null
                  ? l10n.clipboardTypeImage
                  : file
                  ? l10n.clipboardTypeFiles
                  : l10n.clipboardTypeText,
              image != null ? '' : text,
            ),
      excludeSemantics: !held,
      onTap: onTap,
      onLongPress: onHold,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onHold,
        child: Stack(
          children: [
            Container(
              constraints: const BoxConstraints(minHeight: 48),
              width: double.infinity,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: light
                    ? scheme.surfaceContainerLowest
                    : scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(16),
              ),
              child: content,
            ),
            if (entry.pinned && !held)
              PositionedDirectional(
                top: 8,
                end: 8,
                child: Icon(
                  Icons.push_pin_rounded,
                  size: 16,
                  color: scheme.primary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.text,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 32, color: scheme.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 18,
                fontWeight: FontWeight.w500,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 14,
                height: 1.4,
              ),
            ),
            if (action case final action?) ...[
              const SizedBox(height: 12),
              OskTrayKey(label: action, onTap: onAction, child: Text(action)),
            ],
          ],
        ),
      ),
    );
  }
}
