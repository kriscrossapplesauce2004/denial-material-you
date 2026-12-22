import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:denial_material_you/src/live/download_watch.dart';
import 'package:denial_material_you/src/live/job_bus.dart';
import 'package:denial_material_you/src/live/live_activity.dart';
import 'package:denial_material_you/src/live/machine_watch.dart';
import 'package:denial_material_you/src/live/shell_timer.dart';
import 'package:denial_material_you/src/omnibox/omnibox_router.dart';
import 'package:test/test.dart';

Future<void> _until(bool Function() ready) async {
  for (var i = 0; i < 100 && !ready(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  expect(ready(), isTrue, reason: 'it took too long');
}

void main() {
  group('Timers', () {
    test('are read the way people type them', () {
      (int, String)? read(String q) {
        final timer = parseTimerQuery(q);
        return timer == null ? null : (timer.duration.inSeconds, timer.label);
      }

      expect(read('timer 5m'), (300, ''));
      expect(read('timer 5'), (300, ''));
      expect(read('5 min timer'), (300, ''));
      expect(read('timer 10 min Tea'), (600, 'Tea'));
      expect(read('timer for 1h 30m bread'), (5400, 'bread'));
      expect(read('timer 1h30m'), (5400, ''));
      expect(read('timer 90s'), (90, ''));
      expect(read('Timer 1.5 hours'), (5400, ''));
      expect(read('timer 3 minutes for eggs'), (180, 'eggs'));
      expect(read('pomodoro'), (1500, 'Focus'));
      expect(read('timer'), isNull);
      expect(read('timer 0'), isNull);
      expect(read('timer 99h'), isNull);
      expect(read('timers'), isNull);
      expect(read('egg timer'), isNull);
      expect(read('5 min'), isNull);
    });

    test('come first in the launcher', () {
      final first = OmniboxRouter().query('timer 5m tea').results.first;
      expect(first.title, 'Start a timer for 5 minutes');
      expect(first.command!.id, 'timer:300:tea');
    });

    test('pause, go on and get longer', () {
      final start = DateTime(2026);
      final timer = ShellTimer(
        id: 1,
        label: '',
        total: const Duration(minutes: 4),
        endsAt: start.add(const Duration(minutes: 4)),
      );
      final later = start.add(const Duration(minutes: 1));
      expect(timer.progress(later), 0.75);
      final paused = timer.pause(later);
      final muchLater = start.add(const Duration(hours: 1));
      expect(paused.remaining(muchLater), const Duration(minutes: 3));
      final on = paused.resume(muchLater);
      expect(on.endsAt, muchLater.add(const Duration(minutes: 3)));
      expect(on.addMinute(muchLater).progress(muchLater), 1);
      final kept = timersFromJson(jsonEncodeTimers([on.toJson()])).single;
      expect(kept.endsAt, on.endsAt);
      expect(timersFromJson('nonsense'), isEmpty);
    });

    test('count down to zero, not past it', () {
      expect(formatCountdown(const Duration(minutes: 5)), '5:00');
      expect(formatCountdown(const Duration(milliseconds: 1)), '0:01');
      expect(formatCountdown(const Duration(seconds: -3)), '0:00');
      expect(
        formatCountdown(const Duration(minutes: 64, seconds: 9)),
        '1:04:09',
      );
    });
  });

  test('sizes and times are short to read', () {
    expect(formatBytes(999), '999 B');
    expect(formatBytes(3200000), '3.2 MB');
    expect(formatBytes(120000000), '120 MB');
    expect(formatBytes(999999), '1.0 MB');
    expect(
      transferDetail(done: 40000000, total: 120000000, speed: 3200000),
      '40.0 of 120 MB · 3.2 MB/s · 25 s left',
    );
    expect(transferDetail(done: 40000000, paused: true), '40.0 MB · Paused');
    expect(formatTimeLeft(const Duration(minutes: 90)), '1 h 30 min left');
  });

  group('Downloads', () {
    late Directory folder;
    late DateTime now;
    late DownloadWatch watch;
    DownloadFacts? facts;
    setUp(() {
      folder = Directory.systemTemp.createTempSync('dmy-downloads');
      now = DateTime.now();
      facts = null;
      watch = DownloadWatch(
        folder: folder.path,
        facts: (_) async => facts,
        onChanged: () {},
        clock: () => now,
      );
    });
    tearDown(() {
      watch.dispose();
      folder.deleteSync(recursive: true);
    });
    File file(String name) => File('${folder.path}/$name');
    Future<void> second() {
      now = now.add(const Duration(seconds: 1));
      return watch.scan();
    }

    test('fill up, and end as the finished file', () async {
      file('a.zip.part').writeAsBytesSync(List.filled(100, 0));
      await watch.scan();
      expect(watch.downloads, isEmpty, reason: 'it may be an old leftover');
      facts = (total: 1000, target: '${folder.path}/a.zip');
      file('a.zip.part').writeAsBytesSync(List.filled(350, 0));
      await second();
      final download = watch.downloads.single;
      expect(download.progress, 0.35);
      expect(download.speed, 250);
      expect(download.title, 'a.zip');
      file('a.zip.part').renameSync('${folder.path}/a.zip');
      await second();
      expect(watch.downloads.single.done, isTrue);
      expect(watch.downloads.single.target, '${folder.path}/a.zip');
      now = now.add(DownloadWatch.linger);
      await second();
      expect(watch.downloads, isEmpty);
    });

    test('follow Chromium when it renames the file midway', () async {
      file('Unconfirmed 12.crdownload').writeAsBytesSync([1]);
      await watch.scan();
      file('Unconfirmed 12.crdownload').writeAsBytesSync([1, 2]);
      await second();
      expect(watch.downloads.single.title, 'Download');
      file('Unconfirmed 12.crdownload')
          .renameSync('${folder.path}/b.iso.crdownload');
      await second();
      expect(watch.downloads.single.title, 'b.iso');
      file('b.iso.crdownload').renameSync('${folder.path}/b.iso');
      await second();
      expect(watch.downloads.single.done, isTrue);
    });

    test('just go when they are cancelled', () async {
      file('c.part').writeAsBytesSync([1]);
      await watch.scan();
      file('c.part').writeAsBytesSync([1, 2]);
      await second();
      expect(watch.downloads, hasLength(1));
      file('c.part').deleteSync();
      await second();
      expect(watch.downloads, isEmpty);
    });

    test('say so when they stop getting anywhere', () async {
      file('d.part').writeAsBytesSync([1]);
      await watch.scan();
      file('d.part').writeAsBytesSync([1, 2]);
      await second();
      now = now.add(const Duration(seconds: 10));
      await second();
      expect(watch.downloads.single.stalled, isTrue);
      now = now.add(const Duration(minutes: 6));
      await second();
      expect(watch.downloads, isEmpty);
    });

    test('Firefox knows the size', () async {
      final profile = Directory('${folder.path}/.mozilla/firefox/x.default')
        ..createSync(recursive: true);
      final part = '${folder.path}/e.AbC12.zip.part';
      File('${profile.path}/downloads.json').writeAsStringSync(
        jsonEncode({
          'list': [
            {
              'source': {'url': 'https://example.org'},
              'target': '${folder.path}/other.zip',
              'totalBytes': 5,
            },
            {
              'source': {'url': 'https://example.org'},
              'target': {'path': '${folder.path}/e.zip', 'partFilePath': part},
              'totalBytes': 4096,
            },
          ],
        }),
      );
      final known = await BrowserDownloadFacts(folder.path)(part);
      expect(known, (total: 4096, target: '${folder.path}/e.zip'));
      expect(await BrowserDownloadFacts(folder.path)('/nope.part'), isNull);
    });

    final sqlite = Process.runSync('which', ['sqlite3']).exitCode == 0;
    test('Chromium knows the size, locked or not', () async {
      final profile = Directory('${folder.path}/.config/chromium/Default')
        ..createSync(recursive: true);
      final part = "${folder.path}/it's.crdownload";
      final quoted = part.replaceAll("'", "''");
      final made = Process.runSync('sqlite3', [
        '${profile.path}/History',
        'CREATE TABLE downloads (id INTEGER PRIMARY KEY, current_path, '
            'target_path, total_bytes INTEGER); '
            "INSERT INTO downloads VALUES (1, '$quoted', '/x/y|z.iso', 77);",
      ]);
      expect(made.exitCode, 0);
      // Holds the lock Chromium does.
      final lock = await Process.start('sqlite3', ['${profile.path}/History']);
      lock.stdin.writeln('BEGIN EXCLUSIVE; SELECT 1;');
      await lock.stdout.first;
      final known = await BrowserDownloadFacts(folder.path)(part);
      lock.kill();
      expect(known, (total: 77, target: '/x/y|z.iso'));
    }, skip: sqlite ? false : 'needs sqlite3');
  });

  group('Drives and memory', () {
    test('only what is plugged in counts', () {
      final drives = drivesFromMounts(
        '/dev/nvme0n1p2 / ext4 rw 0 0\n'
        r'/dev/sdb1 /run/media/me/My\040Stick vfat rw 0 0'
        '\n/dev/sdb2 /run/media/me/Second ext4 rw 0 0\n'
        '/dev/sda1 /run/media/me/Inside ext4 rw 0 0\n'
        'tmpfs /run/media/x tmpfs rw 0 0\n',
        (device) => device.startsWith('/dev/sdb') ? 'sdb' : null,
      );
      expect(drives.single.name, 'My Stick');
      expect(drives.single.devices, ['/dev/sdb1', '/dev/sdb2']);
    });

    test('memory is read, and warns without flickering', () {
      final memory = memoryFrom(
        'MemTotal: 1000 kB\nMemFree: 10 kB\nMemAvailable: 50 kB\n'
        'Dirty: 7 kB\nWriteback: 3 kB\n',
      )!;
      expect(memory.available, 50 * 1024);
      expect(memory.unwritten, 10 * 1024);
      expect(memoryIsTight(0.95, was: false), isTrue);
      expect(memoryIsTight(0.90, was: false), isFalse);
      expect(memoryIsTight(0.90, was: true), isTrue);
      expect(hungriestProgram(), isNotNull);
    }, testOn: 'linux');
  });

  group('Jobs over D-Bus', () {
    late Process daemon;
    late DBusAddress address;
    late JobBus bus;
    late DBusClient app;
    final heard = <LauncherUpdate>[];
    final gone = <String>[];
    setUp(() async {
      heard.clear();
      gone.clear();
      daemon = await Process.start('dbus-daemon', [
        '--session',
        '--nofork',
        '--print-address',
      ]);
      address = DBusAddress(
        await daemon.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .first,
      );
      bus = JobBus(
        client: DBusClient(address),
        onJobs: () {},
        onLauncher: heard.add,
        onLauncherGone: gone.add,
      );
      await bus.start();
      app = DBusClient(address);
    });
    tearDown(() async {
      await app.close();
      await bus.dispose();
      daemon.kill();
    });

    test('a KDE app finds the server, reports, and is asked to stop', () async {
      final server = DBusRemoteObject(
        app,
        name: 'org.kde.kuiserver',
        path: DBusObjectPath('/JobViewServer'),
      );
      // What KIO checks before it trusts a desktop with its jobs.
      final node = await server.introspect();
      expect(
        node.interfaces.map((i) => i.name),
        contains('org.kde.JobViewServerV2'),
      );
      final required = await server.callMethod(
        'org.kde.kuiserver',
        'requiresJobTracker',
        [],
        replySignature: DBusSignature('b'),
      );
      expect(required.values.single.asBoolean(), isFalse);

      final reply = await server.callMethod(
        'org.kde.JobViewServerV2',
        'requestView',
        [
          const DBusString('org.kde.dolphin'),
          const DBusInt32(3),
          DBusDict.stringVariant(const {'title': DBusString('Copying')}),
        ],
        replySignature: DBusSignature('o'),
      );
      final view = DBusRemoteObject(
        app,
        name: 'org.kde.JobViewServer',
        path: reply.values.single.asObjectPath(),
      );
      await view.callMethod('org.kde.JobViewV3', 'update', [
        DBusDict.stringVariant(const {
          'processedBytes': DBusUint64(25),
          'totalBytes': DBusUint64(100),
          'speed': DBusUint64(5),
        }),
      ]);
      final job = bus.jobs.single;
      expect(job.title, 'Copying');
      expect(job.progress, 0.25);
      expect(job.canPause && job.canCancel, isTrue);

      final asked = DBusRemoteObjectSignalStream(
        object: view,
        interface: 'org.kde.JobViewV3',
        name: 'cancelRequested',
      ).first;
      // Lets the subscription reach the bus.
      await app.getId();
      bus.cancel(job.id);
      await asked.timeout(const Duration(seconds: 2));
      await view.callMethod('org.kde.JobViewV3', 'terminate', [
        const DBusUint32(1),
        const DBusString(''),
        DBusDict.stringVariant(const {}),
      ]);
      expect(bus.jobs, isEmpty);
    });

    test('a job whose app dies does not run for ever', () async {
      await app.callMethod(
        destination: 'org.kde.JobViewServer',
        path: DBusObjectPath('/JobViewServer'),
        interface: 'org.kde.JobViewServerV2',
        name: 'requestView',
        values: [
          const DBusString('x'),
          const DBusInt32(0),
          DBusDict.stringVariant(const {}),
        ],
      );
      expect(bus.jobs.single.finished, isFalse);
      await app.close();
      await _until(() => bus.jobs.single.finished);
      expect(bus.jobs.single.error, isNotEmpty);
    });

    test('an app puts a bar on its icon', () async {
      final entry = DBusObject(DBusObjectPath('/entry'));
      await app.registerObject(entry);
      await entry.emitSignal('com.canonical.Unity.LauncherEntry', 'Update', [
        const DBusString('application://org.gnome.Nautilus.desktop'),
        DBusDict.stringVariant(const {
          'progress': DBusDouble(0.4),
          'progress-visible': DBusBoolean(true),
          'count': DBusInt64(2),
        }),
      ]);
      await _until(() => heard.isNotEmpty);
      expect(heard.single.appId, 'org.gnome.Nautilus.desktop');
      expect(heard.single.progress, 0.4);
      expect(heard.single.countVisible, isNull);
      await app.close();
      await _until(() => gone.isNotEmpty);
    });
  }, skip: File('/usr/bin/dbus-daemon').existsSync() ? false : 'needs D-Bus');
}
