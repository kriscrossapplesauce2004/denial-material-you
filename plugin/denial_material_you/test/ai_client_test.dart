import 'dart:convert';
import 'dart:io';

import 'package:denial_material_you/src/ai/ai_client.dart';
import 'package:denial_material_you/src/ai/ai_credentials.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers each request with the next of [answers].
Future<(Uri, List<(HttpHeaders, Json)>)> _serve(
  List<(int, String)> answers,
) async {
  final asked = <(HttpHeaders, Json)>[];
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  addTearDown(() => server.close(force: true));
  server.listen((request) async {
    final body = jsonDecode(await utf8.decodeStream(request)) as Json;
    asked.add((request.headers, body));
    final (status, text) = answers[asked.length - 1];
    request.response.statusCode = status;
    request.response.headers.set('retry-after', '0');
    request.response.write(text);
    await request.response.close();
  });
  return (Uri.parse('http://127.0.0.1:${server.port}/v1'), asked);
}

String _sse(List<Json> events) =>
    [for (final e in events) 'event: ${e['type']}\ndata: ${jsonEncode(e)}\n\n']
        .join();

const _tool = AiToolSpec(
  name: 'close_window',
  description: 'Closes a window',
  properties: {
    'id': {'type': 'integer'},
  },
  required: ['id'],
);

const _question = <Json>[
  {
    'role': 'user',
    'content': [
      {'type': 'text', 'text': 'Close it'},
    ],
  },
];

void main() {
  // The widget test binding answers every request with a 400.
  setUp(() => HttpOverrides.global = null);

  ClaudeClient claude(Uri uri) => ClaudeClient(
    auth: () async => (header: 'x-api-key', value: 'key'),
    endpoint: uri,
  );
  Future<AiTurn> turn(AiClient client, [List<String>? said]) => client.turn(
    system: 'Be brief',
    messages: _question,
    tools: const [_tool],
    onText: (said ?? []).add,
  );

  test('streams text, thinking and a tool call from Claude', () async {
    final (uri, asked) = await _serve([
      (
        200,
        _sse([
          {'type': 'message_start', 'message': <String, Object?>{}},
          {
            'type': 'content_block_start',
            'index': 0,
            'content_block': {
              'type': 'thinking',
              'thinking': '',
              'signature': '',
            },
          },
          {
            'type': 'content_block_delta',
            'index': 0,
            'delta': {'type': 'signature_delta', 'signature': 'abc'},
          },
          {'type': 'content_block_stop', 'index': 0},
          {
            'type': 'content_block_start',
            'index': 1,
            'content_block': {'type': 'text', 'text': ''},
          },
          {
            'type': 'content_block_delta',
            'index': 1,
            'delta': {'type': 'text_delta', 'text': 'On '},
          },
          {'type': 'ping'},
          {
            'type': 'content_block_delta',
            'index': 1,
            'delta': {'type': 'text_delta', 'text': 'it.'},
          },
          {'type': 'content_block_stop', 'index': 1},
          {
            'type': 'content_block_start',
            'index': 2,
            'content_block': {
              'type': 'tool_use',
              'id': 't1',
              'name': 'close_window',
              'input': <String, Object?>{},
            },
          },
          {
            'type': 'content_block_delta',
            'index': 2,
            'delta': {'type': 'input_json_delta', 'partial_json': '{"id"'},
          },
          {
            'type': 'content_block_delta',
            'index': 2,
            'delta': {'type': 'input_json_delta', 'partial_json': ': 7}'},
          },
          {'type': 'content_block_stop', 'index': 2},
          {
            'type': 'message_delta',
            'delta': {'stop_reason': 'tool_use'},
          },
          {'type': 'message_stop'},
        ]),
      ),
    ]);
    final said = <String>[];
    final answer = await turn(claude(uri), said);

    expect(said, ['On ', 'it.']);
    expect(answer.stopReason, 'tool_use');
    expect(answer.content, [
      {'type': 'thinking', 'thinking': '', 'signature': 'abc'},
      {'type': 'text', 'text': 'On it.'},
      {
        'type': 'tool_use',
        'id': 't1',
        'name': 'close_window',
        'input': {'id': 7},
      },
    ]);
    final (headers, body) = asked.single;
    expect(headers.value('x-api-key'), 'key');
    expect(headers.value('anthropic-version'), isNotNull);
    expect(body['stream'], true);
    expect(body['messages'], _question);
  });

  test('keeps only text of a model another one took over from', () async {
    Json block(int i, Json block) => {
      'type': 'content_block_start',
      'index': i,
      'content_block': block,
    };
    final (uri, _) = await _serve([
      (
        200,
        _sse([
          block(0, {'type': 'thinking', 'thinking': '', 'signature': 'old'}),
          block(1, {'type': 'text', 'text': 'Half'}),
          block(2, {'type': 'fallback'}),
          block(3, {'type': 'thinking', 'thinking': '', 'signature': 'new'}),
          block(4, {'type': 'text', 'text': 'Whole'}),
          {
            'type': 'message_delta',
            'delta': {'stop_reason': 'end_turn'},
          },
          {'type': 'message_stop'},
        ]),
      ),
    ]);
    final answer = await turn(claude(uri));
    expect(
      [for (final b in answer.content) b['signature'] ?? b['type']],
      ['text', 'fallback', 'new', 'text'],
    );
  });

  test('tries once more when busy, and says what is wrong', () async {
    final (uri, asked) = await _serve([
      (529, ''),
      (401, '{"error": {"message": "invalid x-api-key"}}'),
    ]);
    await expectLater(
      turn(claude(uri)),
      throwsA(
        isA<AiException>().having((e) => e.needsSetup, 'needsSetup', true),
      ),
    );
    expect(asked, hasLength(2));
  });

  test('an answer that is cut off is an error', () async {
    final (uri, _) = await _serve([
      (
        200,
        _sse([
          {'type': 'message_start', 'message': <String, Object?>{}},
        ]),
      ),
    ]);
    await expectLater(turn(claude(uri)), throwsA(isA<AiException>()));
  });

  test('a broken tool input is reported, not run', () async {
    expect(_tool.problemWith({'INVALID_JSON': '{"id'}), isNotNull);
    expect(_tool.problemWith({'id': 'seven'}), isNotNull);
    expect(_tool.problemWith({'id': 7, 'force': true}), isNotNull);
    expect(_tool.problemWith({'id': 7}), isNull);
  });

  test('a local server gets and gives the same conversation', () async {
    final (uri, asked) = await _serve([
      (
        200,
        '${[
          for (final e in [
            {
              'choices': [
                {
                  'delta': {'content': 'Sure'},
                },
              ],
            },
            {
              'choices': [
                {
                  'delta': {
                    'tool_calls': [
                      {
                        'index': 0,
                        'id': 'c1',
                        'function': {'name': 'close_window', 'arguments': '{"id":'},
                      },
                    ],
                  },
                },
              ],
            },
            {
              'choices': [
                {
                  'delta': {
                    'tool_calls': [
                      {
                        'index': 0,
                        'function': {'arguments': '3}'},
                      },
                    ],
                  },
                  'finish_reason': 'stop',
                },
              ],
            },
          ]) 'data: ${jsonEncode(e)}\n\n',
        ].join()}data: [DONE]\n\n',
      ),
    ]);
    final answer = await turn(LocalClient(base: uri, model: 'm'));
    expect(answer.stopReason, 'tool_use');
    expect(answer.toolCalls.single['input'], {'id': 3});
    expect(asked.single.$2['model'], 'm');

    expect(
      openAiMessages([
        {'role': 'assistant', 'content': answer.content},
        {
          'role': 'user',
          'content': [
            {'type': 'tool_result', 'tool_use_id': 'c1', 'content': 'Done.'},
          ],
        },
      ]),
      [
        {
          'role': 'assistant',
          'content': 'Sure',
          'tool_calls': [
            {
              'id': 'c1',
              'type': 'function',
              'function': {'name': 'close_window', 'arguments': '{"id":3}'},
            },
          ],
        },
        {'role': 'tool', 'tool_call_id': 'c1', 'content': 'Done.'},
      ],
    );
  });

  test('a saved key is readable by its owner only and comes first', () async {
    final dir = Directory.systemTemp.createTempSync('dmy-key');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/denial/key');
    final credentials = AiCredentials(
      file: file,
      environment: {'ANTHROPIC_API_KEY': 'from-env'},
    );
    expect((await credentials.find())?.value, 'from-env');
    await credentials.save(' typed \n');
    expect((await credentials.find())?.value, 'typed');
    expect(file.statSync().modeString(), 'rw-------');
    expect(file.parent.listSync(), hasLength(1));
    await credentials.save('');
    expect(file.existsSync(), isFalse);
  });
}
