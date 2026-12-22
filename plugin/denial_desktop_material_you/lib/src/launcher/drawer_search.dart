import 'package:denial_flutter_sdk/applications.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:material_ui/material_ui.dart' show IconData, Icons;

import 'quick_answer.dart';

/// A page of Settings the drawer's search can open.
@immutable
class SettingsDestination {
  const SettingsDestination(this.id, this.title, this.icon, this.words);

  /// The page's name to `denial-settings --page`.
  final String id;

  /// As Settings itself titles the page.
  final String title;
  final IconData icon;

  /// What else people call what is on it.
  final String words;
}

/// The pages of Settings with something to set on a phone.
const List<SettingsDestination> settingsDestinations = [
  SettingsDestination(
    'wifi',
    'Wi-Fi',
    Icons.wifi_rounded,
    'wifi wireless internet network password',
  ),
  SettingsDestination(
    'mobile',
    'Mobile network',
    Icons.signal_cellular_alt_rounded,
    'cellular data sim apn roaming',
  ),
  SettingsDestination(
    'bluetooth',
    'Bluetooth',
    Icons.bluetooth_rounded,
    'headphones pair devices',
  ),
  SettingsDestination(
    'display',
    'Display',
    Icons.brightness_6_rounded,
    'brightness dark light theme screen timeout always-on',
  ),
  SettingsDestination(
    'displays',
    'Display configuration',
    Icons.monitor_rounded,
    'resolution refresh rate scale rotation',
  ),
  SettingsDestination(
    'sound',
    'Sound and vibration',
    Icons.volume_up_rounded,
    'volume ringtone haptics mute',
  ),
  SettingsDestination(
    'notifications',
    'Notifications',
    Icons.notifications_rounded,
    'do not disturb alerts',
  ),
  SettingsDestination(
    'power',
    'Power',
    Icons.power_settings_new_rounded,
    'sleep suspend idle button',
  ),
  SettingsDestination(
    'battery',
    'Battery',
    Icons.battery_full_rounded,
    'charge health',
  ),
  SettingsDestination(
    'storage',
    'Storage',
    Icons.storage_rounded,
    'space disk free',
  ),
  SettingsDestination(
    'style',
    'Wallpaper and style',
    Icons.palette_rounded,
    'background accent color theme glass blur font',
  ),
  SettingsDestination(
    'security',
    'Lock screen and security',
    Icons.lock_rounded,
    'pin fingerprint password unlock',
  ),
  SettingsDestination(
    'privacy',
    'Privacy',
    Icons.shield_rounded,
    'camera microphone',
  ),
  SettingsDestination(
    'location',
    'Location',
    Icons.location_on_rounded,
    'gps position',
  ),
  SettingsDestination(
    'permissions',
    'Permissions',
    Icons.key_rounded,
    'access allow',
  ),
  SettingsDestination(
    'apps',
    'Apps',
    Icons.apps_rounded,
    'installed default uninstall',
  ),
  SettingsDestination(
    'android',
    'Android (Droidloom)',
    Icons.android_rounded,
    'droidloom waydroid',
  ),
  SettingsDestination(
    'language',
    'Language and keyboard',
    Icons.language_rounded,
    'locale typing',
  ),
  SettingsDestination(
    'time',
    'Date and time',
    Icons.schedule_rounded,
    'clock timezone 24-hour weather',
  ),
  SettingsDestination(
    'plugins',
    'Plugins',
    Icons.extension_rounded,
    'extensions addons',
  ),
  SettingsDestination(
    'about',
    'About phone',
    Icons.info_rounded,
    'version model system',
  ),
];

/// One of an app's own shortcuts that matches.
typedef DrawerShortcut = ({HomeGridItem app, DesktopAppAction action});

/// What the drawer shows for a query, best first in each kind.
@immutable
class DrawerResults {
  const DrawerResults({
    this.answer,
    this.apps = const [],
    this.shortcuts = const [],
    this.settings = const [],
  });

  final QuickAnswer? answer;
  final List<HomeGridItem> apps;
  final List<DrawerShortcut> shortcuts;
  final List<SettingsDestination> settings;

  bool get isEmpty =>
      answer == null && apps.isEmpty && shortcuts.isEmpty && settings.isEmpty;
}

/// The words of one app that a query can meet, made ready once.
@immutable
class DrawerSearchEntry {
  DrawerSearchEntry(this.app, String name, {Iterable<String> also = const []})
    : name = foldForSearch(name),
      also = [
        for (final word in also)
          for (final part in foldForSearch(word).split(_break))
            if (part.length > 1) part,
      ] {
    words = this.name.split(_break).where((word) => word.isNotEmpty).toList();
    initials = words.map((word) => word[0]).join();
  }

  final HomeGridItem app;
  final String name;

  /// Keywords and categories: "browser" for a browser.
  final List<String> also;
  late final List<String> words;
  late final String initials;
}

final _break = RegExp(r'[\s\-_.,;:/()&+]+');

/// Lower case, without the marks people leave out when typing.
String foldForSearch(String text) {
  final buffer = StringBuffer();
  for (final rune in text.toLowerCase().runes) {
    buffer.write(_plain[rune] ?? String.fromCharCode(rune));
  }
  return buffer.toString();
}

final Map<int, String> _plain = {
  for (final MapEntry(key: plain, value: marked) in const {
    'a': 'àáâãäåā',
    'c': 'çćč',
    'e': 'èéêëēę',
    'i': 'ìíîïī',
    'l': 'ł',
    'n': 'ñń',
    'o': 'òóôõöøō',
    's': 'śš',
    'u': 'ùúûüū',
    'y': 'ýÿ',
    'z': 'źżž',
    'ss': 'ß',
  }.entries)
    for (final rune in marked.runes) rune: plain,
};

/// Most rows of shortcuts and settings a query lists: they are a help under
/// the apps, not a second list to read.
const int _maxRows = 4;

DrawerResults searchDrawer(String query, List<DrawerSearchEntry> entries) {
  final folded = foldForSearch(query.trim());
  if (folded.isEmpty) return const DrawerResults();
  final ranked = <({int rank, int order, HomeGridItem app})>[];
  final shortcuts = <({int rank, DrawerShortcut shortcut})>[];
  for (final (order, entry) in entries.indexed) {
    final rank = _rank(folded, entry);
    if (rank != null) ranked.add((rank: rank, order: order, app: entry.app));
    if (folded.length < 2) continue;
    for (final action in entry.app.app?.actions ?? const <DesktopAppAction>[]) {
      final actionRank = _rankWords(folded, foldForSearch(action.name));
      if (actionRank == null) continue;
      shortcuts.add((
        rank: actionRank,
        shortcut: (app: entry.app, action: action),
      ));
    }
  }
  // Typing gets a chance only where nothing matched as it was typed.
  if (ranked.isEmpty && folded.length >= 4) {
    for (final (order, entry) in entries.indexed) {
      if (entry.words.any((word) => _nearlyStarts(word, folded))) {
        ranked.add((rank: 9, order: order, app: entry.app));
      }
    }
  }
  ranked.sort((a, b) => a.rank != b.rank ? a.rank - b.rank : a.order - b.order);
  shortcuts.sort((a, b) => a.rank - b.rank);
  final settings = [
    if (folded.length >= 2)
      for (final page in settingsDestinations)
        if (_rankWords(folded, foldForSearch(page.title)) ??
                _rankWords(folded, page.words, from: 3)
            case final rank?)
          (rank: rank, page: page),
  ]..sort((a, b) => a.rank - b.rank);
  return DrawerResults(
    answer: quickAnswer(query),
    apps: [for (final each in ranked) each.app],
    shortcuts: [for (final each in shortcuts.take(_maxRows)) each.shortcut],
    settings: [for (final each in settings.take(_maxRows)) each.page],
  );
}

/// Lower is better; null is no match.
int? _rank(String query, DrawerSearchEntry entry) {
  if (entry.name == query) return 0;
  if (entry.name.startsWith(query)) return 1;
  if (entry.words.any((word) => word.startsWith(query))) return 2;
  if (_everyPartStartsAWord(query, entry.words)) return 3;
  if (query.length >= 2 && entry.initials.startsWith(query)) return 4;
  // "whatsapp" for "Whats App".
  if (entry.name.replaceAll(_break, '').startsWith(query)) return 5;
  if (query.length >= 2 && entry.name.contains(query)) return 6;
  if (query.length >= 3 && entry.also.any((word) => word.startsWith(query))) {
    return 7;
  }
  return null;
}

int? _rankWords(String query, String text, {int from = 0}) {
  if (text.startsWith(query)) return from;
  final words = text.split(_break);
  if (words.any((word) => word.startsWith(query))) return from + 1;
  return _everyPartStartsAWord(query, words) ? from + 2 : null;
}

bool _everyPartStartsAWord(String query, List<String> words) {
  final parts = query.split(_break).where((part) => part.isNotEmpty);
  return parts.length > 1 &&
      parts.every((part) => words.any((word) => word.startsWith(part)));
}

/// Whether [word] starts with [query] but for one slip: a letter wrong,
/// missing, extra, or two swapped.
bool _nearlyStarts(String word, String query) {
  for (final length in [query.length - 1, query.length, query.length + 1]) {
    if (length < 3 || length > word.length) continue;
    if (_oneSlip(word.substring(0, length), query)) return true;
  }
  return false;
}

bool _oneSlip(String a, String b) {
  var start = 0;
  while (start < a.length && start < b.length && a[start] == b[start]) {
    start++;
  }
  // The first letter is almost always right; without it too much matches.
  if (start == 0) return false;
  var endA = a.length, endB = b.length;
  while (endA > start && endB > start && a[endA - 1] == b[endB - 1]) {
    endA--;
    endB--;
  }
  final restA = endA - start, restB = endB - start;
  if (restA <= 1 && restB <= 1) return true;
  return restA == 2 &&
      restB == 2 &&
      a[start] == b[start + 1] &&
      a[start + 1] == b[start];
}
