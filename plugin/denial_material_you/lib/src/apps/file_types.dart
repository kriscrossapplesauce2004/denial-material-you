import 'dart:io';

/// The `MimeType` list of a desktop entry.
Set<String> mimeTypesOf(String entry) {
  var inside = false;
  for (final raw in entry.split('\n')) {
    final line = raw.trim();
    if (line.startsWith('[')) {
      if (inside) break;
      inside = line == '[Desktop Entry]';
    } else if (inside && line.startsWith(RegExp(r'MimeType\s*='))) {
      return {
        for (final type in line.substring(line.indexOf('=') + 1).split(';'))
          if (type.trim().isNotEmpty) type.trim().toLowerCase(),
      };
    }
  }
  return const {};
}

const _alsoText = {
  'application/json',
  'application/toml',
  'application/xml',
  'application/yaml',
  'application/x-yaml',
  'application/javascript',
  'application/x-shellscript',
  'application/x-desktop',
};

/// Whether an app that opens [types] opens [type] too. Code and the like is
/// text to a text editor.
bool opensType(Set<String> types, String type) {
  if (types.contains(type)) return true;
  final slash = type.indexOf('/');
  if (slash > 0 && types.contains('${type.substring(0, slash)}/*')) return true;
  return (type.startsWith('text/') || _alsoText.contains(type)) &&
      types.contains('text/plain');
}

/// What GIO says the file at [path] is.
Future<String?> contentTypeOf(String path) async {
  try {
    final result = await Process.run(
      'gio',
      ['info', '-a', 'standard::content-type', path],
      environment: const {'LC_ALL': 'C'},
    );
    return RegExp(r'standard::content-type:\s*(\S+)')
        .firstMatch('${result.stdout}')?[1]
        ?.toLowerCase();
  } on ProcessException {
    return null;
  }
}

/// The words of a desktop entry's `Exec` without its field codes, or null
/// when it is quoted and takes a real parser.
List<String>? plainCommand(String exec) {
  if (exec.contains(RegExp(r'''["'\\`$]'''))) return null;
  final words = [
    for (final word in exec.trim().split(RegExp(r'\s+')))
      if (word.isNotEmpty && !RegExp(r'^%[a-zA-Z]$').hasMatch(word))
        word.replaceAll('%%', '%'),
  ];
  return words.isEmpty ? null : words;
}

/// `1.2 MB`.
String fileSizeLabel(int bytes) {
  if (bytes < 1000) return bytes == 1 ? '1 byte' : '$bytes bytes';
  var size = bytes / 1000;
  for (final unit in const ['KB', 'MB', 'GB']) {
    if (size < 999.5) {
      return '${size.toStringAsFixed(size < 9.95 ? 1 : 0)} $unit';
    }
    size /= 1000;
  }
  return '${size.toStringAsFixed(size < 9.95 ? 1 : 0)} TB';
}

/// How long ago [then] was, in a few words.
String agoLabel(DateTime then, DateTime now) {
  final gone = now.difference(then);
  if (gone.inMinutes < 1) return 'just now';
  if (gone.inHours < 1) return '${gone.inMinutes} min ago';
  if (gone.inDays < 1) return '${gone.inHours} h ago';
  if (gone.inDays == 1) return 'yesterday';
  if (gone.inDays < 30) return '${gone.inDays} days ago';
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${months[then.month - 1]} ${then.day}, ${then.year}';
}

/// The line over a file's menu: `PNG · 1.2 MB · yesterday`.
String fileSummary(String path, {required bool directory, DateTime? now}) {
  final name = path.substring(path.lastIndexOf('/') + 1);
  final dot = name.lastIndexOf('.');
  try {
    final stat = FileStat.statSync(path);
    if (stat.type == FileSystemEntityType.notFound) return name;
    return [
      if (directory)
        'Folder'
      else ...[
        dot > 0 && name.length - dot <= 6
            ? name.substring(dot + 1).toUpperCase()
            : 'File',
        fileSizeLabel(stat.size),
      ],
      agoLabel(stat.modified, now ?? DateTime.now()),
    ].join(' · ');
  } on FileSystemException {
    return name;
  }
}
