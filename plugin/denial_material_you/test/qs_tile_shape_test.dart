import 'package:denial_flutter_sdk/theme.dart';
import 'package:denial_material_you/src/color/theme.dart';
import 'package:denial_material_you/src/panels/qs_math.dart';
import 'package:denial_material_you/src/panels/qs_tiles.dart';
import 'package:denial_material_you/src/widgets/liquid_slider.dart';
import 'package:denial_material_you/src/widgets/symbols.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child) => ProviderScope(
  child: MaterialApp(
    home: ShellTheme(
      data: const ShellThemeData(colors: ShellColorScheme.dark),
      child: MaterialYouScope(
        child: Center(
          child: SizedBox(
            width: 180,
            height: QsLayoutMetrics.gridTileHeight,
            child: child,
          ),
        ),
      ),
    ),
  ),
);

double _corner(WidgetTester tester) {
  final body = tester.widget<Material>(
    find
        .descendant(
          of: find.byType(QsWideTile),
          matching: find.byType(Material),
        )
        .first,
  );
  final shape = body.shape! as RoundedRectangleBorder;
  return (shape.borderRadius as BorderRadius).topLeft.x;
}

void main() {
  testWidgets('a tile is round while off and squarer while on', (tester) async {
    Widget tile(bool on) => _host(
      QsWideTile(
        icon: Symbols.wifi,
        title: 'Wi-Fi',
        subtitle: '',
        on: on,
        onToggle: () {},
      ),
    );
    await tester.pumpWidget(tile(false));
    await tester.pumpAndSettle();
    expect(_corner(tester), QsLayoutMetrics.gridTileHeight / 2);

    await tester.pumpWidget(tile(true));
    await tester.pumpAndSettle();
    expect(_corner(tester), closeTo(QsLayoutMetrics.gridTileRadius, 0.5));
  });

  testWidgets('dragging a level keeps working with the percentage shown', (
    tester,
  ) async {
    var level = 0.5;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) => LiquidSlider(
            value: level,
            icon: Symbols.musicNote,
            label: 'Volume',
            splitTrack: true,
            axis: Axis.horizontal,
            colors: const LiquidSliderColors(
              track: Colors.black,
              fill: Colors.blue,
              onTrack: Colors.white,
              onFill: Colors.black,
            ),
            onChanged: (v) => setState(() => level = v),
            onChangeEnd: (_) {},
          ),
        ),
      ),
    );
    await tester.drag(find.byType(LiquidSlider), const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(level, greaterThan(0.6));
    expect(tester.takeException(), isNull);
  });
}
