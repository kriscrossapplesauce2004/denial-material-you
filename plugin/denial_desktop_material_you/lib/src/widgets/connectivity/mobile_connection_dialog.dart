import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoButton;
import 'package:material_ui/material_ui.dart' show CircularProgressIndicator;
import 'package:flutter/widgets.dart';

import 'package:denial_flutter_sdk/motion.dart';
import 'package:denial_flutter_sdk/shell_theme.dart';
import 'package:denial_flutter_sdk/tokens.dart';

import '../../state/mobile_quick_tile_layout.dart';
import '../google/google_look.dart';
import '../shade/quick_settings_tiles.dart';
import '../shade/shade_page.dart';
import '../shade/shade_reference_geometry.dart';
import '../symbols.dart';

/// The title and Settings shortcut stay put while discovery updates the list.
class MobileConnectionDialog extends StatelessWidget {
  const MobileConnectionDialog({
    required this.title,
    required this.powered,
    required this.powerChanging,
    required this.onToggle,
    required this.onBack,
    required this.onMoreSettings,
    required this.results,
    this.notices = const [],
    this.prompt,
    super.key,
  });

  final String title;
  final bool powered;
  final bool powerChanging;
  final VoidCallback? onToggle;
  final VoidCallback onBack;
  final VoidCallback onMoreSettings;
  final Widget results;
  final List<Widget> notices;
  final Widget? prompt;

  @override
  Widget build(BuildContext context) =>
      ShadeDialogFrame(height: null, builder: _buildContent);

  Widget _buildContent(BuildContext context, BoxConstraints constraints) {
    final view = MediaQuery.sizeOf(context);
    final grid = QuickSettingsGridMetrics.forWidth(
      constraints.maxWidth,
      view.width > view.height ? ShadeReferenceGeometry.landscapeGrowth : 1,
    );
    return QuickTileDialogGrid(
      geometry: grid,
      // A question rises over the list, and the list comes back after it.
      child: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : Motion.tile,
        switchInCurve: const Interval(0.3, 1, curve: Curves.easeOutCubic),
        switchOutCurve: const Interval(0.7, 1),
        transitionBuilder: (child, motion) => FadeTransition(
          opacity: motion,
          child: SlideTransition(
            position: motion.drive(
              Tween(begin: const Offset(0, 0.06), end: Offset.zero),
            ),
            child: child,
          ),
        ),
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topCenter,
          children: [...previous, ?current],
        ),
        child: KeyedSubtree(
          key: ValueKey(prompt != null),
          child: prompt != null
              ? SingleChildScrollView(child: prompt)
              : _controls(context, grid, constraints.maxHeight),
        ),
      ),
    );
  }

  Widget _controls(
    BuildContext context,
    QuickTileGridGeometry grid,
    double height,
  ) {
    final header = Column(
      children: [
        ShadePageHeader(
          title: title,
          onBack: onBack,
          onSettings: onMoreSettings,
        ),
        ShadePageSwitch(
          title: 'Use $title',
          value: powered,
          onChanged: onToggle == null || powerChanging
              ? null
              : (_) => onToggle!(),
        ),
      ],
    );
    // While the keyboard recedes there may be too little room to pin both.
    final pin = height >= 140 + grid.row;
    final list = CustomScrollView(
      primary: false,
      shrinkWrap: true,
      slivers: [
        if (!pin) SliverToBoxAdapter(child: header),
        for (final notice in notices)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.only(top: grid.gutter),
              child: notice,
            ),
          ),
        results,
      ],
    );
    if (!pin) return list;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        Flexible(child: list),
      ],
    );
  }
}

/// A page of quick settings: it takes the tiles' place and lies on the shade
/// like them. Without a shade it is a panel in the middle of the screen. The
/// popup host handles taps outside it. With no [height], the page is as tall
/// as its content.
class ShadeDialogFrame extends StatelessWidget {
  const ShadeDialogFrame({
    required this.height,
    required this.builder,
    super.key,
  });

  final double? height;
  final LayoutWidgetBuilder builder;

  @override
  Widget build(BuildContext context) =>
      ShadeReferenceViewport(child: ShadePagePlace(builder: _buildPage));

  Widget _buildPage(BuildContext context, Rect? panel) {
    final theme = context.shellTheme;
    final view = MediaQuery.sizeOf(context);
    final safe = MediaQuery.paddingOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    const inset = 12.0;
    final width =
        panel?.width ??
        (view.width > view.height
            ? (view.width / 2).clamp(
                colorOsReferenceShortSide,
                colorOsReferenceShortSide *
                    ShadeReferenceGeometry.landscapeGrowth,
              )
            : view.width - inset * 2);
    final bottom = (keyboard > 0 ? keyboard : safe.bottom) + inset;
    // A panel scrolled up still leaves its page clear of the status bar.
    final top = (panel?.top ?? 0).clamp(
      safe.top + inset,
      (view.height * 0.4).clamp(safe.top + inset, double.infinity),
    );
    final page = Container(
      width: width,
      height: height,
      decoration: panel == null
          ? BoxDecoration(
              color: context.shellColors.panelBackground,
              borderRadius: theme.borderRadius(36),
            )
          : null,
      padding: panel == null
          ? const EdgeInsets.fromLTRB(10, 8, 10, 12)
          : EdgeInsets.zero,
      child: FocusTraversalGroup(child: LayoutBuilder(builder: builder)),
    );
    if (panel == null) {
      return Padding(
        padding: EdgeInsets.fromLTRB(inset, top, inset, bottom),
        child: Center(child: page),
      );
    }
    return Padding(
      padding: EdgeInsets.only(left: panel.left, top: top, bottom: bottom),
      child: Align(
        alignment: Alignment.topLeft,
        child: GoogleOnGlass(child: page),
      ),
    );
  }
}

class ConnectionScan extends StatelessWidget {
  const ConnectionScan({
    required this.label,
    required this.onScan,
    this.busy = false,
    this.stop = false,
    super.key,
  });

  final String label;
  final VoidCallback? onScan;
  final bool busy;
  final bool stop;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: onScan,
      child: busy
          ? SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: context.shellTheme.accent,
              ),
            )
          : Icon(
              stop ? Symbols.stopFilled : Symbols.refresh,
              size: 20,
              color: stop
                  ? context.shellTheme.accent
                  : context.shellColors.textSecondary,
            ),
    ),
  );
}

class ConnectionSection extends StatelessWidget {
  const ConnectionSection({
    required this.title,
    required this.child,
    this.scan,
    super.key,
  });

  final String title;
  final Widget? scan;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (QuickTileDialogGrid.maybeOf(context) == null) return child;
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        style: ShellText.base.copyWith(
                          color: context.shellColors.textSecondary,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                  ?scan,
                ],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Keep each group's existing signal/connection order. The desktop continues
/// to use the service's single ungrouped list.
Widget connectionList(
  BuildContext context, {
  required String name,
  required int count,
  required bool Function(int index) saved,
  required String savedTitle,
  required String nearbyTitle,
  required Widget? scan,
  required IndexedWidgetBuilder itemBuilder,
  Widget? footer,
}) {
  final grid = QuickTileDialogGrid.maybeOf(context);
  if (grid != null) {
    final known = <int>[];
    final nearby = <int>[];
    for (var index = 0; index < count; index++) {
      (saved(index) ? known : nearby).add(index);
    }
    Widget section(String title, List<int> indices, Widget? action) =>
        ConnectionSection(
          title: title,
          scan: action,
          child: SliverList.separated(
            itemCount: indices.length,
            separatorBuilder: (_, _) => SizedBox(height: grid.gutter),
            itemBuilder: (context, index) =>
                itemBuilder(context, indices[index]),
          ),
        );
    return SliverMainAxisGroup(
      slivers: [
        if (known.isNotEmpty) section(savedTitle, known, scan),
        if (nearby.isNotEmpty)
          section(nearbyTitle, nearby, known.isEmpty ? scan : null),
        if (footer != null) SliverToBoxAdapter(child: footer),
      ],
    );
  }
  return ListView.separated(
    key: PageStorageKey<String>(name),
    itemCount: count + (footer == null ? 0 : 1),
    separatorBuilder: (_, _) => const SizedBox(height: 7),
    itemBuilder: (context, index) =>
        index < count ? itemBuilder(context, index) : footer!,
  );
}

class ConnectionEmpty extends StatelessWidget {
  const ConnectionEmpty({
    required this.icon,
    required this.title,
    required this.body,
    super.key,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final mobile = QuickTileDialogGrid.maybeOf(context) != null;
    final content = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 330),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 36, color: context.shellColors.textTertiary),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: mobile
                  ? ShellText.cardTitle.copyWith(fontSize: 18)
                  : ShellText.cardTitle,
            ),
            const SizedBox(height: 5),
            Text(
              body,
              textAlign: TextAlign.center,
              style: ShellText.base.copyWith(
                color: context.shellColors.textTertiary,
                fontSize: mobile ? 14 : 11.5,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
    return mobile
        ? SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 22),
              child: content,
            ),
          )
        : content;
  }
}

Widget connectionLoading(BuildContext context) {
  final spinner = Center(
    child: SizedBox.square(
      dimension: 25,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        color: context.shellTheme.accent,
      ),
    ),
  );
  return QuickTileDialogGrid.maybeOf(context) == null
      ? spinner
      : SliverToBoxAdapter(
          child: Padding(padding: const EdgeInsets.all(32), child: spinner),
        );
}

typedef ConnectionAction = ({IconData icon, String label, VoidCallback onTap});

/// Keep destructive and trust actions separate from the connection target.
class MobileConnectionTile extends StatefulWidget {
  const MobileConnectionTile({
    required this.icon,
    required this.title,
    required this.status,
    required this.semanticLabel,
    required this.connected,
    required this.enabled,
    required this.busy,
    required this.onTap,
    required this.actions,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? status;
  final String semanticLabel;
  final bool connected;
  final bool enabled;
  final bool busy;
  final VoidCallback onTap;
  final List<ConnectionAction> actions;

  @override
  State<MobileConnectionTile> createState() => _MobileConnectionTileState();
}

class _MobileConnectionTileState extends State<MobileConnectionTile> {
  bool _expanded = false;

  void _toggle() {
    setState(() => _expanded = !_expanded);
    if (!_expanded) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : Motion.tile,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final grid = QuickTileDialogGrid.maybeOf(context)!;
    final canManage = widget.actions.isNotEmpty && !widget.busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: grid.capsule,
          child: QuickTile(
            wide: true,
            icon: widget.icon,
            title: widget.title,
            subtitle: widget.status,
            semanticLabel: widget.semanticLabel,
            active: widget.connected,
            busy: widget.busy,
            enabled: widget.enabled && !widget.busy,
            onTap: widget.onTap,
            onDetails: canManage ? _toggle : null,
            detailsExpanded: _expanded,
          ),
        ),
        _Unfold(
          open: _expanded && canManage,
          children: [
            for (final action in widget.actions)
              Padding(
                padding: EdgeInsetsDirectional.only(
                  start: grid.gutter,
                  top: grid.gutter / 2,
                ),
                child: SizedBox(
                  height: grid.capsule,
                  child: QuickTile(
                    wide: true,
                    isAction: true,
                    icon: action.icon,
                    title: action.label,
                    active: false,
                    onTap: () {
                      setState(() => _expanded = false);
                      action.onTap();
                    },
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// A row's actions, which open below it and push the rest down.
class _Unfold extends StatelessWidget {
  const _Unfold({required this.open, required this.children});

  final bool open;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Motion.tile;
    return AnimatedSize(
      duration: duration,
      curve: Motion.md3EmphasizedDecelerate,
      alignment: Alignment.topCenter,
      child: !open
          ? const SizedBox(width: double.infinity)
          : TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: duration,
              curve: Curves.easeOutCubic,
              builder: (context, shown, child) =>
                  Opacity(opacity: shown, child: child),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
    );
  }
}
