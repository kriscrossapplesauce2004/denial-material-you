import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show ValueListenable, listEquals, setEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/platform.dart';
import 'package:denial_flutter_sdk/shell_theme.dart';
import 'package:denial_flutter_sdk/tokens.dart';

import 'package:denial_desktop_material_you/src/state/osk_fit.dart';
import 'package:denial_desktop_material_you/src/state/reference_shell_metrics.dart';
import 'package:denial_desktop_material_you/src/widgets/google/google_look.dart';
import 'package:denial_desktop_material_you/src/widgets/osk/osk_alternates.dart';
import 'package:denial_desktop_material_you/src/widgets/osk/osk_denial_mark.dart';
import 'package:denial_desktop_material_you/src/widgets/osk/osk_engine.dart' show OskOdds;
import 'package:denial_desktop_material_you/src/widgets/osk/osk_layouts.dart';
import 'package:denial_desktop_material_you/src/widgets/osk/osk_tools.dart';

import '../symbols.dart';

enum ShellOskKeyAction { text, key, space, backspace, enter, replace }

/// Visual presentation of [ShellOskPanel]: the compact bottom slide-in sheet
/// or the spacious input-deck keyboard with number/function row and full wings.
enum ShellOskPresentation { sheet, deck }

class ShellOskKeyIntent {
  const ShellOskKeyIntent._({
    required this.action,
    this.text,
    this.key,
    this.ctrl = false,
    this.alt = false,
    this.superKey = false,
    this.replaced,
  });

  const ShellOskKeyIntent.text(String value)
    : this._(action: ShellOskKeyAction.text, text: value);

  const ShellOskKeyIntent.key(
    String value, {
    bool ctrl = false,
    bool alt = false,
    bool superKey = false,
  }) : this._(
         action: ShellOskKeyAction.key,
         key: value,
         ctrl: ctrl,
         alt: alt,
         superKey: superKey,
       );

  const ShellOskKeyIntent.space({
    bool ctrl = false,
    bool alt = false,
    bool superKey = false,
  }) : this._(
         action: ShellOskKeyAction.space,
         text: ' ',
         key: 'space',
         ctrl: ctrl,
         alt: alt,
         superKey: superKey,
       );

  const ShellOskKeyIntent.backspace({
    bool ctrl = false,
    bool alt = false,
    bool superKey = false,
  }) : this._(
         action: ShellOskKeyAction.backspace,
         key: 'BackSpace',
         ctrl: ctrl,
         alt: alt,
         superKey: superKey,
       );

  const ShellOskKeyIntent.enter({
    bool ctrl = false,
    bool alt = false,
    bool superKey = false,
  }) : this._(
         action: ShellOskKeyAction.enter,
         key: 'Return',
         ctrl: ctrl,
         alt: alt,
         superKey: superKey,
       );

  /// Replaces [replaced], the text just before the cursor, with [text].
  const ShellOskKeyIntent.replace(String replaced, String text)
    : this._(action: ShellOskKeyAction.replace, text: text, replaced: replaced);

  final ShellOskKeyAction action;
  final String? text;
  final String? key;
  final bool ctrl;
  final bool alt;

  /// The keyboard holds Super down while the key goes: a key, never text.
  final bool superKey;
  final String? replaced;
}

/// The word being typed, for suggestions.
class ShellOskWordRequest {
  const ShellOskWordRequest({
    required this.serial,
    required this.word,
    required this.touchX,
    required this.touchY,
    required this.manualCapital,
    this.before = '',
    this.fromStart = false,
    this.letters = const [],
    this.greeting = false,
  });

  final int serial;

  /// Empty to ask what may come next.
  final String word;

  /// The text before the word that the keyboard knows of: all there is when
  /// [fromStart].
  final String before;
  final bool fromStart;

  /// The rows of letters shown.
  final List<List<String>> letters;

  /// Only asks which languages are there.
  final bool greeting;

  /// Where each letter's key was touched, in key pitches from its center;
  /// NaN when unknown. One per character, or both empty.
  final List<double> touchX;
  final List<double> touchY;

  /// The user capitalized the first letter, not automatic capitals.
  final bool manualCapital;
}

/// A word that was written and now stands.
class ShellOskLesson {
  const ShellOskLesson({
    required this.word,
    required this.before,
    required this.fromStart,
    required this.ownCapital,
    this.insteadOf,
  });

  final String word;

  /// As in [ShellOskWordRequest].
  final String before;
  final bool fromStart;
  final bool ownCapital;

  /// The correction that was taken back for [word].
  final String? insteadOf;
}

/// A finger's path across the letters, from touch down to lift.
class ShellOskSwipe {
  const ShellOskSwipe({
    required this.serial,
    required this.x,
    required this.y,
    required this.milliseconds,
  });

  /// Shares [ShellOskWordRequest.serial]'s count: the newest request wins.
  final int serial;

  /// One entry per sample: [x] in letter pitches right of the center of the
  /// top letter row's first key, [y] in row pitches below it,
  /// [milliseconds] since the finger landed, never decreasing.
  final List<double> x;
  final List<double> y;
  final List<int> milliseconds;
}

/// The software keyboard's keys.
///
/// One recognizer takes every touch on the panel and maps it to the key
/// whose square band contains it, gaps and margins included. A key types
/// when its finger lifts, or when the next finger lands first. Shift and
/// Backspace act as soon as they are touched.
///
/// With [predictions] the panel shows suggestions for the word being typed
/// above the keys, corrects a mistyped word when a space or punctuation
/// follows it, and undoes that correction on the next Backspace.
///
/// With [onSwipe] too, a finger that lands on a letter and travels past its
/// neighbours swipes instead of typing: it leaves a trail in the accent
/// color, and its path goes to [onSwipe] when it lifts.
///
/// Esc, Tab, Ctrl, Alt and the four arrows sit at the sides of a landscape
/// panel, and in a row above the keys of a portrait one while [shortcuts];
/// a key at the strip's right end shows and hides that row. Ctrl and Alt
/// hold for the next key; Backspace and the arrows repeat while held.
///
/// A finger that slides along the space bar moves the cursor. One that
/// slides left from Backspace deletes a word at a time, and brings them back
/// as it slides right again. A hold on the top letters offers the digits.
///
/// With [tools] the sheet's strip opens an emoji and a clipboard tray in
/// place of the keys.
///
/// The letters follow [layout]. With [onNextLayout] a language key beside
/// the numbers key switches to the next layout, and the space bar names
/// the current one, [layoutName].
class ShellOskPanel extends StatefulWidget {
  const ShellOskPanel({
    super.key,
    this.presentation = ShellOskPresentation.sheet,
    this.layout,
    this.layoutName,
    this.onNextLayout,
    this.onKey,
    this.onSuperChanged,
    this.onKeyDown,
    this.onControlDown,
    this.onHold,
    this.onSwipeKey,
    this.onSlide,
    this.fit = OskFit.regular,
    this.onHand,
    this.autocorrect = true,
    this.showKeyPopup = true,
    this.split = true,
    this.textInputState,
    this.textInputStates,
    this.predictions,
    this.onPredict,
    this.odds,
    this.onLearn,
    this.onSwipe,
    this.inputMethodPanels,
    this.onCandidate,
    this.onCandidatePage,
    this.inputMethodPanel = DenialInputMethodPanel.empty,
    this.onInputMethod,
    this.shortcuts = false,
    this.onShortcutsChanged,
    this.onStripDragStart,
    this.onStripDragUpdate,
    this.onStripDragEnd,
    this.onStripDragCancel,
    this.onClose,
    this.touchpad,
    this.tools,
  });

  final ShellOskPresentation presentation;

  /// The letters to show; US QWERTY without one.
  final OskLetterLayout? layout;
  final String? layoutName;
  final VoidCallback? onNextLayout;

  final ValueChanged<ShellOskKeyIntent>? onKey;

  /// Presses Super, or lets it go. A tap on the Super key holds it down
  /// until the next tap, so Super+Tab cycles windows and Super with the
  /// touchpad moves them. Let go with nothing in between, Super alone opens
  /// the applications.
  final ValueChanged<bool>? onSuperChanged;

  /// A finger landed on a key.
  final VoidCallback? onKeyDown;

  /// The same for the keys beside the letters, which feel heavier;
  /// [onKeyDown] without it.
  final VoidCallback? onControlDown;

  /// A hold did something: it opened a key's other characters, or changed
  /// the language.
  final VoidCallback? onHold;

  /// A swiping finger crossed onto another key.
  final VoidCallback? onSwipeKey;

  /// A sliding finger moved the cursor or deleted a word, or a held key
  /// acted again.
  final VoidCallback? onSlide;

  /// Size, digits and hand of a portrait sheet; [onHand] changes the hand.
  final OskFit fit;
  final ValueChanged<OskHand>? onHand;

  /// Replaces a mistyped word with its top correction on space or punctuation.
  final bool autocorrect;

  /// Shows a key bubble above the finger while a key is pressed.
  final bool showKeyPopup;

  /// A panel wide enough for it splits in two halves
  /// ([ReferenceShellMetrics.oskSplit]); without it the panel stays whole.
  final bool split;

  /// Initial editor state when the keyboard mounts; [textInputStates] delivers
  /// subsequent updates.
  final DenialTextInputState? textInputState;

  /// The focused editor's state; its content type drives automatic
  /// capitals and the first layer.
  final Stream<DenialTextInputState>? textInputStates;

  /// Answers to [onPredict]. Without them the panel has no strip.
  final Stream<DenialTextPrediction>? predictions;
  final ValueChanged<ShellOskWordRequest>? onPredict;

  /// Which letters may come next, by the last answer: a touch between two
  /// goes to the likelier. Nothing of it shows.
  final ValueGetter<OskOdds?>? odds;

  /// A word was written, where writing is not secret.
  final ValueChanged<ShellOskLesson>? onLearn;
  final ValueChanged<ShellOskSwipe>? onSwipe;

  /// An input method's candidates while it composes: the strip shows them
  /// in place of suggestions, and [onCandidate] picks one by its index.
  /// [onCandidatePage] turns forward with true.
  final Stream<DenialInputMethodPanel>? inputMethodPanels;
  final ValueChanged<int>? onCandidate;
  final ValueChanged<bool>? onCandidatePage;

  /// The input method panel when the keyboard opens; [inputMethodPanels]
  /// brings its changes.
  final DenialInputMethodPanel inputMethodPanel;

  /// Makes fcitx's input method of this name the active one. With it, while
  /// fcitx composes the editor and has two or more input methods, the
  /// language key cycles them in place of [onNextLayout], the space bar
  /// names the active one, and the letters follow its layout.
  final ValueChanged<String>? onInputMethod;

  /// A portrait panel shows its row of shortcut keys.
  final bool shortcuts;
  final ValueChanged<bool>? onShortcutsChanged;

  /// Vertical drags on the suggestion strip close the sheet alongside the
  /// handle directly above it.
  final VoidCallback? onStripDragStart;
  final ValueChanged<double>? onStripDragUpdate;
  final ValueChanged<double>? onStripDragEnd;
  final VoidCallback? onStripDragCancel;

  /// Puts the keyboard away: an arrow under the keys of an upright phone.
  final VoidCallback? onClose;

  /// Shown between a split board's halves where it fits: the touchpad of
  /// desktop mode.
  final Widget? touchpad;

  /// The trays and offers of the sheet's strip.
  final OskTools? tools;

  @override
  State<ShellOskPanel> createState() => _ShellOskPanelState();
}

enum _Shift { off, once, locked }

enum _AutoCapitals { none, sentences, words }

/// zwp_text_input_v3 content hints and purposes the panel acts on.
abstract final class _ContentType {
  static const hintCompletion = 0x1;
  static const hintSpellcheck = 0x2;
  static const hintAutoCapitalization = 0x4;
  static const hintLowercase = 0x8;
  static const hintUppercase = 0x10;
  static const hintTitlecase = 0x20;
  static const hintHidden = 0x40;
  static const hintSensitive = 0x80;
  static const hintLatin = 0x100;
  static const hintMultiline = 0x200;

  static const purposeNormal = 0;
  static const purposeAlpha = 1;
  static const purposeDigits = 2;
  static const purposePhone = 4;
  static const purposeUrl = 5;
  static const purposeEmail = 6;
  static const purposeName = 7;
  static const purposePassword = 8;
  static const purposePin = 9;
  static const purposeTerminal = 13;
  static const numericPurposes = {2, 3, 4, 9};
}

class _Touch {
  _Touch(this.key, this.position) : start = position;

  _PlacedKey key;

  /// The key under the finger as it landed.
  _OskKeySpec? landed;
  Offset position;
  final Offset start;
  final Stopwatch held = Stopwatch()..start();

  /// How many steps the finger has slid along the space bar, or left from
  /// Backspace; null until it slides.
  int? steps;

  /// The words a slide from Backspace deleted, newest last.
  final deleted = <String>[];

  /// The key already acted; lifting the finger only releases it.
  bool done = false;

  /// A repeating key (such as Backspace) has fired at least one repeat while held.
  bool repeated = false;
  Timer? longPress;

  /// Accented letters a long press opened, and the one under the finger.
  List<String>? accents;
  int accent = 0;

  /// Where the finger went and when, while it may still swipe.
  List<({Offset position, Duration time})>? path;

  /// The finger swipes: it types no key, and its path is the word.
  bool swiping = false;

  /// Came from the symbols key: the symbol it lifts from is the only one,
  /// and the letters come back.
  bool momentary = false;

  /// The key under a swiping finger.
  _OskKeySpec? swipeKey;
}

/// A correction the next Backspace takes back.
class _Autocorrection {
  const _Autocorrection(this.typed, this.correction, this.separator);

  final String typed;
  final String correction;
  final String separator;
}

class _SwipedWord {
  const _SwipedWord(this.prefix, this.word, this.alternatives);

  final String prefix;
  final String word;
  final List<String> alternatives;
}

class _StripSuggestions {
  const _StripSuggestions({required this.words, this.autoCommit = false})
    : undo = null;

  const _StripSuggestions.empty({this.undo})
    : words = const [],
      autoCommit = false;

  /// What a tap brings back: the word a correction replaced, or the words a
  /// slide from Backspace deleted.
  final String? undo;

  final List<String> words;

  /// True when Space or punctuation automatically commits [words.first].
  final bool autoCommit;
}

/// Every row but the bottom one is this much taller than it.
const _tallRow = 1.067;

/// Height of the deck's top number/function row relative to the bottom row.
const _deckTopRow = 0.84;

const _separators = ' \n.,!?;:';
const _punctuation = '.,!?;:';

class _ShellOskPanelState extends State<ShellOskPanel> {
  static const _shiftDoubleTap = Duration(milliseconds: 350);
  static const _longPress = Duration(milliseconds: 450);
  static const _repeatDelay = Duration(milliseconds: 400);
  static const _repeatInterval = Duration(milliseconds: 55);
  static const _repeatWords = Duration(milliseconds: 170);

  /// Characters a held Backspace deletes before it goes on by whole words.
  static const _repeatCharacters = 18;

  /// Two spaces this close together end the sentence.
  static const _doubleSpace = Duration(milliseconds: 1100);

  /// How long keys wait for the engine: for the word a finger swiped, and
  /// for the correction of the word a space follows.
  static const _swipeWait = Duration(milliseconds: 600);
  static const _correctionWait = Duration(milliseconds: 120);

  /// Between two questions about a word still being swiped.
  static const _liveInterval = Duration(milliseconds: 110);
  static const _editorSyncGrace = Duration(milliseconds: 200);

  /// How far a finger travels from where it landed, in key pitches, before
  /// it swipes: past the next key, so a finger that slides onto its
  /// neighbour still types the neighbour.
  static const _swipeStart = 1.0;

  /// Samples kept of one swipe; deniald takes no more.
  static const _swipeSamples = 4096;

  late final _OskTouchRecognizer _recognizer = _OskTouchRecognizer(this);
  final _pressed = _PressedKeys();
  final _popup = ValueNotifier<_Bubble?>(null);
  final _trail = _SwipeTrail();
  final _touches = <int, _Touch>{};
  _OskGeometry? _geometry;
  bool _visible = true;

  /// What shows in place of the keys.
  OskTray? _tray;

  /// The strip shows its tools although there are words to suggest.

  /// The keys type here instead of into the editor while the user looks for
  /// an emoji; null while they do not.
  String? _query;
  final _search = ValueNotifier<String>('');
  ({String typed, bool fromStart})? _typedBeforeSearch;

  /// The board is in two halves, which have their own digits.
  bool _split = false;
  bool _numbersShown = false;
  bool _emojiKey = false;

  /// A finger moves the cursor along the space bar.
  final _movingCursor = ValueNotifier<bool>(false);

  _OskLayer _layer = _OskLayer.letters;
  _Shift _shift = _Shift.off;

  /// Shift was set by automatic capitals, which may also clear it.
  bool _shiftAutomatic = false;
  bool _ctrlArmed = false;
  bool _altArmed = false;
  bool _superArmed = false;

  /// Ctrl shows on the symbols key, which a long press armed it from: no
  /// Ctrl key is on screen.
  bool _ctrlOnSymbols = true;
  Duration? _lastShiftDown;
  Timer? _repeat;

  StreamSubscription<DenialTextInputState>? _inputSubscription;
  DenialTextInputState? _input;

  /// The end of what was typed into the focused editor, as far as the panel
  /// knows, and whether it reaches back to the editor's activation.
  String _typed = '';
  bool _typedFromStart = false;

  /// True once [_typed] has held known text in this editor session (typed or
  /// reported by the editor), so extra Backspaces at empty keep start-of-field
  /// capitalization instead of treating the box as unknown pre-existing text.
  bool _typedSinceBegin = false;

  StreamSubscription<DenialTextPrediction>? _predictionSubscription;
  final _strip = ValueNotifier<_StripSuggestions>(
    const _StripSuggestions.empty(),
  );
  int _predictionSerial = 0;

  StreamSubscription<DenialInputMethodPanel>? _candidateSubscription;
  final _candidates = ValueNotifier<DenialInputMethodPanel>(
    DenialInputMethodPanel.empty,
  );

  /// The word last asked about, and its answer once it came.
  /// The question about the word to come, while it is open.
  int? _nextSerial;
  String? _requestedWord;
  DenialTextPrediction? _prediction;

  /// Where each letter of the current word was touched; see
  /// [ShellOskWordRequest.touchX].
  final _wordTouches = <Offset>[];
  bool _wordManualCapital = false;
  Set<String> _languages = const {};
  final _rejectedCorrections = <String>{};
  _Autocorrection? _undo;

  /// What the last slide from Backspace deleted.
  String? _deleted;
  _SwipedWord? _swiped;
  bool _autoSpace = false;

  /// Punctuation took the place of the space after a chosen word: the next
  /// letter brings a space of its own.
  bool _spaceDue = false;

  /// Runs since a space the user typed; stopped by any other key.
  final _sinceSpace = Stopwatch();

  /// A finger holds Shift and has typed with it.
  bool _shiftChorded = false;

  /// Keys pressed while the engine still thinks about what came before them,
  /// in order. They wait while [_queueLimit] runs.
  final _queue = <VoidCallback>[];
  Timer? _queueLimit;
  bool _engineAnswers = false;

  /// The question about the word a finger is still swiping.
  int? _liveSerial;
  final _sinceLive = Stopwatch();

  final _lastOskEdit = Stopwatch();
  int? _pendingSwipeSerial;
  _Shift _pendingSwipeShift = _Shift.off;

  @override
  void initState() {
    super.initState();
    if (widget.textInputState != null) {
      _input = widget.textInputState;
      _beginEditor();
    }
    _inputSubscription = widget.textInputStates?.listen(_handleInput);
    _listenPredictions();
    _listenCandidates();
  }

  void _listenCandidates() {
    _candidates.value = widget.inputMethodPanel;
    _candidateSubscription = widget.inputMethodPanels?.listen((panel) {
      final before = _candidates.value;
      _candidates.value = panel;
      if (before.current != panel.current ||
          !listEquals(before.methods, panel.methods)) {
        setState(() {});
      }
    });
  }

  /// fcitx composes the editor: its active input method, when the keyboard
  /// follows fcitx's.
  DenialInputMethod? get _inputMethod {
    if (widget.onInputMethod == null || _input?.inputMethod != true) {
      return null;
    }
    return _candidates.value.currentMethod;
  }

  /// The language key's action: fcitx's next input method while it
  /// composes, else [ShellOskPanel.onNextLayout].
  VoidCallback? get _onNextLayout {
    if (_inputMethod != null) {
      final next = _candidates.value.nextMethod;
      final onInputMethod = widget.onInputMethod;
      if (next == null || onInputMethod == null) return null;
      return () => onInputMethod(next.name);
    }
    return widget.onNextLayout;
  }

  String? get _layoutName {
    final method = _inputMethod;
    if (method != null) return method.label;
    return widget.layoutName;
  }

  @override
  void didUpdateWidget(ShellOskPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.textInputStates != widget.textInputStates) {
      unawaited(_inputSubscription?.cancel());
      _inputSubscription = widget.textInputStates?.listen(_handleInput);
    }
    if (oldWidget.predictions != widget.predictions) {
      unawaited(_predictionSubscription?.cancel());
      _listenPredictions();
    }
    if (oldWidget.inputMethodPanels != widget.inputMethodPanels) {
      unawaited(_candidateSubscription?.cancel());
      _listenCandidates();
    }
  }

  void _listenPredictions() {
    _predictionSubscription = widget.predictions?.listen(_handlePrediction);
    // An empty word tells which languages are installed.
    widget.onPredict?.call(
      ShellOskWordRequest(
        serial: ++_predictionSerial,
        word: '',
        touchX: const [],
        touchY: const [],
        manualCapital: false,
        greeting: true,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible == _visible) return;
    _visible = visible;
    // The mobile sheet is retained while hidden: each showing starts fresh.
    _tray = null;
    _endSearch();
    _releaseAll();
    _beginEditor();
  }

  @override
  void dispose() {
    unawaited(_inputSubscription?.cancel());
    unawaited(_predictionSubscription?.cancel());
    unawaited(_candidateSubscription?.cancel());
    _dropQueue();
    _releaseAll();
    if (_superArmed) widget.onSuperChanged?.call(false);
    _recognizer.dispose();
    _pressed.dispose();
    _popup.dispose();
    _trail.dispose();
    _strip.dispose();
    _candidates.dispose();
    _movingCursor.dispose();
    _search.dispose();
    super.dispose();
  }

  void _handleInput(DenialTextInputState input) {
    final previous = _input;
    _input = input;
    final begins =
        input.active &&
        (previous == null ||
            !previous.active ||
            previous.activationSerial != input.activationSerial ||
            previous.contentPurpose != input.contentPurpose ||
            previous.contentHint != input.contentHint);
    if (begins) {
      // Another kind of field needs its own keys first.
      if (previous?.contentPurpose != input.contentPurpose ||
          previous?.contentHint != input.contentHint) {
        _tray = null;
      }
      setState(_beginEditor);
    } else if (input.inputMethod != previous?.inputMethod) {
      // An input method takes the field a moment after it opens: drop the
      // sentence capital and suggestions it would turn into other words.
      setState(() {
        _requestedWord = null;
        _prediction = null;
        _strip.value = const _StripSuggestions.empty();
        _updateAutoShift();
      });
    } else {
      final enterChanged =
          input.enterAction != previous?.enterAction ||
          input.active != previous?.active;
      var needsRebuild = enterChanged;
      if (input.active &&
          _query == null &&
          input.textBeforeCursor != null &&
          (input.textBeforeCursor != previous?.textBeforeCursor ||
              input.textBeforeCursorAtStart !=
                  previous?.textBeforeCursorAtStart)) {
        final before = input.textBeforeCursor!;
        final cleared = before.isEmpty && _typed.isNotEmpty;
        final atEmptyStart =
            before.isEmpty && input.textBeforeCursorAtStart && !_typedFromStart;
        final settled =
            !_lastOskEdit.isRunning || _lastOskEdit.elapsed >= _editorSyncGrace;
        if ((before != _typed && (cleared || settled)) ||
            (before == _typed && atEmptyStart)) {
          final beforeShift = _shift;
          _typed = before;
          _typedFromStart = input.textBeforeCursorAtStart;
          if (before.isNotEmpty) _typedSinceBegin = true;
          _undo = null;
          _swiped = null;
          _autoSpace = false;
          _wordTouches.clear();
          _wordManualCapital = false;
          _updateAutoShift();
          _wordChanged();
          if (_shift != beforeShift) needsRebuild = true;
        }
      }
      if (needsRebuild) setState(() {});
    }
  }

  void _emit(ShellOskKeyIntent intent) {
    final query = _query;
    if (query == null) {
      widget.onKey?.call(intent);
      return;
    }
    switch (intent.action) {
      case ShellOskKeyAction.text || ShellOskKeyAction.space:
        _setQuery(query + (intent.text ?? ''));
      case ShellOskKeyAction.replace:
        final replaced = intent.replaced ?? '';
        if (query.endsWith(replaced)) {
          _setQuery(
            query.substring(0, query.length - replaced.length) +
                (intent.text ?? ''),
          );
        }
      case ShellOskKeyAction.backspace when query.isEmpty:
        _setTray(OskTray.emoji);
      case ShellOskKeyAction.backspace:
        _setQuery(_dropLastCodePoint(query));
      case ShellOskKeyAction.key || ShellOskKeyAction.enter:
        break;
    }
  }

  void _setQuery(String query) => _search.value = _query = query;

  void _startSearch() {
    if (_query != null) return;
    setState(() {
      _tray = null;
      _typedBeforeSearch = (typed: _typed, fromStart: _typedFromStart);
      _setQuery('');
      _typed = '';
      _typedFromStart = false;
      _undo = null;
      _swiped = null;
      _layer = _OskLayer.letters;
      if (_shift == _Shift.once) _shift = _Shift.off;
      _strip.value = const _StripSuggestions.empty();
    });
  }

  void _endSearch() {
    final before = _typedBeforeSearch;
    _query = null;
    _typedBeforeSearch = null;
    if (before == null) return;
    _typed = before.typed;
    _typedFromStart = before.fromStart;
    _undo = null;
    _swiped = null;
  }

  /// Runs [key] once everything pressed before it has.
  void _inOrder(VoidCallback key) {
    if (_queueLimit == null) {
      key();
    } else {
      _queue.add(key);
    }
  }

  void _waitForEngine(Duration limit) {
    _queueLimit?.cancel();
    _queueLimit = Timer(limit, _engineDone);
  }

  void _engineDone() {
    if (_queueLimit == null) return;
    _queueLimit!.cancel();
    _queueLimit = null;
    // A key may have to wait for the engine again.
    while (_queue.isNotEmpty && _queueLimit == null) {
      _queue.removeAt(0)();
    }
  }

  void _dropQueue() {
    _queueLimit?.cancel();
    _queueLimit = null;
    _queue.clear();
  }

  /// A web or mail address.
  bool get _isAddress {
    final input = _input;
    return input != null &&
        input.active &&
        (input.contentPurpose == _ContentType.purposeUrl ||
            input.contentPurpose == _ContentType.purposeEmail);
  }

  /// Text that reads as sentences, or an editor that does not say.
  bool get _writesProse {
    final input = _input;
    return input == null ||
        !input.active ||
        input.contentPurpose == _ContentType.purposeNormal ||
        input.contentPurpose == _ContentType.purposeAlpha ||
        input.contentPurpose == _ContentType.purposeName;
  }

  /// A password or another field that hides what it holds.
  bool get _isSecret {
    final input = _input;
    return input != null &&
        input.active &&
        (input.contentHint &
                    (_ContentType.hintHidden | _ContentType.hintSensitive) !=
                0 ||
            input.contentPurpose == _ContentType.purposePassword ||
            input.contentPurpose == _ContentType.purposePin);
  }

  bool get _isTerminal {
    final input = _input;
    return input != null &&
        input.active &&
        input.contentPurpose == _ContentType.purposeTerminal;
  }

  void _noteOskEdit() {
    _lastOskEdit
      ..reset()
      ..start();
  }

  bool get _isNumericEditor {
    final input = _input;
    return input != null &&
        input.active &&
        _ContentType.numericPurposes.contains(input.contentPurpose);
  }

  DenialTextInputEnterAction get _enterAction {
    final input = _input;
    if (input == null ||
        !input.active ||
        _ctrlArmed ||
        _altArmed ||
        _superArmed) {
      return DenialTextInputEnterAction.standard;
    }
    return input.enterAction;
  }

  void _beginEditor() {
    final input = _input;
    final active = input != null && input.active;
    final before = active ? input.textBeforeCursor : null;
    if (before != null) {
      _typed = before;
      _typedFromStart = input!.textBeforeCursorAtStart;
      _typedSinceBegin = before.isNotEmpty;
    } else {
      _typed = '';
      _typedFromStart = true;
      _typedSinceBegin = false;
    }
    // Super stays down: Super+Tab moves to another window, and with it
    // to another editor, between two Tabs.
    _ctrlArmed = false;
    _altArmed = false;
    _dropQueue();
    _endSearch();
    _undo = null;
    _deleted = null;
    _swiped = null;
    _autoSpace = false;
    _spaceDue = false;
    _liveSerial = null;
    _shiftChorded = false;
    _sinceSpace
      ..stop()
      ..reset();
    _rejectedCorrections.clear();
    _lastOskEdit
      ..stop()
      ..reset();
    _pendingSwipeSerial = null;
    _wordTouches.clear();
    _wordManualCapital = false;
    _requestedWord = null;
    _prediction = null;
    _strip.value = const _StripSuggestions.empty();
    _layer = _isNumericEditor ? _OskLayer.pad : _OskLayer.letters;
    _shiftAutomatic = false;
    _shift = active && input.contentHint & _ContentType.hintUppercase != 0
        ? _Shift.locked
        : _Shift.off;
    _updateAutoShift();
  }

  _AutoCapitals get _autoCapitals {
    final input = _input;
    // An input method composes what the keys spell; a capital changes it.
    if (input == null || !input.active || input.inputMethod || _query != null) {
      return _AutoCapitals.none;
    }
    final hint = input.contentHint;
    const refused =
        _ContentType.hintLowercase |
        _ContentType.hintHidden |
        _ContentType.hintSensitive;
    if (hint & refused != 0) return _AutoCapitals.none;
    if (hint & _ContentType.hintTitlecase != 0 ||
        input.contentPurpose == _ContentType.purposeName) {
      return _AutoCapitals.words;
    }
    if (hint & _ContentType.hintAutoCapitalization != 0) {
      return _AutoCapitals.sentences;
    }
    // Multiline and Latin are structural/script hints, not a refusal of
    // automatic capitals.
    final meaningful =
        hint & ~(_ContentType.hintMultiline | _ContentType.hintLatin);
    // An editor that states other hints without capitals does not want them.
    if (meaningful != 0 || input.legacy) return _AutoCapitals.none;
    return input.contentPurpose == _ContentType.purposeNormal ||
            input.contentPurpose == _ContentType.purposeAlpha
        ? _AutoCapitals.sentences
        : _AutoCapitals.none;
  }

  bool get _wantsCapital {
    final mode = _autoCapitals;
    if (mode == _AutoCapitals.none || _layer != _OskLayer.letters) {
      return false;
    }
    if (_typed.isEmpty) return _typedFromStart;
    final last = _typed[_typed.length - 1];
    if (last == '\n') return true;
    if (last != ' ') return false;
    if (mode == _AutoCapitals.words) return true;
    final sentence = _typed.trimRight();
    if (sentence.isEmpty) return _typedFromStart;
    return '.!?'.contains(sentence[sentence.length - 1]);
  }

  /// Turns automatic Shift on where a capital is due and off where it is
  /// no longer, leaving a Shift the user chose alone.
  void _updateAutoShift() {
    if (_shift == _Shift.locked) return;
    final wanted = _wantsCapital;
    if (wanted && _shift == _Shift.off) {
      _shift = _Shift.once;
      _shiftAutomatic = true;
    } else if (!wanted && _shift == _Shift.once && _shiftAutomatic) {
      _shift = _Shift.off;
      _shiftAutomatic = false;
    }
  }

  void _remember(String text) {
    if (text.isNotEmpty) _typedSinceBegin = true;
    _typed += text;
    if (_typed.length > 64) {
      _typed = _typed.substring(_typed.length - 32);
      _typedFromStart = false;
    }
  }

  /// The cursor moved or text changed in a way the panel cannot follow.
  void _forgetTyped() {
    _typed = '';
    _typedFromStart = false;
  }

  void _replaceTyped(String replaced, String text) {
    if (_typed.endsWith(replaced)) {
      _typed = _typed.substring(0, _typed.length - replaced.length) + text;
    } else {
      _forgetTyped();
    }
  }

  // Words.

  static bool _isWordCharacter(String character) =>
      character == "'" || character.toLowerCase() != character.toUpperCase();

  /// The word just before the cursor.
  String get _word {
    var start = _typed.length;
    while (start > 0 && _isWordCharacter(_typed[start - 1])) {
      start--;
    }
    while (start < _typed.length && _typed[start] == "'") {
      start++;
    }
    return _typed.substring(start);
  }

  /// Suggestions suit the editor, and no input method offers its own.
  bool get _predicts {
    final input = _input;
    if (_query != null ||
        widget.onPredict == null ||
        input == null ||
        !input.active) {
      return false;
    }
    if (input.legacy ||
        input.inputMethod ||
        input.contentHint &
                (_ContentType.hintHidden | _ContentType.hintSensitive) !=
            0) {
      return false;
    }
    return input.contentPurpose == _ContentType.purposeNormal ||
        input.contentPurpose == _ContentType.purposeAlpha ||
        input.contentPurpose == _ContentType.purposeName;
  }

  /// A finger may swipe across the letters, with or without an editor:
  /// never in a secret field, nor in one an input method composes.
  bool get _swipes {
    if (widget.onSwipe == null || _layer != _OskLayer.letters) return false;
    final input = _input;
    if (input == null || !input.active) return true;
    return !input.inputMethod &&
        input.contentHint &
                (_ContentType.hintHidden | _ContentType.hintSensitive) ==
            0;
  }

  /// Corrections suit the editor: not names, and not an editor that
  /// states hints without asking for spellchecking or completion.
  bool get _autocorrects {
    final input = _input;
    if (!widget.autocorrect ||
        !_predicts ||
        input!.contentPurpose == _ContentType.purposeName) {
      return false;
    }
    final hint = input.contentHint;
    final meaningful =
        hint & ~(_ContentType.hintMultiline | _ContentType.hintLatin);
    return meaningful == 0 ||
        hint & (_ContentType.hintSpellcheck | _ContentType.hintCompletion) != 0;
  }

  static const _unknownTouch = Offset(double.nan, double.nan);

  /// Keeps the word's touches in step with [_typed] and asks about a
  /// changed word.
  void _wordChanged() {
    final word = _word;
    final length = word.runes.length;
    if (_wordTouches.length > length) {
      _wordTouches.removeRange(length, _wordTouches.length);
    }
    while (_wordTouches.length < length) {
      // A word Backspace returned to: where it was touched is gone.
      _wordTouches.insert(0, _unknownTouch);
    }
    if (length == 0) _wordManualCapital = false;
    if (word == _requestedWord) return;
    _requestedWord = word;
    _prediction = null;
    _nextSerial = null;
    if (word.isEmpty || !_predicts) {
      _strip.value = const _StripSuggestions.empty();
      if (!_predicts) return;
      _nextSerial = _predictionSerial + 1;
    }
    widget.onPredict?.call(
      ShellOskWordRequest(
        serial: ++_predictionSerial,
        word: word,
        before: _typed.substring(0, _typed.length - word.length),
        fromStart: _typedFromStart,
        letters: _layout.keys,
        touchX: [for (final touch in _wordTouches) touch.dx],
        touchY: [for (final touch in _wordTouches) touch.dy],
        manualCapital: _wordManualCapital,
      ),
    );
  }

  /// The words that may come next, while nothing of one is typed.
  void _showNext(DenialTextPrediction prediction) {
    _nextSerial = null;
    if (!_typed.endsWith(' ') || !_typedSinceBegin || _deleted != null) return;
    final next = {
      for (final word in prediction.suggestions)
        _formatSwipedWord(word, _shift),
    }.toList();
    if (next.isEmpty) return;
    final undo = _undo;
    _strip.value = _StripSuggestions(
      words: [
        next.first,
        // The word a correction took the place of keeps its way back.
        if (undo != null && undo.typed.trim().isNotEmpty) '“${undo.typed}”',
        ...next.skip(1),
      ].take(3).toList(growable: false),
    );
  }

  void _teach(String word, String before, {bool capital = false, String? not}) {
    if (word.isEmpty || !_predicts) return;
    widget.onLearn?.call(
      ShellOskLesson(
        word: word,
        before: before,
        fromStart: _typedFromStart,
        ownCapital: capital,
        insteadOf: not,
      ),
    );
  }

  String _formatSwipedWord(String word, _Shift shift) {
    if (word.isEmpty || shift == _Shift.off) return word;
    if (shift == _Shift.locked) return word.toUpperCase();
    // Keep words that already have their own capitals ("I'm", "Monday").
    if (word != word.toLowerCase()) return word;
    final first = word[0];
    final upper = _layout.capitals[first] ?? first.toUpperCase();
    return upper + word.substring(1);
  }

  bool get _needsSwipeSpace {
    if (_typed.isEmpty) return false;
    final last = _typed[_typed.length - 1];
    return !' \n\t([{"\'/-'.contains(last);
  }

  void _handlePrediction(DenialTextPrediction prediction) {
    final nextLanguages = prediction.languages.toSet();
    final languagesChanged = !setEquals(_languages, nextLanguages);
    _languages = nextLanguages;
    final word = prediction.word;
    if (prediction.serial != _predictionSerial) {
      if (languagesChanged && _word.isNotEmpty && _predicts) {
        _requestedWord = null;
        _prediction = null;
        _wordChanged();
      }
      return;
    }
    _engineAnswers = true;
    if (word.isEmpty) {
      if (prediction.serial == _nextSerial) {
        _showNext(prediction);
        return;
      }
      if (prediction.serial == _liveSerial) {
        _showLiveWord(prediction);
        return;
      }
      if (prediction.serial != _pendingSwipeSerial) return;
      _pendingSwipeSerial = null;
      final best = prediction.correction;
      if (best == null || best.isEmpty) {
        _strip.value = const _StripSuggestions.empty();
        _engineDone();
        return;
      }
      final shift = _pendingSwipeShift;
      final committed = _formatSwipedWord(best, shift);
      final alts = <String>[
        committed,
        for (final suggestion in prediction.suggestions)
          if (suggestion.isNotEmpty) _formatSwipedWord(suggestion, shift),
      ];
      final uniqueAlts = <String>[];
      for (final alt in alts) {
        if (!uniqueAlts.contains(alt)) uniqueAlts.add(alt);
        if (uniqueAlts.length >= 3) break;
      }
      final prefix = _needsSwipeSpace ? ' ' : '';
      final beforeShift = _shift;
      _noteOskEdit();
      _emit(ShellOskKeyIntent.text(prefix + committed));
      _remember(prefix + committed);
      _undo = null;
      _autoSpace = false;
      _wordTouches.clear();
      _wordManualCapital = false;
      _requestedWord = null;
      _prediction = null;
      _swiped = _SwipedWord(prefix, committed, uniqueAlts);
      _strip.value = _StripSuggestions(words: uniqueAlts);
      if (_shift == _Shift.once) {
        _shift = _Shift.off;
        _shiftAutomatic = false;
      }
      _updateAutoShift();
      if (_shift != beforeShift) setState(() {});
      _engineDone();
      return;
    }
    if (word != _requestedWord) {
      return;
    }
    _prediction = prediction;
    final correction = prediction.correction;
    final rejected = _rejectedCorrections.contains(word.toLowerCase());
    final committed = _autocorrects && !rejected ? correction : null;
    _strip.value = _StripSuggestions(
      words: [
        committed ?? word,
        if (committed != null) word else ?correction,
        ...prediction.suggestions,
      ].take(3).toList(growable: false),
      autoCommit: committed != null,
    );
    _engineDone();
  }

  /// The word under a finger that still swipes: shown, not typed.
  void _showLiveWord(DenialTextPrediction prediction) {
    _liveSerial = null;
    final best = prediction.correction;
    if (best == null || best.isEmpty) return;
    if (!_touches.values.any((touch) => touch.swiping)) return;
    _strip.value = _StripSuggestions(
      words: {
        for (final word in [best, ...prediction.suggestions])
          if (word.isNotEmpty) _formatSwipedWord(word, _shift),
      }.take(3).toList(growable: false),
    );
  }

  /// A space or punctuation mark that replaces a mistyped word with its
  /// correction, the mark included: one replacement, never a replacement
  /// and a key, which an editor may apply in either order. Enter types
  /// as it is; it may submit.
  _Autocorrection? _correctWord(String separator) {
    final word = _word;
    final correction = _prediction?.correction;
    if (!_autocorrects ||
        separator == '\n' ||
        correction == null ||
        word.isEmpty ||
        word != _requestedWord ||
        _rejectedCorrections.contains(word.toLowerCase())) {
      return null;
    }
    _emit(ShellOskKeyIntent.replace(word, correction + separator));
    _replaceTyped(word, correction + separator);
    return _Autocorrection(word, correction, separator);
  }

  void _pickSuggestion(String choice) {
    // Its word is not typed yet.
    if (_queueLimit != null || _touches.values.any((touch) => touch.swiping)) {
      return;
    }
    final swiped = _swiped;
    if (swiped != null) {
      widget.onKeyDown?.call();
      if (choice != swiped.word) {
        _noteOskEdit();
        _emit(ShellOskKeyIntent.replace(swiped.word, choice));
        _replaceTyped(swiped.word, choice);
        final reordered = [
          choice,
          for (final alt in swiped.alternatives)
            if (alt != choice) alt,
        ];
        _swiped = _SwipedWord(swiped.prefix, choice, reordered);
        _strip.value = _StripSuggestions(words: reordered);
      }
      return;
    }
    final word = _word;
    final undo = _undo;
    if (undo != null && choice == '“${undo.typed}”') {
      widget.onKeyDown?.call();
      _backspace();
      return;
    }
    if (word.isEmpty && !_typed.endsWith(' ')) return;
    widget.onKeyDown?.call();
    _noteOskEdit();
    _teach(
      choice,
      _typed.substring(0, _typed.length - word.length),
      capital: _wordManualCapital,
    );
    if (word.isEmpty) {
      _emit(ShellOskKeyIntent.text('$choice '));
      _update(() {
        _remember('$choice ');
        _autoSpace = true;
      });
      return;
    }
    _update(() {
      if (choice == word) {
        _rejectedCorrections.add(word.toLowerCase());
        _emit(const ShellOskKeyIntent.space());
      } else {
        _emit(ShellOskKeyIntent.replace(word, '$choice '));
      }
      _replaceTyped(word, '$choice ');
      _autoSpace = true;
      if (_layer != _OskLayer.letters && !_isNumericEditor) {
        _layer = _OskLayer.letters;
        _shift = _Shift.off;
        _shiftAutomatic = false;
      }
    });
  }

  /// The layout's own accents first, then those of the languages
  /// predictions are installed for.
  ///
  /// The top letters hold the digits too, ahead of accents the layout itself
  /// has no use for.
  List<String> _accentsFor(_OskKeySpec spec) {
    if (!spec.isLetter) {
      return spec.value == null
          ? const []
          : spec.value == '.' && _isAddress
          ? oskAddressEndings
          : oskAlternates[spec.value] ?? const [];
    }
    final digit = _digitFor(spec);
    final own = oskAccents[_layout.language]?[spec.value];
    return {
      if (own == null) ?digit,
      for (final language in {_layout.language, ..._languages})
        ...?oskAccents[language]?[spec.value],
      ?digit,
      // Names and loanwords, whatever the language.
      if (_latin) ...?oskLatinAccents[spec.value],
    }.toList(growable: false);
  }

  bool get _latin => _layout.keys.any((row) => row.contains('e'));

  /// The digit above [spec] on a real keyboard: the first ten keys of the
  /// top row. The deck has a row of digits of its own.
  String? _digitFor(_OskKeySpec spec) {
    if (widget.presentation == ShellOskPresentation.deck ||
        _numbersShown ||
        _layer != _OskLayer.letters) {
      return null;
    }
    final index = _layout.keys.first.indexOf(spec.value ?? '');
    return index < 0 || index > 9 ? null : '${(index + 1) % 10}';
  }

  /// The comma beside the space bar opens the emoji when held, where the
  /// language key has taken the place of theirs.
  bool _holdsEmoji(_OskKeySpec spec) =>
      _emojiKey &&
      _onNextLayout != null &&
      _layer == _OskLayer.letters &&
      spec.side &&
      spec.value == ',';

  void _holdForEmoji(_Touch touch) {
    touch.longPress = null;
    if (touch.done) return;
    touch.done = true;
    _popup.value = null;
    (widget.onHold ?? widget.onKeyDown)?.call();
    _setTray(OskTray.emoji);
  }

  Offset _touchOffset(_Touch touch) {
    final geometry = _geometry;
    if (geometry == null) return _unknownTouch;
    final center = touch.key.rect.center;
    return Offset(
      (touch.position.dx - center.dx) / geometry.pitch,
      (touch.position.dy - center.dy) / geometry.rowPitch,
    );
  }

  // Touches, called by the recognizer.

  /// The key a touch at [position] is meant for. Between two letters the one
  /// that goes on with the word has the wider reach; the middle of a key is
  /// always its own.
  _PlacedKey? _meantKey(Offset position) {
    final geometry = _geometry;
    final key = geometry?.keyAt(position);
    if (geometry == null ||
        key == null ||
        !key.spec.isLetter ||
        _layer != _OskLayer.letters ||
        _queueLimit != null ||
        _ctrlArmed ||
        _altArmed ||
        _superArmed ||
        !_predicts) {
      return key;
    }
    final odds = widget.odds?.call();
    if (odds == null) return key;
    Offset from(_PlacedKey key) => Offset(
      (position.dx - key.rect.center.dx) / geometry.pitch,
      (position.dy - key.rect.center.dy) / geometry.rowPitch,
    );
    final off = from(key);
    if (OskOdds.sure(off.dx, off.dy)) return key;
    var word = _word;
    final before = _typed.substring(0, _typed.length - word.length);
    // This finger types the letters still held.
    for (final touch in _touches.values) {
      if (touch.done) continue;
      final held = touch.key.spec;
      if (!held.isLetter || touch.swiping) return key;
      word += held.value ?? '';
    }
    final chance = odds.after(before, word);
    if (chance == null) return key;
    var meant = key;
    var least = double.infinity;
    for (final row in geometry.rows) {
      for (final other in row) {
        if (!other.spec.isLetter) continue;
        final off = from(other);
        if (off.dx.abs() > 0.95 || off.dy.abs() > 0.95) continue;
        final cost = OskOdds.cost(
          off.dx,
          off.dy,
          chance(other.spec.value ?? ''),
        );
        if (cost < least) {
          least = cost;
          meant = other;
        }
      }
    }
    return meant;
  }

  bool _touchDown(int pointer, Offset position, Duration time) {
    final key = _meantKey(position);
    if (!_visible || key == null) return false;
    // A swipe is one finger's: the next finger ends it, and types after it.
    for (final MapEntry(key: other, value: touch)
        in _touches.entries.toList()) {
      if (touch.swiping) _touchUp(other);
    }
    final swipes =
        _touches.isEmpty &&
        _swipes &&
        key.spec.isLetter &&
        !_ctrlArmed &&
        !_altArmed &&
        !_superArmed;
    // A finger that lands commits the keys still held: fast typists touch
    // the next key before lifting the last.
    for (final MapEntry(key: other, value: touch)
        in _touches.entries.toList()) {
      if (!touch.done && touch.key.spec.rollsOver) {
        _recognizer.claim(other);
        touch.done = true;
        touch.longPress?.cancel();
        _inOrder(() => _commit(touch.key.spec, touch: touch));
      }
    }
    for (final touch in _touches.values) {
      touch.path = null;
    }
    final touch = _Touch(key, position)
      ..landed = _geometry?.keyAt(position)?.spec;
    if (swipes) touch.path = [(position: position, time: time)];
    _touches[pointer] = touch;
    if (key.spec.control == null) {
      widget.onKeyDown?.call();
    } else {
      (widget.onControlDown ?? widget.onKeyDown)?.call();
    }
    _pressed.press(key.spec);
    _popup.value = widget.showKeyPopup && key.spec.showsPopup
        ? _Bubble(key, _geometry!.size.width)
        : null;
    if (_holdsEmoji(key.spec)) {
      touch.longPress = Timer(_longPress, () => _holdForEmoji(touch));
    } else if (!_superArmed && _accentsFor(key.spec).isNotEmpty) {
      touch.longPress = Timer(_longPress, () => _openAccents(touch));
    }
    final control = key.spec.control;
    if (control != null && key.spec.repeats) {
      touch.done = true;
      // A key with Ctrl, Alt, or Super acts once.
      final repeat = !_ctrlArmed && !_altArmed && !_superArmed;
      _inOrder(() => _handleControl(control, key.spec));
      if (repeat) {
        _repeat?.cancel();
        _repeat = Timer(_repeatDelay, () => _repeatKey(touch, key.spec, 1));
      }
      return true;
    }
    switch (control) {
      case _OskControl.shift:
        touch.done = true;
        _tapShift(time);
      case _OskControl.ctrl || _OskControl.alt || _OskControl.superKey:
        touch.done = true;
        _handleControl(control!, key.spec);
      case _OskControl.symbols:
        touch.longPress = Timer(_longPress, () => _armCtrl(touch));
      case _OskControl.space when _onNextLayout != null:
        touch.longPress = Timer(_longPress, () => _holdSpace(touch));
      default:
        break;
    }
    return true;
  }

  /// A held key acts again. Backspace goes on by whole words once it is
  /// clear that more than a few letters go; not where a word cannot be seen.
  void _repeatKey(_Touch touch, _OskKeySpec spec, int count) {
    touch.repeated = true;
    final words =
        spec.control == _OskControl.backspace &&
        count > _repeatCharacters &&
        !_isSecret &&
        !_isTerminal;
    if (words) {
      _deleteWord();
    } else {
      _handleControl(spec.control!, spec);
    }
    widget.onSlide?.call();
    _repeat = Timer(
      words ? _repeatWords : _repeatInterval,
      () => _repeatKey(touch, spec, count + 1),
    );
  }

  /// The next language, as a hold on the space bar does everywhere.
  void _holdSpace(_Touch touch) {
    touch.longPress = null;
    if (touch.done) return;
    touch.done = true;
    (widget.onHold ?? widget.onKeyDown)?.call();
    _onNextLayout?.call();
  }

  void _touchMove(int pointer, Offset position, Duration time) {
    final touch = _touches[pointer];
    final geometry = _geometry;
    if (touch == null || geometry == null) return;
    final path = touch.path;
    if (path != null && path.length < _swipeSamples) {
      path.add((position: position, time: time));
    }
    if (touch.swiping) {
      _trail.add(position);
      final under = geometry.keyAt(position)?.spec;
      if (under != null && under != touch.swipeKey) {
        touch.swipeKey = under;
        widget.onSwipeKey?.call();
      }
      _askLive(path!);
      return;
    }
    if (_slide(touch, position, geometry)) return;
    if (_slideOffModifier(touch, position, geometry) || touch.done) return;
    if (path != null &&
        touch.accents == null &&
        (position - path.first.position).distance >=
            geometry.pitch * _swipeStart) {
      _startSwipe(touch);
      return;
    }
    final accents = touch.accents;
    if (accents != null) {
      final index = _Bubble(
        touch.key,
        geometry.size.width,
        accents,
      ).choiceAt(position);
      if (index != touch.accent) {
        touch.accent = index;
        _popup.value = _Bubble(touch.key, geometry.size.width, accents, index);
      }
      return;
    }
    touch.position = position;
    if (touch.key.hit.inflate(geometry.slideMargin).contains(position)) return;
    final next = geometry.keyAt(position);
    if (next == null || next.spec == touch.key.spec) return;
    // Still where it landed, which was meant for the key beside.
    if (next.spec == touch.landed) return;
    touch.landed = null;
    // The finger slid to another key: it types that one instead.
    touch.longPress?.cancel();
    touch.longPress = null;
    _pressed.lift(touch.key.spec, heldFor: _PressedKeys.minimum);
    touch.key = next;
    _pressed.press(next.spec);
    _popup.value = widget.showKeyPopup && next.spec.showsPopup
        ? _Bubble(next, geometry.size.width)
        : null;
    if (_holdsEmoji(next.spec)) {
      touch.longPress = Timer(_longPress, () => _holdForEmoji(touch));
    } else if (_accentsFor(next.spec).isNotEmpty) {
      touch.longPress = Timer(_longPress, () => _openAccents(touch));
    }
  }

  /// A finger that slides off Shift types the capital it lifts from, and one
  /// that slides off the symbols key types one symbol. True while the keys
  /// change under it.
  bool _slideOffModifier(_Touch touch, Offset position, _OskGeometry geometry) {
    final control = touch.key.spec.control;
    final shift = control == _OskControl.shift && touch.done;
    final symbols =
        control == _OskControl.symbols &&
        _layer == _OskLayer.letters &&
        !touch.done;
    if (!shift && !symbols ||
        touch.momentary ||
        _ctrlArmed ||
        _altArmed ||
        _superArmed ||
        touch.key.hit.inflate(geometry.slideMargin).contains(position)) {
      return false;
    }
    touch.longPress?.cancel();
    touch.longPress = null;
    touch.momentary = symbols;
    if (shift) {
      touch.done = false;
      if (_shift == _Shift.off) {
        setState(() {
          _shift = _Shift.once;
          _shiftAutomatic = false;
        });
      }
      return false;
    }
    _setLayer(_OskLayer.numbers);
    return true;
  }

  /// Moves the cursor as the finger slides along the space bar, or deletes
  /// words as it slides left from Backspace. True while it does either.
  bool _slide(_Touch touch, Offset position, _OskGeometry geometry) {
    if (_ctrlArmed || _altArmed || _superArmed) return false;
    final control = touch.key.spec.control;
    final slid = position.dx - touch.start.dx;
    final pitch = geometry.pitch;
    final steps = touch.steps;
    switch (control) {
      case _OskControl.space:
        // Past what a tap wobbles by, and more sideways than up.
        if (steps == null) {
          if (touch.done ||
              slid.abs() < pitch * 0.6 ||
              slid.abs() < (position.dy - touch.start.dy).abs()) {
            return false;
          }
          touch.longPress?.cancel();
          touch
            ..done = true
            ..steps = slid ~/ (pitch * 0.35);
          _movingCursor.value = true;
          widget.onSlide?.call();
          return true;
        }
        final next = slid ~/ (pitch * 0.35);
        for (var step = steps; step != next; step += (next - step).sign) {
          _sendCursorKey(ShellOskKeyIntent.key(next > step ? 'Right' : 'Left'));
        }
        if (next != steps) widget.onSlide?.call();
        touch.steps = next;
        return true;
      case _OskControl.backspace:
        final next = math.max(0, -slid ~/ (pitch * 0.7));
        if (steps == null && next == 0) return false;
        if (steps == null) {
          _repeat?.cancel();
          _repeat = null;
        }
        final before = steps ?? 0;
        for (var step = before; step < next; step++) {
          touch.deleted.add(_deleteWord());
        }
        for (var step = before; step > next; step--) {
          final word = touch.deleted.removeLast();
          if (word.isNotEmpty) _typeText(word);
        }
        if (next != before) widget.onSlide?.call();
        touch.steps = next;
        return true;
      default:
        return false;
    }
  }

  /// Deletes the word before the cursor with the spaces after it, and
  /// returns what it deleted: nothing when the panel cannot know.
  String _deleteWord() {
    final word = RegExp(r'(\S+|\n)[^\S\n]*$').firstMatch(_typed)?[0] ?? '';
    if (word.isEmpty) {
      _sendCursorKey(const ShellOskKeyIntent.backspace(ctrl: true));
      return '';
    }
    _noteOskEdit();
    _emit(ShellOskKeyIntent.replace(word, ''));
    _update(() => _replaceTyped(word, ''));
    return word;
  }

  /// What the undo in the strip brings back, if anything.
  String? get _undoLabel {
    final typed = _undo?.typed.trim() ?? '';
    if (typed.isNotEmpty) return typed;
    return _deleted?.trim();
  }

  void _syncUndo() {
    final undo = _undoLabel;
    final strip = _strip.value;
    if (strip.words.isEmpty && strip.undo != undo) {
      _strip.value = _StripSuggestions.empty(undo: undo);
    }
  }

  void _takeBack() {
    (widget.onControlDown ?? widget.onKeyDown)?.call();
    if (_undo != null) {
      _backspace();
    } else if (_deleted case final deleted?) {
      _typeText(deleted);
    }
  }

  /// Types [text] as it is, from a tray or an offer.
  void _typeText(String text) {
    _noteOskEdit();
    _emit(ShellOskKeyIntent.text(text));
    _update(() => _remember(text));
  }

  /// The finger swipes from here on: its key does not type, and the trail
  /// starts where it landed.
  void _startSwipe(_Touch touch) {
    touch.swiping = true;
    touch.done = true;
    touch.swipeKey = _geometry?.keyAt(touch.path!.last.position)?.spec;
    touch.longPress?.cancel();
    touch.longPress = null;
    _pressed.lift(touch.key.spec, heldFor: _PressedKeys.minimum);
    _popup.value = null;
    _trail.begin([for (final sample in touch.path!) sample.position]);
  }

  /// Asks what the path so far says, not faster than the engine answers.
  void _askLive(List<({Offset position, Duration time})> path) {
    if (_queueLimit != null) return;
    final asked = _sinceLive.isRunning;
    if (asked && _sinceLive.elapsed < _liveInterval) return;
    if (_liveSerial != null && _sinceLive.elapsed < _swipeWait) return;
    _sinceLive
      ..reset()
      ..start();
    _liveSerial = _askSwipe(path);
  }

  /// Asks for the word of a path the finger has finished.
  void _sendSwipe(List<({Offset position, Duration time})> path) {
    // Suggestions for the word before belong to it no more.
    _requestedWord = null;
    _prediction = null;
    _swiped = null;
    _liveSerial = null;
    final serial = _askSwipe(path);
    if (serial == null) return;
    _pendingSwipeSerial = serial;
    _pendingSwipeShift = _shift;
    if (_engineAnswers) _waitForEngine(_swipeWait);
  }

  /// Sends a path in the units of [ShellOskSwipe], and returns its serial.
  int? _askSwipe(List<({Offset position, Duration time})> path) {
    final geometry = _geometry;
    final onSwipe = widget.onSwipe;
    if (geometry == null || onSwipe == null) return null;
    final top = geometry.letters;
    if (top == null) return null;
    final origin = top.rect.center;
    final start = path.first.time;
    final milliseconds = <int>[];
    var last = 0;
    for (final sample in path) {
      last = math.max(last, (sample.time - start).inMilliseconds);
      milliseconds.add(last);
    }
    final serial = ++_predictionSerial;
    onSwipe(
      ShellOskSwipe(
        serial: serial,
        // A split board's path as if drawn on the unsplit one, which the
        // decoder knows.
        x: [
          for (final sample in path)
            (geometry.unsplit(sample.position).dx - origin.dx) / geometry.pitch,
        ],
        y: [
          for (final sample in path)
            (sample.position.dy - origin.dy) / geometry.rowPitch,
        ],
        milliseconds: milliseconds,
      ),
    );
    return serial;
  }

  void _openAccents(_Touch touch) {
    touch.longPress = null;
    final accents = _accentsFor(touch.key.spec);
    if (touch.done || accents.isEmpty) return;
    touch.accents = accents;
    touch.accent = 0;
    (widget.onHold ?? widget.onKeyDown)?.call();
    _popup.value = _Bubble(touch.key, _geometry!.size.width, accents);
  }

  void _touchUp(int pointer) {
    final touch = _touches.remove(pointer);
    if (touch == null) return;
    if (touch.swiping) {
      _trail.end();
      widget.onKeyDown?.call();
      final path = touch.path!;
      _inOrder(() => _sendSwipe(path));
    } else if (!touch.done) {
      final spec = touch.key.spec;
      if (!touch.momentary) {
        _inOrder(() => _commit(spec, touch: touch));
      } else if (spec.control != _OskControl.symbols) {
        _inOrder(() {
          _commit(spec, touch: touch);
          _setLayer(_OskLayer.letters);
        });
      }
    } else if (touch.repeated) {
      widget.onKeyDown?.call();
    }
    if (touch.deleted.isNotEmpty) {
      final deleted = touch.deleted.reversed.join();
      _deleted = deleted.trim().isEmpty ? null : deleted;
      _syncUndo();
    }
    _release(touch, pointer: pointer);
    if (touch.key.spec.control == _OskControl.shift && _shiftChorded) {
      _shiftChorded = false;
      if (_shift == _Shift.once) {
        setState(() {
          _shift = _Shift.off;
          _shiftAutomatic = false;
        });
      }
    }
  }

  void _touchCancel(int pointer) {
    final touch = _touches.remove(pointer);
    if (touch == null) return;
    if (touch.swiping) {
      _trail.end();
      _liveSerial = null;
      _strip.value = const _StripSuggestions.empty();
    }
    _release(touch, pointer: pointer);
  }

  void _release(_Touch touch, {required int pointer}) {
    touch.longPress?.cancel();
    if (touch.key.spec.repeats) {
      _repeat?.cancel();
      _repeat = null;
    }
    if (touch.key.spec.control == _OskControl.space) {
      _movingCursor.value = false;
    }
    _pressed.lift(touch.key.spec, heldFor: touch.held.elapsed);
    if (_popup.value?.placed.spec == touch.key.spec) _popup.value = null;
  }

  void _releaseAll() {
    for (final touch in _touches.values) {
      touch.longPress?.cancel();
    }
    _touches.clear();
    _repeat?.cancel();
    _repeat = null;
    _pressed.clear();
    _movingCursor.value = false;
    _popup.value = null;
    _trail.clear();
  }

  // Key actions.

  /// Applies [change], then automatic capitals, and rebuilds only when
  /// the keys look different.
  /// A correction survives only until the next action.
  void _update(VoidCallback change) {
    final before = (_layer, _shift, _ctrlArmed, _altArmed, _superArmed);
    final undo = _undo;
    final swiped = _swiped;
    final autoSpace = _autoSpace;
    final spaceDue = _spaceDue;
    final deleted = _deleted;
    change();
    if (identical(_undo, undo)) _undo = null;
    if (identical(_swiped, swiped)) _swiped = null;
    if (_autoSpace && autoSpace) _autoSpace = false;
    if (_spaceDue && spaceDue) _spaceDue = false;
    if (identical(_deleted, deleted)) _deleted = null;
    _pendingSwipeSerial = null;
    _updateAutoShift();
    _wordChanged();
    _syncUndo();
    if ((_layer, _shift, _ctrlArmed, _altArmed, _superArmed) != before) {
      setState(() {});
    }
  }

  void _commit(_OskKeySpec spec, {_Touch? touch}) {
    final control = spec.control;
    if (control != null) {
      _handleControl(control, spec);
      return;
    }
    final capital = _shift != _Shift.off;
    final named = _ctrlArmed || _altArmed || _superArmed
        ? spec.namedKey(capital: capital)
        : null;
    if (named != null) {
      _sendCursorKey(_modifiedKey(named));
      return;
    }
    final accent = touch == null ? null : touch.accents?[touch.accent];
    final text = accent == null
        ? spec.outputText(capital: capital)
        : capital
        ? accent.toUpperCase()
        : accent;
    if (text.isNotEmpty &&
        _punctuation.contains(text) &&
        _autoSpace &&
        _typed.endsWith(' ')) {
      _noteOskEdit();
      _emit(ShellOskKeyIntent.replace(' ', text));
      _update(() {
        _replaceTyped(' ', text);
        _spaceDue = _writesProse;
      });
      return;
    }
    if (text.isNotEmpty && _separators.contains(text)) {
      _sendSeparator(ShellOskKeyIntent.text(text), text);
      return;
    }
    // A word swiped or chosen ends where the next one starts.
    final space =
        _writesProse &&
            (_swiped != null || _spaceDue) &&
            text.length == 1 &&
            (_isWordCharacter(text) && text != "'")
        ? ' '
        : '';
    _noteOskEdit();
    _emit(ShellOskKeyIntent.text('$space$text'));
    _update(() {
      if (space.isNotEmpty) {
        _remember(space);
        _wordTouches.clear();
      }
      if (text.length == 1 && _isWordCharacter(text)) {
        if (_word.isEmpty) {
          _wordManualCapital = capital && !_shiftAutomatic;
        }
        _wordTouches.add(
          touch == null || !spec.isLetter ? _unknownTouch : _touchOffset(touch),
        );
      }
      _remember(text);
      if (_shift == _Shift.once && spec.isLetter) {
        // While a finger holds Shift every letter is a capital.
        if (_touches.values.any(
          (touch) => touch.key.spec.control == _OskControl.shift,
        )) {
          _shiftChorded = true;
        } else {
          _shift = _Shift.off;
          _shiftAutomatic = false;
        }
      }
    });
  }

  /// A second space right after a word's ends the sentence.
  bool _endSentence() {
    final quick = _sinceSpace.isRunning && _sinceSpace.elapsed < _doubleSpace;
    if (!quick ||
        !_predicts ||
        _input!.contentPurpose == _ContentType.purposeName ||
        !_wordAndSpace.hasMatch(_typed)) {
      return false;
    }
    _noteOskEdit();
    _emit(const ShellOskKeyIntent.replace(' ', '. '));
    _sinceSpace
      ..stop()
      ..reset();
    _update(() {
      _replaceTyped(' ', '. ');
      // Backspace gives the two spaces back.
      _undo = const _Autocorrection(' ', '.', ' ');
    });
    return true;
  }

  static final _wordAndSpace = RegExp(
    r'''[\p{L}\p{N}'")\]] $''',
    unicode: true,
  );

  /// A space, newline or punctuation mark, after correcting the word
  /// before it.
  void _sendSeparator(
    ShellOskKeyIntent intent,
    String text, {
    _OskLayer? nextLayer,
    bool waited = false,
  }) {
    final word = _word;
    // A quick space may come before the engine's word on the last letter.
    if (!waited &&
        _engineAnswers &&
        _autocorrects &&
        text != '\n' &&
        word.isNotEmpty &&
        word == _requestedWord &&
        _prediction == null &&
        !_rejectedCorrections.contains(word.toLowerCase())) {
      _waitForEngine(_correctionWait);
      _queue.insert(
        0,
        () => _sendSeparator(intent, text, nextLayer: nextLayer, waited: true),
      );
      return;
    }
    if (text == ' ' && _endSentence()) return;
    _noteOskEdit();
    final before = _typed.substring(0, _typed.length - word.length);
    final capital = _wordManualCapital;
    final fromStart = _typedFromStart;
    final doubtful =
        _prediction?.correction != null &&
        !_rejectedCorrections.contains(word.toLowerCase());
    _update(() {
      final correction = _correctWord(text);
      // A word the engine would change, where it may not, teaches nothing.
      if (word.isNotEmpty && _predicts && (correction != null || !doubtful)) {
        widget.onLearn?.call(
          ShellOskLesson(
            word: correction?.correction ?? word,
            before: before,
            fromStart: fromStart,
            ownCapital: capital,
          ),
        );
      }
      if (correction == null) {
        _emit(intent);
        _remember(text);
      } else {
        _undo = correction;
      }
      _sinceSpace
        ..stop()
        ..reset();
      if (text == ' ') _sinceSpace.start();
      if (nextLayer != null && nextLayer != _layer) {
        _layer = nextLayer;
        _shift = _Shift.off;
        _shiftAutomatic = false;
      }
    });
  }

  void _handleControl(_OskControl control, [_OskKeySpec? spec]) {
    switch (control) {
      case _OskControl.shift:
        _tapShift(null);
      case _OskControl.symbols when _ctrlArmed && _ctrlOnSymbols:
        _toggleModifier(_OskControl.ctrl);
      case _OskControl.symbols:
        _setLayer(_OskLayer.numbers);
      case _OskControl.extraSymbols:
        _setLayer(_OskLayer.symbols);
      case _OskControl.letters:
        _setLayer(_OskLayer.letters);
      case _OskControl.pad:
        _setLayer(_OskLayer.pad);
      case _OskControl.emoji:
        _setTray(OskTray.emoji);
      case _OskControl.space:
        _sendTyped(const ShellOskKeyIntent.space(), ' ');
      case _OskControl.backspace:
        _backspace();
      case _OskControl.enter:
        _sendTyped(const ShellOskKeyIntent.enter(), '\n');
      case _OskControl.ctrl || _OskControl.alt:
        _toggleModifier(control);
      case _OskControl.superKey:
        _setSuper(!_superArmed);
      case _OskControl.escape:
        _sendCursorKey(_modifiedKey('Escape'));
      case _OskControl.tab:
        _sendCursorKey(_modifiedKey('Tab'));
      case _OskControl.deleteKey:
        _sendCursorKey(_modifiedKey('Delete'));
      case _OskControl.homeKey:
        _sendCursorKey(_modifiedKey('Home'));
      case _OskControl.endKey:
        _sendCursorKey(_modifiedKey('End'));
      case _OskControl.pageUpKey:
        _sendCursorKey(_modifiedKey('PageUp'));
      case _OskControl.pageDownKey:
        _sendCursorKey(_modifiedKey('PageDown'));
      case _OskControl.functionKey:
        final name = spec?.value;
        if (name != null) _sendCursorKey(_modifiedKey(name));
      case _OskControl.arrowUp:
        _sendCursorKey(_modifiedKey('Up'));
      case _OskControl.arrowDown:
        _sendCursorKey(_modifiedKey('Down'));
      case _OskControl.arrowLeft:
        _sendCursorKey(_modifiedKey('Left'));
      case _OskControl.arrowRight:
        _sendCursorKey(_modifiedKey('Right'));
      case _OskControl.language:
        _onNextLayout?.call();
    }
  }

  ShellOskKeyIntent _modifiedKey(String key) => ShellOskKeyIntent.key(
    key,
    ctrl: _ctrlArmed,
    alt: _altArmed,
    superKey: _superArmed,
  );

  void _setSuper(bool held) {
    if (held == _superArmed) return;
    setState(() => _superArmed = held);
    widget.onSuperChanged?.call(held);
  }

  /// Ctrl or Alt holds for the next key, or lets go. Shift starts
  /// over: a capital typed after it is Shift with the modifier.
  void _toggleModifier(_OskControl control) {
    setState(() {
      switch (control) {
        case _OskControl.ctrl:
          _ctrlArmed = !_ctrlArmed;
        default:
          _altArmed = !_altArmed;
      }
      _shift = _Shift.off;
      _shiftAutomatic = false;
    });
  }

  void _tapShift(Duration? time) {
    final last = _lastShiftDown;
    final quick = time != null && last != null && time - last < _shiftDoubleTap;
    _lastShiftDown = time;
    setState(() {
      _shiftAutomatic = false;
      _shift = switch (_shift) {
        _Shift.off => quick ? _Shift.locked : _Shift.once,
        _Shift.once => quick ? _Shift.locked : _Shift.off,
        _Shift.locked => _Shift.off,
      };
    });
  }

  static String _dropLastCodePoint(String text) {
    if (text.isEmpty) return text;
    final last = text.codeUnitAt(text.length - 1);
    final drop = text.length >= 2 && last >= 0xDC00 && last <= 0xDFFF ? 2 : 1;
    return text.substring(0, text.length - drop);
  }

  void _backspace() {
    if (_ctrlArmed || _altArmed || _superArmed) {
      _sendCursorKey(
        ShellOskKeyIntent.backspace(
          ctrl: _ctrlArmed,
          alt: _altArmed,
          superKey: _superArmed,
        ),
      );
      return;
    }
    final swiped = _swiped;
    if (swiped != null) {
      final full = swiped.prefix + swiped.word;
      _noteOskEdit();
      _emit(ShellOskKeyIntent.replace(full, ''));
      _update(() {
        _replaceTyped(full, '');
        _strip.value = const _StripSuggestions.empty();
      });
      return;
    }
    final undo = _undo;
    if (undo != null) {
      final corrected = undo.correction + undo.separator;
      final typed = undo.typed + undo.separator;
      _rejectedCorrections.add(undo.typed.toLowerCase());
      _noteOskEdit();
      _emit(ShellOskKeyIntent.replace(corrected, typed));
      if (undo.typed.trim().isNotEmpty && _typed.endsWith(corrected)) {
        _teach(
          undo.typed,
          _typed.substring(0, _typed.length - corrected.length),
          capital: undo.typed != undo.typed.toLowerCase(),
          not: undo.correction,
        );
      }
      _update(() => _replaceTyped(corrected, typed));
      return;
    }
    _noteOskEdit();
    _emit(const ShellOskKeyIntent.backspace());
    _update(() {
      if (_typed.isNotEmpty) {
        _typed = _dropLastCodePoint(_typed);
      } else if (!_typedSinceBegin) {
        // Backspace before anything was known in this session deletes
        // pre-existing text before our buffer, unless the editor confirms
        // the field is already empty at its start.
        final input = _input;
        _typedFromStart =
            input != null &&
            input.textBeforeCursor != null &&
            input.textBeforeCursor!.isEmpty &&
            input.textBeforeCursorAtStart;
      }
    });
  }

  void _armCtrl(_Touch touch) {
    touch.longPress = null;
    if (touch.done) return;
    touch.done = true;
    widget.onKeyDown?.call();
    setState(() {
      _ctrlArmed = true;
      _shift = _Shift.off;
      _shiftAutomatic = false;
    });
  }

  void _setLayer(_OskLayer layer) {
    _update(() {
      _layer = layer;
      _shift = _Shift.off;
      _shiftAutomatic = false;
    });
  }

  /// Space or Enter: typed text, or a shortcut while Ctrl, Alt, or Super is held.
  void _sendTyped(ShellOskKeyIntent intent, String text) {
    if (_ctrlArmed || _altArmed || _superArmed) {
      _sendCursorKey(
        intent.action == ShellOskKeyAction.space
            ? ShellOskKeyIntent.space(
                ctrl: _ctrlArmed,
                alt: _altArmed,
                superKey: _superArmed,
              )
            : ShellOskKeyIntent.enter(
                ctrl: _ctrlArmed,
                alt: _altArmed,
                superKey: _superArmed,
              ),
      );
      return;
    }
    _OskLayer? nextLayer;
    if (intent.action == ShellOskKeyAction.space &&
        _layer != _OskLayer.letters &&
        _layer != _OskLayer.pad) {
      nextLayer = _isNumericEditor ? _OskLayer.pad : _OskLayer.letters;
    }
    _sendSeparator(intent, text, nextLayer: nextLayer);
  }

  /// A key after which the panel no longer knows what precedes the cursor.
  void _sendCursorKey(ShellOskKeyIntent intent) {
    _noteOskEdit();
    _emit(intent);
    _update(() {
      _ctrlArmed = false;
      _altArmed = false;
      if (_shift == _Shift.once) {
        _shift = _Shift.off;
        _shiftAutomatic = false;
      }
      _forgetTyped();
    });
  }

  // Layout.

  static final _usLayout = oskLetterLayout('us', '');

  OskLetterLayout get _layout {
    final method = _inputMethod;
    if (method != null) return oskLetterLayout(method.layout, method.variant);
    return widget.layout ?? _usLayout;
  }

  (OskLetterLayout, bool, bool, String)? _lettersFor;
  List<_OskRowData> _letters = const [];

  List<_OskRowData> get _letterRows {
    final purpose = _input?.active ?? false ? _input!.contentPurpose : 0;
    final key = (
      _layout,
      _onNextLayout != null,
      _emojiKey,
      switch (purpose) {
        _ContentType.purposeUrl => '/',
        _ContentType.purposeEmail => '@',
        _ => ',',
      },
    );
    if (_lettersFor != key) {
      _lettersFor = key;
      _letters = _buildLetterRows(
        _layout,
        languageKey: key.$2,
        emojiKey: key.$3,
        mark: key.$4,
      );
    }
    return _letters;
  }

  /// The deck and a split board have digits of their own.
  bool get _hasPad =>
      !_split && widget.presentation != ShellOskPresentation.deck;

  List<_OskRowData> get _rows => switch (_layer) {
    _OskLayer.letters => _letterRows,
    _OskLayer.numbers => _hasPad ? _numberRows : _numberRowsAlone,
    _OskLayer.symbols => _hasPad ? _extraSymbolRows : _extraSymbolRowsAlone,
    _OskLayer.pad when !_hasPad => _numberRowsAlone,
    _OskLayer.pad => switch (_input?.contentPurpose) {
      _ContentType.purposeDigits || _ContentType.purposePin => _pinRows,
      _ContentType.purposePhone => _phoneRows,
      _ => _padRows,
    },
  };

  OskTyping get _typing {
    return OskTyping(
      type: (text) {
        widget.onKeyDown?.call();
        final before = _typedBeforeSearch;
        if (before == null) {
          _typeText(text);
          return;
        }
        // Past the search field, into the editor.
        _noteOskEdit();
        widget.onKey?.call(ShellOskKeyIntent.text(text));
        _typedBeforeSearch = (
          typed: before.typed + text,
          fromStart: before.fromStart,
        );
      },
      backspace: () {
        (widget.onControlDown ?? widget.onKeyDown)?.call();
        _backspace();
      },
      key: (name, {ctrl = false}) {
        widget.onKeyDown?.call();
        _sendCursorKey(ShellOskKeyIntent.key(name, ctrl: ctrl));
      },
      search: _startSearch,
      show: _setTray,
      close: () => _setTray(null),
      secret: _isSecret,
      terminal: _isTerminal,
    );
  }

  void _setTray(OskTray? tray) {
    if (tray == _tray && _query == null) return;
    _releaseAll();
    widget.onKeyDown?.call();
    setState(() {
      _endSearch();
      _tray = tray;
    });
  }

  void _toggleShortcuts() {
    widget.onKeyDown?.call();
    widget.onShortcutsChanged?.call(!widget.shortcuts);
  }

  @override
  Widget build(BuildContext context) {
    final deck = widget.presentation == ShellOskPresentation.deck;
    final safeBottom = deck ? 0.0 : MediaQuery.paddingOf(context).bottom;
    final suggestions =
        widget.predictions == null && widget.inputMethodPanels == null
        ? null
        : _strip;
    final view = MediaQuery.sizeOf(context);
    final split =
        !deck && ReferenceShellMetrics.oskSplit(view, split: widget.split);
    final atSides =
        !deck &&
        ReferenceShellMetrics.oskShortcutsAtSides(view, split: widget.split);
    final shortcutRow = !deck && widget.shortcuts && !atSides && !split;
    // Size, digits and hand are the portrait sheet's.
    final fits =
        !deck && ReferenceShellMetrics.oskFits(view, split: widget.split);
    final fit = fits ? widget.fit : OskFit.regular;
    // A password is as much digits as letters.
    _numbersShown =
        fits &&
        _layer == _OskLayer.letters &&
        (fit.numberRow ||
            (_input?.active ?? false) &&
                _input!.contentPurpose == _ContentType.purposePassword);
    _split = split;
    _emojiKey = widget.tools != null && !deck && !split;
    final rows = _rows;
    _ctrlOnSymbols = !deck && !atSides && !shortcutRow && !split;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            constraints.maxWidth < 560 || constraints.maxHeight < 390;
        final stripHeight = suggestions == null || split
            ? 0.0
            : deck
            ? (constraints.maxHeight * 0.13)
                  .clamp(38.0, ReferenceShellMetrics.oskSuggestionStripHeight)
                  .toDouble()
            : ReferenceShellMetrics.oskSuggestionStripHeight;
        // The split halves stand clear of the thumbs' grip on the edges;
        // touches there still reach the outer keys.
        final horizontalPadding = deck
            ? 10.0
            : split
            ? 32.0
            : atSides
            ? (compact ? 8.0 : 12.0)
            : (constraints.maxWidth * 0.036).clamp(8.0, 24.0).toDouble();
        // The panel grew by the shortcut row; the other rows keep their size.
        final shortcutSpace = shortcutRow
            ? ReferenceShellMetrics.oskShortcutRowExtent
            : 0.0;
        // The user's row of digits has room of its own too; a password's
        // takes it from the letters.
        final numberSpace = _numbersShown
            ? fit.numberRow
                  ? ReferenceShellMetrics.oskNumberRowExtent
                  : 50.0
            : 0.0;
        final foot = math.max(safeBottom + 6, compact ? 22.0 : 26.0);
        // Keys keep Gboard's shape, not much taller than wide; what an
        // upright phone has beyond that goes under them, to the arrow that
        // puts the keyboard away.
        final spareHeight =
            constraints.maxHeight -
            stripHeight -
            shortcutSpace -
            numberSpace -
            constraints.maxWidth * 0.1158 * fit.size.scale * rows.length;
        final bar = fits && widget.onClose != null && spareHeight >= 46
            ? math.min(spareHeight, 88.0)
            : 0.0;
        final padding = deck
            ? const EdgeInsets.all(10.0)
            : EdgeInsets.fromLTRB(
                horizontalPadding,
                suggestions != null && !split
                    ? (bar > 0 ? 8.0 : 2.0)
                    : (compact ? 10.0 : 14.0),
                horizontalPadding,
                bar > 0 ? 8.0 : foot,
              );
        // Gboard's proportions: a sixth of a key between two keys, and more
        // than twice that between two rows.
        final roomy = !deck && !split && !atSides;
        final tallRow = roomy ? 1.0 : _tallRow;
        final keyGap = roomy
            ? (constraints.maxWidth * 0.0134).clamp(5.0, 9.0).toDouble()
            : (compact ? 5.0 : 6.0);
        final rowGap = roomy
            ? (constraints.maxHeight * 0.042).clamp(6.0, 18.0).toDouble()
            : (compact ? 6.0 : 7.0);
        // A one-handed board leaves the far side to its own two buttons.
        final spare = fit.hand == OskHand.both
            ? 0.0
            : math.max(56.0, constraints.maxWidth * 0.16);
        final size = Size(
          constraints.maxWidth - spare,
          math.max(0, constraints.maxHeight - stripHeight - bar),
        );
        final deckSides = deck && size.width >= 640;
        final double rowHeight;
        final double topRowHeight;
        final _OskRowData? topRow;
        _OskRowData? upperRow;
        var upperRowHeight = 0.0;
        if (deck) {
          final units =
              rows.length + (rows.length - 1) * (_tallRow - 1) + _deckTopRow;
          rowHeight =
              ((size.height - padding.vertical - rowGap * rows.length) / units)
                  .clamp(0.0, 148.0)
                  .toDouble();
          topRowHeight = rowHeight * _deckTopRow;
          topRow = deckSides
              ? (_layer == _OskLayer.letters
                    ? _deckNumberRow
                    : _deckFunctionRow)
              : _deckCompactShortcutRow;
        } else {
          final maxRowHeight =
              (rows.length <= 4
                  ? (compact ? 78.0 : 88.0)
                  : (compact ? 70.0 : 76.0)) *
              math.max(1, fit.size.scale);
          // Rows always fit the panel, however short a landscape view makes it.
          rowHeight =
              ((size.height -
                          padding.vertical -
                          shortcutSpace -
                          numberSpace -
                          rowGap * (rows.length - 1)) /
                      (rows.length + (rows.length - 1) * (tallRow - 1)))
                  .clamp(0.0, maxRowHeight)
                  .toDouble();
          topRow = _numbersShown
              ? _deckNumberRow
              : shortcutRow
              ? _shortcutRow
              : null;
          topRowHeight = (_numbersShown ? numberSpace : shortcutSpace) - rowGap;
          if (_numbersShown && shortcutRow) {
            upperRow = _shortcutRow;
            upperRowHeight = shortcutSpace - rowGap;
          }
        }
        final ({double keys, double side})? sides;
        if (deckSides) {
          final inner = size.width - padding.horizontal;
          final wingGap = (keyGap * 2.5).clamp(10.0, 18.0);
          final usable = math.max(0.0, inner - wingGap * 2);
          final keysWidth = usable * (10.0 / 15.2);
          final blockWidth = math.max(0.0, (usable - keysWidth) / 2);
          sides = (
            keys: keysWidth,
            side: math.max(0.0, (blockWidth - keyGap * 2) / 3),
          );
        } else if (atSides) {
          sides = (
            keys: math.min(view.shortestSide, size.width * 0.6),
            side: (rowHeight * 1.1).clamp(44.0, 76.0).toDouble(),
          );
        } else {
          sides = null;
        }
        final letterColumns = _letterRows.first.columns;
        final geometry = _geometry = split
            ? _OskGeometry.split(
                rows,
                columns: letterColumns > 0 ? letterColumns : 10,
                size: size,
                padding: padding,
                keyGap: keyGap,
                rowGap: rowGap,
                rowHeight: rowHeight,
                touchpad: widget.touchpad != null,
              )
            : _OskGeometry.layout(
                rows,
                size: size,
                padding: padding,
                keyGap: keyGap,
                rowGap: rowGap,
                rowHeight: rowHeight,
                topRow: topRow,
                topRowHeight: topRowHeight,
                upperRow: upperRow,
                upperRowHeight: upperRowHeight,
                sides: sides,
                deckSides: deckSides,
                tallRow: tallRow,
              );
        final strip = suggestions == null
            ? null
            : _buildStrip(
                suggestions,
                height: stripHeight,
                deck: deck,
                shortcuts: (deck || atSides || split) ? null : widget.shortcuts,
                narrow: split,
              );
        final stripRect = geometry.split?.strip;

        final spaceLabel = _onNextLayout == null ? null : _layoutName;
        final keys = Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _recognizer.addPointer,
          child: SizedBox.fromSize(
            size: size,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Stack(
                    children: [
                      for (final key in geometry.keys)
                        Positioned.fromRect(
                          rect: key.rect,
                          // A press repaints its key, not the board.
                          child: RepaintBoundary(
                            child: _OskKeyCap(
                              spec: key.spec,
                              deck: deck,
                              keyHeight: key.rect.height,
                              keyWidth: key.rect.width,
                              spaceLabel: spaceLabel,
                              shift: _shift,
                              ctrlArmed: _ctrlArmed,
                              altArmed: _altArmed,
                              superArmed: _superArmed,
                              ctrlOnSymbols: _ctrlOnSymbols,
                              enterAction: _enterAction,
                              pressed: _pressed.listenableFor(key.spec),
                              movingCursor: _movingCursor,
                              corner: ((geometry.pitch - keyGap) * 0.2)
                                  .clamp(8.0, 14.0)
                                  .toDouble(),
                              hint: _digitFor(key.spec),
                              emojiHint: _holdsEmoji(key.spec),
                              onActivate: () => _commit(key.spec),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (strip != null && stripRect != null)
                  Positioned.fromRect(rect: stripRect, child: strip),
                if (geometry.split?.touchpad case final touchpadRect?)
                  Positioned.fromRect(
                    rect: touchpadRect,
                    child: widget.touchpad ?? const SizedBox(),
                  ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: _SwipeTrailLayer(
                        trail: _trail,
                        color: context.shellTheme.accentPalette.primary,
                      ),
                    ),
                  ),
                ),
                ValueListenableBuilder<_Bubble?>(
                  valueListenable: _popup,
                  builder: (context, bubble, _) => bubble == null
                      ? const Positioned(left: 0, top: 0, child: SizedBox())
                      : _KeyPopup(
                          bubble: bubble,
                          capital: _shift != _Shift.off,
                        ),
                ),
              ],
            ),
          ),
        );
        if (strip == null || stripRect != null) return keys;
        final tray = _tray;
        final tools = widget.tools;
        if (tray != null && tools != null && !deck) {
          return Column(
            children: [
              strip,
              SizedBox.fromSize(
                key: ValueKey(tray),
                size: Size(constraints.maxWidth, size.height + bar),
                child: _TrayReveal(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      0,
                      horizontalPadding,
                      math.max(safeBottom + 6, 14),
                    ),
                    child: tools.tray(context, tray, _typing),
                  ),
                ),
              ),
            ],
          );
        }
        return Column(
          children: [
            strip,
            if (spare == 0)
              keys
            else
              Row(
                textDirection: fit.hand == OskHand.right
                    ? TextDirection.ltr
                    : TextDirection.rtl,
                children: [
                  SizedBox(
                    width: spare,
                    height: size.height,
                    child: _HandButtons(hand: fit.hand, onHand: widget.onHand),
                  ),
                  keys,
                ],
              ),
            if (bar > 0)
              _closes(_CloseBar(height: bar, onTap: widget.onClose!)),
          ],
        );
      },
    );
  }

  /// The suggestions, or the input method's candidates while it composes:
  /// above the keys, or between a split board's halves when [narrow].
  Widget _buildStrip(
    ValueListenable<_StripSuggestions> suggestions, {
    required double height,
    required bool deck,
    required bool? shortcuts,
    required bool narrow,
  }) {
    Widget strip = ValueListenableBuilder<DenialInputMethodPanel>(
      valueListenable: _candidates,
      builder: (context, candidates, _) => candidates.composing
          ? _CandidateStrip(
              panel: candidates,
              onSelected: (index) {
                widget.onKeyDown?.call();
                widget.onCandidate?.call(index);
              },
              onPage: (forward) {
                widget.onKeyDown?.call();
                widget.onCandidatePage?.call(forward);
              },
              shortcuts: shortcuts,
              onShortcuts: _toggleShortcuts,
              narrow: narrow,
            )
          : _query != null && widget.tools?.search != null
          ? widget.tools!.search!(context, _search, _typing)
          : ListenableBuilder(
              listenable: suggestions,
              builder: (context, _) {
                final stripState = suggestions.value;
                return _SuggestionStrip(
                  words: stripState.words,
                  undo: stripState.undo,
                  onUndo: _takeBack,
                  onUndoKey: _isTerminal
                      ? null
                      : () => _typing.key('z', ctrl: true),
                  autoCommit: stripState.autoCommit,
                  onSelected: _pickSuggestion,
                  shortcuts: shortcuts,
                  onShortcuts: _toggleShortcuts,
                  narrow: narrow,
                  deck: deck,
                  tray: _tray,
                  onTray: widget.tools == null || deck || narrow
                      ? null
                      : _setTray,
                  offer: widget.tools == null || deck || narrow
                      ? null
                      : (context, idle) =>
                            widget.tools!.offer(context, _typing, idle),
                );
              },
            ),
    );
    if (!narrow) {
      // The buttons at the ends stand over the outer keys.
      final side = deck
          ? 0.0
          : (MediaQuery.sizeOf(context).width * 0.036 - 4).clamp(0.0, 20.0);
      strip = Container(
        height: height,
        padding: EdgeInsets.symmetric(horizontal: side.toDouble()),
        child: strip,
      );
    }
    strip = RepaintBoundary(child: strip);
    if (deck) {
      strip = DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: context.shellColors.hairlineSoft),
          ),
        ),
        child: strip,
      );
    }
    return _closes(strip);
  }

  /// A drag down on [child] closes the sheet.
  Widget _closes(Widget child) {
    if (widget.onStripDragStart == null &&
        widget.onStripDragUpdate == null &&
        widget.onStripDragEnd == null) {
      return child;
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: (_) => widget.onStripDragStart?.call(),
      onVerticalDragUpdate: (details) =>
          widget.onStripDragUpdate?.call(details.delta.dy),
      onVerticalDragEnd: (details) =>
          widget.onStripDragEnd?.call(details.primaryVelocity ?? 0.0),
      onVerticalDragCancel: () => widget.onStripDragCancel?.call(),
      child: child,
    );
  }
}

/// Under the keys: an arrow at the side that puts the keyboard away.
class _CloseBar extends StatelessWidget {
  const _CloseBar({required this.height, required this.onTap});

  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        button: true,
        label: 'Hide keyboard',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: 124,
            height: height,
            child: RepaintBoundary(
              child: Icon(
                Symbols.keyboardArrowDown,
                size: 30,
                color: GoogleLook.of(context).onSurface,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Takes the panel's touches in the gesture arena. A key types only once
/// this recognizer owns its touch, so a gesture above the panel that wins
/// first cancels the key instead of typing it.
class _OskTouchRecognizer extends OneSequenceGestureRecognizer {
  _OskTouchRecognizer(this._panel) : super(debugOwner: _panel);

  final _ShellOskPanelState _panel;

  void claim(int pointer) =>
      resolvePointer(pointer, GestureDisposition.accepted);

  @override
  void handleEvent(PointerEvent event) {
    switch (event) {
      case PointerDownEvent():
        if (!_panel._touchDown(
          event.pointer,
          event.localPosition,
          event.timeStamp,
        )) {
          resolvePointer(event.pointer, GestureDisposition.rejected);
        }
      case PointerMoveEvent():
        _panel._touchMove(event.pointer, event.localPosition, event.timeStamp);
      case PointerUpEvent():
        claim(event.pointer);
        _panel._touchUp(event.pointer);
      case PointerCancelEvent():
        resolvePointer(event.pointer, GestureDisposition.rejected);
        _panel._touchCancel(event.pointer);
      default:
        break;
    }
    stopTrackingIfPointerNoLongerDown(event);
  }

  @override
  void rejectGesture(int pointer) {
    _panel._touchCancel(pointer);
    stopTrackingPointer(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  String get debugDescription => 'keyboard keys';
}

/// Keys under a finger, and keys just released that stay lit a moment so
/// a quick tap still shows.
class _PressedKeys {
  static const minimum = Duration(milliseconds: 90);

  final _held = <_OskKeySpec, int>{};
  final _lingering = <_OskKeySpec, Timer>{};
  final _notifiers = <_OskKeySpec, ValueNotifier<bool>>{};

  bool contains(_OskKeySpec spec) =>
      _held.containsKey(spec) || _lingering.containsKey(spec);

  ValueListenable<bool> listenableFor(_OskKeySpec spec) =>
      _notifiers.putIfAbsent(spec, () => ValueNotifier<bool>(contains(spec)));

  void press(_OskKeySpec spec) {
    _lingering.remove(spec)?.cancel();
    _held.update(spec, (count) => count + 1, ifAbsent: () => 1);
    _notifiers[spec]?.value = true;
  }

  void lift(_OskKeySpec spec, {required Duration heldFor}) {
    final count = _held[spec];
    if (count == null) return;
    if (count > 1) {
      _held[spec] = count - 1;
      return;
    }
    _held.remove(spec);
    final remaining = minimum - heldFor;
    if (remaining > Duration.zero) {
      _lingering[spec] = Timer(remaining, () {
        _lingering.remove(spec);
        _notifiers[spec]?.value = _held.containsKey(spec);
      });
    } else {
      _notifiers[spec]?.value = false;
    }
  }

  void clear() {
    if (_held.isEmpty && _lingering.isEmpty) return;
    for (final timer in _lingering.values) {
      timer.cancel();
    }
    _lingering.clear();
    _held.clear();
    // Reset in place without disposing: the mobile sheet stays mounted while
    // hidden and reuses these notifiers when shown again.
    for (final notifier in _notifiers.values) {
      notifier.value = false;
    }
  }

  void dispose() {
    for (final timer in _lingering.values) {
      timer.cancel();
    }
    _lingering.clear();
    _held.clear();
    for (final notifier in _notifiers.values) {
      notifier.dispose();
    }
    _notifiers.clear();
  }
}

class _PlacedKey {
  const _PlacedKey(this.spec, this.rect, this.hit);

  final _OskKeySpec spec;

  /// Where the key is drawn.
  final Rect rect;

  /// Where a touch reaches it: the key with half of each gap around it,
  /// out to the panel's edges for the outer keys.
  final Rect hit;
}

/// How the split board's right half moved, and each row's two inner edges:
/// enough to take a point back to the unsplit board.
class _OskSplit {
  const _OskSplit(this.shift, this.rows, this.strip, this.touchpad);

  final double shift;
  final List<({double bottom, double leftEnd, double rightStart})> rows;

  /// Where the suggestions stand, over the shortcut keys.
  final Rect strip;

  /// Where the touchpad stands in desktop mode, where it fits.
  final Rect? touchpad;
}

class _OskGeometry {
  const _OskGeometry._(
    this.rows,
    this.shortcuts,
    this.keys,
    this.slideMargin,
    this.size,
    this.pitch,
    this.rowPitch, [
    this.split,
  ]);

  /// The split board's keys are this many times as wide as their rows are
  /// tall, within [_splitPitch]; past its max, which keeps a phone's halves
  /// in reach of the thumbs, they are as wide as tall at least.
  static const _splitKeyAspect = 1.4;
  static const _splitPitch = (min: 40.0, max: 60.0);

  /// Room between the halves, at least: three shortcut keys a row, under
  /// the suggestions.
  static const _splitMiddleMin = 170.0;

  /// The suggestions are as wide as the shortcut keys under them, and this
  /// wide where the middle has the room.
  static const _splitStripWidth = 288.0;

  /// The number pad's keys and the shortcut keys beside the touchpad are
  /// never narrower than this; with less room the number pad, then the
  /// touchpad, is left out, and the digits stay on the numbers layer.
  static const _splitNumpadKeyMin = 40.0;

  /// The touchpad between the blocks in desktop mode, at least this wide.
  static const _splitTouchpadMin = 160.0;

  /// Beside the right half, three keys a row over the bottom rows, the
  /// arrows as an inverted T at the bottom, under the suggestions.
  static const _splitArrows = [
    [_escapeKey, _tabKey, _deleteKey],
    [_ctrlKey, _upKey, _altKey],
    [_leftKey, _downKey, _rightKey],
  ];

  /// Beside the left half, the number pad, over all the rows.
  static const _splitNumpad = [
    [
      _OskKeySpec.text('7', part: 3),
      _OskKeySpec.text('8', part: 3),
      _OskKeySpec.text('9', part: 3),
    ],
    [
      _OskKeySpec.text('4', part: 3),
      _OskKeySpec.text('5', part: 3),
      _OskKeySpec.text('6', part: 3),
    ],
    [
      _OskKeySpec.text('1', part: 3),
      _OskKeySpec.text('2', part: 3),
      _OskKeySpec.text('3', part: 3),
    ],
    [_OskKeySpec.text('0', flex: 20, part: 3), _OskKeySpec.text('.', part: 3)],
  ];

  /// The board in two halves, one under each thumb, [columns] letters wide
  /// together. Between them: the number pad beside the left half where it
  /// fits, beside the right half the shortcut keys, with the suggestions
  /// over them, and with [touchpad] a touchpad between the two.
  /// The board is laid out whole at the halves' pitch, then its right half
  /// moves right: each half keeps the unsplit stagger, and [unsplit] takes
  /// a point back by moving it back. A key whose middle is on the seam goes
  /// left; the space bar is cut in two.
  factory _OskGeometry.split(
    List<_OskRowData> data, {
    required int columns,
    required Size size,
    required EdgeInsets padding,
    required double keyGap,
    required double rowGap,
    required double rowHeight,
    bool touchpad = false,
  }) {
    final inner = size.width - padding.horizontal;
    // The rows of a half start up to half a key past the seam, so the
    // middle is that much narrower than the shift.
    final pitch = math.max(
      0.0,
      math.min(
        (rowHeight * _splitKeyAspect)
            .clamp(_splitPitch.min, math.max(_splitPitch.max, rowHeight))
            .toDouble(),
        (inner - _splitMiddleMin) / (columns + 0.5),
      ),
    );
    final board = math.max(0.0, columns * pitch - keyGap);
    final shift = inner - board;
    final whole = _OskGeometry.layout(
      data,
      size: Size(board + padding.horizontal, size.height),
      padding: padding,
      keyGap: keyGap,
      rowGap: rowGap,
      rowHeight: rowHeight,
    );
    final seam = padding.left + board / 2;
    final middleLeft = seam + pitch / 2 + keyGap / 2;
    final middleRight = seam + shift - keyGap / 2;

    /// [rects] across from [left] to [right], each reaching to the middle
    /// of the gap to the next.
    List<_PlacedKey> place(
      List<(_OskKeySpec, Rect)> rects,
      Rect band, {
      required double left,
      required double right,
    }) => [
      for (var index = 0; index < rects.length; index++)
        _PlacedKey(
          rects[index].$1,
          rects[index].$2,
          Rect.fromLTRB(
            index == 0
                ? left
                : (rects[index - 1].$2.right + rects[index].$2.left) / 2,
            band.top,
            index == rects.length - 1
                ? right
                : (rects[index].$2.right + rects[index + 1].$2.left) / 2,
            band.bottom,
          ),
        ),
    ];

    final rows = <List<_PlacedKey>>[];
    final edges = <({double bottom, double leftEnd, double rightStart})>[];
    for (final row in whole.rows) {
      if (row.isEmpty) {
        rows.add(const []);
        continue;
      }
      final left = <(_OskKeySpec, Rect)>[];
      final right = <(_OskKeySpec, Rect)>[];
      for (final key in row) {
        final rect = key.rect;
        if (key.spec.control == _OskControl.space &&
            rect.left < seam - keyGap &&
            rect.right > seam + keyGap) {
          // The space bar stays under the right thumb; the left gets Super.
          left.add((
            _superKey,
            Rect.fromLTRB(rect.left, rect.top, seam - keyGap / 2, rect.bottom),
          ));
          right.add((
            key.spec,
            Rect.fromLTRB(
              seam + keyGap / 2 + shift,
              rect.top,
              rect.right + shift,
              rect.bottom,
            ),
          ));
        } else if (rect.center.dx <= seam + 0.5) {
          // The odd row wider than the letters gives way to the middle.
          left.add((
            key.spec,
            Rect.fromLTRB(
              rect.left,
              rect.top,
              math.min(rect.right, middleLeft - keyGap),
              rect.bottom,
            ),
          ));
        } else {
          right.add((
            key.spec,
            Rect.fromLTRB(
              math.max(rect.left + shift, middleRight + keyGap),
              rect.top,
              rect.right + shift,
              rect.bottom,
            ),
          ));
        }
      }
      final band = row.first.hit;
      rows.add([
        ...place(left, band, left: 0, right: middleLeft),
        ...place(right, band, left: middleRight, right: size.width),
      ]);
      edges.add((
        bottom: band.bottom,
        leftEnd: left.isEmpty ? seam : left.last.$2.right,
        rightStart: right.isEmpty ? seam + shift : right.first.$2.left,
      ));
    }

    final room = math.max(0.0, middleRight - middleLeft);
    // What the middle holds, in this order while it has the room: the
    // shortcut keys up to the right half, the touchpad, the number pad from
    // the left half, a wider gap between each.
    final between = keyGap * 3;
    double blockWidth(double key) => key * 3 + keyGap * 2;
    double keyFor(int blocks, bool pad) => math.min(
      pitch - keyGap,
      (room -
              between * (blocks - 1) -
              (pad ? _splitTouchpadMin + between : 0) -
              keyGap * 2 * blocks) /
          (blocks * 3),
    );
    var key = keyFor(1, false);
    var hasTouchpad = false;
    if (touchpad && keyFor(1, true) >= _splitNumpadKeyMin) {
      hasTouchpad = true;
      key = keyFor(1, true);
    }
    final numpad = keyFor(2, hasTouchpad) >= _splitNumpadKeyMin;
    if (numpad) key = keyFor(2, hasTouchpad);
    key = math.max(0.0, key);
    final numpadRight = middleLeft + blockWidth(key);
    final arrowsLeft = middleRight - blockWidth(key);
    final reach = numpad ? (numpadRight + arrowsLeft) / 2 : middleLeft;
    final drawn = whole.rows.where((row) => row.isNotEmpty).toList();
    final top = drawn.isEmpty ? 0.0 : drawn.first.first.rect.top;
    final bottom = drawn.isEmpty ? 0.0 : drawn.last.first.rect.bottom;
    final stripLeft =
        middleRight -
        (hasTouchpad
            ? blockWidth(key)
            : math.max(
                blockWidth(key),
                math.min(_splitStripWidth, middleRight - reach),
              ));
    final strip = drawn.isEmpty
        ? Rect.zero
        : Rect.fromLTRB(
            stripLeft,
            top,
            middleRight,
            drawn.first.first.rect.bottom,
          );
    final touchpadRect = hasTouchpad
        ? Rect.fromLTRB(
            numpad ? numpadRight + between : middleLeft,
            top,
            arrowsLeft - between,
            bottom,
          )
        : null;

    final shortcuts = <_PlacedKey>[];
    void placeBlock(
      List<List<_OskKeySpec>> keys,
      double left,
      double hitLeft,
      double hitRight,
    ) {
      final first = math.max(0, whole.rows.length - keys.length);
      for (var index = first; index < whole.rows.length; index++) {
        final row = whole.rows[index];
        if (row.isEmpty || index - first >= keys.length) continue;
        final band = row.first.hit;
        shortcuts.addAll(
          _placeRow(
            keys[index - first],
            left: left,
            width: blockWidth(key),
            inset: 0,
            y: row.first.rect.top,
            height: row.first.rect.height,
            keyGap: keyGap,
            // The top row's touches stop at the suggestions.
            hit: Rect.fromLTRB(
              hitLeft,
              band.top,
              index == 0 ? math.min(hitRight, strip.left) : hitRight,
              band.bottom,
            ),
          ),
        );
      }
    }

    // Touches between the blocks go to the nearer, or to the touchpad.
    if (numpad) {
      placeBlock(
        _splitNumpad,
        middleLeft,
        middleLeft,
        hasTouchpad ? numpadRight + keyGap : reach,
      );
    }
    placeBlock(
      _splitArrows,
      arrowsLeft,
      hasTouchpad ? arrowsLeft - keyGap : reach,
      middleRight,
    );

    final keys = <_PlacedKey>[for (final row in rows) ...row, ...shortcuts];
    return _OskGeometry._(
      rows,
      shortcuts,
      keys,
      whole.slideMargin,
      size,
      whole.pitch,
      whole.rowPitch,
      _OskSplit(shift, edges, strip, touchpadRect),
    );
  }

  /// [topRow] goes [topRowHeight] tall above the rows, [upperRow] above it. With [sides] the
  /// rows are [sides].keys wide in the middle, and the shortcut keys stand
  /// in blocks three [sides].side keys wide at the edges, beside the two
  /// bottom rows: Esc and Tab over Ctrl and Alt on the left, the arrows as
  /// an inverted T on the right.
  factory _OskGeometry.layout(
    List<_OskRowData> data, {
    required Size size,
    required EdgeInsets padding,
    required double keyGap,
    required double rowGap,
    required double rowHeight,
    _OskRowData? topRow,
    double topRowHeight = 0,
    _OskRowData? upperRow,
    double upperRowHeight = 0,
    ({double keys, double side})? sides,
    bool deckSides = false,
    double tallRow = _tallRow,
  }) {
    final count = data.length;
    double heightOf(int index) =>
        index == count - 1 ? rowHeight : rowHeight * tallRow;
    final top =
        size.height -
        padding.bottom -
        rowGap * (count - 1) -
        List.generate(count, heightOf).fold(0.0, (sum, h) => sum + h);
    final inner = size.width - padding.horizontal;
    final block = sides == null ? 0.0 : sides.side * 3 + keyGap * 2;
    final keysWidth = sides == null
        ? inner
        : math.min(sides.keys, inner - 2 * (block + keyGap * 2));
    final keysLeft = sides == null
        ? padding.left
        : padding.left + (inner - keysWidth) / 2;
    // A touch between a side block and the rows goes to the nearer.
    final leftEdge = sides == null
        ? 0.0
        : (padding.left + block + keysLeft) / 2;
    final rightEdge = sides == null
        ? size.width
        : (keysLeft + keysWidth + size.width - padding.right - block) / 2;

    final rows = <List<_PlacedKey>>[];
    final shortcuts = <_PlacedKey>[];
    var y = top;
    for (var index = 0; index < count; index++) {
      final row = data[index];
      final height = heightOf(index);
      final hitTop = index == 0 && topRow == null ? 0.0 : y - rowGap / 2;
      final hitBottom = index == count - 1
          ? size.height
          : y + height + rowGap / 2;
      rows.add(
        _placeRow(
          row.keys,
          left: keysLeft,
          width: keysWidth,
          inset: row.columns > 0
              ? row.sideKeys * (keysWidth + keyGap) / row.columns
              : 0,
          y: y,
          height: height,
          keyGap: keyGap,
          hit: Rect.fromLTRB(leftEdge, hitTop, rightEdge, hitBottom),
        ),
      );
      if (sides != null && deckSides) {
        final leftHit = Rect.fromLTRB(0, hitTop, leftEdge, hitBottom);
        final rightHit = Rect.fromLTRB(
          rightEdge,
          hitTop,
          size.width,
          hitBottom,
        );
        final leftKeys = switch (index) {
          0 => const [_tabKey],
          1 => const [_ctrlKey],
          2 => const [_altKey],
          _ => const [_superKey],
        };
        shortcuts.addAll(
          _placeRow(
            leftKeys,
            left: padding.left,
            width: block,
            inset: 0,
            y: y,
            height: height,
            keyGap: keyGap,
            hit: leftHit,
          ),
        );
        final (rightKeys, rightInset) = switch (index) {
          0 => (const [_homeKey, _endKey], 0.0),
          1 => (const [_pageUpKey, _pageDownKey], 0.0),
          2 => (const [_upKey], sides.side + keyGap),
          _ => (const [_leftKey, _downKey, _rightKey], 0.0),
        };
        shortcuts.addAll(
          _placeRow(
            rightKeys,
            left: size.width - padding.right - block,
            width: block,
            inset: rightInset,
            y: y,
            height: height,
            keyGap: keyGap,
            hit: rightHit,
          ),
        );
      } else if (sides != null && index >= count - 2) {
        final upper = index == count - 2;
        final hit = Rect.fromLTRB(0, hitTop, leftEdge, hitBottom);
        shortcuts
          ..addAll(
            _placeRow(
              upper ? const [_escapeKey, _tabKey] : const [_ctrlKey, _altKey],
              left: padding.left,
              width: block,
              inset: 0,
              y: y,
              height: height,
              keyGap: keyGap,
              hit: hit,
            ),
          )
          ..addAll(
            _placeRow(
              upper ? const [_upKey] : const [_leftKey, _downKey, _rightKey],
              left: size.width - padding.right - block,
              width: block,
              // Up stands over Down, its touches across the block.
              inset: upper ? sides.side + keyGap : 0,
              y: y,
              height: height,
              keyGap: keyGap,
              hit: Rect.fromLTRB(rightEdge, hitTop, size.width, hitBottom),
            ),
          );
      }
      y += height + rowGap;
    }
    if (topRow != null) {
      final topY = top - rowGap - topRowHeight;
      final topHitBottom = top - rowGap / 2;
      shortcuts.addAll(
        _placeRow(
          topRow.keys,
          left: deckSides ? keysLeft : padding.left,
          width: deckSides ? keysWidth : inner,
          inset: 0,
          y: topY,
          height: topRowHeight,
          keyGap: keyGap,
          hit: Rect.fromLTRB(
            deckSides ? leftEdge : 0,
            upperRow == null ? 0 : topY - rowGap / 2,
            deckSides ? rightEdge : size.width,
            topHitBottom,
          ),
        ),
      );
      if (upperRow != null) {
        shortcuts.addAll(
          _placeRow(
            upperRow.keys,
            left: padding.left,
            width: inner,
            inset: 0,
            y: topY - rowGap - upperRowHeight,
            height: upperRowHeight,
            keyGap: keyGap,
            hit: Rect.fromLTRB(0, 0, size.width, topY - rowGap / 2),
          ),
        );
      }
      if (sides != null && deckSides) {
        shortcuts
          ..addAll(
            _placeRow(
              const [_escapeKey],
              left: padding.left,
              width: block,
              inset: 0,
              y: topY,
              height: topRowHeight,
              keyGap: keyGap,
              hit: Rect.fromLTRB(0, 0, leftEdge, topHitBottom),
            ),
          )
          ..addAll(
            _placeRow(
              const [_deleteKey],
              left: size.width - padding.right - block,
              width: block,
              inset: 0,
              y: topY,
              height: topRowHeight,
              keyGap: keyGap,
              hit: Rect.fromLTRB(rightEdge, 0, size.width, topHitBottom),
            ),
          );
      }
    }
    // A finger must leave its key by a quarter key before it slides on.
    final slideMargin = rows.isEmpty || rows.first.isEmpty
        ? 0.0
        : rows.first.first.rect.width * 0.25;
    final first = rows.isEmpty ? const <_PlacedKey>[] : rows.first;
    final pitch = first.length < 2
        ? 1.0
        : first[1].rect.left - first[0].rect.left;
    final rowPitch = rows.length < 2 || rows[1].isEmpty || rows[0].isEmpty
        ? rowHeight + rowGap
        : rows[1].first.rect.top - rows[0].first.rect.top;
    final keys = <_PlacedKey>[for (final row in rows) ...row, ...shortcuts];
    return _OskGeometry._(
      rows,
      shortcuts,
      keys,
      slideMargin,
      size,
      pitch,
      rowPitch,
    );
  }

  /// One row of [keys] across [width] from [left], less [inset] each side;
  /// touches reach out to [hit]'s sides and span its height.
  static List<_PlacedKey> _placeRow(
    List<_OskKeySpec> keys, {
    required double left,
    required double width,
    required double inset,
    required double y,
    required double height,
    required double keyGap,
    required Rect hit,
  }) {
    final flex = keys.fold<int>(0, (sum, key) => sum + key.flex);
    // Each key brings its gap, so keys of rows with other widths among them
    // stand in the same columns.
    final unit = (width - 2 * inset + keyGap) / flex;
    var x = left + inset;
    final placed = <_PlacedKey>[];
    for (var column = 0; column < keys.length; column++) {
      final spec = keys[column];
      final keyWidth = unit * spec.flex - keyGap;
      placed.add(
        _PlacedKey(
          spec,
          Rect.fromLTWH(x, y, keyWidth, height),
          Rect.fromLTRB(
            column == 0 ? hit.left : x - keyGap / 2,
            hit.top,
            column == keys.length - 1 ? hit.right : x + keyWidth + keyGap / 2,
            hit.bottom,
          ),
        ),
      );
      x += keyWidth + keyGap;
    }
    return placed;
  }

  final List<List<_PlacedKey>> rows;

  /// The top letter row's first key, which a swipe is measured from.
  _PlacedKey? get letters =>
      rows.isEmpty || rows.first.isEmpty ? null : rows.first.first;

  /// The shortcut keys, in their row or at the sides.
  final List<_PlacedKey> shortcuts;
  final List<_PlacedKey> keys;
  final double slideMargin;
  final Size size;

  /// From one letter's center to the next, and from row to row.
  final double pitch;
  final double rowPitch;

  /// How the board is split, if it is.
  final _OskSplit? split;

  /// Where [position] would be on the unsplit board: the right half moves
  /// back, and a point between the halves to the same place between the
  /// two keys of its row.
  Offset unsplit(Offset position) {
    final split = this.split;
    if (split == null || split.rows.isEmpty) return position;
    final row = split.rows.firstWhere(
      (row) => position.dy < row.bottom,
      orElse: () => split.rows.last,
    );
    final x = position.dx;
    if (x <= row.leftEnd) return position;
    if (x >= row.rightStart) return Offset(x - split.shift, position.dy);
    final across = (x - row.leftEnd) / (row.rightStart - row.leftEnd);
    return Offset(
      row.leftEnd + across * (row.rightStart - split.shift - row.leftEnd),
      position.dy,
    );
  }

  _PlacedKey? keyAt(Offset position) {
    for (final key in shortcuts) {
      if (key.hit.contains(position)) return key;
    }
    for (final row in rows) {
      if (row.isEmpty) continue;
      final band = row.first.hit;
      if (position.dy < band.top || position.dy >= band.bottom) continue;
      for (final key in row) {
        if (position.dx >= key.hit.left && position.dx < key.hit.right) {
          return key;
        }
      }
    }
    return null;
  }
}

class _OskKeyCap extends StatelessWidget {
  const _OskKeyCap({
    required this.spec,
    this.deck = false,
    this.keyHeight = 0,
    this.keyWidth = 0,
    this.spaceLabel,
    required this.shift,
    required this.ctrlArmed,
    required this.altArmed,
    this.superArmed = false,
    required this.ctrlOnSymbols,
    required this.enterAction,
    required this.pressed,
    required this.movingCursor,
    this.corner = 12,
    this.hint,
    this.emojiHint = false,
    required this.onActivate,
  });

  final _OskKeySpec spec;
  final bool deck;
  final double keyHeight;
  final double keyWidth;

  /// Shown on the space bar in place of its icon.
  final String? spaceLabel;
  final _Shift shift;
  final bool ctrlArmed;
  final bool altArmed;
  final bool superArmed;
  final bool ctrlOnSymbols;
  final DenialTextInputEnterAction enterAction;
  final ValueListenable<bool> pressed;
  final ValueListenable<bool> movingCursor;

  /// The radius of the keys that are not round: a fifth of a letter's width.
  final double corner;

  /// What a hold offers first, small in the corner.
  final String? hint;

  /// A hold opens the emoji, which a small face over the sign says.
  final bool emojiHint;

  /// Types the key for assistive technology, which has no touch.
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) =>
      deck ? _buildDeck(context) : _buildSheet(context);

  bool get _selected => spec.isSelected(
    shift: shift,
    ctrlArmed: ctrlArmed,
    altArmed: altArmed,
    superArmed: superArmed,
    ctrlOnSymbols: ctrlOnSymbols,
  );

  static IconData _enterIcon(DenialTextInputEnterAction action) =>
      switch (action) {
        DenialTextInputEnterAction.search => Symbols.search,
        DenialTextInputEnterAction.go => Symbols.arrowForward,
        DenialTextInputEnterAction.send => Symbols.sendFilled,
        DenialTextInputEnterAction.next => Symbols.keyboardTab,
        DenialTextInputEnterAction.done => Symbols.check,
        DenialTextInputEnterAction.previous => Symbols.arrowBack,
        DenialTextInputEnterAction.standard ||
        DenialTextInputEnterAction.newline => Symbols.keyboardReturn,
      };

  /// The sheet's keys in Gboard's roles: letters a step off the sheet, and
  /// every key around them, Enter too, in the secondary tone.
  Widget _buildSheet(BuildContext context) {
    final scheme = GoogleLook.of(context);
    final l10n = context.l10n;
    final light = scheme.brightness == Brightness.light;
    final control = spec.control;
    final selected = _selected;
    final capital = shift != _Shift.off;
    final letter =
        control == null && !spec.side ||
        control == _OskControl.space ||
        control == _OskControl.emoji ||
        control == _OskControl.pad;
    // Shift shows its state in its arrow alone.
    final (color, ink) = selected && control != _OskControl.shift
        ? (scheme.primaryContainer, scheme.onPrimaryContainer)
        : letter
        ? (
            light ? scheme.surfaceContainerLowest : oskKeyColor(scheme),
            scheme.onSurface,
          )
        : spec.isShortcut
        ? (
            light
                ? scheme.surfaceContainerHighest
                : scheme.surfaceContainerHigh,
            scheme.onSurfaceVariant,
          )
        : (scheme.secondaryContainer, scheme.onSecondaryContainer);
    // Pills at the row's ends, as wide keys have the room for them.
    final pill =
        control == _OskControl.enter ||
        control == _OskControl.letters ||
        // Above the bottom row it stands where Shift does.
        control == _OskControl.symbols && !spec.aboveBottom;

    Widget label(String text, double size, [FontWeight? weight]) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          softWrap: false,
          style: ShellText.base.copyWith(
            color: ink,
            fontSize: size,
            fontWeight: weight,
            height: 1,
          ),
        ),
      ),
    );

    final narrow = keyWidth < 44;
    // The upright board's keys are wide and low: their signs fill them.
    final upright = keyHeight < keyWidth * 1.3;
    Widget content;
    switch (control) {
      case _OskControl.pad:
        content = label('1 2\n3 4', 17, FontWeight.w500);
      case _OskControl.shift:
        content = CustomPaint(
          size: Size.square(math.min(37, keyHeight * (upright ? 0.66 : 0.62))),
          painter: _ShiftGlyphPainter(
            color: ink,
            filled: capital,
            locked: shift == _Shift.locked,
          ),
        );
      case _OskControl.space:
        content = ValueListenableBuilder<bool>(
          valueListenable: movingCursor,
          builder: (context, moving, _) => moving
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final icon in const [
                      Symbols.chevronLeft,
                      Symbols.chevronRight,
                    ])
                      Icon(icon, size: 28, color: scheme.primary),
                  ],
                )
              : spaceLabel == null || spec.flex < 28
              // Among digits it needs a sign; as a wide bar it does not.
              ? spec.flex < 28
                    ? Icon(Symbols.spaceBar, size: 26, color: ink)
                    : const SizedBox()
              : Opacity(
                  opacity: 0.72,
                  child: label(spaceLabel!, 17, FontWeight.w500),
                ),
        );
      case _OskControl.backspace:
        content = Icon(
          Symbols.backspace,
          size: math.min(40, keyHeight * (upright ? 0.74 : 0.66)),
          color: ink,
        );
      case _OskControl.enter:
        content = Icon(
          _enterIcon(enterAction),
          size: math.min(40, keyHeight * (upright ? 0.74 : 0.66)),
          color: ink,
        );
      // Few text fonts have it.
      case null when spec.value == '✓':
        content = Icon(Symbols.check, size: 26, color: ink);
      case _ when spec.icon != null && control != _OskControl.superKey:
        content = Icon(
          spec.icon,
          size: math.min(34, keyHeight * 0.58),
          color: ink,
        );
      default:
        content = label(
          spec.labelText(
            capital: capital,
            ctrlArmed: ctrlArmed && ctrlOnSymbols,
            l10n: l10n,
          ),
          control == null
              ? math.min(
                  math.min(36, keyHeight * (upright ? 0.585 : 0.48)),
                  keyWidth * (upright ? 0.7 : 0.66),
                )
              : spec.isShortcut
              ? 15
              : math.min(22, keyWidth * 0.34),
          control == null ? FontWeight.w400 : FontWeight.w500,
        );
    }
    if (emojiHint) {
      content = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Symbols.emojiEmotions,
            size: math.min(18, keyHeight * 0.3),
            color: ink,
          ),
          content,
        ],
      );
    }
    final hint = this.hint;
    return Semantics(
      button: true,
      selected: selected,
      label: spec.semanticLabel(shift: shift, l10n: l10n),
      onTap: onActivate,
      excludeSemantics: true,
      child: _SheetKeyFill(
        pressed: pressed,
        color: color,
        ink: ink,
        pill: pill,
        radius: context.shellTheme.borderRadius(spec.isShortcut ? 20 : corner),
        child: hint == null
            ? Center(child: content)
            : Stack(
                fit: StackFit.expand,
                children: [
                  Center(child: content),
                  PositionedDirectional(
                    top: narrow ? 4 : 5,
                    end: narrow ? 4 : 6,
                    child: Text(
                      hint,
                      style: ShellText.base.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontSize: narrow ? 11 : 14,
                        fontWeight: FontWeight.w500,
                        height: 1,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildDeck(BuildContext context) {
    final control = spec.control;
    final theme = context.shellTheme;
    final colors = context.shellColors;
    final accentPalette = theme.accentPalette;
    final accent = ShellTheme.of(context).accent;
    final l10n = context.l10n;
    final selected = _selected;
    final enterActionAccent =
        control == _OskControl.enter &&
        enterAction != DenialTextInputEnterAction.standard &&
        enterAction != DenialTextInputEnterAction.newline;
    final highlighted = selected || enterActionAccent;
    final capital = shift != _Shift.off;
    Color surface(Color color) => theme.cardColor(color);
    final baseBackground = highlighted
        ? accentPalette.container
        : control == _OskControl.space
        ? surface(colors.surfaceContainerHighest)
        : control != null
        ? surface(colors.surfaceContainer)
        : surface(colors.surfaceContainerHigh);
    Color foregroundFor(bool isPressed) => highlighted || isPressed
        ? accentPalette.onContainer
        : control == null
        ? colors.panelText
        : colors.textSecondary;
    final icon = switch (control) {
      _OskControl.shift when shift == _Shift.locked => Symbols.shiftLockFilled,
      _OskControl.enter => _enterIcon(enterAction),
      _ => spec.icon,
    };

    final double? fontSize = keyHeight > 0
        ? (spec.isShortcut
              ? (keyHeight * 0.21).clamp(12.0, 19.0)
              : spec.flex >= 28
              ? (keyHeight * 0.23).clamp(14.0, 22.0)
              : (keyHeight * 0.31).clamp(18.0, 30.0))
        : null;
    final double iconSize = keyHeight > 0
        ? (keyHeight * 0.32).clamp(18.0, 30.0)
        : (spec.isShortcut ? 26.0 : 30.0);

    final isLabeledSpace = control == _OskControl.space && spaceLabel != null;
    final String? labelText;
    if (isLabeledSpace) {
      labelText = spaceLabel!;
    } else if (icon == null) {
      labelText = spec.labelText(
        capital: capital,
        ctrlArmed: ctrlArmed && ctrlOnSymbols,
        l10n: l10n,
      );
    } else {
      labelText = null;
    }

    Widget buildContent(Color color) {
      if (control == _OskControl.superKey) {
        return SvgPicture.string(
          oskDenialMark,
          width: iconSize,
          height: iconSize,
          colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
        );
      }
      if (isLabeledSpace) {
        return _OskKeyLabel(
          label: labelText!,
          color: color,
          size: _OskLabelSize.shortcut,
          fontSize: fontSize,
        );
      }
      if (icon == null) {
        return _OskKeyLabel(
          label: labelText!,
          color: color,
          size: spec.isShortcut
              ? _OskLabelSize.shortcut
              : spec.flex >= 28
              ? _OskLabelSize.wide
              : _OskLabelSize.key,
          fontSize: fontSize,
        );
      }
      return Icon(icon, color: color, size: iconSize);
    }

    final unpressedContentColor = isLabeledSpace
        ? colors.textSecondary
        : foregroundFor(false);
    final pressedContentColor = isLabeledSpace
        ? foregroundFor(true)
        : foregroundFor(true);
    final staticChild = unpressedContentColor == pressedContentColor
        ? Center(child: buildContent(unpressedContentColor))
        : null;
    final borderRadius = theme.borderRadius(12);

    return Semantics(
      button: true,
      selected: selected,
      label: spec.semanticLabel(shift: shift, l10n: l10n),
      onTap: onActivate,
      child: ValueListenableBuilder<bool>(
        valueListenable: pressed,
        child: staticChild,
        builder: (context, isPressed, child) {
          final background = isPressed
              ? Color.lerp(
                  baseBackground,
                  highlighted
                      ? accentPalette.onContainer
                      : accentPalette.container,
                  0.85,
                )!
              : baseBackground;

          final topColor = isPressed
              ? background
              : Color.alphaBlend(
                  ShellMediaColors.contrastLight.withValues(alpha: 0.07),
                  background,
                );
          final decoration = BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [topColor, background],
            ),
            borderRadius: borderRadius,
            border: Border.all(
              color: highlighted || isPressed ? accent : colors.hairlineSoft,
            ),
            boxShadow: isPressed
                ? [
                    BoxShadow(
                      color: accentPalette.primary.withValues(alpha: 0.38),
                      blurRadius: 16,
                    ),
                  ]
                : null,
          );

          Widget cap = DecoratedBox(
            decoration: decoration,
            child:
                child ??
                Center(
                  child: buildContent(
                    isPressed ? pressedContentColor : unpressedContentColor,
                  ),
                ),
          );
          if (isPressed) {
            cap = Transform.scale(scale: 0.97, child: cap);
          }
          return cap;
        },
      ),
    );
  }
}

/// A sheet key's face: it takes the pressed tone at once and lets go of it
/// slowly, and a pill squares off under the finger. Paint only.
class _SheetKeyFill extends StatefulWidget {
  const _SheetKeyFill({
    required this.pressed,
    required this.color,
    required this.ink,
    required this.pill,
    required this.radius,
    required this.child,
  });

  final ValueListenable<bool> pressed;
  final Color color;
  final Color ink;
  final bool pill;
  final BorderRadius radius;
  final Widget child;

  @override
  State<_SheetKeyFill> createState() => _SheetKeyFillState();
}

class _SheetKeyFillState extends State<_SheetKeyFill>
    with SingleTickerProviderStateMixin {
  late final _press = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 160),
  );

  @override
  void initState() {
    super.initState();
    widget.pressed.addListener(_changed);
    if (widget.pressed.value) _press.value = 1;
  }

  @override
  void didUpdateWidget(_SheetKeyFill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pressed != widget.pressed) {
      oldWidget.pressed.removeListener(_changed);
      widget.pressed.addListener(_changed);
      _changed();
    }
  }

  void _changed() {
    if (widget.pressed.value) {
      _press.value = 1;
    } else if (MediaQuery.disableAnimationsOf(context)) {
      _press.value = 0;
    } else {
      _press.reverse();
    }
  }

  @override
  void dispose() {
    widget.pressed.removeListener(_changed);
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _SheetKeyPainter(
      press: _press,
      color: widget.color,
      ink: widget.ink,
      pill: widget.pill,
      radius: widget.radius,
    ),
    child: widget.child,
  );
}

class _SheetKeyPainter extends CustomPainter {
  _SheetKeyPainter({
    required this.press,
    required this.color,
    required this.ink,
    required this.pill,
    required this.radius,
  }) : super(repaint: press);

  final Animation<double> press;
  final Color color;
  final Color ink;
  final bool pill;
  final BorderRadius radius;

  @override
  void paint(Canvas canvas, Size size) {
    final held = press.value;
    final paint = Paint()..color = Color.lerp(color, ink, held * 0.18)!;
    final rect = Offset.zero & size;
    if (!pill) {
      canvas.drawRRect(radius.toRRect(rect), paint);
      return;
    }
    final round = size.shortestSide / 2;
    final square = math.min(round, radius.topLeft.x);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect,
        Radius.circular(round + (square - round) * held),
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(_SheetKeyPainter old) =>
      old.color != color ||
      old.ink != ink ||
      old.pill != pill ||
      old.radius != radius;
}

/// The Shift arrow: an outline, filled while the next letter is a capital,
/// over a bar while all of them are.
class _ShiftGlyphPainter extends CustomPainter {
  const _ShiftGlyphPainter({
    required this.color,
    required this.filled,
    required this.locked,
  });

  final Color color;
  final bool filled;
  final bool locked;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final foot = locked ? 16.5 : 20.0;
    final arrow = Path()
      ..moveTo(12, 3.2)
      ..lineTo(20.6, 12)
      ..lineTo(16, 12)
      ..lineTo(16, foot)
      ..lineTo(8, foot)
      ..lineTo(8, 12)
      ..lineTo(3.4, 12)
      ..close();
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(arrow, paint);
    if (filled) canvas.drawPath(arrow, Paint()..color = color);
    if (locked) {
      canvas.drawLine(const Offset(8, 20.8), const Offset(16, 20.8), paint);
    }
  }

  @override
  bool shouldRepaint(_ShiftGlyphPainter old) =>
      old.color != color || old.filled != filled || old.locked != locked;
}

/// Brings a tray in over the room the keys leave, once.
class _TrayReveal extends StatelessWidget {
  const _TrayReveal({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180),
    curve: Curves.easeOutCubic,
    child: child,
    builder: (context, t, child) => Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, 14 * (1 - t)), child: child),
    ),
  );
}

enum _OskLabelSize { key, wide, shortcut }

class _OskKeyLabel extends StatelessWidget {
  const _OskKeyLabel({
    required this.label,
    required this.color,
    required this.size,
    this.fontSize,
  });

  final String label;
  final Color color;
  final _OskLabelSize size;
  final double? fontSize;

  @override
  Widget build(BuildContext context) {
    final style = ShellText.cardTitle.copyWith(
      color: color,
      fontSize:
          fontSize ??
          switch (size) {
            _OskLabelSize.key => 25,
            _OskLabelSize.wide => 22.5,
            _OskLabelSize.shortcut => 17,
          },
      fontWeight: size == _OskLabelSize.key ? FontWeight.w600 : FontWeight.w700,
      height: 1,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label, softWrap: false, style: style),
      ),
    );
  }
}

/// What shows above a held key: its character, or the others a long press
/// offered with the chosen one lit. The first of those stands right over the
/// key, the rest spread out from it, in a second row when one is too long.
class _Bubble {
  _Bubble(this.placed, this.panelWidth, [this.choices, this.selected = 0]) {
    final count = choices?.length ?? 1;
    final most = math.max(
      1,
      math.min(8, ((panelWidth - 2 * _edge) / cellWidth).floor()),
    );
    rows = (count / most).ceil();
    columns = (count / rows).ceil();
    final center = placed.rect.center.dx;
    // To the right of the key as far as the panel goes, then to its left.
    left = math.max(
      _edge,
      math.min(
        center - cellWidth / 2,
        panelWidth - _edge - columns * cellWidth,
      ),
    );
    final over = ((center - left) / cellWidth).floor().clamp(0, columns - 1);
    final across = List.generate(columns, (column) => column)
      ..sort((a, b) {
        final near = (a - over).abs().compareTo((b - over).abs());
        return near != 0 ? near : b.compareTo(a);
      });
    cells = [
      for (var index = 0; index < count; index++)
        (row: index ~/ columns, column: across[index % columns]),
    ];
  }

  /// How far it stays from the sides of the panel.
  static const _edge = 6.0;

  final _PlacedKey placed;
  final double panelWidth;
  final List<String>? choices;
  final int selected;

  late final int rows;
  late final int columns;
  late final double left;

  /// Where each choice stands: rows from the key up, columns from the left.
  late final List<({int row, int column})> cells;

  double get cellWidth => (placed.rect.width + 12).clamp(48.0, 76.0);
  double get cellHeight =>
      choices == null ? placed.rect.height * 1.15 : placed.rect.height;
  double get width => cellWidth * columns;
  double get height => cellHeight * rows;
  double get top => placed.rect.top - height - 6;

  Rect cell(int index) {
    final (:row, :column) = cells[index];
    return Rect.fromLTWH(
      cellWidth * column,
      cellHeight * (rows - 1 - row),
      cellWidth,
      cellHeight,
    );
  }

  /// The choice under a finger, which reads by its column while it is still
  /// on the key.
  int choiceAt(Offset position) {
    final column = ((position.dx - left) / cellWidth).floor().clamp(
      0,
      columns - 1,
    );
    final above = placed.rect.top - 6 - position.dy;
    final row = (above / cellHeight).floor().clamp(0, rows - 1);
    var nearest = 0;
    var least = double.infinity;
    for (final (index, cell) in cells.indexed) {
      final away = (cell.row - row).abs() * 100 + (cell.column - column).abs();
      if (away < least) {
        least = away.toDouble();
        nearest = index;
      }
    }
    return nearest;
  }
}

class _KeyPopup extends StatelessWidget {
  const _KeyPopup({required this.bubble, required this.capital});

  final _Bubble bubble;
  final bool capital;

  @override
  Widget build(BuildContext context) {
    final rect = bubble.placed.rect;
    final choices = bubble.choices;
    final labels = choices == null
        ? [bubble.placed.spec.outputText(capital: capital)]
        : [
            for (final choice in choices)
              capital ? choice.toUpperCase() : choice,
          ];
    final scheme = GoogleLook.of(context);
    final still = MediaQuery.disableAnimationsOf(context);
    return Positioned(
      left: bubble.left,
      top: bubble.top,
      width: bubble.width,
      height: bubble.height,
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          // The letter shows from the first frame; only its size settles.
          key: ValueKey((bubble.placed.spec, choices == null)),
          tween: Tween(begin: still ? 1 : 0.82, end: 1),
          duration: still ? Duration.zero : const Duration(milliseconds: 110),
          curve: Curves.easeOutBack,
          builder: (context, scale, child) => Transform.scale(
            scale: scale,
            alignment: Alignment(
              ((rect.center.dx - bubble.left) / bubble.width) * 2 - 1,
              1,
            ),
            child: child,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.brightness == Brightness.light
                  ? scheme.surfaceContainerLowest
                  : scheme.surfaceBright,
              borderRadius: context.shellTheme.borderRadius(20),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Stack(
              children: [
                for (final (index, label) in labels.indexed)
                  Positioned.fromRect(
                    rect: bubble.cell(index).deflate(5),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: choices != null && index == bubble.selected
                            ? scheme.primary
                            : null,
                        borderRadius: context.shellTheme.borderRadius(15),
                      ),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            softWrap: false,
                            style: ShellText.base.copyWith(
                              fontSize: choices != null ? 28 : 38,
                              height: 1,
                              color: choices != null && index == bubble.selected
                                  ? scheme.onPrimary
                                  : scheme.onSurface,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The points a swiping finger passed and when, oldest first. Each fades
/// out [fade] after the finger passed it, the rest of the trail once the
/// finger lifts.
class _SwipeTrail extends ChangeNotifier {
  static const fade = Duration(milliseconds: 400);

  final _clock = Stopwatch()..start();
  final points = <({Offset position, Duration at})>[];

  /// A finger still draws the trail.
  bool drawing = false;

  Duration get now => _clock.elapsed;

  void begin(List<Offset> positions) {
    points.clear();
    final at = now;
    for (final position in positions) {
      points.add((position: position, at: at));
    }
    drawing = true;
    notifyListeners();
  }

  void add(Offset position) {
    points.add((position: position, at: now));
    notifyListeners();
  }

  void end() {
    drawing = false;
    notifyListeners();
  }

  void clear() {
    if (points.isEmpty && !drawing) return;
    points.clear();
    drawing = false;
    notifyListeners();
  }

  /// Drops the points that faded out; true while something still shows.
  bool prune() {
    final oldest = now - fade;
    final faded = points.indexWhere((point) => point.at > oldest);
    if (faded < 0) {
      points.clear();
    } else if (faded > 0) {
      // Keep the last faded point: the oldest segment ends there.
      points.removeRange(0, faded - 1);
    }
    notifyListeners();
    return drawing || points.isNotEmpty;
  }
}

/// Draws a [_SwipeTrail], ticking while any of it shows so it fades even
/// when the finger rests.
class _SwipeTrailLayer extends StatefulWidget {
  const _SwipeTrailLayer({required this.trail, required this.color});

  final _SwipeTrail trail;
  final Color color;

  @override
  State<_SwipeTrailLayer> createState() => _SwipeTrailLayerState();
}

class _SwipeTrailLayerState extends State<_SwipeTrailLayer>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((_) {
    if (!widget.trail.prune()) _ticker.stop();
  });

  @override
  void initState() {
    super.initState();
    widget.trail.addListener(_changed);
  }

  @override
  void didUpdateWidget(_SwipeTrailLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trail != widget.trail) {
      oldWidget.trail.removeListener(_changed);
      widget.trail.addListener(_changed);
    }
  }

  void _changed() {
    final trail = widget.trail;
    if ((trail.drawing || trail.points.isNotEmpty) && !_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    widget.trail.removeListener(_changed);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _SwipeTrailPainter(widget.trail, widget.color));
}

class _SwipeTrailPainter extends CustomPainter {
  _SwipeTrailPainter(this.trail, this.color) : super(repaint: trail);

  final _SwipeTrail trail;
  final Color color;

  static const double _baseHalfWidth = 6.2;
  static const double _speedBoost = 2.4;

  @override
  void paint(Canvas canvas, Size size) {
    final raw = trail.points;
    if (raw.length < 2) return;
    final now = trail.now;
    final fade = _SwipeTrail.fade.inMicroseconds.toDouble();

    // 1. Keep live points, deduplicating jittery near-identical samples while
    //    always preserving the leading fingertip.
    final live = <({Offset pos, double life, double speed})>[];
    for (var i = 0; i < raw.length; i++) {
      final p = raw[i];
      final life = (1.0 - (now - p.at).inMicroseconds / fade).clamp(0.0, 1.0);
      if (life <= 0.0 && i < raw.length - 1) continue;
      if (live.isNotEmpty) {
        final prev = live.last;
        final dist = (p.position - prev.pos).distance;
        if (dist < 2.2 && i < raw.length - 1) continue;
        final dtMs = math.max(
          1.0,
          (p.at - raw[math.max(0, i - 1)].at).inMicroseconds / 1000.0,
        );
        final speed = ((dist / dtMs - 0.3) / 1.8).clamp(0.0, 1.0);
        live.add((pos: p.position, life: life, speed: speed));
      } else {
        live.add((pos: p.position, life: life, speed: 0.0));
      }
    }
    if (live.length < 2) return;

    // 2. Smooth interior spine points and subdivide long segments for a
    //    smooth curve.
    final smoothed = <({Offset pos, double life, double speed})>[live.first];
    for (var i = 1; i < live.length - 1; i++) {
      final prev = live[i - 1];
      final cur = live[i];
      final next = live[i + 1];
      final pos = Offset(
        0.25 * prev.pos.dx + 0.5 * cur.pos.dx + 0.25 * next.pos.dx,
        0.25 * prev.pos.dy + 0.5 * cur.pos.dy + 0.25 * next.pos.dy,
      );
      final speed = 0.25 * prev.speed + 0.5 * cur.speed + 0.25 * next.speed;
      smoothed.add((pos: pos, life: cur.life, speed: speed));
    }
    smoothed.add(live.last);

    final spine = <({Offset pos, double life, double speed})>[smoothed.first];
    for (var i = 1; i < smoothed.length; i++) {
      final a = smoothed[i - 1];
      final b = smoothed[i];
      final dist = (b.pos - a.pos).distance;
      if (dist > 14.0) {
        final steps = (dist / 12.0).ceil().clamp(2, 6);
        for (var s = 1; s < steps; s++) {
          final t = s / steps;
          spine.add((
            pos: Offset.lerp(a.pos, b.pos, t)!,
            life: a.life + (b.life - a.life) * t,
            speed: a.speed + (b.speed - a.speed) * t,
          ));
        }
      }
      spine.add(b);
    }

    final n = spine.length;
    if (n < 2) return;

    // 3. Compute cumulative arc length and unit normals along the spine.
    final arc = List<double>.filled(n, 0.0);
    for (var i = 1; i < n; i++) {
      arc[i] = arc[i - 1] + (spine[i].pos - spine[i - 1].pos).distance;
    }
    final totalArc = arc.last;
    if (totalArc < 1.0) return;

    final normals = List<Offset>.filled(n, Offset.zero);
    for (var i = 0; i < n; i++) {
      final prev = spine[i > 0 ? i - 1 : i].pos;
      final next = spine[i + 1 < n ? i + 1 : i].pos;
      var tangent = next - prev;
      var len = tangent.distance;
      if (len < 1e-3 && i > 0) {
        tangent = spine[i].pos - spine[i - 1].pos;
        len = tangent.distance;
      }
      if (len < 1e-3) {
        normals[i] = i > 0 ? normals[i - 1] : const Offset(0, 1);
      } else {
        normals[i] = Offset(-tangent.dy / len, tangent.dx / len);
      }
    }

    // 4. The stroke, thin at its tail and full behind the finger.
    Path buildRibbon({
      required double widthScale,
      required double minLife,
      required double power,
    }) {
      final left = <Offset>[];
      final right = <Offset>[];
      final tipWindow = math.min(26.0, totalArc * 0.22);
      for (var i = 0; i < n; i++) {
        final s = spine[i];
        if (s.life < minLife && i < n - 1) continue;
        final normLife = ((s.life - minLife) / (1.0 - minLife)).clamp(0.0, 1.0);
        final tail = math.pow(normLife, power).toDouble();
        final distFromTip = totalArc - arc[i];
        final head = tipWindow > 0.5
            ? (distFromTip / tipWindow).clamp(0.0, 1.0)
            : 1.0;
        // Rounds off the end under the finger.
        final tipProfile = math.sqrt(head);
        final halfW =
            (_baseHalfWidth + _speedBoost * s.speed) *
            widthScale *
            tail *
            tipProfile;
        final off = normals[i] * halfW;
        left.add(s.pos + off);
        right.add(s.pos - off);
      }
      final path = Path();
      if (left.length < 2) return path;
      path.moveTo(left.first.dx, left.first.dy);
      for (var i = 1; i < left.length; i++) {
        path.lineTo(left[i].dx, left[i].dy);
      }
      for (var i = right.length - 1; i >= 0; i--) {
        path.lineTo(right[i].dx, right[i].dy);
      }
      path.close();
      return path;
    }

    final headLife = spine.last.life;
    final baseAlpha = color.a * headLife.clamp(0.0, 1.0);

    canvas.drawPath(
      buildRibbon(widthScale: 1.0, minLife: 0.0, power: 1.2),
      Paint()..color = color.withValues(alpha: baseAlpha * 0.62),
    );
  }

  @override
  bool shouldRepaint(_SwipeTrailPainter oldDelegate) =>
      oldDelegate.trail != trail || oldDelegate.color != color;
}

/// Beside a one-handed board: to the other side, or back to both hands.
class _HandButtons extends StatelessWidget {
  const _HandButtons({required this.hand, required this.onHand});

  final OskHand hand;
  final ValueChanged<OskHand>? onHand;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      OskToolButton(
        icon: Symbols.openInFull,
        label: 'Both hands',
        width: 56,
        onTap: () => onHand?.call(OskHand.both),
      ),
      const SizedBox(height: 24),
      OskToolButton(
        icon: hand == OskHand.right
            ? Symbols.chevronLeft
            : Symbols.chevronRight,
        label: hand == OskHand.right ? 'Left hand' : 'Right hand',
        width: 56,
        onTap: () =>
            onHand?.call(hand == OskHand.right ? OskHand.left : OskHand.right),
      ),
    ],
  );
}

/// Three suggestions, the one a space commits in the middle, and at the
/// right end the key that shows and hides the shortcut row, lit while it
/// shows; none where [shortcuts] is null.
class _SuggestionStrip extends StatelessWidget {
  const _SuggestionStrip({
    required this.words,
    required this.autoCommit,
    required this.onSelected,
    required this.shortcuts,
    required this.onShortcuts,
    this.narrow = false,
    this.deck = false,
    this.tray,
    this.onTray,
    this.offer,
    this.undo,
    this.onUndo,
    this.onUndoKey,
  });

  /// What a tap takes back; see [_StripSuggestions.undo].
  final String? undo;
  final VoidCallback? onUndo;

  /// Takes back the last edit in the application; null in a terminal, where
  /// Ctrl+Z means something else.
  final VoidCallback? onUndoKey;

  final List<String> words;
  final bool autoCommit;
  final ValueChanged<String>? onSelected;
  final bool? shortcuts;
  final VoidCallback onShortcuts;

  /// Between a split board's halves: a long word shrinks to fit its slot.
  final bool narrow;
  final bool deck;

  /// The tray that is open, and opens another or none; no trays without it.
  final OskTray? tray;
  final ValueChanged<OskTray?>? onTray;

  /// Shows while there are no [words].
  final Widget Function(BuildContext context, Widget idle)? offer;

  static const double _toggleWidth = 56;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) =>
        _build(context, constraints.maxWidth < 480 ? 48 : _toggleWidth),
  );

  Widget _build(BuildContext context, double buttonWidth) {
    final marked = autoCommit && !deck;
    String? at(int index) => index < words.length ? words[index] : null;
    final slots = [at(1), at(0), at(2)];
    final scheme = GoogleLook.of(context);
    final divider = SizedBox(
      width: 1,
      height: 24,
      child: ColoredBox(
        color: deck
            ? context.shellColors.hairline
            : words.length < 2
            ? const Color(0x00000000)
            : scheme.outlineVariant,
      ),
    );
    final shortcuts = this.shortcuts;
    final onTray = this.onTray;
    Widget trayButton(OskTray shown, IconData icon, String label) =>
        OskToolButton(
          icon: tray != shown
              ? icon
              : shown == OskTray.more
              ? Symbols.close
              : Symbols.keyboard,
          label: tray == shown ? context.l10n.oskLetters : label,
          selected: tray == shown,
          width: buttonWidth,
          onTap: () => onTray!(tray == shown ? null : shown),
        );
    final more = onTray == null
        ? null
        : trayButton(OskTray.more, Symbols.gridViewFilled, 'Tools');
    final toggle = shortcuts == null
        ? null
        : _ShortcutsToggle(
            width: buttonWidth,
            shown: shortcuts,
            onTap: onShortcuts,
          );
    if (onTray != null && (words.isEmpty || tray != null)) {
      final undoKey = onUndoKey;
      final buttons = Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          trayButton(
            OskTray.options,
            Symbols.settingsFilled,
            'Keyboard options',
          ),
          trayButton(OskTray.emoji, Symbols.emojiEmotions, 'Emoji'),
          if (undoKey == null)
            trayButton(OskTray.edit, Symbols.textFields, 'Edit text')
          else
            OskToolButton(
              icon: Symbols.undo,
              label: 'Undo',
              width: buttonWidth,
              onTap: undoKey,
            ),
          trayButton(OskTray.clipboard, Symbols.contentPaste, 'Clipboard'),
        ],
      );
      return Row(
        children: [
          ?more,
          Expanded(
            child: tray != null
                ? buttons
                : undo != null
                ? OskChip(
                    key: ValueKey(undo),
                    icon: Symbols.undo,
                    label: undo!,
                    semantics: 'Undo, $undo',
                    onTap: onUndo!,
                  )
                : offer?.call(context, buttons) ?? buttons,
          ),
          toggle ?? SizedBox(width: buttonWidth),
        ],
      );
    }
    return Row(
      children: [
        // The middle suggestion stays over the space bar.
        if (more != null)
          more
        else if (shortcuts != null)
          SizedBox(width: buttonWidth),
        for (var index = 0; index < slots.length; index++) ...[
          if (index > 0) divider,
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: slots[index] == null || onSelected == null
                  ? null
                  : () => onSelected!(slots[index]!),
              child: Center(
                child: Container(
                  height: 40,
                  padding: EdgeInsets.symmetric(
                    horizontal: index == 1 && marked ? 14 : 6,
                  ),
                  // The word Space puts in place of the typed one.
                  decoration: index == 1 && marked
                      ? BoxDecoration(
                          color: scheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(20),
                        )
                      : null,
                  child: Center(
                    widthFactor: 1,
                    child: _fit(
                      Text(
                        slots[index] ?? '',
                        maxLines: 1,
                        softWrap: false,
                        overflow: narrow ? null : TextOverflow.ellipsis,
                        style: ShellText.base.copyWith(
                          color: deck
                              ? context.shellColors.panelText
                              : index == 1 && marked
                              ? scheme.onSecondaryContainer
                              : index == 1
                              ? scheme.onSurface
                              : scheme.onSurfaceVariant,
                          fontSize: narrow ? 20 : 23,
                          fontWeight: index == 1 && autoCommit
                              ? FontWeight.w600
                              : FontWeight.w400,
                          // Room for the letters that hang below the line.
                          height: 1.2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
        toggle ??
            (onTray == null ? const SizedBox() : SizedBox(width: buttonWidth)),
      ],
    );
  }

  Widget _fit(Widget text) =>
      narrow ? FittedBox(fit: BoxFit.scaleDown, child: text) : text;
}

/// An input method's candidates after the text they come from, scrolled
/// sideways, with arrows for its pages. A candidate types when tapped.
class _CandidateStrip extends StatelessWidget {
  const _CandidateStrip({
    required this.panel,
    required this.onSelected,
    required this.onPage,
    required this.shortcuts,
    required this.onShortcuts,
    this.narrow = false,
  });

  final DenialInputMethodPanel panel;
  final ValueChanged<int> onSelected;
  final ValueChanged<bool> onPage;
  final bool? shortcuts;
  final VoidCallback onShortcuts;

  /// Between a split board's halves: the text being composed takes less.
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final colors = context.shellColors;
    final candidates = panel.candidates;
    final shortcuts = this.shortcuts;
    Widget arrow(IconData icon, bool forward) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onPage(forward),
      child: SizedBox(
        width: narrow ? 32 : 44,
        child: Icon(icon, size: 26, color: colors.textSecondary),
      ),
    );
    return Row(
      children: [
        if (panel.preedit.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 10, right: 6),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: narrow ? 64 : 140),
              child: Text(
                panel.preedit,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                style: ShellText.cardTitle.copyWith(
                  color: colors.textSecondary,
                  fontSize: 16,
                  height: 1,
                ),
              ),
            ),
          ),
        if (panel.previous) arrow(Symbols.keyboardArrowLeft, false),
        Expanded(
          child: ListView.builder(
            // A new word starts at its first candidate.
            key: ValueKey(panel.preedit),
            scrollDirection: Axis.horizontal,
            itemCount: candidates.length,
            itemBuilder: (context, index) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelected(index),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Center(
                  child: Text(
                    candidates[index],
                    maxLines: 1,
                    softWrap: false,
                    style: ShellText.cardTitle.copyWith(
                      color: colors.panelText,
                      fontSize: 22,
                      fontWeight: index == panel.cursor
                          ? FontWeight.w600
                          : FontWeight.w400,
                      height: 1,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (panel.next) arrow(Symbols.keyboardArrowRight, true),
        if (shortcuts != null)
          _ShortcutsToggle(
            width: _SuggestionStrip._toggleWidth,
            shown: shortcuts,
            onTap: onShortcuts,
          ),
      ],
    );
  }
}

class _ShortcutsToggle extends StatelessWidget {
  const _ShortcutsToggle({
    required this.width,
    required this.shown,
    required this.onTap,
  });

  final double width;
  final bool shown;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    toggled: shown,
    child: OskToolButton(
      icon: Symbols.terminal,
      label: context.l10n.oskShortcutKeys,
      width: width,
      selected: shown,
      filled: true,
      onTap: onTap,
    ),
  );
}

enum _OskLayer { letters, numbers, symbols, pad }

enum _OskControl {
  shift,
  symbols,
  extraSymbols,
  letters,
  pad,
  emoji,
  space,
  backspace,
  enter,
  escape,
  tab,
  ctrl,
  alt,
  superKey,
  deleteKey,
  homeKey,
  endKey,
  pageUpKey,
  pageDownKey,
  functionKey,
  arrowUp,
  arrowDown,
  arrowLeft,
  arrowRight,
  language,
}

class _OskRowData {
  const _OskRowData(this.keys, {this.sideKeys = 0, this.columns = 0});

  final List<_OskKeySpec> keys;

  /// With [columns], the row is as wide as that many letters, and leaves
  /// [sideKeys] letters of space at each side: its keys line up with a
  /// longer row's.
  final double sideKeys;
  final int columns;
}

@immutable
class _OskKeySpec {
  const _OskKeySpec.text(
    this.value, {
    this.flex = 10,
    this.capital,
    this.part = 0,
    this.side = false,
  }) : control = null,
       icon = null,
       aboveBottom = false;

  const _OskKeySpec.control(
    this.control, {
    this.icon,
    this.flex = 14,
    this.aboveBottom = false,
  }) : value = null,
       capital = null,
       side = false,
       part = 0;

  const _OskKeySpec.functionKey(this.value)
    : control = _OskControl.functionKey,
      icon = null,
      flex = 10,
      capital = null,
      side = false,
      aboveBottom = false,
      part = 0;

  final String? value;
  final _OskControl? control;
  final IconData? icon;
  final int flex;

  /// Not at the start of the bottom row, where the key is a pill.
  final bool aboveBottom;

  /// Another copy of a key the layers have, such as the split board's
  /// number pad: each copy lights alone under its finger.
  final int part;

  /// A sign beside the space bar, in the tone of the keys around the letters.
  final bool side;

  /// The capital where it is not the letter's `toUpperCase`.
  final String? capital;

  /// A letter of a script with capitals.
  bool get isLetter {
    final text = value;
    return text != null &&
        text.length == 1 &&
        text.toUpperCase() != text.toLowerCase();
  }

  /// The wide keys of the number pad show under any finger.
  bool get showsPopup => control == null && flex <= 10;

  /// Acts as the finger lands and again and again while it stays.
  bool get repeats => switch (control) {
    _OskControl.backspace ||
    _OskControl.deleteKey ||
    _OskControl.arrowUp ||
    _OskControl.arrowDown ||
    _OskControl.arrowLeft ||
    _OskControl.arrowRight => true,
    _ => false,
  };

  /// One of the shortcut keys, smaller than the letters.
  bool get isShortcut => switch (control) {
    _OskControl.escape ||
    _OskControl.tab ||
    _OskControl.ctrl ||
    _OskControl.alt ||
    _OskControl.superKey ||
    _OskControl.deleteKey ||
    _OskControl.homeKey ||
    _OskControl.endKey ||
    _OskControl.pageUpKey ||
    _OskControl.pageDownKey ||
    _OskControl.functionKey ||
    _OskControl.arrowUp ||
    _OskControl.arrowDown ||
    _OskControl.arrowLeft ||
    _OskControl.arrowRight => true,
    _ => false,
  };

  /// Types when the next finger lands, without waiting for its own lift.
  bool get rollsOver => control == null || control == _OskControl.space;

  String outputText({required bool capital}) {
    final text = value ?? '';
    return capital && isLetter ? this.capital ?? text.toUpperCase() : text;
  }

  String labelText({
    required bool capital,
    required bool ctrlArmed,
    required AppLocalizations l10n,
  }) {
    if (control == _OskControl.symbols && ctrlArmed) {
      return l10n.oskControlKey;
    }
    if (control == _OskControl.symbols) {
      return l10n.oskNumbersAndSymbolsKey;
    }
    if (control == _OskControl.extraSymbols) {
      return r'=\<';
    }
    if (control == _OskControl.letters) {
      return l10n.oskLettersKey;
    }
    switch (control) {
      case _OskControl.escape:
        return l10n.oskEscapeKey;
      case _OskControl.tab:
        return l10n.oskTabKey;
      case _OskControl.ctrl:
        return l10n.oskControlKey;
      case _OskControl.alt:
        return l10n.oskAltKey;
      case _OskControl.superKey:
        return 'SUPER';
      case _OskControl.deleteKey:
        return 'DEL';
      case _OskControl.homeKey:
        return 'HOME';
      case _OskControl.endKey:
        return 'END';
      case _OskControl.pageUpKey:
        return 'PGUP';
      case _OskControl.pageDownKey:
        return 'PGDN';
      case _OskControl.functionKey:
        return value ?? '';
      default:
        break;
    }
    return outputText(capital: capital);
  }

  String semanticLabel({
    required _Shift shift,
    required AppLocalizations l10n,
  }) {
    return switch (control) {
      _OskControl.shift =>
        shift == _Shift.locked ? l10n.oskCapsLock : l10n.oskShift,
      _OskControl.symbols => l10n.oskNumbersAndSymbols,
      _OskControl.extraSymbols => l10n.oskMoreSymbols,
      _OskControl.letters => l10n.oskLetters,
      _OskControl.pad => 'Number pad',
      _OskControl.emoji => 'Emoji',
      _OskControl.space => l10n.oskSpace,
      _OskControl.backspace => l10n.oskBackspace,
      _OskControl.enter => l10n.oskEnter,
      _OskControl.escape => l10n.oskEscape,
      _OskControl.tab => l10n.oskTab,
      _OskControl.ctrl => l10n.oskControl,
      _OskControl.alt => l10n.oskAlt,
      _OskControl.superKey => 'Super',
      _OskControl.deleteKey => 'Delete',
      _OskControl.homeKey => 'Home',
      _OskControl.endKey => 'End',
      _OskControl.pageUpKey => 'Page Up',
      _OskControl.pageDownKey => 'Page Down',
      _OskControl.functionKey => value ?? '',
      _OskControl.arrowUp => l10n.oskArrowUp,
      _OskControl.arrowDown => l10n.oskArrowDown,
      _OskControl.arrowLeft => l10n.oskArrowLeft,
      _OskControl.arrowRight => l10n.oskArrowRight,
      _OskControl.language => l10n.settingsShortcutActionNextKeyboardLayout,
      null => labelText(
        capital: shift != _Shift.off,
        ctrlArmed: false,
        l10n: l10n,
      ),
    };
  }

  String? namedKey({required bool capital}) {
    final control = this.control;
    if (control != null) {
      return switch (control) {
        _OskControl.space => 'space',
        _OskControl.backspace => 'BackSpace',
        _OskControl.enter => 'Return',
        _OskControl.escape => 'Escape',
        _OskControl.tab => 'Tab',
        _OskControl.deleteKey => 'Delete',
        _OskControl.homeKey => 'Home',
        _OskControl.endKey => 'End',
        _OskControl.pageUpKey => 'PageUp',
        _OskControl.pageDownKey => 'PageDown',
        _OskControl.functionKey => value,
        _OskControl.arrowUp => 'Up',
        _OskControl.arrowDown => 'Down',
        _OskControl.arrowLeft => 'Left',
        _OskControl.arrowRight => 'Right',
        _ => null,
      };
    }

    final text = value;
    if (text == null || text.isEmpty) {
      return null;
    }
    if (isLetter) {
      // A capital is the letter with Shift.
      return outputText(capital: capital);
    }
    return switch (text) {
      ',' => 'comma',
      '.' => 'period',
      '/' => 'slash',
      r'\' => 'backslash',
      '-' => 'minus',
      '=' => 'equal',
      "'" => 'apostrophe',
      ';' => 'semicolon',
      ':' => 'colon',
      '[' => 'bracketleft',
      ']' => 'bracketright',
      _ => capital ? outputText(capital: true) : text,
    };
  }

  bool isSelected({
    required _Shift shift,
    required bool ctrlArmed,
    required bool altArmed,
    required bool superArmed,
    required bool ctrlOnSymbols,
  }) {
    return switch (control) {
      _OskControl.shift => shift != _Shift.off,
      _OskControl.symbols => ctrlArmed && ctrlOnSymbols,
      _OskControl.ctrl => ctrlArmed,
      _OskControl.alt => altArmed,
      _OskControl.superKey => superArmed,
      _ => false,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _OskKeySpec &&
          other.value == value &&
          other.control == control &&
          other.icon == icon &&
          other.flex == flex &&
          other.capital == capital &&
          other.part == part;

  @override
  int get hashCode => Object.hash(value, control, icon, flex, capital, part);
}

/// The letters layer: [layout]'s three rows, every letter as wide as in
/// its longest row, and the bottom row, with the language key when
/// [languageKey].
List<_OskRowData> _buildLetterRows(
  OskLetterLayout layout, {
  required bool languageKey,
  required bool emojiKey,
  required String mark,
}) {
  final rows = layout.keys;
  final third = rows[2].length;
  // Shift and Backspace take at least a letter's width each.
  final columns = math.max(math.max(rows[0].length, rows[1].length), third + 2);
  List<_OskKeySpec> letters(List<String> keys) => [
    for (final key in keys)
      _OskKeySpec.text(key, capital: layout.capitals[key]),
  ];
  _OskRowData row(List<String> keys) => _OskRowData(
    letters(keys),
    sideKeys: (columns - keys.length) / 2,
    columns: columns,
  );
  final edge = (columns - third) * 5;
  return [
    row(rows[0]),
    row(rows[1]),
    _OskRowData([
      _OskKeySpec.control(_OskControl.shift, icon: Symbols.shift, flex: edge),
      ...letters(rows[2]),
      _OskKeySpec.control(
        _OskControl.backspace,
        icon: Symbols.backspace,
        flex: edge,
      ),
    ]),
    _bottomRow(
      _OskControl.symbols,
      mark: mark,
      second: languageKey
          ? _languageKey
          : emojiKey
          ? _emojiKeySpec
          : null,
    ),
  ];
}

const _languageKey = _OskKeySpec.control(
  _OskControl.language,
  icon: Symbols.language,
  flex: 10,
);
const _emojiKeySpec = _OskKeySpec.control(
  _OskControl.emoji,
  icon: Symbols.emojiEmotions,
  flex: 10,
);
const _padKey = _OskKeySpec.control(
  _OskControl.pad,
  icon: Symbols.dialpad,
  flex: 10,
);
const _spaceKey = _OskKeySpec.control(
  _OskControl.space,
  icon: Symbols.spaceBar,
  flex: 15,
);
const _backspaceKey = _OskKeySpec.control(
  _OskControl.backspace,
  icon: Symbols.backspace,
  flex: 15,
);
const _enterKey = _OskKeySpec.control(
  _OskControl.enter,
  icon: Symbols.keyboardReturn,
  flex: 15,
);

/// The way to another layer, a comma or an address's own mark, [second], the
/// space bar, the period, or [end] in its place, and Enter.
_OskRowData _bottomRow(
  _OskControl layer, {
  String mark = ',',
  String end = '.',
  _OskKeySpec? second,
}) => _OskRowData([
  _OskKeySpec.control(layer, flex: 15),
  _OskKeySpec.text(mark, side: true),
  ?second,
  _OskKeySpec.control(
    _OskControl.space,
    icon: Symbols.spaceBar,
    flex: second == null ? 50 : 40,
  ),
  _OskKeySpec.text(end, side: true),
  _enterKey,
]);

List<_OskKeySpec> _signs(String signs) => [
  for (final sign in signs.split(' ')) _OskKeySpec.text(sign),
];

/// The two pages of signs, in Gboard's places.
final _numberRows = [
  _OskRowData(_signs('1 2 3 4 5 6 7 8 9 0')),
  _OskRowData(_signs(r'@ # $ _ & - + ( ) /')),
  _OskRowData([
    const _OskKeySpec.control(_OskControl.extraSymbols, flex: 15),
    ..._signs('* " \' : ; ! ?'),
    _backspaceKey,
  ]),
  _bottomRow(_OskControl.letters, second: _padKey),
];

/// The same where there is no pad to turn to.
List<_OskRowData> _withoutPad(List<_OskRowData> rows) => [
  ...rows.take(rows.length - 1),
  _OskRowData([
    for (final key in rows.last.keys)
      if (key.control == _OskControl.space)
        const _OskKeySpec.control(
          _OskControl.space,
          icon: Symbols.spaceBar,
          flex: 50,
        )
      else if (key.control != _OskControl.pad)
        key,
  ]),
];
final _numberRowsAlone = _withoutPad(_numberRows);
final _extraSymbolRowsAlone = _withoutPad(_extraSymbolRows);

final _extraSymbolRows = [
  _OskRowData(_signs('~ ` | • √ π ÷ × § ∆')),
  _OskRowData(_signs(r'£ ¢ € ¥ ^ ° = { } \')),
  _OskRowData([
    const _OskKeySpec.control(_OskControl.symbols, flex: 15, aboveBottom: true),
    ..._signs('% © ® ™ ✓ [ ]'),
    _backspaceKey,
  ]),
  _bottomRow(_OskControl.letters, mark: '<', end: '>', second: _padKey),
];

/// Number pads, their digits twice as wide as the signs beside them.
List<_OskKeySpec> _padDigits(String digits) => [
  for (final digit in digits.split(' ')) _OskKeySpec.text(digit, flex: 20),
];

final _padRows = [
  _OskRowData([
    const _OskKeySpec.text('+'),
    ..._padDigits('1 2 3'),
    const _OskKeySpec.text('%', flex: 15),
  ]),
  _OskRowData([const _OskKeySpec.text('-'), ..._padDigits('4 5 6'), _spaceKey]),
  _OskRowData([
    const _OskKeySpec.text('*'),
    ..._padDigits('7 8 9'),
    _backspaceKey,
  ]),
  _OskRowData([
    const _OskKeySpec.control(_OskControl.letters, flex: 10),
    ..._padDigits(', 0 .'),
    _enterKey,
  ]),
];

final _phoneRows = [
  _OskRowData([
    const _OskKeySpec.text('+'),
    ..._padDigits('1 2 3'),
    const _OskKeySpec.text('-', flex: 15),
  ]),
  _OskRowData([const _OskKeySpec.text('('), ..._padDigits('4 5 6'), _spaceKey]),
  _OskRowData([
    const _OskKeySpec.text(')'),
    ..._padDigits('7 8 9'),
    _backspaceKey,
  ]),
  _OskRowData([
    const _OskKeySpec.control(_OskControl.letters, flex: 10),
    ..._padDigits('* 0 #'),
    _enterKey,
  ]),
];

final _pinRows = [
  _OskRowData(_padDigits('1 2 3')),
  _OskRowData(_padDigits('4 5 6')),
  _OskRowData(_padDigits('7 8 9')),
  const _OskRowData([
    _OskKeySpec.control(
      _OskControl.backspace,
      icon: Symbols.backspace,
      flex: 20,
    ),
    _OskKeySpec.text('0', flex: 20),
    _OskKeySpec.control(
      _OskControl.enter,
      icon: Symbols.keyboardReturn,
      flex: 20,
    ),
  ]),
];

const _escapeKey = _OskKeySpec.control(_OskControl.escape, flex: 10);
const _tabKey = _OskKeySpec.control(_OskControl.tab, flex: 10);
const _ctrlKey = _OskKeySpec.control(_OskControl.ctrl, flex: 10);
const _altKey = _OskKeySpec.control(_OskControl.alt, flex: 10);
const _superKey = _OskKeySpec.control(
  _OskControl.superKey,
  icon: Symbols.apps,
  flex: 10,
);
const _deleteKey = _OskKeySpec.control(_OskControl.deleteKey, flex: 10);
const _homeKey = _OskKeySpec.control(_OskControl.homeKey, flex: 10);
const _endKey = _OskKeySpec.control(_OskControl.endKey, flex: 10);
const _pageUpKey = _OskKeySpec.control(_OskControl.pageUpKey, flex: 10);
const _pageDownKey = _OskKeySpec.control(_OskControl.pageDownKey, flex: 10);
const _leftKey = _OskKeySpec.control(
  _OskControl.arrowLeft,
  icon: Symbols.keyboardArrowLeft,
  flex: 10,
);
const _upKey = _OskKeySpec.control(
  _OskControl.arrowUp,
  icon: Symbols.keyboardArrowUp,
  flex: 10,
);
const _downKey = _OskKeySpec.control(
  _OskControl.arrowDown,
  icon: Symbols.keyboardArrowDown,
  flex: 10,
);
const _rightKey = _OskKeySpec.control(
  _OskControl.arrowRight,
  icon: Symbols.keyboardArrowRight,
  flex: 10,
);

const _shortcutRow = _OskRowData([
  _escapeKey,
  _tabKey,
  _ctrlKey,
  _altKey,
  _leftKey,
  _upKey,
  _downKey,
  _rightKey,
]);

const _deckCompactShortcutRow = _OskRowData([
  _escapeKey,
  _tabKey,
  _ctrlKey,
  _altKey,
  _superKey,
  _leftKey,
  _upKey,
  _downKey,
  _rightKey,
]);

const _deckNumberRow = _OskRowData([
  _OskKeySpec.text('1'),
  _OskKeySpec.text('2'),
  _OskKeySpec.text('3'),
  _OskKeySpec.text('4'),
  _OskKeySpec.text('5'),
  _OskKeySpec.text('6'),
  _OskKeySpec.text('7'),
  _OskKeySpec.text('8'),
  _OskKeySpec.text('9'),
  _OskKeySpec.text('0'),
]);

const _deckFunctionRow = _OskRowData([
  _OskKeySpec.functionKey('F1'),
  _OskKeySpec.functionKey('F2'),
  _OskKeySpec.functionKey('F3'),
  _OskKeySpec.functionKey('F4'),
  _OskKeySpec.functionKey('F5'),
  _OskKeySpec.functionKey('F6'),
  _OskKeySpec.functionKey('F7'),
  _OskKeySpec.functionKey('F8'),
  _OskKeySpec.functionKey('F9'),
  _OskKeySpec.functionKey('F10'),
  _OskKeySpec.functionKey('F11'),
  _OskKeySpec.functionKey('F12'),
]);
