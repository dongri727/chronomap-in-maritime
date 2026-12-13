import 'dart:io';
import 'dart:ui' show Offset, Size;

import 'package:chronomap_in_maritime/search/dive/dive_data.dart';
import 'package:flutter_scene/scene.dart' as fs;
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart' as vm;

void main() {
  for (final dive in [dive1350, dive1257]) {
    test('Dive ${dive.number} compass and observations agree from all sides',
        () {
      final points = parseDiveCsv(File(dive.asset).readAsStringSync());
      final layout = DiveLayout(points);
      final compass = layout.compassPositions;
      final westToEast = [...points]
        ..sort((a, b) => a.longitude.compareTo(b.longitude));
      final southToNorth = [...points]
        ..sort((a, b) => a.latitude.compareTo(b.latitude));

      void checkView(String near, String far, String left, String right,
          List<DivePoint> leftToRight) {
        final target = vm.Vector3(0, -35, 0);
        final eye = compass[near]!.normalized() * 85;
        eye.y = 10;
        final camera = fs.OrthographicCamera(
          position: target + eye,
          target: target,
          projection: fs.OrthographicProjection(
              size: fs.OrthographicSize.contain(layout.viewWidth, 76),
              far: 250),
        );
        Offset screen(vm.Vector3 position) =>
            camera.worldToScreen(position, const Size(400, 760))!;
        expect(
            screen(compass[near]!).dy, greaterThan(screen(compass[far]!).dy));
        expect(screen(compass[left]!).dx, lessThan(screen(compass[right]!).dx));
        final xs =
            leftToRight.map((p) => screen(layout.position(p)).dx).toList();
        for (var i = 1; i < xs.length; i++) {
          expect(xs[i], greaterThan(xs[i - 1]), reason: 'Facing $far');
        }
      }

      checkView('S', 'N', 'W', 'E', westToEast);
      checkView('N', 'S', 'E', 'W', westToEast.reversed.toList());
      checkView('E', 'W', 'S', 'N', southToNorth);
      checkView('W', 'E', 'N', 'S', southToNorth.reversed.toList());
    });
  }
}
