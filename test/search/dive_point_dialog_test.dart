import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chronomap_in_maritime/search/dive/dive_data.dart';
import 'package:chronomap_in_maritime/search/dive/dive_point_dialog.dart';

void main() {
  final points = parseDiveCsv(File(diveAsset).readAsStringSync());
  for (final japanese in [true, false]) {
    testWidgets(
        'ID 379 shares one marker and five untimed observations ($japanese)',
        (tester) async {
      final dive = divesByPrincipalId[379]!;
      final csv = await rootBundle.loadString(dive.asset, cache: false);
      final layout = DiveLayout(parseDiveCsv(csv));
      expect(layout.deepestDepth, 2606);
      final marker = layout.markers.single;
      expect(marker, hasLength(5));
      expect(marker.first.title, 'Discovery of Solitaire hydrothermal field');
      expect(marker.last.title, 'Liger chimney site observed');
      final selected = layout.nearby(marker.first);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: DivePointDialog(
          points: selected,
          japanese: japanese,
          areaSideMeters: dive.areaSideMeters,
        )),
      ));
      expect(
          find.text(japanese ? '時刻不明  ·  −2606 m' : 'Time unknown  ·  −2606 m'),
          findsOneWidget);
      expect(find.textContaining('00:00'), findsNothing);
      for (final point in marker) {
        expect(find.text(point.title), findsOneWidget);
      }
    });

    testWidgets('Nearby observations share a dismissible popup ($japanese)',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
          home: Builder(
              builder: (context) => Scaffold(
                    body: TextButton(
                        onPressed: () => showDialog<void>(
                            context: context,
                            builder: (_) => DivePointDialog(
                                points: DiveLayout(points).nearby(points[2]),
                                japanese: japanese)),
                        child: const Text('Open')),
                  ))));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text(points[2].title), findsOneWidget);
      expect(find.text(points[3].title), findsOneWidget);
      expect(find.text('19:26 UTC  ·  −4962 m'), findsOneWidget);
      expect(find.text(points[1].title), findsNothing);
      await tester.tap(find.text(japanese ? '閉じる' : 'Close'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Open'), findsOneWidget);
    });
  }
}
