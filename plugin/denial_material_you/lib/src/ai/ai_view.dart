import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../launcher/launcher_math.dart';
import '../color/theme.dart' show MaterialYouScope;
import '../preferences.dart';
import '../widgets/menu.dart';
import '../widgets/motion.dart';
import '../widgets/symbols.dart';
import 'ai_assistant.dart';
import 'ai_client.dart';
import 'ai_credentials.dart';
import 'claude_code.dart';

/// The conversation with the assistant, under the launcher's search field:
/// questions are typed there. Shows the setup while the assistant is off.
class AiChatView extends ConsumerStatefulWidget {
  const AiChatView({required this.onAsk, required this.field, super.key});

  final ValueChanged<String> onAsk;

  /// Where questions are typed: under the conversation, or over the setup.
  final Widget field;

  @override
  ConsumerState<AiChatView> createState() => _AiChatViewState();
}

class _AiChatViewState extends ConsumerState<AiChatView> {
  bool _setup = false;

  static const _examples = [
    (Symbols.doNotDisturbOn, 'Turn on Do not disturb'),
    (Symbols.notifications, 'What did I miss?'),
    (Symbols.viewQuilt, 'Tile my windows'),
    (Symbols.darkMode, 'Make it dark and dim the screen'),
  ];

  @override
  Widget build(BuildContext context) {
    final enabled = ref.watch(aiEnabledProvider);
    // Turning it on stays on the page: a key or model comes next.
    if (!enabled) _setup = true;
    // A question asked from the setup shows its answer.
    ref.listen(aiAssistantProvider.select((chat) => chat.busy), (_, busy) {
      if (busy && _setup) setState(() => _setup = false);
    });
    if (_setup) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: LauncherSheetMetrics.paddingTop),
          widget.field,
          const SizedBox(height: LauncherSheetMetrics.searchGap),
          Expanded(
            child: AiSetupView(
              onDone: enabled ? () => setState(() => _setup = false) : null,
            ),
          ),
        ],
      );
    }
    final chat = ref.watch(aiAssistantProvider);
    final assistant = ref.read(aiAssistantProvider.notifier);
    final sys = MaterialYouScope.of(context).sys;
    final entries = chat.entries;
    final waiting =
        chat.busy &&
        (entries.last is AiQuestion ||
            entries.last is AiStep && chat.question == null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 6),
          child: Row(
            children: [
              if (chat.busy)
                _Pill(
                  icon: Symbols.stopFilled,
                  label: 'Stop',
                  onTap: assistant.stop,
                )
              else if (entries.isNotEmpty)
                _Pill(
                  icon: Symbols.add,
                  label: 'New chat',
                  onTap: assistant.clear,
                ),
              const Spacer(),
              _Pill(
                icon: Symbols.tune,
                label: 'Set up',
                onTap: () => setState(() => _setup = true),
              ),
            ],
          ),
        ),
        Expanded(
          child: entries.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Symbols.autoAwesomeFilled,
                          size: 36,
                          color: sys.controlOn,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'What can I do for you?',
                          style: _style(sys.onLauncher, 22, 520),
                        ),
                        const SizedBox(height: 20),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final (icon, text) in _examples)
                              _Pill(
                                icon: icon,
                                label: text,
                                onTap: () => widget.onAsk(text),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )
              // From the bottom, so what is new stays in view.
              : ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: entries.length + (waiting ? 1 : 0),
                  itemBuilder: (context, i) {
                    if (waiting && i == 0) return const _Thinking();
                    final entry =
                        entries[entries.length - 1 - i + (waiting ? 1 : 0)];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: switch (entry) {
                        AiQuestion() => _QuestionBubble(entry),
                        AiAnswer(:final text) => _AnswerText(text),
                        AiStep() => _StepRow(entry),
                        AiProblem() => _ProblemRow(
                          entry,
                          onSetup: () => setState(() => _setup = true),
                        ),
                      },
                    );
                  },
                ),
        ),
        if (chat.question case final question?)
          _Approval(
            question: question,
            onAllow: () => assistant.allow(true),
            onDecline: () => assistant.allow(false),
          ),
        const SizedBox(height: 8),
        widget.field,
        const SizedBox(height: LauncherSheetMetrics.padding),
      ],
    );
  }
}

TextStyle _style(Color color, double size, double weight) => TextStyle(
  color: color,
  fontSize: size,
  height: 1.4,
  fontVariations: [FontVariation('wght', weight)],
);

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.onTap,
    this.icon,
    this.filled = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final ink = filled ? sys.onControlOn : sys.onLauncher;
    return Squash(
      scaleX: 0.03,
      scaleY: 0.05,
      child: Material(
        color: filled ? sys.controlOn : sys.launcherField,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: ink.withValues(alpha: 0.08),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon case final icon?) ...[
                  Icon(icon, size: 18, color: ink),
                  const SizedBox(width: 8),
                ],
                Text(label, style: _style(ink, 14, 520)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuestionBubble extends StatelessWidget {
  const _QuestionBubble(this.question);

  final AiQuestion question;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        decoration: BoxDecoration(
          color: sys.launcherField,
          borderRadius: const BorderRadius.all(Radius.circular(24))
              .copyWith(bottomRight: const Radius.circular(6)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(question.text, style: _style(sys.onLauncher, 15.5, 480)),
            if (question.about case final about?)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Symbols.attachFile,
                    size: 14,
                    color: sys.onLauncher.withValues(alpha: 0.78),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      about,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _style(
                        sys.onLauncher.withValues(alpha: 0.78),
                        13,
                        460,
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _AnswerText extends StatelessWidget {
  const _AnswerText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(
            Symbols.autoAwesomeFilled,
            size: 20,
            color: sys.controlOn,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: SelectableText.rich(
            aiTextSpan(text.trim()),
            contextMenuBuilder: shellTextMenu,
            style: _style(sys.onLauncher, 16, 440),
          ),
        ),
        IconButton(
          tooltip: 'Copy',
          visualDensity: VisualDensity.compact,
          icon: Icon(
            Symbols.contentCopy,
            size: 16,
            color: sys.onLauncher.withValues(alpha: 0.7),
          ),
          onPressed: () =>
              unawaited(Clipboard.setData(ClipboardData(text: text.trim()))),
        ),
      ],
    );
  }
}

/// [text] with the **bold** and `code` that models write anyway.
TextSpan aiTextSpan(String text) {
  final spans = <TextSpan>[];
  var from = 0;
  for (final match in RegExp(
    r'\*\*(\S(?:.*?\S)?)\*\*|`([^`\n]+)`',
  ).allMatches(text)) {
    if (match.start > from) {
      spans.add(TextSpan(text: text.substring(from, match.start)));
    }
    spans.add(
      match[1] != null
          ? TextSpan(
              text: match[1],
              style: const TextStyle(
                fontVariations: [FontVariation('wght', 680)],
              ),
            )
          : TextSpan(
              text: match[2],
              style: const TextStyle(fontFamily: 'monospace'),
            ),
    );
    from = match.end;
  }
  spans.add(TextSpan(text: text.substring(from)));
  return TextSpan(children: spans);
}

class _StepRow extends StatelessWidget {
  const _StepRow(this.step);

  final AiStep step;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final ink = sys.onLauncher.withValues(alpha: 0.78);
    return Row(
      children: [
        SizedBox.square(
          dimension: 20,
          child: Center(
            child: Icon(
              switch (step.state) {
                AiStepState.asking => Symbols.help,
                AiStepState.running => Symbols.moreHoriz,
                AiStepState.done => Symbols.check,
                AiStepState.failed => Symbols.error,
                AiStepState.declined => Symbols.block,
              },
              size: 18,
              color: step.state == AiStepState.failed
                  ? Theme.of(context).colorScheme.error
                  : ink,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            step.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _style(ink, 14, 460).copyWith(
              decoration: step.state == AiStepState.declined
                  ? TextDecoration.lineThrough
                  : null,
            ),
          ),
        ),
      ],
    );
  }
}

class _ProblemRow extends StatelessWidget {
  const _ProblemRow(this.problem, {required this.onSetup});

  final AiProblem problem;
  final VoidCallback onSetup;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Row(
      children: [
        Icon(
          Symbols.info,
          size: 20,
          color: sys.onLauncher.withValues(alpha: 0.78),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(problem.text, style: _style(sys.onLauncher, 14.5, 460)),
        ),
        if (problem.needsSetup) ...[
          const SizedBox(width: 12),
          _Pill(label: 'Set up', onTap: onSetup),
        ],
      ],
    );
  }
}

class _Thinking extends StatefulWidget {
  const _Thinking();

  @override
  State<_Thinking> createState() => _ThinkingState();
}

class _ThinkingState extends State<_Thinking>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _pulse.value = 1;
    } else if (!_pulse.isAnimating) {
      unawaited(_pulse.repeat(reverse: true));
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Thinking',
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FadeTransition(
          opacity: Tween(begin: 0.3, end: 1.0).animate(_pulse),
          child: Icon(
            Symbols.autoAwesomeFilled,
            size: 20,
            color: MaterialYouScope.of(context).sys.controlOn,
          ),
        ),
      ),
    ),
  );
}

class _Approval extends StatelessWidget {
  const _Approval({
    required this.question,
    required this.onAllow,
    required this.onDecline,
  });

  final String question;
  final VoidCallback onAllow;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.fromLTRB(20, 14, 14, 14),
      decoration: BoxDecoration(
        color: sys.launcherField,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              question,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: _style(sys.onLauncher, 15.5, 540),
            ),
          ),
          const SizedBox(width: 12),
          _Pill(label: 'Don’t', onTap: onDecline),
          const SizedBox(width: 6),
          _Pill(label: 'Allow', filled: true, onTap: onAllow),
        ],
      ),
    );
  }
}

/// How the assistant gets its way in to Claude, asked again when shown.
final _signInProvider = FutureProvider.autoDispose<String?>(
  (ref) => ref.watch(aiCredentialsProvider).describe(),
);

/// Who answers, and with what key or model.
class AiSetupView extends ConsumerStatefulWidget {
  const AiSetupView({this.onDone, super.key});

  /// Goes back to the conversation; null while the assistant is off.
  final VoidCallback? onDone;

  @override
  ConsumerState<AiSetupView> createState() => _AiSetupViewState();
}

class _AiSetupViewState extends ConsumerState<AiSetupView> {
  final _key = TextEditingController();
  final _model = TextEditingController();
  final _url = TextEditingController();
  String? _error;
  var _connecting = false;

  @override
  void initState() {
    super.initState();
    final at = ref.read(materialYouPreferencesProvider);
    _model.text = at.assistantModel;
    _url.text = at.assistantUrl;
  }

  @override
  void dispose() {
    _key.dispose();
    _model.dispose();
    _url.dispose();
    super.dispose();
  }

  void _update(
    MaterialYouPreferences Function(MaterialYouPreferences) change,
  ) => ref
      .read(materialYouPreferencesProvider.notifier)
      .update(change(ref.read(materialYouPreferencesProvider)));

  void _choose(String who) {
    // The name of a model means nothing to the other one.
    _model.clear();
    _update((p) => p.copyWith(assistant: who, assistantModel: ''));
  }

  Future<void> _saveKey(String key) async {
    try {
      await ref.read(aiCredentialsProvider).save(key);
      _key.clear();
      _error = null;
    } on Object {
      _error = 'The key could not be saved.';
    }
    if (!mounted) return;
    setState(() {});
    ref.invalidate(_signInProvider);
  }

  Future<void> _connect(bool on) async {
    if (_connecting) return;
    setState(() {
      _connecting = true;
      _error = null;
    });
    final code = ref.read(claudeCodeProvider);
    try {
      await (on ? code.connect() : code.disconnect());
    } on AiException catch (error) {
      _error = error.message;
    } on Object {
      _error = 'The connection could not be changed.';
    }
    if (!mounted) return;
    setState(() => _connecting = false);
    ref.invalidate(mcpTokenProvider);
  }

  Future<void> _done() async {
    if (_key.text.trim().isNotEmpty) await _saveKey(_key.text);
    if (!mounted || _error != null) return;
    final model = _model.text.trim();
    final url = _url.text.trim();
    final now = ref.read(materialYouPreferencesProvider);
    if (now.assistantModel != model || now.assistantUrl != url) {
      _update((p) => p.copyWith(assistantModel: model, assistantUrl: url));
    }
    widget.onDone?.call();
  }

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final faint = sys.onLauncher.withValues(alpha: 0.78);
    final who = ref.watch(
      materialYouPreferencesProvider.select((p) => p.assistant),
    );
    final connected = ref.watch(mcpTokenProvider).value;
    final signIn = who == 'claude' ? ref.watch(_signInProvider) : null;

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        Text('Assistant', style: _style(sys.onLauncher, 22, 520)),
        const SizedBox(height: 4),
        Text(
          'Ask questions and have things done on this computer. Nothing is '
          'sent until you ask; then it may look at window titles and file '
          'names. It asks first before it reads notifications, the clipboard '
          'or a file, closes a window or ends the session.',
          style: _style(faint, 14, 440),
        ),
        const SizedBox(height: 16),
        for (final (id, icon, title, subtitle) in const [
          ('off', Symbols.block, 'Off', 'No assistant in the launcher'),
          (
            'claude-code',
            Symbols.autoAwesomeFilled,
            'Claude Code',
            'Your own sign-in, with this desktop connected over MCP',
          ),
          (
            'claude',
            Symbols.lock,
            'Claude API key',
            'Billed by use to your Anthropic account',
          ),
          (
            'local',
            Symbols.memory,
            'On this computer',
            'Ollama, llama.cpp or LM Studio',
          ),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: _Choice(
              icon: icon,
              title: title,
              subtitle: subtitle,
              selected: who == id,
              onTap: () => _choose(id),
            ),
          ),
        if (who == 'claude-code') ...[
          const SizedBox(height: 12),
          Text(
            ref.watch(claudeCodeProvider).find() == null
                ? '${ClaudeCode.missing} Install it and sign in, then come '
                      'back.'
                : connected == null
                ? 'The launcher asks Claude Code. Connect it to also use this '
                      'desktop from Claude Code in a terminal.'
                : 'Connected. Claude Code in a terminal can use this desktop '
                      'too, and still asks here before anything private.',
            style: _style(faint, 14, 460),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: _Pill(
              icon: connected == null ? Symbols.add : Symbols.block,
              label: _connecting
                  ? 'One moment…'
                  : connected == null
                  ? 'Connect Claude Code'
                  : 'Disconnect',
              onTap: () => _connect(connected == null),
            ),
          ),
        ],
        if (who == 'claude') ...[
          const SizedBox(height: 12),
          Text(switch (signIn) {
            AsyncData(value: final way?) => way,
            AsyncData() =>
              'Not signed in. Run "ant auth login" in a terminal, or save '
                  'an API key here.',
            _ => 'Looking for a sign-in…',
          }, style: _style(faint, 14, 460)),
          const SizedBox(height: 8),
          _Field(
            controller: _key,
            hint: 'API key',
            secret: true,
            onSubmitted: _saveKey,
          ),
        ],
        if (who == 'local') ...[
          const SizedBox(height: 12),
          _Field(
            controller: _url,
            hint: LocalClient.defaultBase,
            onSubmitted: (_) => _done(),
          ),
        ],
        if (who != 'off') ...[
          const SizedBox(height: 6),
          _Field(
            controller: _model,
            hint: switch (who) {
              'claude-code' => 'Model: the one Claude Code uses',
              'claude' => 'Model: ${ClaudeClient.defaultModel}',
              _ => 'Model: the first one there is',
            },
            onSubmitted: (_) => _done(),
          ),
          if (_error case final error?)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                error,
                style: _style(Theme.of(context).colorScheme.error, 14, 480),
              ),
            ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (signIn?.value == AiCredentialWords.saved) ...[
                _Pill(label: 'Forget key', onTap: () => _saveKey('')),
                const SizedBox(width: 6),
              ],
              _Pill(label: 'Done', filled: true, onTap: _done),
            ],
          ),
        ],
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final ink = selected ? sys.onControlOn : sys.onLauncher;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: Material(
        color: selected ? sys.controlOn : sys.launcherField,
        borderRadius: BorderRadius.circular(selected ? 28 : 16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: ink.withValues(alpha: 0.08),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            child: Row(
              children: [
                Icon(icon, size: 22, color: ink),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: _style(ink, 15.5, 540)),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _style(ink.withValues(alpha: 0.82), 13, 440),
                      ),
                    ],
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

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.hint,
    required this.onSubmitted,
    this.secret = false,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onSubmitted;
  final bool secret;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: sys.launcherField,
        borderRadius: BorderRadius.circular(16),
      ),
      child: TextField(
        controller: controller,
        obscureText: secret,
        autocorrect: !secret,
        enableSuggestions: !secret,
        contextMenuBuilder: shellTextMenu,
        cursorColor: sys.onLauncher,
        style: _style(sys.onLauncher, 15, 460),
        decoration: InputDecoration.collapsed(
          hintText: hint,
          hintStyle: _style(sys.onLauncher.withValues(alpha: 0.6), 15, 440),
        ),
        onSubmitted: onSubmitted,
      ),
    );
  }
}
