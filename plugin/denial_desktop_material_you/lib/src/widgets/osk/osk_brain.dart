import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:denial_flutter_sdk/environment.dart';
import 'package:denial_flutter_sdk/platform.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/osk_fit.dart' show OskStore, oskStoreProvider;
import '../../state/osk_typing.dart';
import '../symbols.dart';
import 'osk_engine.dart';
import 'osk_model.dart';
import 'shell_osk_panel.dart' show ShellOskLesson, ShellOskWordRequest;

/// The keyboard's own reader of words, in an isolate of its own. Denial's
/// answers while it loads, for languages it has no words of, and for swipes.
final oskBrainProvider = Provider.family<OskBrain, DenialBridge>((ref, bridge) {
  final brain = OskBrain(
    others: bridge.textPredictions,
    ask: (word) => bridge.requestTextPrediction(
      serial: word.serial,
      word: word.word,
      touchX: word.touchX,
      touchY: word.touchY,
      manualCapital: word.manualCapital,
    ),
    store: ref.watch(oskStoreProvider('keyboard-words.json')),
    dictionaries: _dictionaries(ref.watch(startupEnvironmentProvider).values),
  );
  ref
    ..onDispose(brain.dispose)
    ..listen(
      oskTypingProvider,
      (_, habits) => brain.habits = habits,
      fireImmediately: true,
    )
    ..listen(
      shellSettingsProvider.select((settings) {
        final active = settings.osk.resolvedActivePredictionLanguage;
        return active ?? settings.osk.predictionLanguages.join(' ');
      }),
      (_, languages) => unawaited(brain.speak(languages.split(' '))),
      fireImmediately: true,
    );
  return brain;
});

List<String> _dictionaries(Map<String, String> environment) {
  final home = environment['XDG_DATA_HOME'] ?? '';
  final shared = environment['XDG_DATA_DIRS'] ?? '';
  return [
    if (home.isNotEmpty) home else '${environment['HOME']}/.local/share',
    ...(shared.isEmpty ? '/usr/local/share:/usr/share' : shared).split(':'),
  ].where((root) => root.startsWith('/')).toList();
}

class OskBrain {
  OskBrain({
    required Stream<DenialTextPrediction> others,
    required this.ask,
    required this.store,
    this.dictionaries = const [],
    @visibleForTesting this.loadEnglish = _bundledEnglish,
  }) {
    _others = others.listen(_answers.add);
  }

  /// Denial's engine.
  final void Function(ShellOskWordRequest word) ask;
  final OskStore store;

  /// The data directories that may hold Denial's word lists.
  final List<String> dictionaries;
  final Future<Uint8List> Function() loadEnglish;

  OskTypingHabits habits = OskTypingHabits.regular;

  late final StreamSubscription<DenialTextPrediction> _others;
  final _answers = StreamController<DenialTextPrediction>.broadcast();
  List<String> _languages = const [];
  Isolate? _isolate;
  SendPort? _engine;
  ReceivePort? _port;
  int _loads = 0;
  bool _disposed = false;

  /// The question the engine is at, and the newest one after it.
  ShellOskWordRequest? _asked;
  ShellOskWordRequest? _next;
  Timer? _save;
  Future<void> _saved = Future.value();

  /// What may come next, as of the last answer.
  OskOdds? odds;

  Stream<DenialTextPrediction> get answers => _answers.stream;

  bool get ready => _engine != null;

  // The plugin that ships the symbols ships the words.
  static Future<Uint8List> _bundledEnglish() async {
    final package = Symbols.keyboard.fontPackage;
    return Uint8List.sublistView(
      await rootBundle.load('packages/$package/assets/keyboard/en.model.gz'),
    );
  }

  /// Loads the words of [languages]. Without those of each one, Denial's
  /// engine keeps answering.
  Future<void> speak(List<String> languages) async {
    final load = ++_loads;
    await _stop();
    _languages = languages;
    Uint8List? english;
    final lists = <Uint8List>[];
    try {
      for (final language in languages) {
        if (language == 'en') {
          english = await loadEnglish();
        } else {
          lists.add(await _list(language));
        }
      }
    } on Object {
      // No such words here.
      return;
    }
    final memory = await store.read();
    if (_disposed || load != _loads) return;
    final port = ReceivePort();
    try {
      final isolate = await Isolate.spawn(
        _run,
        (port.sendPort, english, lists, memory),
        debugName: 'keyboard',
        onExit: port.sendPort,
      );
      if (_disposed || load != _loads) {
        isolate.kill(priority: Isolate.immediate);
        port.close();
        return;
      }
      _isolate = isolate;
      _port = port..listen(_heard);
    } on Object {
      port.close();
    }
  }

  Future<Uint8List> _list(String language) async {
    if (!RegExp(r'^[A-Za-z_-]+$').hasMatch(language)) {
      throw ArgumentError.value(language);
    }
    for (final root in dictionaries) {
      final file = File('$root/denial/dictionaries/$language.words.gz');
      if (await file.exists()) return file.readAsBytes();
    }
    throw StateError('no words for $language');
  }

  void _heard(Object? message) {
    switch (message) {
      case final SendPort engine:
        _engine = engine;
      case final OskAnswer answer:
        final asked = _asked;
        _asked = null;
        if (asked != null) _tell(asked, answer);
        final next = _next;
        _next = null;
        if (next != null) _send(next);
      case final Map<Object?, Object?> memory:
        store.write(memory);
        _keeping?.complete();
        _keeping = null;
      case null:
        // It ended by itself: Denial's engine takes over.
        final open = _next ?? _asked;
        _engine = _isolate = _asked = _next = odds = null;
        _port?.close();
        if (open != null && open.word.isNotEmpty) ask(open);
    }
  }

  void _tell(ShellOskWordRequest asked, OskAnswer answer) {
    odds = answer.odds == null
        ? null
        : OskOdds(asked.before, asked.word, answer.odds!, answer.ahead!);
    // A newer question is on its way already.
    if (_next != null || _answers.isClosed) return;
    _answers.add(
      DenialTextPrediction(
        serial: asked.serial,
        word: asked.word,
        correction: answer.correction,
        suggestions: answer.suggestions,
        languages: _languages,
      ),
    );
  }

  void question(ShellOskWordRequest word) {
    if (word.greeting) {
      ask(word);
    } else if (_engine == null) {
      if (word.word.isNotEmpty) ask(word);
    } else if (_asked != null) {
      _next = word;
    } else {
      _send(word);
    }
  }

  void _send(ShellOskWordRequest word) {
    _asked = word;
    _engine?.send((
      word.letters,
      OskQuestion(
        word: word.word,
        before: word.before,
        fromStart: word.fromStart,
        touches: [
          for (final (index, x) in word.touchX.indexed) (x, word.touchY[index]),
        ],
        manualCapital: word.manualCapital,
        next: habits.nextWords,
        correction: switch (habits.autocorrect) {
          OskAutocorrect.gentle => OskCorrection.careful,
          OskAutocorrect.strong => OskCorrection.bold,
          _ => OskCorrection.normal,
        },
      ),
    ));
  }

  void learn(ShellOskLesson lesson) {
    if (!habits.learns || _engine == null) return;
    _engine!.send(
      OskLesson(
        before: lesson.before,
        fromStart: lesson.fromStart,
        word: lesson.word,
        ownCapital: lesson.ownCapital,
        insteadOf: lesson.insteadOf,
      ),
    );
    _save ??= Timer(const Duration(seconds: 5), _keep);
  }

  Completer<void>? _keeping;

  Future<void> _keep() {
    _save?.cancel();
    _save = null;
    final engine = _engine;
    if (engine == null) return Future.value();
    final keeping = _keeping ??= Completer<void>();
    engine.send(_Order.save);
    return _saved = keeping.future.timeout(
      const Duration(seconds: 2),
      onTimeout: () {},
    );
  }

  /// Forgets every word learned.
  void forget() {
    _save?.cancel();
    _save = null;
    _engine?.send(_Order.forget);
    store.write(OskMemory().toJson());
  }

  Future<void> _stop() async {
    if (_save != null) await _keep();
    await _saved;
    _engine = null;
    _asked = _next = null;
    odds = null;
    _port?.close();
    _port = null;
    _isolate?.kill();
    _isolate = null;
  }

  void dispose() {
    _disposed = true;
    unawaited(_others.cancel());
    unawaited(_stop().whenComplete(_answers.close));
  }
}

enum _Order { save, forget }

void _run((SendPort, Uint8List?, List<Uint8List>, Object?) start) {
  final (out, english, lists, saved) = start;
  final engine = OskEngine(
    OskModel.load(english: english, lists: lists),
    memory: OskMemory(saved),
  );
  final port = ReceivePort();
  out.send(port.sendPort);
  port.listen((message) {
    switch (message) {
      case (final List<List<String>> letters, final OskQuestion question):
        engine.place(letters);
        OskAnswer answer;
        try {
          answer = engine.answer(question);
        } on Object {
          // One odd word never silences the rest.
          answer = const OskAnswer();
        }
        out.send(answer);
      case final OskLesson lesson:
        engine.learn(lesson);
      case _Order.save:
        out.send(engine.memory.toJson());
      case _Order.forget:
        engine.memory = OskMemory();
    }
  });
}
