import 'dart:io';

import 'ai_client.dart';

/// What [AiCredentials.describe] says.
abstract final class AiCredentialWords {
  static const saved = 'Using the API key you saved';
}

/// Where the way in to Claude comes from: a key the user typed in, a key in
/// the environment, or the browser sign-in of Anthropic's `ant` program.
///
/// A typed key has a file of its own that only the user can read. It is
/// never in the preferences, which people share.
class AiCredentials {
  AiCredentials({required this.file, Map<String, String>? environment})
    : _environment = environment ?? Platform.environment;

  final File? file;
  final Map<String, String> _environment;

  static File? defaultFile([Map<String, String>? environment]) {
    final env = environment ?? Platform.environment;
    final config = env['XDG_CONFIG_HOME'];
    final home = env['HOME'];
    final root = config != null && config.startsWith('/')
        ? config
        : home != null && home.startsWith('/')
        ? '$home/.config'
        : null;
    return root == null ? null : File('$root/denial/material-you-ai.key');
  }

  Future<ClaudeAuth?> find() async {
    final typed = await _typed();
    if (typed != null) return (header: 'x-api-key', value: typed);
    final key = _environment['ANTHROPIC_API_KEY']?.trim() ?? '';
    if (key.isNotEmpty) return (header: 'x-api-key', value: key);
    final token = await _signIn();
    return token == null
        ? null
        : (header: 'authorization', value: 'Bearer $token');
  }

  /// In words for the settings page.
  Future<String?> describe() async {
    if (await _typed() != null) return AiCredentialWords.saved;
    if (_environment['ANTHROPIC_API_KEY']?.trim().isNotEmpty ?? false) {
      return 'Using the API key in ANTHROPIC_API_KEY';
    }
    return await _signIn() == null ? null : 'Using your ant sign-in';
  }

  Future<String?> _typed() async {
    try {
      final key = (await file?.readAsString())?.trim() ?? '';
      return key.isEmpty ? null : key;
    } on FileSystemException {
      return null;
    }
  }

  Future<String?> _signIn() async {
    try {
      final result = await Process.run('ant', [
        'auth',
        'print-credentials',
        '--access-token',
      ]).timeout(const Duration(seconds: 10));
      final token = '${result.stdout}'.trim();
      return result.exitCode == 0 && RegExp(r'^\S+$').hasMatch(token)
          ? token
          : null;
    } on Object {
      return null;
    }
  }

  /// Keeps [key], or forgets the one there is when it is empty.
  Future<void> save(String key) async {
    final file = this.file;
    if (file == null) return;
    if (key.trim().isEmpty) {
      if (await file.exists()) await file.delete();
      return;
    }
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.$pid.tmp');
    try {
      // Closed to others before the key is in it.
      await temp.create();
      final mode = await Process.run('chmod', ['600', temp.path]);
      if (mode.exitCode != 0) {
        throw FileSystemException('Could not protect the key', temp.path);
      }
      await temp.writeAsString('${key.trim()}\n', flush: true);
      await temp.rename(file.path);
    } finally {
      if (await temp.exists()) await temp.delete();
    }
  }
}
