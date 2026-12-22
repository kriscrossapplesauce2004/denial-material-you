import 'dart:convert';
import 'dart:io';

import 'package:denial_material_you/src/ai/ai_assistant.dart';
import 'package:denial_material_you/src/ai/ai_client.dart';
import 'package:denial_material_you/src/ai/ai_desktop.dart';
import 'package:denial_material_you/src/ai/claude_code.dart';
import 'package:denial_material_you/src/ai/desktop_mcp.dart';
import 'package:denial_material_you/src/preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Preferences extends MaterialYouPreferencesController {
  @override
  MaterialYouPreferences build() =>
      const MaterialYouPreferences(assistant: 'claude-code');
}

void main() {
  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync('claude-code-'));
  tearDown(() => temp.deleteSync(recursive: true));

  const token = 'a-token';
  Future<(int, Object?)> post(
    DesktopMcp server,
    Object body, {
    String bearer = token,
    String? origin,
  }) async {
    final http = HttpClient();
    try {
      final request = await http.postUrl(Uri.parse(server.url));
      request.headers
        ..contentType = ContentType.json
        ..set('authorization', 'Bearer $bearer');
      if (origin != null) request.headers.set('origin', origin);
      request.write(jsonEncode(body));
      final response = await request.close();
      final text = await utf8.decodeStream(response);
      return (response.statusCode, text.isEmpty ? null : jsonDecode(text));
    } finally {
      http.close(force: true);
    }
  }

  Json rpc(String method, [Json? params]) => {
    'jsonrpc': '2.0',
    'id': 1,
    'method': method,
    'params': ?params,
  };

  group('the server', () {
    late DesktopMcp server;
    final calls = <String>[];
    setUp(() async {
      calls.clear();
      server = await DesktopMcp.start(
        token: token,
        tools: const [
          AiToolSpec(
            name: 'mute',
            description: 'Mutes',
            properties: {
              'on': {'type': 'boolean'},
            },
          ),
        ],
        call: (name, input) async {
          calls.add('$name $input');
          return ('Done.', input['on'] == false);
        },
      );
    });
    tearDown(() => server.close());

    test('says hello, lists its tools and runs them', () async {
      final (_, hello) = await post(
        server,
        rpc('initialize', {'protocolVersion': '2025-06-18'}),
      );
      expect(
        (hello! as Json)['result'],
        containsPair('protocolVersion', '2025-06-18'),
      );
      final (_, list) = await post(server, rpc('tools/list'));
      expect(jsonEncode(list), contains('"inputSchema":{"type":"object"'));
      final (_, done) = await post(
        server,
        rpc('tools/call', {
          'name': 'mute',
          'arguments': {'on': false},
        }),
      );
      expect((done! as Json)['result'], {
        'content': [
          {'type': 'text', 'text': 'Done.'},
        ],
        'isError': true,
      });
      expect(calls, ['mute {on: false}']);
    });

    test('is closed to web pages and to who has no token', () async {
      final call = rpc('tools/call', {'name': 'mute'});
      expect((await post(server, call, bearer: 'other')).$1, 401);
      expect((await post(server, call, origin: 'https://evil.test')).$1, 403);
      expect((await post(server, 'text')).$1, 400);
      expect(calls, isEmpty);
    });
  });

  /// A stand-in for the `claude` program.
  ClaudeCode code(String script) {
    final file = File('${temp.path}/claude')
      ..writeAsStringSync('#!/bin/sh\n$script\n');
    Process.runSync('chmod', ['+x', file.path]);
    return ClaudeCode(
      program: file.path,
      tokenFile: File('${temp.path}/token'),
    );
  }

  ProviderContainer start(ClaudeCode code, List<String> ran) {
    final container = ProviderContainer(
      overrides: [
        materialYouPreferencesProvider.overrideWith(_Preferences.new),
        claudeCodeProvider.overrideWithValue(code),
        aiToolsProvider.overrideWithValue([
          for (final private in [false, true])
            AiTool(
              spec: AiToolSpec(
                name: private ? 'read' : 'mute',
                description: '',
              ),
              private: private,
              step: (_) => private ? 'Reading' : 'Muting',
              run: (_) async {
                ran.add(private ? 'read' : 'mute');
                return 'ok';
              },
            ),
        ]),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  String line(Json event) => "echo '${jsonEncode(event)}'";
  Json stream(Json event) => {'type': 'stream_event', 'event': event};

  test(
    'an answer comes in piece by piece, with what was said before',
    () async {
      final container = start(
        code(
          [
            'cat > ${temp.path}/asked',
            r'echo "$@" > '
                '${temp.path}/how',
            line(
              stream({
                'type': 'content_block_start',
                'content_block': {'type': 'text', 'text': ''},
              }),
            ),
            for (final text in ['Hel', 'lo.'])
              line(
                stream({
                  'type': 'content_block_delta',
                  'delta': {'type': 'text_delta', 'text': text},
                }),
              ),
            line({'type': 'result', 'is_error': false, 'result': 'Hello.'}),
          ].join('\n'),
        ),
        [],
      );
      final assistant = container.read(aiAssistantProvider.notifier);
      await assistant.ask('Hi');
      final entries = container.read(aiAssistantProvider).entries;
      expect(entries, hasLength(2));
      expect((entries.last as AiAnswer).text, 'Hello.');
      expect(File('${temp.path}/asked').readAsStringSync(), 'Hi');
      expect(
        File('${temp.path}/how').readAsStringSync(),
        allOf(contains('--strict-mcp-config'), contains('mcp__denial-desktop')),
      );
      await assistant.ask('And now?');
      expect(
        File('${temp.path}/asked').readAsStringSync(),
        stringContainsInOrder(['User: Hi', 'You: Hello.', 'And now?']),
      );
    },
  );

  test('a missing sign-in is said plainly', () async {
    final container = start(
      code(
        line({
          'type': 'result',
          'is_error': true,
          'result': 'Not logged in · Please run /login',
        }),
      ),
      [],
    );
    await container.read(aiAssistantProvider.notifier).ask('Hi');
    final problem =
        container.read(aiAssistantProvider).entries.last as AiProblem;
    expect(problem.text, contains('not signed in'));
    expect(problem.needsSetup, isTrue);
  });

  test('another session acts at once, but reads only after a yes', () async {
    final ran = <String>[];
    final container = start(code('exit 1'), ran);
    final assistant = container.read(aiAssistantProvider.notifier);
    var shown = 0;
    expect(await assistant.serve('mute', {}, onAsk: () => shown++), (
      'ok',
      false,
    ));
    expect(shown, 0);

    for (final yes in [false, true]) {
      final result = assistant.serve('read', {}, onAsk: () => shown++);
      while (container.read(aiAssistantProvider).question == null) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(ran.contains('read'), isFalse);
      assistant.allow(yes);
      expect((await result).$2, !yes);
    }
    expect(shown, 2);
    expect(ran, ['mute', 'read']);
    expect(container.read(aiAssistantProvider).busy, isFalse);
  });

  test('connecting keeps the token private, disconnecting drops it', () async {
    final claude = code('echo "\$@" >> ${temp.path}/ran');
    await claude.connect();
    final token = await claude.token();
    expect(token, hasLength(64));
    final file = File('${temp.path}/token');
    expect(file.statSync().mode & 0x3f, 0);
    expect(
      File('${temp.path}/ran').readAsStringSync(),
      contains('mcp add --scope user --transport http denial-desktop'),
    );
    await claude.disconnect();
    expect(await claude.token(), isNull);
  });
}
