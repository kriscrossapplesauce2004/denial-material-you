import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'ai_client.dart';
import 'desktop_mcp.dart';

/// The Claude Code on this computer, with the sign-in it already has.
class ClaudeCode {
  ClaudeCode({this.program, Map<String, String>? environment, File? tokenFile})
    : _environment = environment ?? Platform.environment,
      _tokenFile = tokenFile ?? _defaultToken(environment);

  /// What to run instead of looking for `claude`.
  final String? program;
  final Map<String, String> _environment;
  final File? _tokenFile;

  /// Where Claude Code finds the desktop, always the same.
  static const port = 47615;

  static File? _defaultToken(Map<String, String>? environment) {
    final env = environment ?? Platform.environment;
    final config = env['XDG_CONFIG_HOME'];
    final home = env['HOME'];
    final root = config != null && config.startsWith('/')
        ? config
        : home != null && home.startsWith('/')
        ? '$home/.config'
        : null;
    return root == null ? null : File('$root/denial/material-you-mcp.token');
  }

  /// Where the program is, or null. A session that did not start from a shell
  /// may lack the user's own folders on its path.
  String? find() {
    if (program != null) return program;
    final home = _environment['HOME'];
    for (final folder in [
      ...?_environment['PATH']?.split(':'),
      if (home != null) ...[
        '$home/.local/bin',
        '$home/.claude/local',
        '$home/.npm-global/bin',
        '$home/.bun/bin',
      ],
    ]) {
      if (!folder.startsWith('/')) continue;
      final file = File('$folder/claude');
      if (file.existsSync()) return file.path;
    }
    return null;
  }

  /// The token other Claude Code sessions use, or null while they may not
  /// reach the desktop.
  Future<String?> token() async {
    try {
      final token = (await _tokenFile?.readAsString())?.trim() ?? '';
      return token.length < 32 ? null : token;
    } on FileSystemException {
      return null;
    }
  }

  /// Lets every Claude Code session of the user reach the desktop.
  Future<void> connect() async {
    final file = _tokenFile;
    if (file == null) throw const AiException('There is no home folder.');
    final token = await this.token() ?? newMcpToken();
    await writePrivate(file, token);
    // Take away an earlier one first: adding does not replace.
    await _run(['mcp', 'remove', '--scope', 'user', DesktopMcp.name]);
    final added = await _run([
      'mcp',
      'add',
      '--scope',
      'user',
      '--transport',
      'http',
      DesktopMcp.name,
      'http://127.0.0.1:$port/mcp',
      '--header',
      'Authorization: Bearer $token',
    ]);
    if (!added) {
      await file.delete();
      throw const AiException('Claude Code did not accept the connection.');
    }
  }

  Future<void> disconnect() async {
    final file = _tokenFile;
    if (file != null && await file.exists()) await file.delete();
    await _run(['mcp', 'remove', '--scope', 'user', DesktopMcp.name]);
  }

  Future<bool> _run(List<String> arguments) async {
    final claude = find();
    if (claude == null) throw const AiException(missing, needsSetup: true);
    try {
      final result = await Process.run(
        claude,
        arguments,
        environment: _environment,
      ).timeout(const Duration(seconds: 20));
      return result.exitCode == 0;
    } on Object {
      return false;
    }
  }

  static const missing = 'Claude Code is not installed on this computer.';
}

/// Writes [text] to [file] so that only the user can read it.
Future<void> writePrivate(File file, String text) async {
  await file.parent.create(recursive: true);
  final temp = File('${file.path}.$pid.tmp');
  try {
    // Closed to others before anything is in it.
    await temp.create();
    final mode = await Process.run('chmod', ['600', temp.path]);
    if (mode.exitCode != 0) {
      throw FileSystemException('Could not protect the file', temp.path);
    }
    await temp.writeAsString('$text\n', flush: true);
    await temp.rename(file.path);
  } finally {
    if (await temp.exists()) await temp.delete();
  }
}

/// Answers a question by running Claude Code once. It does the back and forth
/// itself and gets at the desktop, and nothing else, over [DesktopMcp].
class ClaudeCodeAgent implements AiAgent {
  ClaudeCodeAgent(this.code, {this.model = ''});

  final ClaudeCode code;
  final String model;
  Process? _process;
  var _closed = false;

  @override
  void close() {
    _closed = true;
    _process?.kill();
  }

  /// The conversation so far as one text: each question is a run of its own.
  static String promptOf(List<Json> messages) {
    String textOf(Json message) => [
      for (final block in message['content']! as List<Object?>)
        if (block case {'type': 'text', 'text': final String text}) text,
    ].join('\n');
    final last = textOf(messages.last);
    if (messages.length == 1) return last;
    return 'The conversation so far:\n<conversation>\n'
        '${[for (final m in messages.take(messages.length - 1)) '${m['role'] == 'user' ? 'User' : 'You'}: ${textOf(m)}'].join('\n\n')}\n</conversation>\n\nThe user now says:\n$last';
  }

  @override
  Future<String> answer({
    required String system,
    required List<Json> messages,
    required List<AiToolSpec> tools,
    required McpCall call,
    required void Function() onStart,
    required void Function(String text) onText,
  }) async {
    final claude = code.find();
    if (claude == null) {
      throw const AiException(ClaudeCode.missing, needsSetup: true);
    }
    final folder = await Directory.systemTemp.createTemp('denial-assistant-');
    DesktopMcp? server;
    try {
      server = await DesktopMcp.start(
        tools: tools,
        call: call,
        token: newMcpToken(),
      );
      final config = File('${folder.path}/mcp.json');
      await writePrivate(config, jsonEncode(server.config));
      if (_closed) throw const AiException('Stopped.');
      final process = _process = await Process.start(claude, [
        '-p',
        '--output-format',
        'stream-json',
        '--verbose',
        '--include-partial-messages',
        '--system-prompt',
        system,
        // The desktop's tools and no others, and none of the user's hooks.
        '--tools',
        '',
        '--strict-mcp-config',
        '--mcp-config',
        config.path,
        '--allowedTools',
        'mcp__${DesktopMcp.name}',
        '--setting-sources',
        '',
        '--disable-slash-commands',
        '--no-session-persistence',
        if (model.isNotEmpty) ...['--model', model],
      ], workingDirectory: folder.path);
      if (_closed) process.kill();
      // It may be gone before it read the question; the exit code tells.
      unawaited(process.stdin.done.catchError((Object _) {}));
      process.stdin.write(promptOf(messages));
      unawaited(process.stdin.close().catchError((Object _) {}));
      final errors = process.stderr
          .transform(const Utf8Decoder(allowMalformed: true))
          .join();

      String? result;
      String? problem;
      await for (final line
          in process.stdout
              .transform(const Utf8Decoder(allowMalformed: true))
              .transform(const LineSplitter())) {
        final Object? event;
        try {
          event = jsonDecode(line);
        } on FormatException {
          continue;
        }
        switch (event) {
          case {
            'type': 'stream_event',
            'event': {
              'type': 'content_block_start',
              'content_block': {'type': 'text'},
            },
          }:
            onStart();
          case {
            'type': 'stream_event',
            'event': {
              'type': 'content_block_delta',
              'delta': {'type': 'text_delta', 'text': final String text},
            },
          }:
            onText(text);
          case {'type': 'result', 'is_error': true}:
            problem = event['result'] is String && event['result'] != ''
                ? event['result']! as String
                : 'Claude Code stopped without an answer.';
          case {'type': 'result', 'result': final String text}:
            result = text;
        }
      }
      final code = await process.exitCode;
      if (problem == null && result == null) {
        final said = (await errors).trim().split('\n').last;
        problem = said.isEmpty ? 'Claude Code stopped ($code).' : said;
      }
      if (problem != null) {
        throw AiException(
          problem.contains('/login')
              ? 'Claude Code is not signed in. Run "claude" in a terminal '
                    'and sign in there.'
              : problem,
          needsSetup: problem.contains('/login'),
        );
      }
      return result!;
    } on ProcessException {
      throw const AiException('Claude Code did not start.', needsSetup: true);
    } finally {
      _process?.kill();
      await server?.close();
      try {
        await folder.delete(recursive: true);
      } on FileSystemException {
        // The system clears it.
      }
    }
  }
}
