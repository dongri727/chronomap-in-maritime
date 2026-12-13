import 'package:flutter/material.dart';
import 'package:chronomap_in_maritime/search/ocean/ocean_time_scene.dart';
import 'package:chronomap_in_maritime/search/ocean/ocean_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart' as vm;
import 'classic_view_test.dart' show principal;

void main() {
  testWidgets(
      'Overlapping points show titles only on request and open the chosen record',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: OceanTimeScene(
      ocean: Ocean.atlantic,
      rows: const [
        {
          'principalId': 47,
          'name': 'Dive A',
          'value': [0, 0, 1]
        },
        {
          'principalId': 379,
          'name': 'Dive B',
          'value': [0, 0, 1]
        },
      ],
      principals: [principal(379), principal(47)],
      coast: const [],
      ridges: const [],
      trenches: const [],
    ))));
    expect(find.text('Dive A'), findsNothing);
    expect(find.text('Dive B'), findsNothing);
    await tester.tapAt(
        tester.getCenter(find.byType(OceanTimeScene)) + const Offset(0, 23));
    await tester.pumpAndSettle();
    expect(find.text('Dive A'), findsOneWidget);
    await tester.tap(find.text('Dive B'));
    await tester.pumpAndSettle();
    expect(find.text('Dive A'), findsNothing);
    expect(find.text('Dive B'), findsOneWidget);
    expect(find.text('379-01-02'), findsOneWidget);
    expect(find.byTooltip('View dive in 3D'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Dive B'), findsNothing);
  });

  final events = OceanEvent.fromSearch([
    {
      'principalId': 385,
      'name': 'Japan',
      'value': [143, 37, 90]
    },
    {
      'principalId': 379,
      'name': 'Solitaire',
      'value': [65, -19, 10]
    },
    {
      'principalId': 47,
      'name': 'Cayman',
      'value': [-81, 18, 110]
    },
    {
      'principalId': 123,
      'name': 'Missing',
      'value': [null, null, 5]
    },
  ], [47, 379, 385].map(principal).toList());
  final timeline = OceanTimeline(events);
  test('Search identity, original coordinates and logarithmic spacing', () {
    expect(events.map((e) => e.id), [379, 385, 47]);
    expect(events[1].date, '385-01-02');
    expect(events.last.coordinates, '18.000°N   81.000°W');
    expect(timeline.level(events[1]), closeTo(.8, 1e-6));
    expect(Ocean.pacific.x(155), 0);
    expect(Ocean.pacific.x(-179) - Ocean.pacific.x(179), 2);
  });
  for (final ocean in Ocean.values) {
    test('$ocean: north is up and east right in plan view', () {
      final view = OceanView(
          ocean, timeline, const Size(360, 620), 1, .7, 1, Offset.zero, true);
      final origin = view.screen(vm.Vector3.zero());
      expect(view.screen(vm.Vector3(0, 0, 90)).dy, lessThan(origin.dy));
      expect(view.screen(vm.Vector3(180, 0, 0)).dx, greaterThan(origin.dx));
      for (final event in events) {
        expect(view.hits(view.point(event)), contains(event));
      }
    });
    test('$ocean: map remains within the default frame at all dates and angles',
        () {
      for (final size in [const Size(290, 620), const Size(740, 190)]) {
        for (final yaw in [0.0, .6, 1.57, 2.3, 3.14, 4.7]) {
          final v =
              OceanView(ocean, timeline, size, yaw, .72, 1, Offset.zero, false);
          expect(v.railY(1), lessThan(v.railY(0)));
          for (final level in [0.0, 1.0]) {
            for (final x in [-180.0, 180.0]) {
              for (final z in [-90.0, 90.0]) {
                expect(size.contains(v.screen(vm.Vector3(x, v.y(level), z))),
                    isTrue);
              }
            }
          }
          for (final e in events) {
            expect(v.screen(v.position(e, timeline.level(e))), v.point(e));
            expect(v.hits(v.point(e)), contains(e));
          }
        }
      }
    });
  }
  test('Two events with the same position and date can both be selected', () {
    final grouped = OceanTimeline([
      events.first,
      const OceanEvent(9, 'Other', '2009', '2009', 65, -19, 10)
    ]);
    final v = OceanView(Ocean.pacific, grouped, const Size(320, 600), 0, .7, 1,
        Offset.zero, false);
    expect(grouped.level(events.first), .5);
    expect(v.hits(v.point(events.first)), unorderedEquals(grouped.events));
    expect(v.hits(Offset.zero), isEmpty);
  });
}
