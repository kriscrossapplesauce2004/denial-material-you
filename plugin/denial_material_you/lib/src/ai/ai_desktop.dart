import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:denial_flutter_sdk/actions.dart';
import 'package:denial_flutter_sdk/applications.dart';
import 'package:denial_flutter_sdk/models.dart' show DenialWindow;
import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/shell.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/system_services.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../apps/app_catalog.dart';
import '../launcher/commands.dart';
import '../omnibox/omnibox_controller.dart';
import '../omnibox/omnibox_models.dart';
import '../panels/qs_catalog.dart';
import '../preferences_model.dart';
import '../widgets/dismiss_all.dart';
import 'ai_assistant.dart';
import 'ai_client.dart';

/// Actions every plugin offers for shortcuts, this one's included. Denial
/// injects them when it builds the shell; the bar surface hands them over.
List<ShellAction> shellActions = const [];

/// Opens the launcher on the conversation. The bar surface sets it.
void Function() showAssistant = () {};

/// Lends the assistant what only a widget can reach: the quick settings
/// tiles and the names of actions. The bar shows one while there is a
/// question to answer, so nothing is watched the rest of the time.
class AiDesktopHost extends ConsumerStatefulWidget {
  const AiDesktopHost({required this.services, this.monitorId, super.key});

  final ShellServices services;
  final int? monitorId;

  static _AiDesktopHostState? _current;

  static bool get ready => _current != null;

  @override
  ConsumerState<AiDesktopHost> createState() => _AiDesktopHostState();
}

class _AiDesktopHostState extends ConsumerState<AiDesktopHost> {
  List<QsTileView> _tiles = const [];

  @override
  void initState() {
    super.initState();
    AiDesktopHost._current = this;
  }

  @override
  void dispose() {
    if (identical(AiDesktopHost._current, this)) AiDesktopHost._current = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A card has nothing to switch.
    _tiles = [
      for (final tile in watchQsTiles(context, ref))
        if (tile.card == null) tile,
    ];
    // Read by a tool as soon as it is asked for.
    ref
      ..watch(displayBrightnessProvider)
      ..watch(widget.services.volume)
      ..watch(widget.services.volumeAvailable)
      ..watch(widget.services.muted);
    return const SizedBox.shrink();
  }
}

_AiDesktopHostState get _host =>
    AiDesktopHost._current ??
    (throw const AiException('The desktop is not ready for this.'));

/// What the assistant can do. The list is the same for the whole session;
/// what changes, such as tiles and windows, comes from calls.
final aiToolsProvider = Provider<List<AiTool>>((ref) => desktopTools(ref.read));

const _text = {'type': 'string'};
Json _described(String type, String description) => {
  'type': type,
  'description': description,
};

/// The commands that end or suspend the session.
const _power = {
  'system.sleep': SessionPowerAction.suspend,
  'system.reboot': SessionPowerAction.reboot,
  'system.shutdown': SessionPowerAction.powerOff,
};

List<AiTool> desktopTools(ProviderRead read) {
  DenialWindow windowOf(Json input) =>
      read(userAppWindowsProvider)
          .where((w) => w.windowId == input['id'])
          .firstOrNull ??
      (throw const AiException('There is no window with this id.'));
  String nameOf(DenialWindow window) =>
      window.title.isEmpty ? window.appId : window.title;
  DesktopApp appOf(Json input) {
    final wanted = (input['name']! as String).trim().toLowerCase();
    final apps = read(desktopAppsProvider);
    if (wanted.isEmpty) throw const AiException('Which app?');
    final names = apps.values.toList()
      ..sort((a, b) => a.name.length.compareTo(b.name.length));
    return names.where((a) => a.name.toLowerCase() == wanted).firstOrNull ??
        findDesktopApp(
          apps,
          read(appLauncherProvider).expectedWindowAppIds,
          wanted,
        ) ??
        names.where((a) => a.name.toLowerCase().contains(wanted)).firstOrNull ??
        (throw AiException('No app called "${input['name']}" is installed.'));
  }

  QsTileView tileOf(Json input) =>
      _host._tiles.where((t) => t.id == input['id']).firstOrNull ??
      (throw const AiException('There is no quick setting with this id.'));
  OmniboxCommandItem? commandOf(Json input) =>
      read(omniboxSessionProvider).router.commands
          .where((c) => c.id == input['id'])
          .firstOrNull;
  // This plugin's own only open parts of the launcher.
  Iterable<ShellAction> actions() =>
      shellActions.where((a) => !a.id.startsWith('denial_material_you.'));
  ShellAction? actionOf(Json input) =>
      actions().where((a) => a.id == input['id']).firstOrNull;
  String commandName(Json input) =>
      commandOf(input)?.title ??
      actionOf(input)?.label(_host.context) ??
      (throw const AiException('There is no command with this id.'));

  return [
    AiTool(
      spec: const AiToolSpec(
        name: 'get_status',
        description:
            'The date and time, battery, volume, screen brightness, whether '
            'the desktop is dark, and what is playing.',
      ),
      acts: false,
      step: (_) => 'Checking the computer',
      run: (_) async {
        final host = _host;
        final battery = read(batteryProvider);
        final song = read(mediaPlaybackProvider).value;
        final screens = read(displayBrightnessProvider).levels;
        return jsonEncode({
          'time': DateTime.now().toString().substring(0, 16),
          if (battery.capacity != null) 'battery_percent': battery.capacity,
          if (read(host.widget.services.volumeAvailable)) ...{
            'volume_percent': (read(host.widget.services.volume) * 100).round(),
            'muted': read(host.widget.services.muted),
          },
          'screen_brightness_percent': [
            for (final level in screens.values) (level * 100).round(),
          ],
          'dark':
              read(shellSettingsProvider)
                  .appearance
                  .colorSchemePreference
                  .effectiveBrightness ==
              Brightness.dark,
          if (song != null && song.available)
            'media': {
              'title': song.title,
              'artist': song.artistLabel,
              'player': song.identity,
              'playing': song.playing,
            },
        });
      },
    ),
    AiTool(
      spec: const AiToolSpec(
        name: 'list_windows',
        description: 'The open windows, with their ids.',
      ),
      acts: false,
      step: (_) => 'Looking at your open windows',
      run: (_) async {
        final front = read(shellControllerProvider).foregroundWindow?.windowId;
        return jsonEncode([
          for (final w in read(userAppWindowsProvider))
            {
              'id': w.windowId,
              'app': w.appId,
              'title': w.title,
              'workspace': w.workspaceId,
              if (w.minimized) 'minimized': true,
              if (w.windowId == front) 'in_front': true,
            },
        ]);
      },
    ),
    AiTool(
      spec: AiToolSpec(
        name: 'focus_window',
        description: 'Brings an open window to the front.',
        properties: {'id': _described('integer', 'From list_windows')},
        required: const ['id'],
      ),
      step: (input) => 'Switching to ${nameOf(windowOf(input))}',
      run: (input) async {
        read(shellControllerProvider.notifier).focusWindow(windowOf(input));
        return 'Done.';
      },
    ),
    AiTool(
      spec: AiToolSpec(
        name: 'close_window',
        description:
            'Closes an open window. The app may ask to save first. The user '
            'is asked to allow it.',
        properties: {'id': _described('integer', 'From list_windows')},
        required: const ['id'],
      ),
      step: (input) => 'Closing ${nameOf(windowOf(input))}',
      confirm: (input) => 'Close ${nameOf(windowOf(input))}?',
      run: (input) async {
        read(denialBridgeProvider).closeWindow(windowOf(input));
        return 'Asked the window to close.';
      },
    ),
    AiTool(
      spec: AiToolSpec(
        name: 'open_app',
        description: 'Opens an installed app by its name.',
        properties: {'name': _described('string', 'Such as Firefox')},
        required: const ['name'],
      ),
      step: (input) => 'Opening ${appOf(input).name}',
      run: (input) async {
        final app = appOf(input);
        read(applicationRecentsProvider.notifier)
            .record(desktopApplicationRecentId(app.id));
        return await read(appLauncherProvider).launch(app)
            ? 'Opened ${app.name}.'
            : throw AiException('${app.name} did not start.');
      },
    ),
    AiTool(
      spec: const AiToolSpec(
        name: 'list_quick_settings',
        description:
            'The quick settings switches of this computer and of its '
            'plugins, such as Wi-Fi, Bluetooth, Do not disturb, power '
            'profile and flashlight, with their ids and state.',
      ),
      acts: false,
      step: (_) => 'Checking quick settings',
      run: (_) async => jsonEncode([
        for (final tile in _host._tiles)
          {
            'id': tile.id,
            'name': tile.label,
            if (tile.subtitle.isNotEmpty) 'state': tile.subtitle,
            'on': tile.on,
            if (!tile.enabled) 'available': false,
          },
      ]),
    ),
    AiTool(
      spec: AiToolSpec(
        name: 'press_quick_setting',
        description:
            'Presses a quick settings switch: toggles it, or goes to the '
            'next choice for the power profile. Give "on" to only press it '
            'when it is not already that way.',
        properties: {
          'id': _described('string', 'From list_quick_settings'),
          'on': _described('boolean', 'How it should end up'),
        },
        required: const ['id'],
      ),
      step: (input) => switch (input['on']) {
        true => 'Turning on ${tileOf(input).label}',
        false => 'Turning off ${tileOf(input).label}',
        _ => 'Changing ${tileOf(input).label}',
      },
      confirm: (input) =>
          input['id'] == DenialQuickTiles.screenRecording &&
              !tileOf(input).on &&
              input['on'] != false
          ? 'Start recording the screen?'
          : null,
      run: (input) async {
        final tile = tileOf(input);
        if (tile.on == input['on']) return 'It already is.';
        if (!tile.enabled || tile.busy) {
          throw AiException('${tile.label} can’t be changed right now.');
        }
        tile.onTap();
        await Future<void>.delayed(const Duration(milliseconds: 900));
        final now = tileOf(input);
        return jsonEncode({
          'name': now.label,
          'on': now.on,
          if (now.subtitle.isNotEmpty) 'state': now.subtitle,
          if (now.busy) 'still_changing': true,
        });
      },
    ),
    AiTool(
      spec: AiToolSpec(
        name: 'set_volume',
        description: 'Sets the sound volume or mutes it.',
        properties: {
          'percent': _described('integer', '0 to 100'),
          'muted': const {'type': 'boolean'},
        },
      ),
      step: (input) => input['percent'] == null
          ? (input['muted'] == false ? 'Unmuting' : 'Muting')
          : 'Setting the volume to ${input['percent']}%',
      run: (input) async {
        final services = _host.widget.services;
        if (!read(services.volumeAvailable)) {
          throw const AiException('There is no sound output.');
        }
        if (input['muted'] case final bool muted) services.setMuted(muted);
        if (input['percent'] case final int percent) {
          final value = percent.clamp(0, 100) / 100;
          services
            ..beginVolumeInteraction()
            ..setVolume(value)
            ..commitVolume(value);
        }
        return 'Done.';
      },
    ),
    AiTool(
      spec: AiToolSpec(
        name: 'set_brightness',
        description: 'Sets the brightness of every screen that has one.',
        properties: {'percent': _described('integer', '1 to 100')},
        required: const ['percent'],
      ),
      step: (input) => 'Setting the brightness to ${input['percent']}%',
      run: (input) async {
        final levels = read(displayBrightnessProvider).levels;
        final screens = [
          for (final output in [...?read(displayLayoutProvider)?.outputs])
            if (levels.containsKey(output.monitorId)) output,
        ];
        if (screens.isEmpty) {
          throw const AiException('No screen here has adjustable brightness.');
        }
        final value = (input['percent']! as int).clamp(1, 100) / 100;
        final controller = read(displayBrightnessProvider.notifier);
        for (final screen in screens) {
          controller
            ..setLevel(screen, value)
            ..commitLevel(screen, value);
        }
        return 'Done.';
      },
    ),
    AiTool(
      spec: const AiToolSpec(
        name: 'control_media',
        description: 'Controls what is playing.',
        properties: {
          'action': {
            'type': 'string',
            'enum': ['play_pause', 'next', 'previous'],
          },
        },
        required: ['action'],
      ),
      step: (input) => switch (input['action']) {
        'next' => 'Skipping to the next track',
        'previous' => 'Going back a track',
        _ => 'Pressing play or pause',
      },
      run: (input) async {
        final song = read(mediaPlaybackProvider).value;
        if (song == null || !song.available) {
          throw const AiException('Nothing is playing.');
        }
        final player = read(mediaPlayerServiceProvider);
        await switch (input['action']) {
          'next' => player.next(),
          'previous' => player.previous(),
          _ => player.playPause(),
        };
        return 'Done.';
      },
    ),
    AiTool(
      spec: const AiToolSpec(
        name: 'list_commands',
        description:
            'Other things this desktop and its plugins can do, with their '
            'ids: settings pages, screenshot, wallpaper, dark mode, colour '
            'styles, tiling windows, lock, sleep, restart, shut down, and '
            'whatever plugins add.',
      ),
      acts: false,
      step: (_) => 'Looking up what the desktop can do',
      run: (_) async {
        final context = _host.context;
        return jsonEncode([
          for (final c in read(omniboxSessionProvider).router.commands)
            {'id': c.id, 'name': c.title, 'about': c.subtitle},
          for (final a in actions())
            {
              'id': a.id,
              'name': a.label(context),
              'about': a.description(context),
              'plugin': a.provider,
            },
        ]);
      },
    ),
    AiTool(
      spec: AiToolSpec(
        name: 'run_command',
        description:
            'Runs a command. The user is asked to allow the ones that end '
            'the session or belong to another plugin.',
        properties: {'id': _described('string', 'From list_commands')},
        required: const ['id'],
      ),
      step: commandName,
      confirm: (input) =>
          _power.containsKey(input['id']) || commandOf(input) == null
          ? '${commandName(input)}?'
          : null,
      run: (input) async {
        final id = input['id']! as String;
        if (_power[id] case final action?) {
          final power = read(sessionPowerProvider.notifier);
          // One left from elsewhere would keep this from being asked.
          power.cancelConfirmation();
          await power.request(action);
          // The user has just said yes to it here.
          if (read(sessionPowerProvider).confirmationAction == action) {
            await power.confirm();
          }
          if (read(sessionPowerProvider).error case final error?) {
            throw AiException(error);
          }
          return 'Done.';
        }
        // These want the screen for themselves.
        if (id == 'capture.screenshot' || id == 'desktop.wallpaper') {
          OpenSurfaces.closeAll();
        }
        if (commandOf(input) != null) {
          runLauncherCommand(read, id);
        } else {
          final host = _host;
          await actionOf(input)!.invoke(
            ShellActionContext(
              services: host.widget.services,
              monitorId: host.widget.monitorId,
            ),
          );
        }
        return 'Done.';
      },
    ),
    AiTool(
      spec: const AiToolSpec(
        name: 'find_files',
        description:
            'Finds files and folders in the home folder by name. Returns '
            'paths, not what is inside.',
        properties: {'name': _text},
        required: ['name'],
      ),
      acts: false,
      step: (input) => 'Looking for files called ${input['name']}',
      run: (input) async {
        final router = read(omniboxSessionProvider).router;
        await read(launcherFilesProvider).refresh(router);
        return jsonEncode([
          for (final (file, _) in router.fileIndex.search(
            (input['name']! as String).trim().toLowerCase(),
            limit: 12,
          ))
            {'path': file.path, if (file.isDirectory) 'folder': true},
        ]);
      },
    ),
    AiTool(
      spec: AiToolSpec(
        name: 'open_file',
        description:
            'Opens a file or folder in the home folder in its usual app.',
        properties: {'path': _described('string', 'From find_files')},
        required: const ['path'],
      ),
      step: (input) => 'Opening ${_nameOfPath(input)}',
      // Opening a script or an app image may run it.
      confirm: (input) =>
          _openable.contains(_homePath(input).split('.').last.toLowerCase())
          ? null
          : 'Open ${_homePath(input)}?',
      run: (input) async {
        read(denialBridgeProvider)
            .launchApplication(['xdg-open', _homePath(input)]);
        return 'Opened.';
      },
    ),
    AiTool(
      spec: const AiToolSpec(
        name: 'read_file',
        description:
            'Reads a text file in the home folder. The user is asked to '
            'allow it.',
        properties: {'path': _text},
        required: ['path'],
      ),
      private: true,
      acts: false,
      step: (input) => 'Read ${_homePath(input)}',
      run: (input) => readTextFile(_homePath(input)),
    ),
    AiTool(
      spec: const AiToolSpec(
        name: 'search_web',
        description: 'Opens a web search in the browser for the user to read.',
        properties: {'query': _text},
        required: ['query'],
      ),
      step: (input) => 'Searching the web for ${input['query']}',
      run: (input) async {
        read(denialBridgeProvider).launchApplication([
          'xdg-open',
          Uri.https('www.google.com', '/search', {
            'q': input['query']! as String,
          }).toString(),
        ]);
        return 'The results are in the browser. You can’t see them.';
      },
    ),
    AiTool(
      spec: const AiToolSpec(
        name: 'read_notifications',
        description:
            'The notifications waiting now. The user is asked to allow it.',
      ),
      private: true,
      acts: false,
      step: (_) => 'Read your notifications',
      run: (_) async =>
          notificationsText(read(desktopNotificationsProvider)) ??
          'There are none.',
    ),
    AiTool(
      spec: const AiToolSpec(
        name: 'read_clipboard',
        description:
            'The text that was copied last. The user is asked to allow it.',
      ),
      private: true,
      acts: false,
      step: (_) => 'Read your clipboard',
      run: (_) async =>
          (await Clipboard.getData(Clipboard.kTextPlain))?.text ??
          'There is no text on it.',
    ),
    AiTool(
      spec: const AiToolSpec(
        name: 'copy_text',
        description: 'Puts text on the clipboard for the user to paste.',
        properties: {'text': _text},
        required: ['text'],
      ),
      step: (_) => 'Copying to the clipboard',
      run: (input) async {
        await Clipboard.setData(ClipboardData(text: input['text']! as String));
        return 'Copied.';
      },
    ),
  ];
}

String _nameOfPath(Json input) => _homePath(input).split('/').last;

/// The path a call names, once it is sure to be in the home folder and
/// outside the hidden folders, where keys and passwords are.
String _homePath(Json input) {
  final home = Platform.environment['HOME'] ?? '';
  final path = Uri.file(
    '${input['path']}',
    windows: false,
  ).normalizePath().toFilePath(windows: false);
  if (home.length < 2 || !path.startsWith('$home/')) {
    throw const AiException('Only files in the home folder can be used.');
  }
  if (path.contains('/.')) {
    throw const AiException('Hidden files can’t be used.');
  }
  return path;
}

/// Kinds of files that open in a viewer or an editor and don't run.
const _openable = {
  'pdf', 'png', 'jpg', 'jpeg', 'webp', 'gif', 'mp4', 'mkv', 'webm', 'mp3', //
  'flac', 'ogg', 'wav', 'txt', 'md', 'odt', 'ods', 'odp', 'docx', 'xlsx', //
  'pptx', 'csv',
};

/// Text files the assistant can read, by what their names end in.
const readableFileTypes = {
  'txt', 'md', 'markdown', 'rst', 'org', 'log', 'csv', 'tsv', 'json', 'yaml', //
  'yml', 'toml', 'xml', 'html', 'css', 'js', 'ts', 'py', 'rs', 'dart', 'c', //
  'h', 'cpp', 'go', 'java', 'kt', 'rb', 'php', 'sh', 'lua', 'sql', 'tex', //
  'ini', 'conf', 'diff', 'patch',
};

Future<String> readTextFile(String path) async {
  try {
    final real = await File(path).resolveSymbolicLinks();
    // A link must not lead out to what _homePath keeps closed.
    _homePath({'path': real});
    final file = File(real);
    const most = 60000;
    final bytes = <int>[];
    await for (final part in file.openRead(0, most)) {
      bytes.addAll(part);
    }
    if (bytes.contains(0)) throw const AiException('That is not a text file.');
    final text = utf8.decode(bytes, allowMalformed: true);
    return text.trim().isEmpty ? 'The file is empty.' : text;
  } on FileSystemException {
    throw const AiException('The file can’t be read.');
  }
}

/// What is waiting, as text for the model, or null when nothing is.
String? notificationsText(DesktopNotificationsState state) {
  final lines = [
    for (final group in state.groups)
      for (final record in group.members)
        if (record.notification case final n)
          '${n.appName}: ${n.summary}'
              '${n.body.trim().isEmpty ? '' : '\n${_plain(n.body)}'}',
  ];
  return lines.isEmpty ? null : lines.join('\n\n');
}

/// Notification bodies may carry simple markup.
String _plain(String body) =>
    body.replaceAll(RegExp(r'</?[a-zA-Z][^>]*>'), '').trim();
