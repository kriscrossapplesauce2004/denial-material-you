import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:denial_flutter_sdk/environment.dart';

/// How tall the phone keyboard's keys are.
enum OskSize {
  short(0.88),
  regular(1),
  tall(1.12),
  tallest(1.24);

  const OskSize(this.scale);

  final double scale;
}

/// The side a one-handed keyboard keeps to.
enum OskHand { both, left, right }

/// How the phone keyboard fits the hand that uses it.
@immutable
class OskFit {
  const OskFit({
    this.size = OskSize.regular,
    this.numberRow = false,
    this.hand = OskHand.both,
  });

  static const regular = OskFit();

  final OskSize size;

  /// The digits stand in a row of their own over the letters.
  final bool numberRow;
  final OskHand hand;

  OskFit copyWith({OskSize? size, bool? numberRow, OskHand? hand}) => OskFit(
    size: size ?? this.size,
    numberRow: numberRow ?? this.numberRow,
    hand: hand ?? this.hand,
  );

  @override
  bool operator ==(Object other) =>
      other is OskFit &&
      other.size == size &&
      other.numberRow == numberRow &&
      other.hand == hand;

  @override
  int get hashCode => Object.hash(size, numberRow, hand);
}

/// The keyboard's own choices, beside the list of recent emoji: the shell's
/// settings have no place for them.
final oskFitProvider = NotifierProvider<OskFitController, OskFit>(
  OskFitController.new,
);

class OskFitController extends Notifier<OskFit> {
  bool _changed = false;

  @override
  OskFit build() {
    unawaited(_load());
    return OskFit.regular;
  }

  Future<void> _load() async {
    final saved = await ref.read(oskStoreProvider('keyboard.json')).read();
    // What the user changed meanwhile is newer.
    if (!ref.mounted || _changed || saved is! Map) return;
    T pick<T extends Enum>(List<T> values, Object? name, T fallback) =>
        values.where((value) => value.name == name).firstOrNull ?? fallback;
    state = OskFit(
      size: pick(OskSize.values, saved['size'], OskSize.regular),
      numberRow: saved['numberRow'] == true,
      hand: pick(OskHand.values, saved['hand'], OskHand.both),
    );
  }

  void change(OskFit fit) {
    if (fit == state) return;
    _changed = true;
    state = fit;
    ref.read(oskStoreProvider('keyboard.json')).write({
      'size': fit.size.name,
      'numberRow': fit.numberRow,
      'hand': fit.hand.name,
    });
  }
}

/// A small file of the keyboard's own in the user's state directory.
final oskStoreProvider = Provider.family<OskStore, String>((ref, name) {
  final environment = ref.watch(startupEnvironmentProvider);
  final state = environment['XDG_STATE_HOME'] ?? '';
  final home = environment['HOME'] ?? '/nonexistent';
  final root = state.startsWith('/') ? state : '$home/.local/state';
  return OskStore(File('$root/denial/$name'));
});

class OskStore {
  OskStore(this.file);

  final File file;
  Future<void>? _saving;

  /// Null when nothing is saved, or nothing that can be read.
  Future<Object?> read() async {
    if (_saving case final saving?) await saving;
    try {
      return jsonDecode(await file.readAsString());
    } on Object {
      return null;
    }
  }

  /// One after the other, so an older value never lands last.
  void write(Object value) {
    final before = _saving;
    _saving = () async {
      await before;
      try {
        await file.parent.create(recursive: true);
        final temporary = File('${file.path}.tmp');
        await temporary.writeAsString(jsonEncode(value), flush: true);
        await temporary.rename(file.path);
      } on Object {
        // A convenience; typing never waits for it.
      }
    }();
  }
}
