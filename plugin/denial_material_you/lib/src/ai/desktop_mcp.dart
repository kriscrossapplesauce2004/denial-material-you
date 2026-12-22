/// Offers the assistant's tools to Claude Code over the Model Context
/// Protocol, on this computer only.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data' show BytesBuilder;

import 'ai_client.dart';

/// Runs a tool. Answers its result, and whether that is a failure.
typedef McpCall = Future<(String, bool)> Function(String name, Json input);

String newMcpToken() {
  final random = math.Random.secure();
  return [
    for (var i = 0; i < 32; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
}

/// A server that only answers who knows [token]. Web pages are turned away
/// even then: a browser always says where a request comes from.
class DesktopMcp {
  DesktopMcp._(this._server, this.token, this._tools, this._call) {
    _server.listen((request) => unawaited(_answer(request)));
  }

  static Future<DesktopMcp> start({
    required List<AiToolSpec> tools,
    required McpCall call,
    required String token,
    int port = 0,
  }) async => DesktopMcp._(
    await HttpServer.bind(InternetAddress.loopbackIPv4, port),
    token,
    tools,
    call,
  );

  static const name = 'denial-desktop';
  static const _version = '2025-11-25';
  static const _versions = {'2025-03-26', '2025-06-18', _version};
  static const _mostBytes = 1024 * 1024;

  final HttpServer _server;
  final String token;
  final List<AiToolSpec> _tools;
  final McpCall _call;

  String get url => 'http://127.0.0.1:${_server.port}/mcp';

  /// How Claude Code is told about it.
  Json get config => {
    'mcpServers': {
      name: {
        'type': 'http',
        'url': url,
        'headers': {'Authorization': 'Bearer $token'},
      },
    },
  };

  Future<void> close() => _server.close(force: true);

  bool _knowsToken(HttpRequest request) {
    final given = request.headers.value(HttpHeaders.authorizationHeader) ?? '';
    final wanted = 'Bearer $token';
    var differs = given.length ^ wanted.length;
    for (var i = 0; i < given.length && i < wanted.length; i++) {
      differs |= given.codeUnitAt(i) ^ wanted.codeUnitAt(i);
    }
    return differs == 0;
  }

  Future<void> _answer(HttpRequest request) async {
    final response = request.response;
    try {
      if (request.headers.value('origin') != null) {
        response.statusCode = HttpStatus.forbidden;
      } else if (!_knowsToken(request)) {
        response.statusCode = HttpStatus.unauthorized;
      } else if (request.uri.path != '/mcp') {
        response.statusCode = HttpStatus.notFound;
      } else if (request.method != 'POST') {
        response.statusCode = HttpStatus.methodNotAllowed;
      } else {
        final bytes = BytesBuilder(copy: false);
        await for (final piece in request) {
          bytes.add(piece);
          if (bytes.length > _mostBytes) {
            throw const FormatException('Too long');
          }
        }
        final message = jsonDecode(utf8.decode(bytes.takeBytes()));
        if (message is! Json) throw const FormatException('Not an object');
        if (message['id'] == null) {
          response.statusCode = HttpStatus.accepted;
        } else {
          response.headers.contentType = ContentType.json;
          response.write(
            jsonEncode({
              'jsonrpc': '2.0',
              'id': message['id'],
              ...await _handle(message['method'], message['params']),
            }),
          );
        }
      }
    } on FormatException {
      response.statusCode = HttpStatus.badRequest;
    } on IOException {
      // Whoever asked is gone.
    } finally {
      try {
        await response.close();
      } on Object {
        // The same.
      }
    }
  }

  Future<Json> _handle(Object? method, Object? params) async {
    final given = params is Json ? params : const <String, Object?>{};
    switch (method) {
      case 'initialize':
        final asked = given['protocolVersion'];
        return {
          'result': {
            'protocolVersion': _versions.contains(asked) ? asked : _version,
            'capabilities': {'tools': <String, Object?>{}},
            'serverInfo': {'name': name, 'version': '1'},
            'instructions':
                'The desktop this computer is running: its windows, apps, '
                'quick settings and notifications. Some calls wait for the '
                'user to allow them on screen.',
          },
        };
      case 'ping':
        return {'result': <String, Object?>{}};
      case 'tools/list':
        return {
          'result': {
            'tools': [
              for (final tool in _tools)
                {
                  'name': tool.name,
                  'description': tool.description,
                  'inputSchema': tool.schema,
                },
            ],
          },
        };
      case 'tools/call':
        final name = given['name'];
        final input = given['arguments'] ?? const <String, Object?>{};
        if (name is! String || input is! Json) {
          return {
            'error': {'code': -32602, 'message': 'Which tool?'},
          };
        }
        final (text, failed) = await _call(name, input);
        return {
          'result': {
            'content': [
              {'type': 'text', 'text': text},
            ],
            if (failed) 'isError': true,
          },
        };
      default:
        return {
          'error': {'code': -32601, 'message': 'Not supported'},
        };
    }
  }
}
