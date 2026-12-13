import 'dart:math' as math;
import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:vector_math/vector_math.dart' as vm;

const dive1350 = DiveDefinition(
    '1350', '2013-06-22', 'assets/dives/Shinkai6500_Dive1350_20130622.csv');
const dive1257 = DiveDefinition(
    '1257', '2011-08-05', 'assets/dives/Shinkai6500_Dive1257_20110805.csv');
const dive1168 = DiveDefinition(
    '1168?', '2009-10-27', 'assets/dives/Shinkai6500_Dive1168?_20091027.csv',
    areaSideMeters: 50);
const divesByPrincipalId = {47: dive1350, 379: dive1168, 385: dive1257};
final diveAsset = dive1350.asset;

class DiveDefinition {
  const DiveDefinition(this.number, this.date, this.asset,
      {this.areaSideMeters});
  final String number, date, asset;
  final int? areaSideMeters;

  String dateLabel(bool japanese) =>
      DateFormat(japanese ? 'y年M月d日' : 'd MMMM y', 'en')
          .format(DateTime.parse(date));
}

class DivePoint {
  const DivePoint(
      this.time, this.latitude, this.longitude, this.depth, this.title,
      {this.shipTime = false, this.hasTime = true});
  final DateTime time;
  final double latitude, longitude, depth;
  final String title;
  final bool shipTime;
  final bool hasTime;
}

List<DivePoint> parseDiveCsv(String source) {
  final rows = const CsvToListConverter(eol: '\n')
      .convert(source.replaceAll('\r\n', '\n').trim());
  const positionColumns = ['latitude_deg', 'longitude_deg', 'depth_m', 'title'];
  if (rows.isEmpty ||
      rows.first.length != 5 ||
      !['datetime_utc', 'datetime_ship'].contains(rows.first[0]) ||
      rows.first.skip(1).join(',') != positionColumns.join(',')) {
    throw const FormatException('Unexpected dive CSV columns');
  }
  final shipTime = rows.first[0] == 'datetime_ship';
  double number(dynamic value) => double.parse(value.toString());
  final points = <DivePoint>[];
  for (final row in rows.skip(1)) {
    if (row.length != 5) throw const FormatException('Incomplete dive record');
    final timestamp = row[0].toString().trim();
    final parsedTime = DateTime.parse(timestamp);
    final hasTime = !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(timestamp);
    // Ship time has no supplied UTC offset: retain its wall-clock fields.
    final point = DivePoint(shipTime ? parsedTime : parsedTime.toUtc(),
        number(row[1]), number(row[2]), number(row[3]), row[4].toString(),
        shipTime: shipTime, hasTime: hasTime);
    if (!point.latitude.isFinite ||
        !point.longitude.isFinite ||
        !point.depth.isFinite ||
        point.latitude.abs() > 90 ||
        point.longitude.abs() > 180 ||
        point.depth < 0 ||
        point.depth > 7000 ||
        point.title.isEmpty) {
      throw const FormatException('Invalid dive position');
    }
    points.add(point);
  }
  if (points.isEmpty) throw const FormatException('No dive points');
  // Preserve source order when observation times are unknown.
  if (points.every((p) => p.hasTime)) {
    points.sort((a, b) => a.time.compareTo(b.time));
  }
  return points;
}

/// Local approximation for this small test area. One scene unit is 100 m
/// vertically; horizontal distances are exaggerated 3x for readability.
class DiveLayout {
  DiveLayout(this.points)
      : latitude = points.map((p) => p.latitude).reduce((a, b) => a + b) /
            points.length,
        longitude = points.map((p) => p.longitude).reduce((a, b) => a + b) /
            points.length;
  final List<DivePoint> points;
  // Only draw one sphere per recorded position, retaining every observation.
  late final markers = _groupByPosition();

  List<List<DivePoint>> _groupByPosition() {
    final groups = <(double, double, double), List<DivePoint>>{};
    for (final point in points) {
      final key = (point.latitude, point.longitude, point.depth);
      (groups[key] ??= []).add(point);
    }
    return groups.values.toList();
  }

  final double latitude, longitude;
  static const horizontalExaggeration = 3.0;

  // FlutterScene uses +Y up and +Z forward. Facing north, +X is east.
  vm.Vector3 meters(DivePoint p) => vm.Vector3(
      (p.longitude - longitude) * 111320 * math.cos(latitude * math.pi / 180),
      -p.depth,
      (p.latitude - latitude) * 111320);

  vm.Vector3 position(DivePoint p) {
    final m = meters(p);
    return vm.Vector3(m.x * .03, m.y * .01, m.z * .03);
  }

  double get deepestDepth => points.map((p) => p.depth).reduce(math.max);
  double get focusDepth =>
      points.map((p) => p.depth).reduce((a, b) => a + b) / points.length;
  double get halfWidth =>
      math.max(7, points.map((p) => position(p).x.abs()).reduce(math.max) + 1);
  double get halfDepth =>
      math.max(5, points.map((p) => position(p).z.abs()).reduce(math.max) + 1);
  double get viewWidth => math.max(
      24, 2 * math.sqrt(halfWidth * halfWidth + halfDepth * halfDepth) + 4);

  Map<String, vm.Vector3> get compassPositions => {
        'N': vm.Vector3(0, .5, halfDepth + 1),
        'E': vm.Vector3(halfWidth + 1, .5, 0),
        'S': vm.Vector3(0, .5, -halfDepth - 1),
        'W': vm.Vector3(-halfWidth - 1, .5, 0),
      };

  /// Include all observations at the selected position and within 5 m.
  List<DivePoint> nearby(DivePoint selected) =>
      points.where((p) => meters(p).distanceTo(meters(selected)) <= 5).toList();
}
