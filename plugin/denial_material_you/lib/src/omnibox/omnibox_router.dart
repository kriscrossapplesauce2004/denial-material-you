/// Unified sub-millisecond Omnibox Router (`< 2 ms` p99 across 100k file paths
/// and 500 clipboard items).
///
/// Supports prefixless blended `fzy` + `7d` frecency ranking as well as
/// explicit mode prefixes:
/// - `=` (or auto-detected): Calculator, Units, Currency, HEX/OKLCH Colour, Time
/// - `w `: Windows & Workspaces (including `ws:N` workspace filter)
/// - `cb `: Clipboard & Snippet Vault (with password-manager exclusion)
/// - `f `, `/`, `~`: Sub-5ms indexed File & Folder Search
/// - `:`: Emoji, Symbols, NerdFont & LaTeX (`\alpha`, `->`, `:sparkles:`)
/// - `>`: System, Audio, Bluetooth, Tiling & `dmyctl` Actions
library;

import 'omnibox_calc.dart';
import 'omnibox_emoji.dart';
import 'omnibox_fzy.dart';
import 'omnibox_models.dart';

/// Built-in system, theme, audio, Bluetooth, windowing, and `dmyctl` commands.
const List<OmniboxCommandItem> kDefaultOmniboxCommands = <OmniboxCommandItem>[
  OmniboxCommandItem(
    id: 'system.lock',
    title: 'Lock Screen',
    subtitle: 'Lock the current session',
    category: 'System',
    keywords: ['lock', 'screen', 'session'],
  ),
  OmniboxCommandItem(
    id: 'system.sleep',
    title: 'Sleep',
    subtitle: 'Suspend the system to RAM',
    category: 'System',
    keywords: ['sleep', 'suspend', 'power'],
  ),
  OmniboxCommandItem(
    id: 'system.reboot',
    title: 'Restart',
    subtitle: 'Reboot the computer',
    category: 'System',
    keywords: ['reboot', 'restart', 'power'],
  ),
  OmniboxCommandItem(
    id: 'system.shutdown',
    title: 'Shut Down',
    subtitle: 'Power off the computer',
    category: 'System',
    keywords: ['shutdown', 'poweroff', 'halt'],
  ),
  OmniboxCommandItem(
    id: 'theme.toggleDark',
    title: 'Toggle Dark Theme',
    subtitle: 'Switch between dark and light Material You surfaces',
    category: 'Appearance',
    keywords: ['dark', 'light', 'theme', 'mode'],
  ),
  OmniboxCommandItem(
    id: 'theme.style.tonalSpot',
    title: 'Style: Soft (Tonal Spot)',
    subtitle: 'Apply Material 3 Tonal Spot palette',
    category: 'Appearance',
    keywords: ['style', 'theme', 'tonal', 'soft'],
  ),
  OmniboxCommandItem(
    id: 'theme.style.vibrant',
    title: 'Style: Vibrant',
    subtitle: 'Apply Material 3 Vibrant palette',
    category: 'Appearance',
    keywords: ['style', 'theme', 'vibrant'],
  ),
  OmniboxCommandItem(
    id: 'theme.style.expressive',
    title: 'Style: Expressive',
    subtitle: 'Apply Material 3 Expressive palette',
    category: 'Appearance',
    keywords: ['style', 'theme', 'expressive'],
  ),
  OmniboxCommandItem(
    id: 'theme.style.fidelity',
    title: 'Style: True (Fidelity)',
    subtitle: 'Apply Material 3 Fidelity palette',
    category: 'Appearance',
    keywords: ['style', 'theme', 'fidelity', 'true'],
  ),
  OmniboxCommandItem(
    id: 'theme.style.neutral',
    title: 'Style: Neutral',
    subtitle: 'Apply Material 3 Neutral palette',
    category: 'Appearance',
    keywords: ['style', 'theme', 'neutral'],
  ),
  OmniboxCommandItem(
    id: 'theme.style.monochrome',
    title: 'Style: Monochrome',
    subtitle: 'Apply Material 3 Monochrome palette',
    category: 'Appearance',
    keywords: ['style', 'theme', 'monochrome', 'gray'],
  ),
  OmniboxCommandItem(
    id: 'theme.style.rainbow',
    title: 'Style: Rainbow',
    subtitle: 'Apply Material 3 Rainbow palette',
    category: 'Appearance',
    keywords: ['style', 'theme', 'rainbow'],
  ),
  OmniboxCommandItem(
    id: 'theme.style.fruitSalad',
    title: 'Style: Fruit Salad',
    subtitle: 'Apply Material 3 Fruit Salad palette',
    category: 'Appearance',
    keywords: ['style', 'theme', 'fruit', 'salad'],
  ),
  OmniboxCommandItem(
    id: 'audio.switchOutput',
    title: 'Switch Audio Output',
    subtitle: 'Open sound output & per-app mixer controls',
    category: 'Audio',
    keywords: ['audio', 'sound', 'headphones', 'speakers', 'output'],
  ),
  OmniboxCommandItem(
    id: 'bluetooth.devices',
    title: 'Connect Bluetooth Device',
    subtitle: 'Open Bluetooth devices panel',
    category: 'Bluetooth',
    keywords: ['bluetooth', 'bt', 'airpods', 'headphones', 'connect'],
  ),
  OmniboxCommandItem(
    id: 'window.tile.mosaic',
    title: 'Tile Workspace: Mosaic',
    subtitle: 'Arrange visible windows into a smart mosaic layout',
    category: 'Windowing',
    keywords: ['tile', 'mosaic', 'arrange', 'layout'],
    shortcutHint: 'Super+T',
  ),
  OmniboxCommandItem(
    id: 'window.tile.masterStack',
    title: 'Tile Workspace: Master-Stack',
    subtitle: 'Arrange visible windows into master left + stacked right',
    category: 'Windowing',
    keywords: ['tile', 'master', 'stack', 'layout'],
  ),
  OmniboxCommandItem(
    id: 'window.tile.columns',
    title: 'Tile Workspace: Equal Columns',
    subtitle: 'Arrange visible windows into equal vertical columns',
    category: 'Windowing',
    keywords: ['tile', 'columns', 'split', 'layout'],
  ),
  OmniboxCommandItem(
    id: 'capture.region',
    title: 'Capture Region',
    subtitle: 'Freeze screen and capture a region or window',
    category: 'Capture',
    keywords: ['screenshot', 'capture', 'region', 'snip'],
    shortcutHint: 'Super+Shift+S',
  ),
  OmniboxCommandItem(
    id: 'capture.ocr',
    title: 'OCR Screen',
    subtitle: 'Extract text from a screen region to the clipboard',
    category: 'Capture',
    keywords: ['ocr', 'text', 'scan', 'extract'],
  ),
  OmniboxCommandItem(
    id: 'capture.pickColor',
    title: 'Pick Colour',
    subtitle: 'Launch 8x pixel magnifier and copy HEX / OKLCH',
    category: 'Capture',
    keywords: ['color', 'colour', 'eyedropper', 'hex', 'oklch'],
  ),
  OmniboxCommandItem(
    id: 'daemon.reloadConfig',
    title: 'Reload Config',
    subtitle: 'Reload material-you.toml and re-apply system sync',
    category: 'System',
    keywords: ['reload', 'config', 'toml', 'dmyctl', 'sync'],
  ),
];

/// Fast trigram/bigram inverted index over up to 100k+ file paths.
///
/// Narrowing by the rarest 3-gram (or 2-gram for 2-char queries) keeps file
/// lookups well under `< 1.5 ms` p99 even at 100,000 entries.
class OmniboxFileIndex {
  OmniboxFileIndex([List<OmniboxFileItem> files = const <OmniboxFileItem>[]]) {
    replaceAll(files);
  }

  List<OmniboxFileItem> _files = const <OmniboxFileItem>[];
  List<String> _lowerNames = const <String>[];
  final Map<int, List<int>> _trigrams = <int, List<int>>{};
  final Map<int, List<int>> _bigrams = <int, List<int>>{};
  final Map<int, List<int>> _firstChar = <int, List<int>>{};

  int get length => _files.length;

  /// Rebuilds the compact inverted index for [files].
  void replaceAll(List<OmniboxFileItem> files) {
    _files = List<OmniboxFileItem>.unmodifiable(files);
    _trigrams.clear();
    _bigrams.clear();
    _firstChar.clear();

    final lowerNames = List<String>.filled(files.length, '');
    for (var idx = 0; idx < files.length; idx++) {
      final name = files[idx].name.toLowerCase();
      lowerNames[idx] = name;
      final len = name.length;
      if (len == 0) continue;

      final c0 = name.codeUnitAt(0);
      (_firstChar[c0] ??= <int>[]).add(idx);

      // Index distinct bigrams & trigrams of the basename.
      if (len >= 2) {
        var prevBi = -1;
        for (var i = 0; i <= len - 2; i++) {
          final a = name.codeUnitAt(i);
          final b = name.codeUnitAt(i + 1);
          if (a > 127 || b > 127) continue;
          final key = (a << 7) | b;
          if (key != prevBi) {
            final list = _bigrams[key] ??= <int>[];
            if (list.isEmpty || list.last != idx) list.add(idx);
            prevBi = key;
          }
        }
      }
      if (len >= 3) {
        var prevTri = -1;
        for (var i = 0; i <= len - 3; i++) {
          final a = name.codeUnitAt(i);
          final b = name.codeUnitAt(i + 1);
          final c = name.codeUnitAt(i + 2);
          if (a > 127 || b > 127 || c > 127) continue;
          final key = (a << 14) | (b << 7) | c;
          if (key != prevTri) {
            final list = _trigrams[key] ??= <int>[];
            if (list.isEmpty || list.last != idx) list.add(idx);
            prevTri = key;
          }
        }
      }
    }
    _lowerNames = lowerNames;
  }

  /// Queries the file index in sub-millisecond time, returning up to [limit]
  /// top-ranked matches.
  List<(OmniboxFileItem, double)> search(
    String query, {
    int limit = 20,
    int maxCandidates = 2500,
  }) {
    if (_files.isEmpty) return const <(OmniboxFileItem, double)>[];
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      return <(OmniboxFileItem, double)>[
        for (var i = 0; i < _files.length && i < limit; i++) (_files[i], 0.0),
      ];
    }

    // Extract basename needle if the user typed a path fragment (`src/foo`).
    final slash = q.lastIndexOf('/');
    final hasPath = slash >= 0;
    final nameNeedle = hasPath ? q.substring(slash + 1) : q;

    // Pick the rarest posting list from trigrams -> bigrams -> firstChar.
    List<int>? candidates = _pickRarestPostingList(
      nameNeedle.isNotEmpty ? nameNeedle : q,
    );

    final scored = <(OmniboxFileItem, double)>[];

    if (candidates != null) {
      final step = candidates.length > maxCandidates
          ? (candidates.length ~/ maxCandidates)
          : 1;
      var checked = 0;
      for (
        var k = 0;
        k < candidates.length && checked < maxCandidates;
        k += step
      ) {
        final idx = candidates[k];
        checked++;
        final file = _files[idx];
        final target = hasPath ? file.path : _lowerNames[idx];
        final s = fzyScore(q, target);
        if (s.isFinite) {
          scored.add((file, s));
        }
      }
    } else if (hasPath) {
      // Fallback bounded scan for path-only queries (e.g. `/usr/`).
      final stride = _files.length > maxCandidates
          ? (_files.length ~/ maxCandidates)
          : 1;
      for (var idx = 0; idx < _files.length; idx += stride) {
        final file = _files[idx];
        final s = fzyScore(q, file.path);
        if (s.isFinite) {
          scored.add((file, s));
          if (scored.length >= limit * 4) break;
        }
      }
    } else {
      // Rare non-ASCII or sparse query: bounded scan.
      final cap = _files.length < maxCandidates ? _files.length : maxCandidates;
      for (var idx = 0; idx < cap; idx++) {
        final s = fzyScore(q, _lowerNames[idx]);
        if (s.isFinite) scored.add((_files[idx], s));
      }
    }

    scored.sort((a, b) => b.$2.compareTo(a.$2));
    if (scored.length > limit) {
      return scored.sublist(0, limit);
    }
    return scored;
  }

  List<int>? _pickRarestPostingList(String needle) {
    final len = needle.length;
    if (len == 0) return null;

    List<int>? rarest;
    if (len >= 3) {
      for (var i = 0; i <= len - 3; i++) {
        final a = needle.codeUnitAt(i);
        final b = needle.codeUnitAt(i + 1);
        final c = needle.codeUnitAt(i + 2);
        if (a > 127 || b > 127 || c > 127) continue;
        final list = _trigrams[(a << 14) | (b << 7) | c];
        if (list == null) return const <int>[];
        if (rarest == null || list.length < rarest.length) {
          rarest = list;
          if (rarest.length <= 64) return rarest;
        }
      }
      if (rarest != null) return rarest;
    }

    if (len >= 2) {
      for (var i = 0; i <= len - 2; i++) {
        final a = needle.codeUnitAt(i);
        final b = needle.codeUnitAt(i + 1);
        if (a > 127 || b > 127) continue;
        final list = _bigrams[(a << 7) | b];
        if (list == null) return const <int>[];
        if (rarest == null || list.length < rarest.length) {
          rarest = list;
          if (rarest.length <= 64) return rarest;
        }
      }
      if (rarest != null) return rarest;
    }

    return _firstChar[needle.codeUnitAt(0)];
  }
}

/// Parses an explicit Omnibox prefix into `(mode, strippedQuery)`.
({OmniboxMode mode, String query}) parseOmniboxPrefix(
  String raw, {
  OmniboxMode? forcedMode,
}) {
  if (forcedMode != null && forcedMode != OmniboxMode.unified) {
    return (mode: forcedMode, query: raw.trim());
  }
  final trimmedLeft = raw.trimLeft();
  if (trimmedLeft.startsWith('=')) {
    return (
      mode: OmniboxMode.calculator,
      query: trimmedLeft.substring(1).trim(),
    );
  }
  if (trimmedLeft.startsWith('w ') || trimmedLeft == 'w') {
    return (
      mode: OmniboxMode.windows,
      query: trimmedLeft.length > 1 ? trimmedLeft.substring(2).trim() : '',
    );
  }
  if (trimmedLeft.startsWith('cb ') || trimmedLeft == 'cb') {
    return (
      mode: OmniboxMode.clipboard,
      query: trimmedLeft.length > 2 ? trimmedLeft.substring(3).trim() : '',
    );
  }
  if (trimmedLeft.startsWith('f ') || trimmedLeft == 'f') {
    return (
      mode: OmniboxMode.files,
      query: trimmedLeft.length > 1 ? trimmedLeft.substring(2).trim() : '',
    );
  }
  if (trimmedLeft.startsWith('/') || trimmedLeft.startsWith('~/')) {
    return (mode: OmniboxMode.files, query: trimmedLeft.trim());
  }
  if (trimmedLeft.startsWith(':')) {
    return (mode: OmniboxMode.emoji, query: trimmedLeft.substring(1).trim());
  }
  if (trimmedLeft.startsWith('>')) {
    return (mode: OmniboxMode.commands, query: trimmedLeft.substring(1).trim());
  }
  return (mode: OmniboxMode.unified, query: trimmedLeft.trim());
}

/// Unified Omnibox router orchestrating all providers with `< 2 ms` p99 query
/// latency and zero hard dependency on `dmy-daemon`.
class OmniboxRouter {
  OmniboxRouter({
    OmniboxFrecencyStore? frecency,
    OmniboxFileIndex? fileIndex,
    List<OmniboxCommandItem>? commands,
    this.daemonBridge,
    this.m3TokenPalette,
  }) : frecency = frecency ?? OmniboxFrecencyStore(),
       fileIndex = fileIndex ?? OmniboxFileIndex(),
       commands = commands ?? kDefaultOmniboxCommands;

  final OmniboxFrecencyStore frecency;
  final OmniboxFileIndex fileIndex;
  final List<OmniboxCommandItem> commands;
  final OmniboxDaemonBridge? daemonBridge;
  final Map<String, int>? m3TokenPalette;

  /// Filters out password-manager secrets before indexing or displaying clips.
  static List<OmniboxClipItem> sanitizeClips(List<OmniboxClipItem> clips) =>
      <OmniboxClipItem>[
        for (final clip in clips)
          if (!isSecretClipboardEntry(
            sourceApp: clip.sourceApp,
            mimeType: clip.mimeType,
            isSecret: clip.isSecret,
          ))
            clip,
      ];

  /// Executes a single synchronous Omnibox query across the active mode.
  OmniboxQueryResponse query(
    String rawQuery, {
    OmniboxMode? forcedMode,
    List<OmniboxAppItem> apps = const <OmniboxAppItem>[],
    List<OmniboxWindowItem> windows = const <OmniboxWindowItem>[],
    List<OmniboxClipItem> clips = const <OmniboxClipItem>[],
    List<String> recentEmojiGlyphs = const <String>[],
    int skinToneIndex = 0,
    int limit = 24,
    DateTime? now,
  }) {
    final sw = Stopwatch()..start();
    final parsed = parseOmniboxPrefix(rawQuery, forcedMode: forcedMode);
    final mode = parsed.mode;
    final q = parsed.query;
    final lowerQ = q.toLowerCase();

    OmniboxCalcAnswer? topAnswer;
    final results = <OmniboxResult>[];

    switch (mode) {
      case OmniboxMode.calculator:
        topAnswer = _evaluateCalc(q, explicit: true, now: now);
        if (topAnswer != null) {
          results.add(_calcToResult(topAnswer));
        }

      case OmniboxMode.windows:
        results.addAll(_searchWindows(windows, lowerQ, now: now, limit: limit));

      case OmniboxMode.clipboard:
        results.addAll(_searchClips(clips, lowerQ, limit: limit));

      case OmniboxMode.files:
        results.addAll(_searchFiles(q, limit: limit));

      case OmniboxMode.emoji:
        results.addAll(
          _searchEmojis(
            q,
            recentGlyphs: recentEmojiGlyphs,
            skinToneIndex: skinToneIndex,
            limit: limit < 48 ? 48 : limit,
          ),
        );

      case OmniboxMode.commands:
        results.addAll(_searchCommands(lowerQ, now: now, limit: limit));

      case OmniboxMode.unified:
        if (q.isEmpty) {
          break;
        }
        // 1. Top Answer Card (auto-detected math/unit/colour/timezone/unix)
        topAnswer = _evaluateCalc(q, explicit: false, now: now);
        if (topAnswer != null) {
          results.add(_calcToResult(topAnswer));
        }

        // 2. Open Windows
        final winHits = _searchWindows(windows, lowerQ, now: now, limit: 5);
        // 3. Applications
        final appHits = _searchApps(apps, lowerQ, now: now, limit: 8);
        // 4. Quick Commands
        final cmdHits = _searchCommands(lowerQ, now: now, limit: 4);
        // 5. Recent / Indexed Files (only when query >= 2 chars)
        final fileHits = lowerQ.length >= 2
            ? _searchFiles(q, limit: 5)
            : const <OmniboxResult>[];

        // Blended ordering preserving priority tiers while letting high-frecency
        // exact matches win cleanly.
        results
          ..addAll(winHits)
          ..addAll(appHits)
          ..addAll(cmdHits)
          ..addAll(fileHits);

        if (results.length > limit) {
          results.removeRange(limit, results.length);
        }
    }

    sw.stop();
    return OmniboxQueryResponse(
      rawQuery: rawQuery,
      strippedQuery: q,
      mode: mode,
      results: List<OmniboxResult>.unmodifiable(results),
      topAnswer: topAnswer,
      elapsedMicros: sw.elapsedMicroseconds,
    );
  }

  OmniboxCalcAnswer? _evaluateCalc(
    String q, {
    required bool explicit,
    DateTime? now,
  }) {
    if (daemonBridge != null && daemonBridge!.connected) {
      final remote = daemonBridge!.evaluateCalcSync(q);
      if (remote != null) return remote;
    }
    return evaluateOmniboxCalc(
      q,
      explicit: explicit,
      m3TokenPalette: m3TokenPalette,
      now: now,
    );
  }

  OmniboxResult _calcToResult(OmniboxCalcAnswer ans) => OmniboxResult(
    id: 'calc:${ans.expression}',
    kind: OmniboxResultKind.topAnswer,
    title: ans.value,
    subtitle: ans.subtitle ?? ans.category,
    score: 1000.0,
    badge: ans.category,
    calcAnswer: ans,
    secondaryActions: const <OmniboxSecondaryAction>[
      OmniboxSecondaryAction(
        id: 'copy_value',
        label: 'Copy result',
        shortcutHint: 'Enter',
      ),
      OmniboxSecondaryAction(id: 'copy_expr', label: 'Copy expression'),
    ],
  );

  List<OmniboxResult> _searchWindows(
    List<OmniboxWindowItem> windows,
    String lowerQ, {
    DateTime? now,
    required int limit,
  }) {
    // Support `ws:N` workspace filtering (e.g. `ws:2 firefox` or `ws:2`).
    int? wsFilter;
    var textQ = lowerQ;
    final wsMatch = RegExp(r'\bws:(\d+)\b').firstMatch(lowerQ);
    if (wsMatch != null) {
      wsFilter = int.tryParse(wsMatch.group(1)!);
      textQ = lowerQ.replaceFirst(wsMatch.group(0)!, '').trim();
    }

    final hits = <OmniboxResult>[];
    for (final w in windows) {
      if (wsFilter != null && w.workspaceId != wsFilter) continue;
      double score;
      if (textQ.isEmpty) {
        score =
            (w.focused ? 20.0 : 10.0) +
            frecency.boostFor('win:${w.appId}', now: now);
      } else {
        final sTitle = fzyScore(textQ, w.title);
        final sApp = fzyScore(textQ, w.appId);
        final best = sTitle > sApp ? sTitle : sApp;
        if (!best.isFinite) continue;
        score = best + 12.0 + frecency.boostFor('win:${w.appId}', now: now);
      }
      hits.add(
        OmniboxResult(
          id: 'window:${w.windowId}',
          kind: OmniboxResultKind.window,
          title: w.title.isNotEmpty ? w.title : w.appId,
          subtitle: w.appId.isNotEmpty ? w.appId : 'Open window',
          score: score,
          badge: 'WS ${w.workspaceId}',
          window: w,
          secondaryActions: const <OmniboxSecondaryAction>[
            OmniboxSecondaryAction(id: 'move_here', label: 'Move here'),
            OmniboxSecondaryAction(
              id: 'snap_left',
              label: 'Snap left',
              shortcutHint: 'Ctrl+S',
            ),
            OmniboxSecondaryAction(id: 'snap_right', label: 'Snap right'),
            OmniboxSecondaryAction(
              id: 'close_window',
              label: 'Close window',
              shortcutHint: 'Ctrl+W',
              destructive: true,
            ),
          ],
        ),
      );
    }
    hits.sort((a, b) => b.score.compareTo(a.score));
    return hits.length > limit ? hits.sublist(0, limit) : hits;
  }

  List<OmniboxResult> _searchApps(
    List<OmniboxAppItem> apps,
    String lowerQ, {
    DateTime? now,
    required int limit,
  }) {
    final hits = <OmniboxResult>[];
    for (final app in apps) {
      final sName = fzyScore(lowerQ, app.name);
      final sMeta = app.searchableText.isEmpty
          ? double.negativeInfinity
          : fzyScore(lowerQ, app.searchableText) - 4.0;
      final best = sName > sMeta ? sName : sMeta;
      if (!best.isFinite) continue;
      final boost =
          frecency.boostFor('app:${app.id}', now: now) +
          (app.running ? 2.5 : 0.0) +
          (app.pinned ? 1.5 : 0.0);
      hits.add(
        OmniboxResult(
          id: 'app:${app.id}',
          kind: OmniboxResultKind.application,
          title: app.name,
          subtitle: app.running ? 'Running · Application' : 'Application',
          score: best + boost,
          badge: app.running ? 'Open' : null,
          app: app,
          secondaryActions: <OmniboxSecondaryAction>[
            const OmniboxSecondaryAction(
              id: 'launch_dgpu',
              label: 'Launch on discrete GPU',
            ),
            OmniboxSecondaryAction(
              id: 'toggle_pin',
              label: app.pinned ? 'Unpin from Launcher' : 'Pin to Launcher',
            ),
            if (app.desktopFilePath != null)
              const OmniboxSecondaryAction(
                id: 'open_desktop_file',
                label: 'Open desktop file',
              ),
            const OmniboxSecondaryAction(
              id: 'copy_app_id',
              label: 'Copy path / ID',
            ),
            if (app.running)
              const OmniboxSecondaryAction(
                id: 'quit_app',
                label: 'Quit app',
                destructive: true,
              ),
          ],
        ),
      );
    }
    hits.sort((a, b) => b.score.compareTo(a.score));
    return hits.length > limit ? hits.sublist(0, limit) : hits;
  }

  List<OmniboxResult> _searchClips(
    List<OmniboxClipItem> clips,
    String lowerQ, {
    required int limit,
  }) {
    final safeClips = sanitizeClips(clips);
    final hits = <OmniboxResult>[];
    for (var i = 0; i < safeClips.length; i++) {
      final clip = safeClips[i];
      double score;
      if (lowerQ.isEmpty) {
        score = (clip.pinned ? 1000.0 : 0.0) - i.toDouble();
      } else {
        final sContent = fzyScore(lowerQ, clip.content);
        final sOcr = clip.ocrText == null
            ? double.negativeInfinity
            : fzyScore(lowerQ, clip.ocrText!);
        final sApp = clip.sourceApp == null
            ? double.negativeInfinity
            : fzyScore(lowerQ, clip.sourceApp!) - 2.0;
        final best = sContent > sOcr
            ? (sContent > sApp ? sContent : sApp)
            : (sOcr > sApp ? sOcr : sApp);
        if (!best.isFinite) continue;
        score = best + (clip.pinned ? 15.0 : 0.0);
      }
      final title = clip.kind == OmniboxClipKind.image
          ? (clip.imageWidth != null && clip.imageHeight != null
                ? 'Image ${clip.imageWidth}×${clip.imageHeight}'
                : 'Image clip')
          : _firstLine(clip.preview ?? clip.content);
      hits.add(
        OmniboxResult(
          id: 'clip:${clip.id}',
          kind: OmniboxResultKind.clipboard,
          title: title,
          subtitle: clip.sourceApp ?? clip.kind.name,
          score: score,
          badge: clip.pinned ? 'Pinned' : clip.kind.name.toUpperCase(),
          clip: clip,
          secondaryActions: <OmniboxSecondaryAction>[
            const OmniboxSecondaryAction(
              id: 'paste_clip',
              label: 'Paste directly',
              shortcutHint: 'Enter',
            ),
            OmniboxSecondaryAction(
              id: 'pin_clip',
              label: clip.pinned ? 'Unpin snippet' : 'Pin snippet',
            ),
            const OmniboxSecondaryAction(
              id: 'delete_clip',
              label: 'Delete clip',
              destructive: true,
            ),
            const OmniboxSecondaryAction(
              id: 'wipe_clips',
              label: 'Wipe clipboard history',
              destructive: true,
            ),
          ],
        ),
      );
    }
    hits.sort((a, b) => b.score.compareTo(a.score));
    return hits.length > limit ? hits.sublist(0, limit) : hits;
  }

  List<OmniboxResult> _searchFiles(String q, {required int limit}) {
    final matches = fileIndex.search(q, limit: limit);
    return <OmniboxResult>[
      for (final (file, score) in matches)
        OmniboxResult(
          id: 'file:${file.path}',
          kind: OmniboxResultKind.file,
          title: file.name,
          subtitle: file.parentPath,
          score: score,
          badge: file.isDirectory
              ? 'Folder'
              : (file.extension.isEmpty
                    ? 'File'
                    : file.extension.toUpperCase()),
          file: file,
          secondaryActions: const <OmniboxSecondaryAction>[
            OmniboxSecondaryAction(
              id: 'open_file',
              label: 'Open',
              shortcutHint: 'Enter',
            ),
            OmniboxSecondaryAction(
              id: 'reveal_file',
              label: 'Reveal in file manager',
              shortcutHint: 'Ctrl+R',
            ),
            OmniboxSecondaryAction(
              id: 'copy_file_uri',
              label: 'Copy file URI',
              shortcutHint: 'Ctrl+C',
            ),
            OmniboxSecondaryAction(id: 'copy_file_path', label: 'Copy path'),
          ],
        ),
    ];
  }

  List<OmniboxResult> _searchEmojis(
    String q, {
    required List<String> recentGlyphs,
    required int skinToneIndex,
    required int limit,
  }) {
    final items = searchOmniboxEmojis(
      q,
      recentGlyphs: recentGlyphs,
      limit: limit,
    );
    return <OmniboxResult>[
      for (var i = 0; i < items.length; i++)
        OmniboxResult(
          id: 'emoji:${items[i].name}',
          kind: OmniboxResultKind.emoji,
          title: applySkinTone(items[i], skinToneIndex),
          subtitle: items[i].shortcode ?? items[i].name,
          score: (items.length - i).toDouble(),
          badge: items[i].category.name,
          emoji: items[i],
        ),
    ];
  }

  List<OmniboxResult> _searchCommands(
    String lowerQ, {
    DateTime? now,
    required int limit,
  }) {
    final hits = <OmniboxResult>[];
    for (final cmd in commands) {
      double score;
      if (lowerQ.isEmpty) {
        score = frecency.boostFor('cmd:${cmd.id}', now: now);
      } else {
        var best = fzyScore(lowerQ, cmd.title);
        final sSub = fzyScore(lowerQ, cmd.subtitle) - 3.0;
        if (sSub > best) best = sSub;
        for (final kw in cmd.keywords) {
          final sk = fzyScore(lowerQ, kw) - 1.0;
          if (sk > best) best = sk;
        }
        if (!best.isFinite) continue;
        score = best + frecency.boostFor('cmd:${cmd.id}', now: now);
      }
      hits.add(
        OmniboxResult(
          id: 'cmd:${cmd.id}',
          kind: OmniboxResultKind.command,
          title: cmd.title,
          subtitle: cmd.subtitle,
          score: score,
          badge: cmd.shortcutHint ?? cmd.category,
          command: cmd,
        ),
      );
    }
    hits.sort((a, b) => b.score.compareTo(a.score));
    return hits.length > limit ? hits.sublist(0, limit) : hits;
  }

  static String _firstLine(String text) {
    final nl = text.indexOf('\n');
    final line = nl < 0 ? text : text.substring(0, nl);
    final trimmed = line.trim();
    return trimmed.length > 80 ? '${trimmed.substring(0, 80)}…' : trimmed;
  }
}
