import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Album art as players report it: a local file or a web address. Browsers
/// and streaming apps hand over https art, so reading only `file://` left
/// them blank. Anything unreadable shows [fallback].
class MediaArt extends ConsumerWidget {
  const MediaArt({required this.url, required this.fallback, super.key});

  final String url;
  final Widget fallback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uri = Uri.tryParse(url);
    if (uri == null) return fallback;
    if (uri.scheme == 'http' || uri.scheme == 'https') {
      return Image.network(
        url,
        fit: BoxFit.cover,
        cacheWidth: 320,
        cacheHeight: 320,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    if (uri.scheme != 'file') return fallback;
    final String path;
    try {
      path = uri.toFilePath();
    } on UnsupportedError {
      return fallback;
    }
    final services = ShellServicesScope.of(context);
    final bytes = ref.watch(services.imageBytes(path)).value;
    if (bytes == null) return fallback;
    return Image.memory(
      bytes,
      fit: BoxFit.cover,
      cacheWidth: 320,
      cacheHeight: 320,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}
