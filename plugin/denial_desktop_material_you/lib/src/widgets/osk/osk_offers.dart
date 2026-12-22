import 'dart:async';

import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../symbols.dart';
import 'osk_clipboard.dart';
import 'osk_tools.dart';

final _codeWords = RegExp(
  r'\b(code|codes|passcode|otp|2fa|verification|verify|one[- ]time|sign[- ]?in|log[- ]?in|'
  r'codice|código|codigo|kode|kod|bestätigungscode|sicherheitscode)\b|код|验证码|驗證碼|認証コード|인증번호',
  caseSensitive: false,
);
final _codeDigits = RegExp(
  r'(?<![\w.,:/+$€£¥#-])(?:[A-Z]{1,3}-)?(\d{3}[ -]\d{3}|\d{4,8})(?![\w/%$€£¥]|[.,:-]\d)',
);
final _year = RegExp(r'^(19|20)\d\d$');

/// The one-time code a message carries, or null when it carries none: a run
/// of digits in a message that also says what they are.
String? oneTimeCodeIn(String message) {
  final word = _codeWords.firstMatch(message);
  if (word == null) return null;
  String? best;
  var nearest = double.infinity;
  for (final match in _codeDigits.allMatches(message)) {
    final digits = match[1]!.replaceAll(RegExp('[ -]'), '');
    var distance = (match.start - word.end).abs().toDouble();
    if (match.end <= word.start) {
      distance = (word.start - match.end).toDouble();
    }
    // A bare year is more likely a date than a code.
    if (_year.hasMatch(digits)) distance += 1000;
    if (distance < nearest) {
      nearest = distance;
      best = digits;
    }
  }
  return best;
}

@immutable
class OskCode {
  const OskCode(this.notificationId, this.code, this.appName, this.at);

  final int notificationId;
  final String code;
  final String appName;
  final DateTime at;
}

/// The one-time code that arrived last, until it is typed or grows old.
final oskCodeProvider = NotifierProvider<OskCodeOffer, OskCode?>(
  OskCodeOffer.new,
);

class OskCodeOffer extends Notifier<OskCode?> {
  static const lifetime = Duration(minutes: 5);

  final _seen = <(int, String)>{};
  Timer? _expiry;

  @override
  OskCode? build() {
    ref.onDispose(() => _expiry?.cancel());
    ref.listen(
      desktopNotificationsProvider.select((state) => state.history),
      (_, history) => _offer(_newest(history)),
    );
    final first = _newest(ref.read(desktopNotificationsProvider).history);
    if (first != null) _expire(first);
    return first;
  }

  void _offer(OskCode? code) {
    if (code == null) return;
    state = code;
    _expire(code);
  }

  void _expire(OskCode code) {
    _expiry?.cancel();
    final left = lifetime - DateTime.now().difference(code.at);
    _expiry = Timer(left.isNegative ? Duration.zero : left, clear);
  }

  OskCode? _newest(List<DesktopNotificationRecord> history) {
    OskCode? newest;
    final now = DateTime.now();
    for (final DesktopNotificationRecord(:notification) in history) {
      final code = oneTimeCodeIn(
        '${notification.summary}\n${notification.body}',
      );
      // Each code is offered once, however often its message is updated.
      if (code == null || !_seen.add((notification.id, code))) continue;
      final at = notification.timeMs > 0
          ? DateTime.fromMillisecondsSinceEpoch(notification.timeMs)
          : now;
      if (now.difference(at) >= lifetime) continue;
      if (newest == null || at.isAfter(newest.at)) {
        newest = OskCode(notification.id, code, notification.appName, at);
      }
    }
    return newest;
  }

  void clear() {
    _expiry?.cancel();
    state = null;
  }
}

/// What was copied a moment ago, until it is pasted or grows old.
final oskRecentClipProvider =
    NotifierProvider<OskRecentClip, ClipboardHistoryEntry?>(OskRecentClip.new);

class OskRecentClip extends Notifier<ClipboardHistoryEntry?> {
  static const lifetime = Duration(minutes: 1);

  int? _used;
  Timer? _expiry;

  @override
  ClipboardHistoryEntry? build() {
    ref.onDispose(() => _expiry?.cancel());
    _expiry?.cancel();
    final snapshot = ref.watch(
      clipboardHistoryProvider.select((state) => state.snapshot),
    );
    if (snapshot == null || snapshot.locked) return null;
    final now = DateTime.now();
    for (final entry in snapshot.entries) {
      if (entry.id != snapshot.activeId || entry.id == _used) continue;
      final left = lifetime - now.difference(entry.capturedAt);
      if (left <= Duration.zero || left > lifetime * 2) continue;
      _expiry = Timer(left, () => state = null);
      return entry;
    }
    return null;
  }

  void clear() {
    _used = state?.id;
    _expiry?.cancel();
    state = null;
  }
}

/// The strip's offer while there is no word to suggest: a one-time code that
/// just arrived, else what was just copied.
class OskOffer extends ConsumerWidget {
  const OskOffer({required this.typing, required this.idle, super.key});

  final OskTyping typing;

  /// Shows while there is nothing to offer.
  final Widget idle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final code = ref.watch(oskCodeProvider);
    if (code != null) {
      return OskChip(
        key: ValueKey(code.code),
        icon: Symbols.password,
        label: code.code,
        detail: code.appName,
        semantics: 'Type code ${code.code}',
        onTap: () {
          ref.read(oskCodeProvider.notifier).clear();
          typing.type(code.code);
        },
      );
    }
    final clip = ref.watch(oskRecentClipProvider);
    if (clip == null) return idle;
    // A password manager's copy must not appear in the clear.
    final text = typing.secret
        ? 'Paste'
        : oskClipLabel(context, clip, fallback: 'Paste');
    return OskChip(
      key: ValueKey(clip.id),
      icon: oskClipIcon(clip),
      label: text,
      semantics: 'Paste $text',
      onTap: () {
        ref.read(oskRecentClipProvider.notifier).clear();
        unawaited(pasteOskClip(ref, clip, terminal: typing.terminal));
      },
    );
  }
}

/// What a clip is called where there is room for a line.
String oskClipLabel(
  BuildContext context,
  ClipboardHistoryEntry entry, {
  required String fallback,
}) {
  if (oskClipIsImage(entry)) return context.l10n.clipboardImagePreview;
  final text = oskClipText(context, entry).trim();
  return text.isEmpty ? fallback : text;
}
