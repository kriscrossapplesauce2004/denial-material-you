import 'dart:async';

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'osk_fit.dart' show oskStoreProvider;

/// How readily the keyboard corrects.
enum OskAutocorrect { off, gentle, normal, strong }

/// What the keyboard does with the words typed on it.
@immutable
class OskTypingHabits {
  const OskTypingHabits({
    this.autocorrect,
    this.nextWords = true,
    this.likelyKeys = true,
    this.learns = true,
  });

  static const regular = OskTypingHabits();

  /// Null until it is chosen here: Denial's own setting stands.
  final OskAutocorrect? autocorrect;

  /// Offers the next word after a space.
  final bool nextWords;

  /// A touch between two letters goes to the likelier one.
  final bool likelyKeys;

  /// Remembers the words this person writes.
  final bool learns;

  OskTypingHabits copyWith({
    OskAutocorrect? autocorrect,
    bool? nextWords,
    bool? likelyKeys,
    bool? learns,
  }) => OskTypingHabits(
    autocorrect: autocorrect ?? this.autocorrect,
    nextWords: nextWords ?? this.nextWords,
    likelyKeys: likelyKeys ?? this.likelyKeys,
    learns: learns ?? this.learns,
  );

  @override
  bool operator ==(Object other) =>
      other is OskTypingHabits &&
      other.autocorrect == autocorrect &&
      other.nextWords == nextWords &&
      other.likelyKeys == likelyKeys &&
      other.learns == learns;

  @override
  int get hashCode => Object.hash(autocorrect, nextWords, likelyKeys, learns);
}

final oskTypingProvider =
    NotifierProvider<OskTypingController, OskTypingHabits>(
      OskTypingController.new,
    );

class OskTypingController extends Notifier<OskTypingHabits> {
  static const _file = 'keyboard-typing.json';

  bool _changed = false;

  @override
  OskTypingHabits build() {
    unawaited(_load());
    return OskTypingHabits.regular;
  }

  Future<void> _load() async {
    final saved = await ref.read(oskStoreProvider(_file)).read();
    // What the user changed meanwhile is newer.
    if (!ref.mounted || _changed || saved is! Map) return;
    state = OskTypingHabits(
      autocorrect: OskAutocorrect.values
          .where((value) => value.name == saved['autocorrect'])
          .firstOrNull,
      nextWords: saved['nextWords'] != false,
      likelyKeys: saved['likelyKeys'] != false,
      learns: saved['learns'] != false,
    );
  }

  void change(OskTypingHabits habits) {
    if (habits == state) return;
    _changed = true;
    state = habits;
    ref.read(oskStoreProvider(_file)).write({
      'autocorrect': ?habits.autocorrect?.name,
      'nextWords': habits.nextWords,
      'likelyKeys': habits.likelyKeys,
      'learns': habits.learns,
    });
  }
}
