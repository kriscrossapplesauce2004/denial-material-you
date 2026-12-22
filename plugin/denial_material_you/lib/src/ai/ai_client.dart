/// Talks to the model behind the assistant: Claude over its Messages API, or
/// a program on this computer that speaks the OpenAI chat protocol, such as
/// Ollama, llama.cpp or LM Studio.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

typedef Json = Map<String, Object?>;

/// Something the model may ask for. [schema] is a JSON schema of an object
/// with flat properties.
class AiToolSpec {
  const AiToolSpec({
    required this.name,
    required this.description,
    this.properties = const {},
    this.required = const [],
  });

  final String name;
  final String description;
  final Map<String, Json> properties;
  final List<String> required;

  Json get schema => {
    'type': 'object',
    'properties': properties,
    'required': required,
  };

  /// What is wrong with [input], or null. The server does not check it for
  /// a streamed call.
  String? problemWith(Json input) {
    for (final name in required) {
      if (input[name] == null) return 'Missing "$name".';
    }
    for (final MapEntry(:key, :value) in input.entries) {
      final property = properties[key];
      if (property == null) return 'Unknown "$key".';
      final fits = switch (property['type']) {
        'string' => value is String,
        'integer' => value is int,
        'number' => value is num,
        'boolean' => value is bool,
        _ => false,
      };
      if (!fits) return '"$key" must be a ${property['type']}.';
      if (property['enum'] case final List<Object?> choices
          when !choices.contains(value)) {
        return '"$key" must be one of ${choices.join(', ')}.';
      }
    }
    return null;
  }
}

/// One answer of the model: its content blocks as the Messages API writes
/// them, and why it stopped.
class AiTurn {
  const AiTurn({required this.content, required this.stopReason});

  final List<Json> content;
  final String stopReason;

  Iterable<Json> get toolCalls => content.where((b) => b['type'] == 'tool_use');
}

/// An error in words for the user.
class AiException implements Exception {
  const AiException(this.message, {this.needsSetup = false});

  final String message;

  /// Whether the assistant's settings are the place to fix it.
  final bool needsSetup;

  @override
  String toString() => message;
}

/// Who answers the assistant's questions.
abstract interface class AiBackend {
  /// Drops what is running; it fails.
  void close();
}

/// One that goes back and forth with the tools by itself.
abstract interface class AiAgent implements AiBackend {
  /// Completes with the last thing it said. [onStart] comes before each text
  /// it writes, and [onText] gives that piece by piece.
  Future<String> answer({
    required String system,
    required List<Json> messages,
    required List<AiToolSpec> tools,
    required Future<(String, bool)> Function(String name, Json input) call,
    required void Function() onStart,
    required void Function(String text) onText,
  });
}

abstract interface class AiClient implements AiBackend {
  /// Sends the conversation and completes with the whole answer. [onText]
  /// gets its text piece by piece.
  Future<AiTurn> turn({
    required String system,
    required List<Json> messages,
    required List<AiToolSpec> tools,
    required void Function(String text) onText,
  });

  /// Drops the connection; a running [turn] fails.
  @override
  void close();
}

/// How a request to Claude proves who is asking.
typedef ClaudeAuth = ({String header, String value});

class ClaudeClient implements AiClient {
  ClaudeClient({
    required this.auth,
    this.model = '',
    Uri? endpoint,
    HttpClient? http,
  }) : endpoint =
           endpoint ?? Uri.parse('https://api.anthropic.com/v1/messages'),
       _http = http ?? _newClient();

  static const defaultModel = 'claude-opus-5-6';

  final Future<ClaudeAuth?> Function() auth;
  final String model;
  final Uri endpoint;
  final HttpClient _http;

  @override
  void close() => _http.close(force: true);

  @override
  Future<AiTurn> turn({
    required String system,
    required List<Json> messages,
    required List<AiToolSpec> tools,
    required void Function(String text) onText,
  }) async {
    final auth = await this.auth();
    if (auth == null) {
      throw const AiException(
        'There is no Claude sign-in or API key on this computer.',
        needsSetup: true,
      );
    }
    final response = await _post(
      _http,
      endpoint,
      headers: {
        auth.header: auth.value,
        'anthropic-version': '2026-10-21',
        'anthropic-beta': 'server-side-fallback-2026-07-01',
      },
      body: {
        'model': model.isEmpty ? defaultModel : model,
        'max_tokens': 16000,
        'stream': true,
        'output_config': {'effort': 'low'},
        // A declined request goes to the model Anthropic suggests for it.
        'fallbacks': 'default',
        'cache_control': {'type': 'ephemeral'},
        'system': system,
        'messages': messages,
        if (tools.isNotEmpty)
          'tools': [
            for (final tool in tools)
              {
                'name': tool.name,
                'description': tool.description,
                'input_schema': tool.schema,
                'eager_input_streaming': true,
              },
          ],
      },
    );

    final blocks = <int, Json>{};
    final inputs = <int, StringBuffer>{};
    var stopReason = '';
    var finished = false;
    await for (final event in _events(response)) {
      switch (event['type']) {
        case 'content_block_start':
          final index = event['index']! as int;
          blocks[index] = {...event['content_block']! as Json};
          if (blocks[index]!['type'] == 'tool_use') {
            inputs[index] = StringBuffer();
          }
        case 'content_block_delta':
          final index = event['index']! as int;
          final block = blocks[index]!;
          final delta = event['delta']! as Json;
          void add(String key) =>
              block[key] = '${block[key] ?? ''}${delta[key] ?? ''}';
          switch (delta['type']) {
            case 'text_delta':
              add('text');
              onText(delta['text']! as String);
            case 'thinking_delta':
              add('thinking');
            case 'signature_delta':
              add('signature');
            case 'input_json_delta':
              inputs[index]?.write(delta['partial_json']);
          }
        case 'content_block_stop':
          final index = event['index']! as int;
          if (inputs[index] case final input?) {
            blocks[index]!['input'] = _object(input.toString());
          }
        case 'message_delta':
          final delta = event['delta'];
          if (delta is Json && delta['stop_reason'] is String) {
            stopReason = delta['stop_reason']! as String;
          }
        case 'message_stop':
          finished = true;
        case 'error':
          final error = event['error'];
          throw AiException(
            error is Json && error['message'] is String
                ? 'Claude: ${error['message']}'
                : 'Claude stopped with an error.',
          );
      }
    }
    if (!finished) {
      throw const AiException('The connection to Claude was cut off.');
    }
    final order = blocks.keys.toList()..sort();
    return AiTurn(
      content: _replayable([for (final i in order) blocks[i]!]),
      stopReason: stopReason,
    );
  }

  /// [content] as it may be sent back. When another model took over halfway,
  /// what the first one was thinking and calling must not come along.
  static List<Json> _replayable(List<Json> content) {
    final last = content.lastIndexWhere((b) => b['type'] == 'fallback');
    return [
      for (final (i, block) in content.indexed)
        if (i >= last || block['type'] == 'text' || block['type'] == 'fallback')
          block,
    ];
  }
}

/// A server with the OpenAI chat protocol, normally on this computer.
class LocalClient implements AiClient {
  LocalClient({required this.base, this.model = '', HttpClient? http})
    : _http = http ?? _newClient();

  static const defaultBase = 'http://localhost:11434/v1';

  final Uri base;

  /// The first one the server has when empty.
  final String model;
  final HttpClient _http;
  String? _found;

  Uri _at(String path) =>
      base.replace(path: '${base.path.replaceAll(RegExp(r'/+$'), '')}/$path');

  @override
  void close() => _http.close(force: true);

  Future<String> _model() async {
    if (model.isNotEmpty) return model;
    if (_found case final found?) return found;
    try {
      final request = await _http.getUrl(_at('models'));
      final response = await request.close();
      final json = jsonDecode(await utf8.decodeStream(response));
      if (json case {'data': [{'id': final String id}, ...]}) {
        return _found = id;
      }
    } on FormatException {
      // Not a list of models: said below.
    } on IOException {
      throw AiException(
        'No model server answers at ${base.authority}.',
        needsSetup: true,
      );
    }
    throw AiException(
      'The server at ${base.authority} has no model yet.',
      needsSetup: true,
    );
  }

  @override
  Future<AiTurn> turn({
    required String system,
    required List<Json> messages,
    required List<AiToolSpec> tools,
    required void Function(String text) onText,
  }) async {
    final response = await _post(
      _http,
      _at('chat/completions'),
      headers: const {},
      body: {
        'model': await _model(),
        'stream': true,
        'messages': [
          {'role': 'system', 'content': system},
          ...openAiMessages(messages),
        ],
        if (tools.isNotEmpty)
          'tools': [
            for (final tool in tools)
              {
                'type': 'function',
                'function': {
                  'name': tool.name,
                  'description': tool.description,
                  'parameters': tool.schema,
                },
              },
          ],
      },
    );

    final text = StringBuffer();
    final calls = <int, ({StringBuffer name, StringBuffer input, String id})>{};
    var reason = '';
    await for (final event in _events(response)) {
      if (event['error'] case final error?) {
        throw AiException(
          'The model server: '
          '${error is Json ? error['message'] ?? error : error}',
        );
      }
      if (event case {'choices': [final Json choice, ...]}) {
        if (choice['finish_reason'] case final String why) reason = why;
        final delta = choice['delta'];
        if (delta is! Json) continue;
        if (delta['content'] case final String piece when piece.isNotEmpty) {
          text.write(piece);
          onText(piece);
        }
        if (delta['tool_calls'] case final List<Object?> parts) {
          for (final part in parts.whereType<Json>()) {
            final index = part['index'] as int? ?? calls.length;
            final call = calls[index] ??= (
              name: StringBuffer(),
              input: StringBuffer(),
              id: part['id'] as String? ?? 'call_$index',
            );
            if (part['function'] case final Json function) {
              call.name.write(function['name'] ?? '');
              call.input.write(function['arguments'] ?? '');
            }
          }
        }
      }
    }
    if (reason.isEmpty) {
      throw const AiException('The model server stopped in the middle.');
    }
    return AiTurn(
      content: [
        if (text.isNotEmpty) {'type': 'text', 'text': '$text'},
        for (final call in calls.values)
          {
            'type': 'tool_use',
            'id': call.id,
            'name': '${call.name}',
            'input': _object('${call.input}'),
          },
      ],
      stopReason: reason == 'length'
          ? 'max_tokens'
          // Some servers say "stop" after a call too.
          : calls.isNotEmpty
          ? 'tool_use'
          : 'end_turn',
    );
  }
}

/// A conversation in Claude's form, in the OpenAI one.
List<Json> openAiMessages(List<Json> messages) => [
  for (final message in messages)
    if (message['content'] case final String text)
      {'role': message['role'], 'content': text}
    else if (message['content'] case final List<Object?> blocks) ...[
      for (final block in blocks.whereType<Json>())
        if (block['type'] == 'tool_result')
          {
            'role': 'tool',
            'tool_call_id': block['tool_use_id'],
            'content': block['content'],
          },
      if (blocks.whereType<Json>().any(
        (b) => b['type'] == 'text' || b['type'] == 'tool_use',
      ))
        {
          'role': message['role'],
          'content': [
            for (final block in blocks.whereType<Json>())
              if (block['type'] == 'text') block['text'],
          ].join(),
          if (blocks.whereType<Json>().any((b) => b['type'] == 'tool_use'))
            'tool_calls': [
              for (final block in blocks.whereType<Json>())
                if (block['type'] == 'tool_use')
                  {
                    'id': block['id'],
                    'type': 'function',
                    'function': {
                      'name': block['name'],
                      'arguments': jsonEncode(block['input']),
                    },
                  },
            ],
        },
    ],
];

/// What the input of a call that is not a JSON object becomes. No tool has
/// a property of this name, so the check of the input reports it.
const _invalid = 'INVALID_JSON';

Json _object(String text) {
  if (text.trim().isEmpty) return {};
  try {
    final value = jsonDecode(text);
    if (value is Json) return value;
  } on FormatException {
    // Below.
  }
  return {_invalid: text};
}

HttpClient _newClient() =>
    HttpClient()..connectionTimeout = const Duration(seconds: 15);

/// Posts [body], once more when the server is only busy.
Future<HttpClientResponse> _post(
  HttpClient http,
  Uri uri, {
  required Map<String, String> headers,
  required Json body,
}) async {
  for (var attempt = 0; ; attempt++) {
    final HttpClientResponse response;
    try {
      final request = await http.postUrl(uri);
      // Credentials must not follow a redirect elsewhere.
      request.followRedirects = false;
      request.headers.contentType = ContentType.json;
      headers.forEach(request.headers.set);
      request.add(utf8.encode(jsonEncode(body)));
      response = await request.close();
    } on IOException {
      throw AiException('${uri.host} can’t be reached.');
    }
    if (response.statusCode == 200) return response;
    final text = await utf8.decodeStream(response);
    final busy = response.statusCode == 429 || response.statusCode >= 500;
    final wait = int.tryParse(response.headers.value('retry-after') ?? '') ?? 2;
    if (busy && attempt == 0 && wait <= 20) {
      await Future<void>.delayed(Duration(seconds: wait));
      continue;
    }
    throw AiException(switch (response.statusCode) {
      401 => 'The sign-in or key was not accepted.',
      429 => 'Too many requests for now. Try again in a moment.',
      _ => _messageOf(text) ?? 'Error ${response.statusCode}.',
    }, needsSetup: const {401, 403, 404}.contains(response.statusCode));
  }
}

String? _messageOf(String text) {
  try {
    if (jsonDecode(text) case {'error': {'message': final String message}}) {
      return message;
    }
  } on FormatException {
    // No reason given.
  }
  return null;
}

/// The JSON objects of an event stream.
Stream<Json> _events(HttpClientResponse response) async* {
  final lines = response
      .timeout(const Duration(minutes: 3))
      .transform(utf8.decoder)
      .transform(const LineSplitter());
  try {
    await for (final line in lines) {
      if (!line.startsWith('data:')) continue;
      final data = line.substring(5).trim();
      if (data == '[DONE]') return;
      try {
        if (jsonDecode(data) case final Json event) yield event;
      } on FormatException {
        // Not an event.
      }
    }
  } on TimeoutException {
    throw const AiException('No answer for a long time, so it was stopped.');
  } on IOException {
    throw const AiException('The connection was cut off.');
  }
}
