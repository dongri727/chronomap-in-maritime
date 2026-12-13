import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:chronomap_in_maritime/search/dive/dive_data.dart';

void main() {
  final points = parseDiveCsv(File(diveAsset).readAsStringSync());
  final layout = DiveLayout(points);
  test('CSV keeps five timed observations and absolute depth', () {
    expect(points, hasLength(5));
    expect(points.first.time, DateTime.utc(2013, 6, 22, 16, 32));
    expect(points.first.title, 'Seafloor Landing');
    expect(points.last.title, 'Departure from the Seafloor');
    for (final p in points) {
      final position = layout.position(p);
      expect(position.y, closeTo(-p.depth / 100, 1e-5));
      expect(position.x.abs(), lessThan(7));
      expect(position.z.abs(), lessThan(5));
    }
  });
  test('Either Beebe 125 point reveals both titles, but not Beebe Woods', () {
    for (final p in [points[2], points[3]]) {
      expect(layout.nearby(p), [points[2], points[3]]);
    }
    expect(layout.nearby(points[1]), [points[1]]);
  });
  test('Bad or missing coordinates fail instead of becoming surface points',
      () {
    final csv = File(diveAsset).readAsStringSync();
    expect(() => parseDiveCsv(csv.replaceFirst('4967', 'NaN')),
        throwsFormatException);
    expect(() => parseDiveCsv(csv.replaceFirst('4967', '-4967')),
        throwsFormatException);
    expect(() => parseDiveCsv('datetime,title\n2013-06-22,Landing'),
        throwsFormatException);
  });
}
