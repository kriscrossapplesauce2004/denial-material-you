import 'dart:io';

/// A drive the user plugged in and that is mounted.
final class MountedDrive {
  const MountedDrive({
    required this.name,
    required this.disk,
    required this.devices,
    required this.folder,
  });

  final String name;

  /// The whole drive, such as `sdb`.
  final String disk;

  /// Its mounted partitions, such as `/dev/sdb1`.
  final List<String> devices;
  final String folder;
}

String _unescape(String field) => field.replaceAllMapped(
  RegExp(r'\\([0-7]{3})'),
  (m) => String.fromCharCode(int.parse(m[1]!, radix: 8)),
);

/// The USB sticks and cards in the text of `/proc/self/mounts`. [diskOf] names
/// the drive a device is on, or null when it is built in.
List<MountedDrive> drivesFromMounts(
  String mounts,
  String? Function(String device) diskOf,
) {
  final drives = <String, MountedDrive>{};
  for (final line in mounts.split('\n')) {
    final fields = line.split(' ');
    if (fields.length < 2 || !fields[0].startsWith('/dev/')) continue;
    final folder = _unescape(fields[1]);
    if (!folder.startsWith('/run/media/') && !folder.startsWith('/media/')) {
      continue;
    }
    final disk = diskOf(fields[0]);
    if (disk == null) continue;
    final known = drives[disk];
    final device = _unescape(fields[0]);
    if (known != null && known.devices.contains(device)) continue;
    drives[disk] = MountedDrive(
      name: known?.name ?? folder.substring(folder.lastIndexOf('/') + 1),
      disk: disk,
      devices: [...?known?.devices, device],
      folder: known?.folder ?? folder,
    );
  }
  return drives.values.toList();
}

/// The drive behind `/dev/sdb1` when it hangs on USB or is a memory card.
String? removableDiskOf(String device) {
  try {
    // Encrypted drives are a device on top of the drive; look below it.
    var name = File(device).resolveSymbolicLinksSync().split('/').last;
    final below = Directory('/sys/class/block/$name/slaves');
    if (below.existsSync()) {
      final under = below.listSync();
      if (under.isNotEmpty) name = under.first.path.split('/').last;
    }
    final path = Directory('/sys/class/block/$name').resolveSymbolicLinksSync();
    if (!path.contains('/usb') && !path.contains('/mmc_host/')) return null;
    final after = path.split('/block/').last.split('/');
    return after.first;
  } on FileSystemException {
    return null;
  }
}

/// From the text of `/proc/meminfo`, in bytes.
({int total, int available, int unwritten})? memoryFrom(String meminfo) {
  int? read(String key) {
    final match = RegExp(
      '^$key:\\s+(\\d+) kB',
      multiLine: true,
    ).firstMatch(meminfo);
    return match == null ? null : int.parse(match[1]!) * 1024;
  }

  final total = read('MemTotal'), available = read('MemAvailable');
  if (total == null || available == null || total <= 0) return null;
  return (
    total: total,
    available: available,
    unwritten: (read('Dirty') ?? 0) + (read('Writeback') ?? 0),
  );
}

/// Tells when to warn, and holds on so the pill doesn't flicker.
bool memoryIsTight(double used, {required bool was}) =>
    used >= (was ? 0.88 : 0.93);

/// The program that uses the most memory, adding up its processes.
({String name, int bytes})? hungriestProgram([String proc = '/proc']) {
  final sums = <String, int>{};
  for (final entry in Directory(proc).listSync(followLinks: false)) {
    if (int.tryParse(entry.path.split('/').last) == null) continue;
    try {
      final status = File('${entry.path}/status').readAsStringSync();
      final name = RegExp(
        r'^Name:\s+(.+)$',
        multiLine: true,
      ).firstMatch(status);
      // Only what is the process's own, so shared pages don't count twice.
      final own = RegExp(
        r'^RssAnon:\s+(\d+) kB',
        multiLine: true,
      ).firstMatch(status);
      if (name == null || own == null) continue;
      sums.update(
        name[1]!,
        (sum) => sum + int.parse(own[1]!) * 1024,
        ifAbsent: () => int.parse(own[1]!) * 1024,
      );
    } on FileSystemException {
      continue;
    }
  }
  if (sums.isEmpty) return null;
  final top = sums.entries.reduce((a, b) => b.value > a.value ? b : a);
  return (name: top.key, bytes: top.value);
}
