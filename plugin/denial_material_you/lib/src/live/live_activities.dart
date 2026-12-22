import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:dbus/dbus.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../apps/app_catalog.dart' show showInFolder;
import '../bar/app_signals.dart';
import '../desktop/desktop_items_model.dart' show DesktopFolders;
import '../preferences.dart';
import 'download_watch.dart';
import 'job_bus.dart';
import 'live_activity.dart';
import 'machine_watch.dart';
import 'shell_timer.dart';

export 'live_activity.dart';

// ---------------------------------------------------------------------------
// Timers

final shellTimersProvider =
    NotifierProvider<ShellTimersController, List<ShellTimer>>(
      ShellTimersController.new,
    );

/// Runs the countdowns, and keeps them on disk so they outlive the shell.
class ShellTimersController extends Notifier<List<ShellTimer>> {
  Timer? _next;

  /// Null keeps the timers in memory, for tests.
  File? get file {
    final env = Platform.environment;
    final home = env['HOME'];
    if (home == null || !home.startsWith('/')) return null;
    final state = env['XDG_STATE_HOME'];
    final root = state != null && state.startsWith('/')
        ? state
        : '$home/.local/state';
    return File('$root/denial-material-you/timers.json');
  }

  @override
  List<ShellTimer> build() {
    ref.onDispose(() => _next?.cancel());
    var timers = const <ShellTimer>[];
    try {
      timers = timersFromJson(file?.readAsStringSync() ?? '[]');
    } on FileSystemException {
      // None yet.
    }
    if (timers.isNotEmpty) scheduleMicrotask(_schedule);
    return timers;
  }

  void start(Duration duration, String label) {
    final now = DateTime.now();
    _set([
      ...state,
      ShellTimer(
        id: now.microsecondsSinceEpoch,
        label: label,
        total: duration,
        endsAt: now.add(duration),
      ),
    ]);
  }

  void change(int id, ShellTimer Function(ShellTimer timer) edit) =>
      _set([for (final t in state) t.id == id ? edit(t) : t]);

  void remove(int id) => _set([
    for (final t in state)
      if (t.id != id) t,
  ]);

  void _set(List<ShellTimer> timers) {
    state = List.unmodifiable(timers);
    _schedule();
    final file = this.file;
    if (file == null) return;
    try {
      file.parent.createSync(recursive: true);
      final kept = [
        for (final t in timers)
          if (!t.rung) t.toJson(),
      ];
      File('${file.path}.new')
        ..writeAsStringSync(jsonEncodeTimers(kept))
        ..renameSync(file.path);
    } on FileSystemException {
      // They still run until the shell restarts.
    }
  }

  void _schedule() {
    _next?.cancel();
    _next = null;
    if (!ref.mounted) return;
    final now = DateTime.now();
    final due = [
      for (final t in state)
        if (!t.paused && !t.rung && !t.endsAt!.isAfter(now)) t,
    ];
    if (due.isNotEmpty) {
      for (final timer in due) {
        unawaited(announce(timer));
      }
      _set([for (final t in state) due.contains(t) ? t.ring() : t]);
      return;
    }
    final ends = [
      for (final t in state)
        if (!t.paused && !t.rung) t.endsAt!,
    ]..sort();
    if (ends.isNotEmpty) {
      _next = Timer(ends.first.difference(now), _schedule);
    }
  }

  /// A notification as well: it makes a sound, and shows over a game.
  @protected
  Future<void> announce(ShellTimer timer) async {
    final client = DBusClient.session();
    try {
      await client.callMethod(
        destination: 'org.freedesktop.Notifications',
        path: DBusObjectPath('/org/freedesktop/Notifications'),
        interface: 'org.freedesktop.Notifications',
        name: 'Notify',
        values: [
          const DBusString('Timer'),
          const DBusUint32(0),
          const DBusString('alarm-clock'),
          DBusString(timer.label.isEmpty ? 'Time’s up' : timer.label),
          DBusString('Your ${spellDuration(timer.total)} timer is done'),
          DBusArray.string(const []),
          DBusDict.stringVariant(const {
            'urgency': DBusByte(2),
            'sound-name': DBusString('alarm-clock-elapsed'),
          }),
          const DBusInt32(20000),
        ],
      );
    } on Object {
      // The pill rings all the same.
    } finally {
      await client.close();
    }
  }
}

/// Ticks once a second while a timer runs.
final _secondsProvider = StreamProvider.autoDispose<int>(
  (ref) => Stream.periodic(const Duration(seconds: 1), (i) => i),
);

// ---------------------------------------------------------------------------
// Downloads, jobs, drives and memory

@immutable
class LiveSources {
  const LiveSources({
    this.downloads = const [],
    this.jobs = const [],
    this.drives = const [],
    this.memory,
  });

  final List<LiveActivity> downloads;
  final List<LiveActivity> jobs;
  final List<LiveActivity> drives;
  final LiveActivity? memory;

  LiveSources copyWith({
    List<LiveActivity>? downloads,
    List<LiveActivity>? jobs,
    List<LiveActivity>? drives,
    LiveActivity? Function()? memory,
  }) => LiveSources(
    downloads: downloads ?? this.downloads,
    jobs: jobs ?? this.jobs,
    drives: drives ?? this.drives,
    memory: memory == null ? this.memory : memory(),
  );
}

final liveSourcesProvider =
    NotifierProvider<LiveSourcesController, LiveSources>(
      LiveSourcesController.new,
    );

/// `42%`, or nothing while the size isn't known.
String _percent(double? progress) =>
    progress == null ? '' : '${(progress * 100).floor()}%';

LiveActivity downloadActivity(WatchedDownload d) => LiveActivity(
  id: 'download:${d.partial}',
  kind: LiveKind.download,
  title: d.title,
  detail: d.done
      ? 'Downloaded'
      : transferDetail(
          done: d.bytes,
          total: d.total,
          speed: d.speed,
          paused: d.stalled,
        ),
  short: d.done
      ? 'Done'
      : d.total == null
      ? formatBytes(d.bytes)
      : _percent(d.progress),
  progress: d.progress,
  state: d.done
      ? LiveState.done
      : d.stalled
      ? LiveState.paused
      : LiveState.running,
  path: d.done ? d.target ?? '' : '',
  // Only the browser can stop its download.
  actions: d.done
      ? const [LiveAction.open, LiveAction.showInFolder, LiveAction.dismiss]
      : const [LiveAction.dismiss],
);

LiveActivity jobActivity(AppJob job) {
  final target = Uri.tryParse(job.target);
  final path = target != null && target.isScheme('file')
      ? target.toFilePath()
      : '';
  final failed = job.error.isNotEmpty;
  return LiveActivity(
    id: 'job:${job.id}',
    kind: LiveKind.job,
    title: job.title.isEmpty ? 'Working' : job.title,
    detail: failed
        ? job.error
        : job.finished
        ? 'Done'
        : job.total > 0
        ? transferDetail(
            done: job.done,
            total: job.total,
            speed: job.speed,
            paused: job.paused,
          )
        : job.totalFiles > 0
        ? '${job.doneFiles} of ${job.totalFiles} files'
        : job.message,
    short: failed
        ? 'Failed'
        : job.finished
        ? 'Done'
        : _percent(job.progress),
    progress: job.progress,
    state: failed
        ? LiveState.failed
        : job.finished
        ? LiveState.done
        : job.paused
        ? LiveState.paused
        : LiveState.running,
    appId: job.appId,
    path: path,
    actions: [
      if (job.finished) ...[
        if (path.isNotEmpty && !failed) LiveAction.open,
        LiveAction.dismiss,
      ] else ...[
        if (job.canPause) job.paused ? LiveAction.resume : LiveAction.pause,
        if (job.canCancel) LiveAction.cancel,
      ],
    ],
  );
}

class LiveSourcesController extends Notifier<LiveSources> {
  DownloadWatch? _downloads;
  JobBus? _jobs;
  Timer? _sampler;
  var _drives = const <MountedDrive>[];

  /// What became of drives that were ejected or are on their way out.
  final _ejecting = <String, LiveActivity>{};
  int _unwrittenAtStart = 0;
  var _tight = false;
  var _looking = false;

  @override
  LiveSources build() {
    final folders = DesktopFolders.read();
    final home = Platform.environment['HOME'];
    final folder = folders.downloads;
    if (folder != null && home != null) {
      _downloads = DownloadWatch(
        folder: folder,
        facts: BrowserDownloadFacts(home).call,
        onChanged: () => _publish(
          (s) => s.copyWith(
            downloads: [
              for (final d in _downloads!.downloads) downloadActivity(d),
            ],
          ),
        ),
      )..start();
    }
    final signals = ref.read(unityLauncherSignalsProvider.notifier);
    final heard = <String, UnityLauncherSignal>{};
    final jobs = _jobs = JobBus(
      onJobs: () => _publish(
        (s) =>
            s.copyWith(jobs: [for (final job in _jobs!.jobs) jobActivity(job)]),
      ),
      // An update names only what changed.
      onLauncher: (update) {
        final before = heard[update.appId];
        final signal = heard[update.appId] = UnityLauncherSignal(
          appId: update.appId,
          progress: update.progress ?? before?.progress,
          progressVisible:
              update.progressVisible ?? before?.progressVisible ?? false,
          count: update.count ?? before?.count,
          countVisible: update.countVisible ?? before?.countVisible ?? false,
          urgent: update.urgent ?? before?.urgent ?? false,
        );
        if (ref.mounted) signals.updateSignal(signal);
      },
      onLauncherGone: (app) {
        heard.remove(app);
        if (ref.mounted) signals.clearApp(app);
      },
    );
    unawaited(jobs.start());
    _sampler = Timer.periodic(const Duration(seconds: 5), (_) => _sample());
    scheduleMicrotask(_sample);
    ref.onDispose(() {
      _downloads?.dispose();
      unawaited(jobs.dispose());
      _sampler?.cancel();
    });
    return const LiveSources();
  }

  void _publish(LiveSources Function(LiveSources before) edit) {
    if (ref.mounted) state = edit(state);
  }

  void _sample() {
    if (!ref.mounted) return;
    try {
      final memory = memoryFrom(File('/proc/meminfo').readAsStringSync());
      if (memory != null) {
        _follow(memory.unwritten);
        final used = 1 - memory.available / memory.total;
        _tight = memoryIsTight(used, was: _tight);
        if (_tight) {
          unawaited(_reportMemory(used, memory.available));
        } else if (state.memory != null) {
          _publish((s) => s.copyWith(memory: () => null));
        }
      }
      _drives = drivesFromMounts(
        File('/proc/self/mounts').readAsStringSync(),
        removableDiskOf,
      );
      _publishDrives();
    } on FileSystemException {
      // Not a Linux this knows.
    }
  }

  Future<void> _reportMemory(double used, int available) async {
    if (_looking) return;
    _looking = true;
    ({String name, int bytes})? top;
    try {
      top = await Isolate.run(hungriestProgram);
    } on Object {
      // The warning alone, then.
    } finally {
      _looking = false;
    }
    if (!_tight) return;
    _publish(
      (s) => s.copyWith(
        memory: () => LiveActivity(
          id: 'memory',
          kind: LiveKind.memory,
          title: 'Memory almost full',
          detail: [
            '${formatBytes(available)} free',
            if (top != null) '${top.name} uses ${formatBytes(top.bytes)}',
          ].join(' · '),
          short: _percent(used),
          progress: used,
        ),
      ),
    );
  }

  // Drives

  LiveActivity _leaving(MountedDrive drive, double? progress) => LiveActivity(
    id: 'drive:${drive.disk}',
    kind: LiveKind.drive,
    title: drive.name,
    detail: 'Finishing up, don’t unplug it yet',
    short: 'Ejecting',
    progress: progress ?? 0,
  );

  /// Ejecting waits for what is still to be written, which can take minutes
  /// after a copy looks done.
  void _follow(int unwritten) {
    if (_ejecting.isEmpty || _unwrittenAtStart <= 0) return;
    for (final drive in _drives) {
      final now = _ejecting[drive.disk];
      if (now == null || now.state != LiveState.running) continue;
      _ejecting[drive.disk] = _leaving(
        drive,
        (1 - unwritten / _unwrittenAtStart).clamp(now.progress ?? 0, 0.99),
      );
    }
  }

  void _publishDrives() {
    final shown = [
      ..._ejecting.values,
      for (final drive in _drives)
        if (!_ejecting.containsKey(drive.disk))
          LiveActivity(
            id: 'drive:${drive.disk}',
            kind: LiveKind.drive,
            title: drive.name,
            detail: 'Eject it before you unplug it',
            path: drive.folder,
            actions: const [LiveAction.open, LiveAction.eject],
          ),
    ];
    if (!listEquals(shown, state.drives)) {
      _publish((s) => s.copyWith(drives: shown));
    }
  }

  Future<void> _eject(String disk) async {
    final drive = _drives.where((d) => d.disk == disk).firstOrNull;
    if (drive == null || _ejecting[disk]?.state == LiveState.running) {
      return;
    }
    _unwrittenAtStart =
        memoryFrom(File('/proc/meminfo').readAsStringSync())?.unwritten ?? 0;
    _ejecting[disk] = _leaving(drive, null);
    _publishDrives();
    // Faster steps than the sampler's while it writes.
    final steps = Timer.periodic(
      const Duration(milliseconds: 500),
      (_) => _sample(),
    );
    var error = '';
    try {
      for (final device in drive.devices) {
        final result = await Process.run('udisksctl', [
          'unmount',
          '-b',
          device,
        ]);
        if (result.exitCode != 0) {
          error = '${result.stderr}'.contains('busy')
              ? 'Something still uses it. Close its files and try again.'
              : 'It couldn’t be ejected';
          break;
        }
      }
      if (error.isEmpty) {
        // Card readers can't be switched off; unmounted is safe enough.
        await Process.run('udisksctl', ['power-off', '-b', '/dev/$disk']);
      }
    } on ProcessException {
      error = 'Ejecting needs udisks2';
    } finally {
      steps.cancel();
    }
    if (!ref.mounted) return;
    _ejecting[disk] = LiveActivity(
      id: 'drive:$disk',
      kind: LiveKind.drive,
      title: drive.name,
      detail: error.isEmpty ? 'Safe to unplug' : error,
      short: error.isEmpty ? 'Safe to unplug' : 'Busy',
      progress: 1,
      state: error.isEmpty ? LiveState.done : LiveState.failed,
      actions: const [LiveAction.dismiss],
    );
    _sample();
    _publishDrives();
    Timer(const Duration(seconds: 10), () {
      if (!ref.mounted) return;
      _ejecting.remove(disk);
      _publishDrives();
    });
  }

  void act(LiveActivity activity, LiveAction action) {
    final rest = activity.id.substring(activity.id.indexOf(':') + 1);
    switch (activity.kind) {
      case LiveKind.download:
        _downloads?.dismiss(rest);
      case LiveKind.job:
        final id = int.tryParse(rest);
        if (id == null) {
          // A notification's job; its app can't be asked anything.
          return;
        }
        switch (action) {
          case LiveAction.cancel:
            _jobs?.cancel(id);
          case LiveAction.pause:
            _jobs?.pause(id);
          case LiveAction.resume:
            _jobs?.resume(id);
          default:
            _jobs?.dismiss(id);
        }
      case LiveKind.drive:
        if (action == LiveAction.eject) {
          unawaited(_eject(rest));
        } else {
          _ejecting.remove(rest);
          _publishDrives();
        }
      case LiveKind.timer || LiveKind.microphone || LiveKind.memory:
        break;
    }
  }
}

// ---------------------------------------------------------------------------
// All of it

/// Scripts that show the volume as a notification mean a level, not a job.
final _level = RegExp(
  r'volume|brightness|backlight|battery|microphone',
  caseSensitive: false,
);

List<LiveActivity> notificationActivities(Iterable<DesktopNotification> all) =>
    [
      for (final n in all)
        if (n.hasProgress &&
            !n.transient &&
            n.progress < 100 &&
            !_level.hasMatch('${n.summary} ${n.appIcon} ${n.category}'))
          LiveActivity(
            id: 'job:notification-${n.id}',
            kind: LiveKind.job,
            title: n.summary.trim().isEmpty ? n.appName : n.summary.trim(),
            detail: n.body.trim().split('\n').first,
            short: _percent(n.progress.clamp(0, 100) / 100),
            progress: n.progress.clamp(0, 100) / 100,
            appId: n.desktopEntry.isNotEmpty ? n.desktopEntry : n.appName,
          ),
    ];

LiveActivity timerActivity(ShellTimer timer, DateTime now) {
  final name = timer.label.isEmpty
      ? '${spellDuration(timer.total)} timer'
      : timer.label;
  final left = formatCountdown(timer.remaining(now));
  return LiveActivity(
    id: 'timer:${timer.id}',
    kind: LiveKind.timer,
    title: name,
    detail: timer.rung
        ? 'Time’s up'
        : timer.paused
        ? '$left · Paused'
        : '$left left',
    short: timer.rung ? 'Time’s up' : left,
    progress: timer.rung ? 1 : timer.progress(now),
    state: timer.rung
        ? LiveState.done
        : timer.paused
        ? LiveState.paused
        : LiveState.running,
    actions: [
      LiveAction.addMinute,
      if (!timer.rung) timer.paused ? LiveAction.resume : LiveAction.pause,
      timer.rung ? LiveAction.dismiss : LiveAction.cancel,
    ],
  );
}

/// The kinds the user turned off.
final hiddenLiveKindsProvider = Provider<Set<LiveKind>>((ref) {
  final names = ref.watch(
    materialYouPreferencesProvider.select((p) => p.hiddenPills),
  );
  return {
    for (final kind in LiveKind.values)
      if (names.contains(kind.name)) kind,
  };
});

/// Everything going on, what matters most first.
final liveActivitiesProvider = Provider<List<LiveActivity>>((ref) {
  final hidden = ref.watch(hiddenLiveKindsProvider);
  bool shows(LiveKind kind) => !hidden.contains(kind);

  final timers = shows(LiveKind.timer)
      ? ref.watch(shellTimersProvider)
      : const <ShellTimer>[];
  if (timers.any((t) => !t.paused && !t.rung)) ref.watch(_secondsProvider);
  final now = DateTime.now();

  final sources = ref.watch(liveSourcesProvider);
  final jobs = <LiveActivity>[];
  if (shows(LiveKind.job)) {
    jobs
      ..addAll(sources.jobs)
      ..addAll(
        notificationActivities(
          ref
              .watch(desktopNotificationsProvider.select((s) => s.active))
              .values,
        ),
      );
    // An app that says it twice shows once, the way that says more.
    final said = {for (final job in jobs) normalizeAppId(job.appId)};
    for (final MapEntry(:key, value: signal)
        in ref.watch(unityLauncherSignalsProvider).entries) {
      final progress = signal.effectiveProgress;
      if (progress == null || said.contains(key)) continue;
      if (sources.downloads.isNotEmpty && _browser.hasMatch(key)) continue;
      jobs.add(
        LiveActivity(
          id: 'job:app-$key',
          kind: LiveKind.job,
          title: _appName(key),
          detail: 'Working',
          short: _percent(progress),
          progress: progress,
          appId: key,
        ),
      );
    }
  }

  final microphone = shows(LiveKind.microphone)
      ? ref.watch(microphonesProvider)
      : null;
  final listeners = {
    for (final r in microphone?.recordings ?? const <AppAudioStream>[])
      if (r.name.trim().isNotEmpty) r.name.trim(),
  };

  final running = [for (final t in timers) timerActivity(t, now)];
  final memory = sources.memory;
  return List.unmodifiable([
    for (final t in running)
      if (t.state == LiveState.done) t,
    if (shows(LiveKind.download)) ...sources.downloads,
    ...jobs,
    for (final t in running)
      if (t.state != LiveState.done) t,
    if (memory != null && shows(LiveKind.memory)) memory,
    if (shows(LiveKind.drive)) ...sources.drives,
    if (microphone != null && microphone.recordings.isNotEmpty)
      LiveActivity(
        id: 'microphone',
        kind: LiveKind.microphone,
        title: microphone.muted ? 'Microphone muted' : 'Microphone in use',
        detail: listeners.isEmpty
            ? 'An app is listening'
            : listeners.join(', '),
        state: microphone.muted ? LiveState.paused : LiveState.running,
        actions: [microphone.muted ? LiveAction.unmute : LiveAction.mute],
      ),
  ]);
});

final _browser = RegExp('firefox|chrom|brave|vivaldi|edge|opera|zen|librewolf');

String _appName(String id) {
  final last = id.split('.').last;
  return last.isEmpty ? 'App' : last[0].toUpperCase() + last.substring(1);
}

/// Does what one of an activity's buttons says.
void runLiveAction(WidgetRef ref, LiveActivity activity, LiveAction action) {
  switch (action) {
    case LiveAction.open:
      ref.read(denialBridgeProvider).launchApplication([
        'xdg-open',
        activity.path,
      ]);
      return;
    case LiveAction.showInFolder:
      unawaited(showInFolder(ref.read, activity.path));
      return;
    default:
      break;
  }
  switch (activity.kind) {
    case LiveKind.microphone:
      ref
          .read(microphonesProvider.notifier)
          .setMuted(action == LiveAction.mute);
    case LiveKind.timer:
      final id = int.parse(activity.id.substring('timer:'.length));
      final timers = ref.read(shellTimersProvider.notifier);
      final now = DateTime.now();
      switch (action) {
        case LiveAction.addMinute:
          timers.change(id, (t) => t.addMinute(now));
        case LiveAction.pause:
          timers.change(id, (t) => t.pause(now));
        case LiveAction.resume:
          timers.change(id, (t) => t.resume(now));
        default:
          timers.remove(id);
      }
    default:
      ref.read(liveSourcesProvider.notifier).act(activity, action);
  }
}
