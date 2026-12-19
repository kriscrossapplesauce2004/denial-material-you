import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/theme.dart';
import '../widgets/expressive_shape.dart';
import '../widgets/flyout.dart';
import '../widgets/menu.dart';
import '../widgets/motion.dart';
import 'clock_math.dart';

String? _xdgDataRoot() {
  final env = Platform.environment;
  final dataHome = env['XDG_DATA_HOME'];
  if (dataHome != null && dataHome.startsWith('/')) return dataHome;
  final home = env['HOME'];
  if (home != null && home.startsWith('/')) return '$home/.local/share';
  return null;
}

/// Writable local calendar file stored inside XDG calendars so quick-added
/// events persist locally and interoperate with standard `.ics` tools.
String? localEditableCalendarPath() {
  final root = _xdgDataRoot();
  return root == null ? null : '$root/calendars/denial-local.ics';
}

/// Scans local XDG `.ics` calendars (`$XDG_DATA_HOME/calendars/**/*.ics` and
/// `~/.local/share/evolution/calendar/`) asynchronously — zero cloud bloat.
final localCalendarEventsProvider = FutureProvider<List<LocalCalendarEvent>>((
  ref,
) async {
  final dataRoot = _xdgDataRoot();
  if (dataRoot == null) return const [];

  final dirs = [
    Directory('$dataRoot/calendars'),
    Directory('$dataRoot/evolution/calendar'),
  ];
  final events = <LocalCalendarEvent>[];
  for (final dir in dirs) {
    if (!await dir.exists()) continue;
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is! File || !entity.path.toLowerCase().endsWith('.ics')) {
        continue;
      }
      try {
        final raw = await entity.readAsString();
        final baseName = entity.uri.pathSegments.last.replaceFirst(
          RegExp(r'\.ics$', caseSensitive: false),
          '',
        );
        events.addAll(
          parseIcsContent(
            raw,
            calendarName: baseName == 'denial-local' ? 'Personal' : baseName,
            sourcePath: entity.path,
          ),
        );
      } on FileSystemException {
        continue;
      }
    }
  }
  events.sort((a, b) => a.start.compareTo(b.start));
  return List.unmodifiable(events);
});

Future<bool> _saveLocalCalendarEvent(LocalCalendarEvent event) async {
  final path = localEditableCalendarPath();
  if (path == null) return false;
  try {
    final file = File(path);
    await file.parent.create(recursive: true);
    final existing = await file.exists() ? await file.readAsString() : '';
    final updated = insertVEventIntoIcs(existing, event);
    await file.writeAsString(updated);
    return true;
  } on FileSystemException {
    return false;
  }
}

Future<bool> _deleteLocalCalendarEvent(LocalCalendarEvent event) async {
  final path = event.sourcePath;
  if (path.isEmpty) return false;
  try {
    final file = File(path);
    if (!await file.exists()) return false;
    final existing = await file.readAsString();
    final updated = removeVEventFromIcs(existing, event.uid);
    await file.writeAsString(updated);
    return true;
  } on FileSystemException {
    return false;
  }
}

const monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const _fullWeekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

enum _CalendarPage { calendar, addEvent }

/// Googlebook OS Calendar & local agenda flyout opened from the top-left
/// clock (`design/gbos/` & `design/googlebook-oct/6.jpg` / `1.jpg`):
/// - Solid `sys.panel` sheet (`408 px` wide, `32 px` corners)
/// - Crisp date header with ISO week / Today quick-return & `+` composer pill
/// - Solid `sys.control` 6-week month grid with interactive Month/Year picker,
///   keyboard & scroll-wheel navigation, and multi-dot event indicators
/// - Solid `sys.control` Agenda / "Up next" card with color-coded all-day
///   stadium pills, timed cards, multi-day spans, expandable details, and
///   expressive `cookie12` empty state
class CalendarPanel extends ConsumerStatefulWidget {
  const CalendarPanel({this.handle, super.key});

  final FlyoutHandle? handle;

  @override
  ConsumerState<CalendarPanel> createState() => _CalendarPanelState();
}

class _CalendarPanelState extends ConsumerState<CalendarPanel> {
  var _page = _CalendarPage.calendar;
  var _pageSlideDir = 1.0;
  DateTime? _month;
  DateTime? _selected;
  var _monthSlideDir = 0.0;
  var _monthTransitionId = 0;
  var _pickerOpen = false;
  var _pickerYear = DateTime.now().year;

  DateTime _currentMonth(DateTime now) =>
      _month ?? DateTime(now.year, now.month);

  DateTime _currentSelected(DateTime now) =>
      _selected ?? DateTime(now.year, now.month, now.day);

  void _go(_CalendarPage next) {
    if (next == _page) return;
    setState(() {
      _pageSlideDir = next == _CalendarPage.calendar ? -1.0 : 1.0;
      _page = next;
    });
  }

  void _shiftMonth(DateTime now, int delta) {
    final m = _currentMonth(now);
    setState(() {
      _month = DateTime(m.year, m.month + delta);
      _monthSlideDir = delta >= 0 ? 1.0 : -1.0;
      _monthTransitionId++;
    });
  }

  void _jumpToMonth(int year, int month) {
    final current = _month ?? DateTime.now();
    final forward = (year * 12 + month) >= (current.year * 12 + current.month);
    setState(() {
      _month = DateTime(year, month);
      _pickerOpen = false;
      _monthSlideDir = forward ? 1.0 : -1.0;
      _monthTransitionId++;
    });
  }

  void _selectDay(DateTime date) {
    final current = _month ?? DateTime(date.year, date.month);
    final changingMonth =
        current.year != date.year || current.month != date.month;
    setState(() {
      _selected = DateTime(date.year, date.month, date.day);
      if (changingMonth) {
        _monthSlideDir = date.isAfter(current) ? 1.0 : -1.0;
        _monthTransitionId++;
      }
      _month = DateTime(date.year, date.month);
    });
  }

  void _stepDay(DateTime now, int deltaDays) {
    final cur = _currentSelected(now);
    _selectDay(DateTime(cur.year, cur.month, cur.day + deltaDays));
  }

  void _resetToToday(DateTime now) {
    setState(() {
      _month = DateTime(now.year, now.month);
      _selected = DateTime(now.year, now.month, now.day);
      _pickerOpen = false;
      _monthSlideDir = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final now = ref.watch(services.clock).value ?? DateTime.now();
    final events =
        ref.watch(localCalendarEventsProvider).value ??
        const <LocalCalendarEvent>[];
    final month = _currentMonth(now);
    final selected = _currentSelected(now);
    final isAway =
        month.year != now.year ||
        month.month != now.month ||
        !isSameCalendarDay(selected, now);

    final Widget body = switch (_page) {
      _CalendarPage.calendar => SingleChildScrollView(
        padding: const EdgeInsets.all(PanelShellMetrics.panelPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _CalendarHeader(
              now: now,
              isAway: isAway,
              canAdd: localEditableCalendarPath() != null,
              onJumpToday: () => _resetToToday(now),
              onAddEvent: () => _go(_CalendarPage.addEvent),
            ),
            const SizedBox(height: PanelShellMetrics.sectionGap),
            _MonthGridCard(
              month: month,
              today: now,
              selected: selected,
              events: events,
              pickerOpen: _pickerOpen,
              pickerYear: _pickerYear,
              monthSlideDir: _monthSlideDir,
              monthTransitionId: _monthTransitionId,
              onTogglePicker: () => setState(() {
                _pickerOpen = !_pickerOpen;
                if (_pickerOpen) _pickerYear = month.year;
              }),
              onShiftPickerYear: (d) => setState(() => _pickerYear += d),
              onPickMonth: (m) => _jumpToMonth(_pickerYear, m),
              onShiftMonth: (delta) => _shiftMonth(now, delta),
              onSelectDay: _selectDay,
            ),
            const SizedBox(height: PanelShellMetrics.sectionGap),
            _AgendaCard(
              now: now,
              selected: selected,
              events: events,
              onAddEvent: localEditableCalendarPath() != null
                  ? () => _go(_CalendarPage.addEvent)
                  : null,
              onDeleteEvent: (ev) async {
                if (await _deleteLocalCalendarEvent(ev)) {
                  ref.invalidate(localCalendarEventsProvider);
                }
              },
            ),
          ],
        ),
      ),
      _CalendarPage.addEvent => _AddEventPage(
        initialDate: selected,
        onBack: () => _go(_CalendarPage.calendar),
        onSaved: (created) {
          ref.invalidate(localCalendarEventsProvider);
          _selectDay(created.start);
          _go(_CalendarPage.calendar);
        },
      ),
    };

    return CallbackShortcuts(
      bindings: {
        if (_page == _CalendarPage.addEvent)
          const SingleActivator(LogicalKeyboardKey.backspace): () =>
              _go(_CalendarPage.calendar)
        else if (!_pickerOpen) ...{
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
              _stepDay(now, -1),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
              _stepDay(now, 1),
          const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
              _stepDay(now, -7),
          const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
              _stepDay(now, 7),
          const SingleActivator(LogicalKeyboardKey.pageUp): () =>
              _shiftMonth(now, -1),
          const SingleActivator(LogicalKeyboardKey.pageDown): () =>
              _shiftMonth(now, 1),
          const SingleActivator(LogicalKeyboardKey.home): () =>
              _resetToToday(now),
        },
      },
      child: SpringHeight(
        spring: LiquidSprings.layout,
        animateOn: _page,
        child: ClipRect(
          child: _CalendarSlidePage(
            key: ValueKey(_page),
            fromOffsetX: _page == _CalendarPage.calendar
                ? 0.0
                : _pageSlideDir * 40.0,
            child: body,
          ),
        ),
      ),
    );
  }
}

class _CalendarSlidePage extends StatelessWidget {
  const _CalendarSlidePage({
    required this.fromOffsetX,
    required this.child,
    super.key,
  });

  final double fromOffsetX;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (fromOffsetX == 0) return child;
    return SpringValue(
      from: 1.0,
      value: 0.0,
      spring: LiquidSprings.slide,
      builder: (context, t, content) {
        final dx = fromOffsetX * t;
        final scale = (1.0 - 0.04 * t.clamp(0.0, 1.0)).clamp(0.92, 1.02);
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..translateByDouble(dx, 0.0, 0.0, 1.0)
            ..scaleByDouble(scale, scale, 1.0, 1.0),
          child: content,
        );
      },
      child: child,
    );
  }
}

class _CalendarHeader extends StatelessWidget {
  const _CalendarHeader({
    required this.now,
    required this.isAway,
    required this.canAdd,
    required this.onJumpToday,
    required this.onAddEvent,
  });

  final DateTime now;
  final bool isAway;
  final bool canAdd;
  final VoidCallback onJumpToday;
  final VoidCallback onAddEvent;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final week = isoWeekNumber(now);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 2, 2, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _fullWeekdays[now.weekday - 1],
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.2,
                    color: sys.controlOn,
                    fontVariations: const [FontVariation('wght', 600)],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${monthNames[now.month - 1]} ${now.day}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 26,
                    height: 1.12,
                    letterSpacing: -0.45,
                    color: sys.onPanel,
                    fontVariations: const [
                      FontVariation('wght', 640),
                      FontVariation('opsz', 32),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (isAway)
            SpringValue(
              from: 0.80,
              value: 1.0,
              spring: LiquidSprings.bouncy,
              builder: (context, s, pill) =>
                  Transform.scale(scale: s.clamp(0.7, 1.15), child: pill),
              child: Squash(
                scaleX: 0.04,
                scaleY: 0.06,
                child: Material(
                  color: sys.control,
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onJumpToday,
                    hoverColor: sys.onPanel.withValues(alpha: 0.09),
                    splashFactory: NoSplash.splashFactory,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 7,
                      ),
                      child: Text(
                        'Today',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: sys.controlOn,
                          fontVariations: const [FontVariation('wght', 620)],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: sys.control,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'Week $week',
                style: TextStyle(
                  fontSize: 12.5,
                  color: sys.onPanelVariant,
                  fontVariations: const [FontVariation('wght', 560)],
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          if (canAdd) ...[
            const SizedBox(width: 8),
            _AddEventFabPill(onPressed: onAddEvent),
          ],
        ],
      ),
    );
  }
}

class _AddEventFabPill extends StatefulWidget {
  const _AddEventFabPill({required this.onPressed});

  final VoidCallback onPressed;

  @override
  State<_AddEventFabPill> createState() => _AddEventFabPillState();
}

class _AddEventFabPillState extends State<_AddEventFabPill> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Tooltip(
      message: 'Add event',
      child: Semantics(
        button: true,
        label: 'Add event',
        child: MouseRegion(
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: Squash(
            scaleX: 0.05,
            scaleY: 0.06,
            child: SpringValue(
              value: _hovered ? 1.0 : 0.0,
              spring: LiquidSprings.bouncy,
              builder: (context, t, icon) {
                final k = t.clamp(0.0, 1.0);
                final radius = 16.0 - 4.0 * k;
                return Material(
                  color: sys.controlOn,
                  borderRadius: BorderRadius.circular(radius),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: widget.onPressed,
                    hoverColor: sys.onControlOn.withValues(alpha: 0.12),
                    splashFactory: NoSplash.splashFactory,
                    child: SizedBox(
                      width: 44,
                      height: 32,
                      child: Center(
                        child: Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..rotateZ(t * math.pi / 2)
                            ..scaleByDouble(
                              1.0 + 0.08 * k,
                              1.0 + 0.08 * k,
                              1.0,
                              1.0,
                            ),
                          child: icon,
                        ),
                      ),
                    ),
                  ),
                );
              },
              child: Icon(Icons.add_rounded, size: 20, color: sys.onControlOn),
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthGridCard extends StatelessWidget {
  const _MonthGridCard({
    required this.month,
    required this.today,
    required this.selected,
    required this.events,
    required this.pickerOpen,
    required this.pickerYear,
    required this.monthSlideDir,
    required this.monthTransitionId,
    required this.onTogglePicker,
    required this.onShiftPickerYear,
    required this.onPickMonth,
    required this.onShiftMonth,
    required this.onSelectDay,
  });

  final DateTime month;
  final DateTime today;
  final DateTime selected;
  final List<LocalCalendarEvent> events;
  final bool pickerOpen;
  final int pickerYear;
  final double monthSlideDir;
  final int monthTransitionId;
  final VoidCallback onTogglePicker;
  final ValueChanged<int> onShiftPickerYear;
  final ValueChanged<int> onPickMonth;
  final ValueChanged<int> onShiftMonth;
  final ValueChanged<DateTime> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final cells = buildMonthGrid(month, today);
    final visibleEvents = expandEventsInRange(
      events,
      cells.first.date,
      cells.last.date,
    );

    return Listener(
      onPointerSignal: (signal) {
        if (pickerOpen) return;
        if (signal is PointerScrollEvent && signal.scrollDelta.dy.abs() > 8) {
          onShiftMonth(signal.scrollDelta.dy > 0 ? 1 : -1);
        }
      },
      child: Material(
        color: sys.control,
        borderRadius: BorderRadius.circular(PanelShellMetrics.cardOuterRadius),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Material(
                    type: MaterialType.transparency,
                    shape: const StadiumBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: onTogglePicker,
                      hoverColor: sys.onPanel.withValues(alpha: 0.08),
                      splashFactory: NoSplash.splashFactory,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 5, 6, 5),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ClipRect(
                              child: SpringValue(
                                key: ValueKey(
                                  pickerOpen
                                      ? 'yr-$pickerYear'
                                      : 'mo-$monthTransitionId',
                                ),
                                from: monthSlideDir == 0
                                    ? 0.0
                                    : monthSlideDir * 8.0,
                                value: 0.0,
                                spring: LiquidSprings.layout,
                                builder: (context, dy, label) =>
                                    Transform.translate(
                                      offset: Offset(0, dy),
                                      child: label,
                                    ),
                                child: Text(
                                  pickerOpen
                                      ? '$pickerYear'
                                      : '${monthNames[month.month - 1]} '
                                            '${month.year}',
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    height: 1.2,
                                    color: sys.onPanel,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                    fontVariations: const [
                                      FontVariation('wght', 600),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            SpringValue(
                              value: pickerOpen ? 0.5 : 0.0,
                              spring: LiquidSprings.layout,
                              builder: (context, turns, icon) =>
                                  Transform.rotate(
                                    angle: turns * 2 * math.pi,
                                    child: icon,
                                  ),
                              child: Icon(
                                Icons.arrow_drop_down_rounded,
                                size: 20,
                                color: sys.onPanelVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                  _MonthNavButton(
                    icon: Icons.chevron_left_rounded,
                    tooltip: pickerOpen ? 'Previous year' : 'Previous month',
                    onPressed: () =>
                        pickerOpen ? onShiftPickerYear(-1) : onShiftMonth(-1),
                  ),
                  const SizedBox(width: 2),
                  _MonthNavButton(
                    icon: Icons.chevron_right_rounded,
                    tooltip: pickerOpen ? 'Next year' : 'Next month',
                    onPressed: () =>
                        pickerOpen ? onShiftPickerYear(1) : onShiftMonth(1),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SpringHeight(
                spring: LiquidSprings.layout,
                animateOn: pickerOpen,
                child: pickerOpen
                    ? _MonthYearPickerGrid(
                        year: pickerYear,
                        activeMonth: month,
                        today: today,
                        onPick: onPickMonth,
                      )
                    : ClipRect(
                        child: _MonthGridBody(
                          key: ValueKey(monthTransitionId),
                          slideDir: monthSlideDir,
                          cells: cells,
                          selected: selected,
                          visibleEvents: visibleEvents,
                          onSelectDay: onSelectDay,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthYearPickerGrid extends StatelessWidget {
  const _MonthYearPickerGrid({
    required this.year,
    required this.activeMonth,
    required this.today,
    required this.onPick,
  });

  final int year;
  final DateTime activeMonth;
  final DateTime today;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Padding(
      padding: const EdgeInsets.only(right: 4, top: 4, bottom: 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var row = 0; row < 4; row++) ...[
            if (row > 0) const SizedBox(height: 8),
            Row(
              children: [
                for (var col = 0; col < 3; col++) ...[
                  if (col > 0) const SizedBox(width: 8),
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final m = row * 3 + col + 1;
                        final isViewed =
                            activeMonth.year == year && activeMonth.month == m;
                        final isNow = today.year == year && today.month == m;
                        return Squash(
                          scaleX: 0.04,
                          scaleY: 0.06,
                          child: Material(
                            color: isViewed ? sys.controlOn : sys.panel,
                            shape: StadiumBorder(
                              side: isNow && !isViewed
                                  ? BorderSide(color: sys.controlOn, width: 1.5)
                                  : BorderSide.none,
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => onPick(m),
                              hoverColor:
                                  (isViewed ? sys.onControlOn : sys.onPanel)
                                      .withValues(alpha: 0.09),
                              splashFactory: NoSplash.splashFactory,
                              child: SizedBox(
                                height: 40,
                                child: Center(
                                  child: Text(
                                    shortMonthName(m),
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: isViewed
                                          ? sys.onControlOn
                                          : sys.onPanel,
                                      fontVariations: [
                                        FontVariation(
                                          'wght',
                                          isViewed || isNow ? 640 : 500,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MonthGridBody extends StatelessWidget {
  const _MonthGridBody({
    required this.slideDir,
    required this.cells,
    required this.selected,
    required this.visibleEvents,
    required this.onSelectDay,
    super.key,
  });

  final double slideDir;
  final List<MonthGridDay> cells;
  final DateTime selected;
  final List<LocalCalendarEvent> visibleEvents;
  final ValueChanged<DateTime> onSelectDay;

  static const double _rowHeight = 40.0;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final scheme = Theme.of(context).colorScheme;

    List<Color> dotsFor(DateTime day) {
      final d = DateTime(day.year, day.month, day.day);
      final colors = <Color>[];
      for (final ev in visibleEvents) {
        if (!d.isBefore(ev.startDay) && !d.isAfter(ev.endDayInclusive)) {
          colors.add(_eventAccentColor(sys, scheme, ev.colorBucket));
          if (colors.length == 3) break;
        }
      }
      return colors;
    }

    var selectedIndex = -1;
    for (var i = 0; i < cells.length; i++) {
      if (isSameCalendarDay(cells[i].date, selected)) {
        selectedIndex = i;
        break;
      }
    }
    final showRing = selectedIndex >= 0 && !cells[selectedIndex].isToday;
    final targetCol = selectedIndex >= 0 ? (selectedIndex % 7).toDouble() : 0.0;
    final targetRow = selectedIndex >= 0
        ? (selectedIndex ~/ 7).toDouble()
        : 0.0;

    final grid = Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Column(
        children: [
          Row(
            children: [
              for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                Expanded(
                  child: SizedBox(
                    height: 26,
                    child: Center(
                      child: Text(
                        d,
                        style: TextStyle(
                          fontSize: 12,
                          color: sys.onPanelVariant,
                          fontVariations: const [FontVariation('wght', 600)],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          LayoutBuilder(
            builder: (context, constraints) {
              final cellWidth = constraints.maxWidth / 7;
              return Stack(
                children: [
                  // Material 3 Expressive gliding selection ring that slides
                  // smoothly across the 6x7 grid on spatial spring physics.
                  Positioned.fill(
                    child: IgnorePointer(
                      child: SpringValue(
                        value: targetCol,
                        spring: LiquidSprings.slide,
                        builder: (context, col, _) => SpringValue(
                          value: targetRow,
                          spring: LiquidSprings.slide,
                          builder: (context, row, _) => SpringValue(
                            value: showRing ? 1.0 : 0.0,
                            spring: LiquidSprings.bouncy,
                            builder: (context, scale, ring) {
                              if (scale <= 0.02) return const SizedBox.shrink();
                              final left =
                                  col * cellWidth + (cellWidth - 36) / 2;
                              final top =
                                  row * _rowHeight + (_rowHeight - 36) / 2;
                              return Stack(
                                children: [
                                  Positioned(
                                    left: left,
                                    top: top,
                                    child: Transform.scale(
                                      scale: scale.clamp(0.0, 1.15),
                                      child: ring,
                                    ),
                                  ),
                                ],
                              );
                            },
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: sys.panel,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: sys.controlOn,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Column(
                    children: [
                      for (var r = 0; r < 6; r++)
                        Row(
                          children: [
                            for (final cell in cells.sublist(r * 7, r * 7 + 7))
                              Expanded(
                                child: _CalendarDayCell(
                                  cell: cell,
                                  selected: isSameCalendarDay(
                                    cell.date,
                                    selected,
                                  ),
                                  dotColors: dotsFor(cell.date),
                                  onTap: () => onSelectDay(cell.date),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );

    if (slideDir == 0) return grid;
    return SpringValue(
      from: 1.0,
      value: 0.0,
      spring: LiquidSprings.slide,
      builder: (context, t, child) {
        final dx = slideDir * 28.0 * t;
        final scale = (1.0 - 0.03 * t.clamp(0.0, 1.0)).clamp(0.94, 1.02);
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..translateByDouble(dx, 0.0, 0.0, 1.0)
            ..scaleByDouble(scale, scale, 1.0, 1.0),
          child: child,
        );
      },
      child: grid,
    );
  }
}

class _MonthNavButton extends StatelessWidget {
  const _MonthNavButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Tooltip(
      message: tooltip,
      child: Material(
        type: MaterialType.transparency,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          hoverColor: sys.onPanel.withValues(alpha: 0.09),
          splashFactory: NoSplash.splashFactory,
          child: SizedBox.square(
            dimension: 34,
            child: Center(child: Icon(icon, size: 20, color: sys.onPanel)),
          ),
        ),
      ),
    );
  }
}

class _CalendarDayCell extends StatelessWidget {
  const _CalendarDayCell({
    required this.cell,
    required this.selected,
    required this.dotColors,
    required this.onTap,
  });

  final MonthGridDay cell;
  final bool selected;
  final List<Color> dotColors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final ink = cell.isToday
        ? sys.onControlOn
        : cell.inMonth
        ? sys.onPanel
        : sys.onPanelVariant.withValues(alpha: 0.38);

    final inner = Stack(
      alignment: Alignment.center,
      children: [
        Text(
          '${cell.date.day}',
          style: TextStyle(
            fontSize: 13.5,
            height: 1.0,
            color: ink,
            fontFeatures: const [FontFeature.tabularFigures()],
            fontVariations: [
              FontVariation('wght', cell.isToday || selected ? 650 : 480),
            ],
          ),
        ),
        if (dotColors.isNotEmpty)
          Positioned(
            bottom: 4,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < dotColors.length; i++) ...[
                  if (i > 0) const SizedBox(width: 2),
                  Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      color: cell.isToday ? sys.onControlOn : dotColors[i],
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );

    final Widget face = cell.isToday
        ? ExpressiveShapeBox(
            shape: selected ? ExpressiveShape.cookie12 : ExpressiveShape.circle,
            size: 36,
            color: sys.controlOn,
            child: inner,
          )
        : SizedBox.square(dimension: 36, child: inner);

    return SizedBox(
      height: 40,
      child: Center(
        child: Squash(
          scaleX: 0.06,
          scaleY: 0.08,
          child: Material(
            type: MaterialType.transparency,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              hoverColor: sys.onPanel.withValues(alpha: 0.08),
              splashFactory: NoSplash.splashFactory,
              child: face,
            ),
          ),
        ),
      ),
    );
  }
}

Color _eventAccentColor(SystemRoles sys, ColorScheme scheme, int bucket) =>
    switch (bucket % 4) {
      0 => sys.controlOn,
      1 => scheme.tertiary,
      2 => scheme.secondary,
      _ => scheme.primary,
    };

// ---------------------------------------------------------------------------
// Agenda / "Up next" card (`design/googlebook-oct/6.jpg` & `1.jpg`)

class _AgendaCard extends StatefulWidget {
  const _AgendaCard({
    required this.now,
    required this.selected,
    required this.events,
    required this.onDeleteEvent,
    this.onAddEvent,
  });

  final DateTime now;
  final DateTime selected;
  final List<LocalCalendarEvent> events;
  final Future<void> Function(LocalCalendarEvent) onDeleteEvent;
  final VoidCallback? onAddEvent;

  @override
  State<_AgendaCard> createState() => _AgendaCardState();
}

class _AgendaCardState extends State<_AgendaCard> {
  String? _expandedKey;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final editablePath = localEditableCalendarPath();
    final selectedIsToday = isSameCalendarDay(widget.selected, widget.now);
    final dayEvents = eventsOnDay(widget.events, widget.selected);
    final showUpcoming = selectedIsToday && dayEvents.isEmpty;
    final items = showUpcoming
        ? upcomingEvents(widget.events, widget.now, maxCount: 5)
        : dayEvents.take(6).toList(growable: false);

    final heading = showUpcoming
        ? 'Up next'
        : selectedIsToday
        ? 'Today'
        : '${shortWeekdayName(widget.selected.weekday)}, '
              '${shortMonthName(widget.selected.month)} ${widget.selected.day}';

    final trailing = showUpcoming
        ? (items.isEmpty ? 'Next 7 days' : '${items.length} upcoming')
        : (items.isEmpty
              ? ''
              : items.length == 1
              ? '1 event'
              : '${items.length} events');

    return Material(
      color: sys.control,
      borderRadius: BorderRadius.circular(PanelShellMetrics.cardOuterRadius),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    heading,
                    style: TextStyle(
                      fontSize: 14,
                      color: sys.onPanel,
                      fontVariations: const [FontVariation('wght', 600)],
                    ),
                  ),
                ),
                if (trailing.isNotEmpty)
                  Text(
                    trailing,
                    style: TextStyle(
                      fontSize: 12,
                      color: sys.onPanelVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (items.isEmpty)
              _EmptyAgendaState(
                showUpcoming: showUpcoming,
                onAddEvent: widget.onAddEvent,
              )
            else
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    () {
                      final ev = items[i];
                      final key =
                          '${ev.uid}-${ev.start.millisecondsSinceEpoch}';
                      final canDelete =
                          editablePath != null && ev.sourcePath == editablePath;
                      final rowKey =
                          '${widget.selected.year}-${widget.selected.month}-'
                          '${widget.selected.day}-$key';
                      return SpringValue(
                        key: ValueKey(rowKey),
                        from: 1.0,
                        value: 0.0,
                        spring: LiquidSprings.layout,
                        builder: (context, t, row) {
                          final dy = (8.0 + i * 5.0) * t;
                          final scale = (1.0 - 0.025 * t.clamp(0.0, 1.0)).clamp(
                            0.95,
                            1.02,
                          );
                          return Transform(
                            alignment: Alignment.topCenter,
                            transform: Matrix4.identity()
                              ..translateByDouble(0.0, dy, 0.0, 1.0)
                              ..scaleByDouble(scale, scale, 1.0, 1.0),
                            child: row,
                          );
                        },
                        child: _AgendaEventRow(
                          event: ev,
                          referenceDay: showUpcoming
                              ? ev.start
                              : widget.selected,
                          now: widget.now,
                          showDateBadge: showUpcoming,
                          expanded: _expandedKey == key,
                          canDelete: canDelete,
                          onToggleExpand: () => setState(
                            () =>
                                _expandedKey = _expandedKey == key ? null : key,
                          ),
                          onDelete: canDelete
                              ? () {
                                  setState(() => _expandedKey = null);
                                  unawaited(widget.onDeleteEvent(ev));
                                }
                              : null,
                        ),
                      );
                    }(),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Compact scalloped `cookie12` empty state matching `design/googlebook-oct/1.jpg`
/// and `6.jpg` ("No events / for the next 7 days").
class _EmptyAgendaState extends StatelessWidget {
  const _EmptyAgendaState({required this.showUpcoming, this.onAddEvent});

  final bool showUpcoming;
  final VoidCallback? onAddEvent;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          ExpressiveShapeBox(
            shape: ExpressiveShape.cookie12,
            size: 44,
            color: sys.panel,
            hoverTilt: true,
            child: Center(
              child: Icon(
                Icons.event_available_rounded,
                size: 20,
                color: sys.controlOn,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'No events',
                  style: TextStyle(
                    fontSize: 14,
                    color: sys.onPanel,
                    fontVariations: const [FontVariation('wght', 580)],
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  showUpcoming ? 'For the next 7 days' : 'Nothing scheduled',
                  style: TextStyle(fontSize: 12.5, color: sys.onPanelVariant),
                ),
              ],
            ),
          ),
          if (onAddEvent != null)
            Material(
              type: MaterialType.transparency,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onAddEvent,
                hoverColor: sys.controlOn.withValues(alpha: 0.12),
                splashFactory: NoSplash.splashFactory,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  child: Text(
                    'Add',
                    style: TextStyle(
                      fontSize: 13,
                      color: sys.controlOn,
                      fontVariations: const [FontVariation('wght', 600)],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AgendaEventRow extends StatefulWidget {
  const _AgendaEventRow({
    required this.event,
    required this.referenceDay,
    required this.now,
    required this.showDateBadge,
    required this.expanded,
    required this.canDelete,
    required this.onToggleExpand,
    this.onDelete,
  });

  final LocalCalendarEvent event;
  final DateTime referenceDay;
  final DateTime now;
  final bool showDateBadge;
  final bool expanded;
  final bool canDelete;
  final VoidCallback onToggleExpand;
  final VoidCallback? onDelete;

  @override
  State<_AgendaEventRow> createState() => _AgendaEventRowState();
}

class _AgendaEventRowState extends State<_AgendaEventRow> {
  var _copied = false;
  Timer? _copiedTimer;

  @override
  void dispose() {
    _copiedTimer?.cancel();
    super.dispose();
  }

  void _copyEvent() {
    final ev = widget.event;
    final parts = <String>[
      ev.summary,
      '${shortWeekdayName(ev.start.weekday)}, '
          '${shortMonthName(ev.start.month)} ${ev.start.day} · '
          '${ev.timeRangeLabel}',
      if (ev.location.isNotEmpty) ev.location,
      if (ev.description.isNotEmpty) ev.description,
    ];
    unawaited(Clipboard.setData(ClipboardData(text: parts.join('\n'))));
    _copiedTimer?.cancel();
    setState(() => _copied = true);
    _copiedTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final scheme = Theme.of(context).colorScheme;
    final ev = widget.event;
    final isToday = isSameCalendarDay(widget.referenceDay, widget.now);
    final accent = _eventAccentColor(sys, scheme, ev.colorBucket);
    final spanLabel = ev.daySpanLabel(widget.referenceDay);
    final displayTitle = spanLabel != null
        ? '${ev.summary} ($spanLabel)'
        : ev.summary;

    // All-day events use a sleek Googlebook stadium pill (`6.jpg`), while timed
    // events use a taller `16 px` rounded card with time range underneath.
    final isCompactAllDay = ev.allDay && !widget.expanded;
    final targetRadius = isCompactAllDay
        ? 20.0
        : (widget.expanded ? 14.0 : 16.0);
    final pillFill = ev.allDay
        ? Color.lerp(sys.panel, accent, sys.dark ? 0.24 : 0.16)!
        : sys.panel;

    final subtitle = ev.location.isEmpty
        ? ev.timeRangeLabel
        : '${ev.timeRangeLabel} · ${ev.location}';

    final pill = Squash(
      scaleX: 0.015,
      scaleY: 0.025,
      kick: 3,
      child: SpringValue(
        value: targetRadius,
        spring: LiquidSprings.layout,
        builder: (context, radius, content) => Material(
          color: pillFill,
          borderRadius: BorderRadius.circular(radius.clamp(10.0, 22.0)),
          clipBehavior: Clip.antiAlias,
          child: content,
        ),
        child: InkWell(
          onTap: widget.onToggleExpand,
          hoverColor: sys.onPanel.withValues(alpha: 0.06),
          splashFactory: NoSplash.splashFactory,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              12,
              isCompactAllDay ? 8 : 9,
              10,
              isCompactAllDay ? 8 : 9,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 3.5,
                      height: isCompactAllDay ? 16 : 28,
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayTitle,
                            maxLines: widget.expanded ? 3 : 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.22,
                              color: sys.onPanel,
                              fontVariations: const [
                                FontVariation('wght', 580),
                              ],
                            ),
                          ),
                          if (!isCompactAllDay) ...[
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              maxLines: widget.expanded ? 2 : 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.2,
                                color: sys.onPanelVariant,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    SpringValue(
                      value: widget.expanded ? 0.5 : 0.0,
                      spring: LiquidSprings.layout,
                      builder: (context, turns, icon) => Transform.rotate(
                        angle: turns * 2 * math.pi,
                        child: icon,
                      ),
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: sys.onPanelVariant,
                      ),
                    ),
                  ],
                ),
                SpringHeight(
                  spring: LiquidSprings.layout,
                  child: widget.expanded
                      ? Padding(
                          padding: const EdgeInsets.only(left: 14, top: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (ev.description.isNotEmpty) ...[
                                Text(
                                  ev.description,
                                  maxLines: 4,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    height: 1.35,
                                    color: sys.onPanel.withValues(alpha: 0.86),
                                  ),
                                ),
                                const SizedBox(height: 8),
                              ],
                              Row(
                                children: [
                                  if (ev.calendarName.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: sys.control,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        ev.calendarName,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: sys.onPanelVariant,
                                        ),
                                      ),
                                    ),
                                  const Spacer(),
                                  _SmallActionChip(
                                    icon: _copied
                                        ? Icons.check_rounded
                                        : Icons.content_copy_rounded,
                                    label: _copied ? 'Copied' : 'Copy',
                                    color: sys.controlOn,
                                    onPressed: _copyEvent,
                                  ),
                                  if (widget.canDelete &&
                                      widget.onDelete != null) ...[
                                    const SizedBox(width: 4),
                                    _SmallActionChip(
                                      icon: Icons.delete_outline_rounded,
                                      label: 'Delete',
                                      color: scheme.error,
                                      onPressed: widget.onDelete!,
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (!widget.showDateBadge) return pill;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 36,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                shortWeekdayName(widget.referenceDay.weekday),
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.1,
                  color: isToday ? sys.controlOn : sys.onPanelVariant,
                  fontVariations: const [FontVariation('wght', 600)],
                ),
              ),
              const SizedBox(height: 2),
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: isToday
                    ? BoxDecoration(
                        color: sys.controlOn,
                        shape: BoxShape.circle,
                      )
                    : null,
                child: Text(
                  '${widget.referenceDay.day}',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: isToday ? sys.onControlOn : sys.onPanel,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    fontVariations: const [FontVariation('wght', 640)],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: pill),
      ],
    );
  }
}

class _SmallActionChip extends StatelessWidget {
  const _SmallActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    shape: const StadiumBorder(),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onPressed,
      hoverColor: color.withValues(alpha: 0.12),
      splashFactory: NoSplash.splashFactory,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.5, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: color,
                fontVariations: const [FontVariation('wght', 600)],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Inline New Event composer (`6.jpg`'s `+` button -> real local `.ics` event)

class _AddEventPage extends StatefulWidget {
  const _AddEventPage({
    required this.initialDate,
    required this.onBack,
    required this.onSaved,
  });

  final DateTime initialDate;
  final VoidCallback onBack;
  final ValueChanged<LocalCalendarEvent> onSaved;

  @override
  State<_AddEventPage> createState() => _AddEventPageState();
}

class _AddEventPageState extends State<_AddEventPage> {
  final _title = TextEditingController();
  final _location = TextEditingController();
  var _allDay = false;
  var _startMinutes = 9 * 60; // 09:00
  var _durationMinutes = 60;
  var _rrule = '';
  var _saving = false;

  static const _quickStarts = [
    9 * 60,
    10 * 60,
    12 * 60,
    14 * 60,
    16 * 60,
    18 * 60,
  ];
  static const _durations = [(30, '30m'), (60, '1h'), (120, '2h')];
  static const _repeats = [
    ('', 'Once'),
    ('FREQ=DAILY', 'Daily'),
    ('FREQ=WEEKLY', 'Weekly'),
    ('FREQ=MONTHLY', 'Monthly'),
  ];

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    super.dispose();
  }

  String _fmtMins(int totalMins) {
    final wrapped = ((totalMins % 1440) + 1440) % 1440;
    final hh = (wrapped ~/ 60).toString().padLeft(2, '0');
    final mm = (wrapped % 60).toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  Future<void> _save() async {
    final summary = _title.text.trim();
    if (summary.isEmpty || _saving) return;
    setState(() => _saving = true);
    final d = widget.initialDate;
    final start = _allDay
        ? DateTime(d.year, d.month, d.day)
        : DateTime(
            d.year,
            d.month,
            d.day,
            _startMinutes ~/ 60,
            _startMinutes % 60,
          );
    final end = _allDay
        ? DateTime(d.year, d.month, d.day + 1)
        : start.add(Duration(minutes: _durationMinutes));
    final event = LocalCalendarEvent(
      uid: 'denial-${DateTime.now().microsecondsSinceEpoch}@local',
      summary: summary,
      start: start,
      end: end,
      allDay: _allDay,
      location: _location.text.trim(),
      calendarName: 'Personal',
      sourcePath: localEditableCalendarPath() ?? '',
      rrule: _rrule,
    );
    final ok = await _saveLocalCalendarEvent(event);
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) widget.onSaved(event);
  }

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final d = widget.initialDate;
    final dateLabel =
        '${shortWeekdayName(d.weekday)}, ${monthNames[d.month - 1]} ${d.day}, '
        '${d.year}';
    final canSave = _title.text.trim().isNotEmpty && !_saving;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(PanelShellMetrics.panelPadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 40,
            child: Row(
              children: [
                Tooltip(
                  message: 'Back',
                  child: Material(
                    type: MaterialType.transparency,
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: widget.onBack,
                      hoverColor: sys.onPanel.withValues(alpha: 0.09),
                      splashFactory: NoSplash.splashFactory,
                      child: SizedBox.square(
                        dimension: 38,
                        child: Center(
                          child: Icon(
                            Icons.arrow_back_rounded,
                            size: 20,
                            color: sys.onPanel,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'New event',
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.15,
                          color: sys.onPanel,
                          fontVariations: const [FontVariation('wght', 600)],
                        ),
                      ),
                      Text(
                        dateLabel,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.2,
                          color: sys.onPanelVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Squash(
                  enabled: canSave,
                  scaleX: 0.04,
                  scaleY: 0.06,
                  child: Material(
                    color: canSave
                        ? sys.controlOn
                        : sys.control.withValues(alpha: 0.65),
                    shape: const StadiumBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: canSave ? () => unawaited(_save()) : null,
                      splashFactory: NoSplash.splashFactory,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Text(
                          'Save',
                          style: TextStyle(
                            fontSize: 13.5,
                            color: canSave
                                ? sys.onControlOn
                                : sys.onPanelVariant,
                            fontVariations: const [FontVariation('wght', 620)],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Material(
            color: sys.control,
            borderRadius: BorderRadius.circular(
              PanelShellMetrics.cardOuterRadius,
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    contextMenuBuilder: shellTextMenu,
                    controller: _title,
                    autofocus: true,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => unawaited(_save()),
                    style: TextStyle(
                      fontSize: 15,
                      color: sys.onPanel,
                      fontVariations: const [FontVariation('wght', 560)],
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Event title',
                      hintStyle: TextStyle(color: sys.onPanelVariant),
                      filled: true,
                      fillColor: sys.panel,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    contextMenuBuilder: shellTextMenu,
                    controller: _location,
                    style: TextStyle(fontSize: 13.5, color: sys.onPanel),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Location (optional)',
                      hintStyle: TextStyle(color: sys.onPanelVariant),
                      prefixIcon: Icon(
                        Icons.place_outlined,
                        size: 18,
                        color: sys.onPanelVariant,
                      ),
                      filled: true,
                      fillColor: sys.panel,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _ChoicePill(
                        label: 'Timed',
                        selected: !_allDay,
                        onTap: () => setState(() => _allDay = false),
                      ),
                      const SizedBox(width: 8),
                      _ChoicePill(
                        label: 'All day',
                        selected: _allDay,
                        onTap: () => setState(() => _allDay = true),
                      ),
                      const Spacer(),
                      if (!_allDay)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _TimeStepButton(
                              icon: Icons.remove_rounded,
                              onTap: () => setState(
                                () => _startMinutes = (_startMinutes - 15)
                                    .clamp(0, 23 * 60 + 45),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              child: Text(
                                '${_fmtMins(_startMinutes)} – '
                                '${_fmtMins(_startMinutes + _durationMinutes)}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: sys.onPanel,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  fontVariations: const [
                                    FontVariation('wght', 600),
                                  ],
                                ),
                              ),
                            ),
                            _TimeStepButton(
                              icon: Icons.add_rounded,
                              onTap: () => setState(
                                () => _startMinutes = (_startMinutes + 15)
                                    .clamp(0, 23 * 60 + 45),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  SpringHeight(
                    spring: LiquidSprings.layout,
                    child: !_allDay
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final mins in _quickStarts)
                                    _ChoicePill(
                                      label: _fmtMins(mins),
                                      selected: _startMinutes == mins,
                                      onTap: () =>
                                          setState(() => _startMinutes = mins),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final (mins, label) in _durations)
                                    _ChoicePill(
                                      label: label,
                                      selected: _durationMinutes == mins,
                                      onTap: () => setState(
                                        () => _durationMinutes = mins,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          )
                        : const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final (rule, label) in _repeats)
                        _ChoicePill(
                          label: label,
                          selected: _rrule == rule,
                          onTap: () => setState(() => _rrule = rule),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    // Material 3 Expressive chip morph: stadium at rest, tightened 10 px
    // rounded rectangle with tonal accent fill when selected.
    return Squash(
      scaleX: 0.04,
      scaleY: 0.06,
      child: SpringValue(
        value: selected ? 1.0 : 0.0,
        spring: LiquidSprings.layout,
        builder: (context, t, _) {
          final k = t.clamp(0.0, 1.0);
          final fill = Color.lerp(sys.panel, sys.controlOn, k)!;
          final ink = Color.lerp(sys.onPanel, sys.onControlOn, k)!;
          final radius = 18.0 - 8.0 * k;
          return Material(
            color: fill,
            borderRadius: BorderRadius.circular(radius),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              splashFactory: NoSplash.splashFactory,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 6,
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    fontVariations: [FontVariation('wght', 500 + 130 * k)],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TimeStepButton extends StatelessWidget {
  const _TimeStepButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Material(
      color: sys.panel,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        splashFactory: NoSplash.splashFactory,
        child: SizedBox.square(
          dimension: 24,
          child: Center(child: Icon(icon, size: 15, color: sys.onPanel)),
        ),
      ),
    );
  }
}
