import 'dart:async';

import 'package:dbus/dbus.dart';

/// Unity's way for an app to put a bar and a number on its icon. Nautilus,
/// Thunderbird and many others still send it.
const _launcherInterface = 'com.canonical.Unity.LauncherEntry';

/// What KDE's apps talk to about copies, archives and other work.
const _serverInterface = 'org.kde.JobViewServerV2';
const _viewInterface = 'org.kde.JobViewV3';
const _kuiserver = 'org.kde.kuiserver';

/// What an app said about its icon.
typedef LauncherUpdate = ({
  String appId,
  double? progress,
  bool? progressVisible,
  int? count,
  bool? countVisible,
  bool? urgent,
});

/// One job of a KDE app.
final class AppJob {
  AppJob({
    required this.id,
    required this.appId,
    required this.canCancel,
    required this.canPause,
  });

  final int id;
  final String appId;
  final bool canCancel;
  final bool canPause;

  String title = '';
  String message = '';
  String target = '';
  int? percent;
  int done = 0;
  int total = 0;
  int doneFiles = 0;
  int totalFiles = 0;
  double speed = 0;
  bool paused = false;
  bool finished = false;
  String error = '';

  double? get progress {
    if (finished && error.isEmpty) return 1;
    if (total > 0) return (done / total).clamp(0.0, 1.0);
    final percent = this.percent;
    if (percent != null && percent > 0) return (percent / 100).clamp(0.0, 1.0);
    if (totalFiles > 0) return (doneFiles / totalFiles).clamp(0.0, 1.0);
    return null;
  }

  void apply(Map<String, DBusValue> update) {
    for (final MapEntry(:key, :value) in update.entries) {
      final v = value is DBusVariant ? value.value : value;
      switch (key) {
        case 'title':
          title = _text(v);
        case 'infoMessage':
          message = _text(v);
        case 'destUrl':
          target = _text(v);
        case 'percent':
          percent = _number(v);
        case 'processedBytes':
          done = _number(v) ?? done;
        case 'totalBytes':
          total = _number(v) ?? total;
        case 'processedFiles':
          doneFiles = _number(v) ?? doneFiles;
        case 'totalFiles':
          totalFiles = _number(v) ?? totalFiles;
        case 'speed':
          speed = (_number(v) ?? 0).toDouble();
        case 'suspended':
          paused = v is DBusBoolean && v.value;
      }
    }
  }
}

String _text(DBusValue value) => value is DBusString ? value.value : '';

int? _number(DBusValue value) => switch (value.toNative()) {
  final int n => n,
  final double n => n.round(),
  _ => null,
};

DBusValue _open(DBusValue value) => value is DBusVariant ? value.value : value;

LauncherUpdate? launcherUpdateFrom(List<DBusValue> values) {
  if (values.length < 2 || values[0] is! DBusString || values[1] is! DBusDict) {
    return null;
  }
  final app = values[0].asString().replaceFirst('application://', '');
  if (app.isEmpty) return null;
  final fields = {
    for (final MapEntry(:key, :value) in values[1].asDict().entries)
      if (key is DBusString) key.value: _open(value),
  };
  bool? flag(String key) => switch (fields[key]) {
    DBusBoolean(:final value) => value,
    _ => null,
  };
  final progress = fields['progress'];
  final count = fields['count'];
  return (
    appId: app,
    progress: progress is DBusDouble ? progress.value : null,
    progressVisible: flag('progress-visible'),
    count: count == null ? null : _number(count),
    countVisible: flag('count-visible'),
    urgent: flag('urgent'),
  );
}

class JobBus {
  JobBus({
    required this.onJobs,
    required this.onLauncher,
    required this.onLauncherGone,
    DBusClient? client,
  }) : _client = client ?? DBusClient.session();

  final DBusClient _client;
  final void Function() onJobs;
  final void Function(LauncherUpdate update) onLauncher;
  final void Function(String appId) onLauncherGone;

  /// How long a finished job stays.
  static const linger = Duration(seconds: 8);

  final _views = <int, _JobView>{};
  final _launcherSenders = <String, Set<String>>{};
  final _subscriptions = <StreamSubscription<Object?>>[];
  var _next = 1;
  var _disposed = false;

  List<AppJob> get jobs => [for (final view in _views.values) view.job];

  Future<void> start() async {
    try {
      _subscriptions
        ..add(
          DBusSignalStream(
            _client,
            interface: _launcherInterface,
            name: 'Update',
          ).listen((signal) {
            final update = launcherUpdateFrom(signal.values);
            if (update == null) return;
            final sender = signal.sender;
            if (sender != null) {
              (_launcherSenders[sender] ??= {}).add(update.appId);
            }
            onLauncher(update);
          }, onError: (Object _) {}),
        )
        ..add(
          _client.nameOwnerChanged.listen((change) {
            if (change.newOwner == null) _senderGone(change.name);
          }, onError: (Object _) {}),
        );
      await _client.registerObject(_JobServer(this));
      // Waits its turn while something else has them, such as the shell this
      // one is about to replace. KDE's apps use both names.
      await _client.requestName(_kuiserver);
      await _client.requestName('org.kde.JobViewServer');
    } on Object {
      // No session bus: only what doesn't need one shows.
    }
  }

  void _senderGone(String sender) {
    for (final app in _launcherSenders.remove(sender) ?? const <String>{}) {
      onLauncherGone(app);
    }
    for (final view in [..._views.values]) {
      if (view.owner == sender && !view.job.finished) {
        _finish(view, error: 'The app closed');
      }
    }
  }

  Future<DBusObjectPath> _request(
    String owner,
    String appId,
    int capabilities,
    Map<String, DBusValue> hints,
  ) async {
    final id = _next++;
    final view = _JobView(
      this,
      owner,
      AppJob(
        id: id,
        appId: appId,
        canCancel: capabilities & 1 != 0,
        canPause: capabilities & 2 != 0,
      )..apply(hints),
    );
    _views[id] = view;
    await _client.registerObject(view);
    onJobs();
    return view.path;
  }

  void _finish(_JobView view, {String error = ''}) {
    view.job
      ..finished = true
      ..speed = 0
      ..error = error;
    onJobs();
    Timer(linger, () => dismiss(view.job.id));
  }

  void dismiss(int id) {
    final view = _views.remove(id);
    if (view == null || _disposed) return;
    unawaited(_client.unregisterObject(view));
    onJobs();
  }

  void cancel(int id) => _ask(id, 'cancelRequested');
  void pause(int id) => _ask(id, 'suspendRequested');
  void resume(int id) => _ask(id, 'resumeRequested');

  void _ask(int id, String signal) {
    final view = _views[id];
    if (view == null || view.job.finished) return;
    unawaited(view.emitSignal(_viewInterface, signal));
  }

  Future<void> dispose() async {
    _disposed = true;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _client.close();
  }
}

DBusIntrospectArgument _arg(String type, String name, {bool out = false}) =>
    DBusIntrospectArgument(
      DBusSignature(type),
      out ? DBusArgumentDirection.out : DBusArgumentDirection.in_,
      name: name,
    );

class _JobServer extends DBusObject {
  _JobServer(this.bus) : super(DBusObjectPath('/JobViewServer'));
  final JobBus bus;

  // KDE's apps read this to decide whether they need a window of their own.
  @override
  List<DBusIntrospectInterface> introspect() => [
    DBusIntrospectInterface(
      _serverInterface,
      methods: [
        DBusIntrospectMethod(
          'requestView',
          args: [
            _arg('s', 'desktopEntry'),
            _arg('i', 'capabilities'),
            _arg('a{sv}', 'hints'),
            _arg('o', 'trackerPath', out: true),
          ],
        ),
      ],
    ),
    DBusIntrospectInterface(
      _kuiserver,
      methods: [
        DBusIntrospectMethod(
          'requiresJobTracker',
          args: [_arg('b', 'required', out: true)],
        ),
      ],
    ),
  ];

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    switch ((call.interface, call.name)) {
      case (_kuiserver, 'requiresJobTracker'):
        return DBusMethodSuccessResponse([const DBusBoolean(false)]);
      case (_serverInterface, 'requestView'):
        if (call.signature != DBusSignature('sia{sv}')) {
          return DBusMethodErrorResponse.invalidArgs();
        }
        final path = await bus._request(
          call.sender ?? '',
          call.values[0].asString(),
          call.values[1].asInt32(),
          call.values[2].asStringVariantDict(),
        );
        return DBusMethodSuccessResponse([path]);
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }
}

class _JobView extends DBusObject {
  _JobView(this.bus, this.owner, this.job)
    : super(DBusObjectPath('/org/denial/MaterialYou/jobs/Job${job.id}'));

  final JobBus bus;
  final String owner;
  final AppJob job;

  @override
  List<DBusIntrospectInterface> introspect() => [
    DBusIntrospectInterface(
      _viewInterface,
      methods: [
        DBusIntrospectMethod('update', args: [_arg('a{sv}', 'properties')]),
        DBusIntrospectMethod(
          'terminate',
          args: [
            _arg('u', 'errorCode'),
            _arg('s', 'errorMessage'),
            _arg('a{sv}', 'hints'),
          ],
        ),
      ],
      signals: [
        DBusIntrospectSignal('cancelRequested'),
        DBusIntrospectSignal('suspendRequested'),
        DBusIntrospectSignal('resumeRequested'),
      ],
    ),
  ];

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    // Another program has no business with this job.
    if (call.interface != _viewInterface || call.sender != owner) {
      return DBusMethodErrorResponse.unknownMethod();
    }
    switch (call.name) {
      case 'update' when call.signature == DBusSignature('a{sv}'):
        job.apply(call.values[0].asStringVariantDict());
        bus.onJobs();
        return DBusMethodSuccessResponse();
      case 'terminate' when call.signature == DBusSignature('usa{sv}'):
        // 1 is what a job the user cancelled ends with.
        final code = call.values[0].asUint32();
        if (code == 1) {
          bus.dismiss(job.id);
        } else {
          final message = call.values[1].asString();
          bus._finish(
            this,
            error: code == 0
                ? ''
                : message.isEmpty
                ? 'Something went wrong'
                : message,
          );
        }
        return DBusMethodSuccessResponse();
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }
}
