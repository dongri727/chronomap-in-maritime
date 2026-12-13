import 'dart:math' as math;
import 'dart:ui';

import 'package:acorn_client/acorn_client.dart';
import 'package:flutter_scene/scene.dart' as fs;
import 'package:vector_math/vector_math.dart' as vm;

enum Ocean {
  atlantic(0),
  pacific(155);

  const Ocean(this.center);
  final double center;
  double x(double longitude) => (longitude - center + 180) % 360 - 180;
}

class OceanEvent {
  const OceanEvent(
      this.id, this.title, this.year, this.date, this.lon, this.lat, this.time);
  final int id;
  final String title, year, date;
  final double lon, lat, time;

  String get coordinates {
    String degree(double n, String positive, String negative) =>
        "${n.abs().toStringAsFixed(3)}°${n < 0 ? negative : positive}";
    return "${degree(lat, 'N', 'S')}   ${degree(lon, 'E', 'W')}";
  }

  static List<OceanEvent> fromSearch(
      List<Map<String, dynamic>> rows, List<Principal> principals) {
    final byId = {for (final p in principals) p.id: p};
    final events = <OceanEvent>[];
    for (final row in rows) {
      final id = row['principalId'];
      final v = row['value'];
      if (id is! int ||
          v is! List ||
          v.length < 3 ||
          !v.take(3).every((n) => n is num && n.isFinite)) {
        continue;
      }
      final lon = (v[0] as num).toDouble(), lat = (v[1] as num).toDouble();
      if (lon.abs() > 180 || lat.abs() > 90) continue;
      final p = byId[id];
      final year = p?.annee ?? row['year']?.toString() ?? '—';
      final date = [
        year,
        if (p != null && p.month > 0) ...[
          p.month.toString().padLeft(2, '0'),
          if (p.day > 0) p.day.toString().padLeft(2, '0'),
        ]
      ].join('-');
      final title = row['name']?.toString().trim() ?? '';
      events.add(OceanEvent(id, title.isEmpty ? p?.affair ?? '—' : title, year,
          date, lon, lat, (v[2] as num).toDouble()));
    }
    return events..sort((a, b) => a.time.compareTo(b.time));
  }
}

/// Keep the original logarithmic spacing, including dates before the common era.
class OceanTimeline {
  OceanTimeline(this.events);
  final List<OceanEvent> events;
  late final span = events.last.time - events.first.time;
  double level(OceanEvent e) =>
      span == 0 ? .5 : (e.time - events.first.time) / span;
  OceanEvent closest(double levelToFind) => events.reduce((a, b) =>
      (level(a) - levelToFind).abs() <= (level(b) - levelToFind).abs() ? a : b);
}

/// X points east, Z north, and Y toward more recent events.
class OceanView {
  OceanView(this.ocean, this.timeline, this.size, double yaw, double tilt,
      double zoom, Offset pan, this.flat) {
    final angle = flat ? 0.0 : yaw;
    final sin = math.sin(angle), cos = math.cos(angle);
    final wide = size.aspectRatio > 1.6;
    final elevation = wide ? tilt * .64 : tilt;
    final rise = flat ? 1.0 : math.sin(elevation);
    final forward = flat ? 0.0 : math.cos(elevation);
    final across = 360 * cos.abs() + 180 * sin.abs();
    final along = (180 * cos.abs() + 360 * sin.abs()) * rise;
    final hasSpan = timeline.span > 0 && !flat;
    // Reserve room for the entire map even at the earliest and latest dates.
    final mapFraction = !hasSpan
        ? 1.0
        : wide
            ? .65
            : .53;
    final fit = math.min(
        size.width / (across + 18), size.height * mapFraction / (along + 18));
    pixels = fit * zoom;
    height = hasSpan ? (size.height / fit - along - 18) / forward : 0;
    camera = fs.OrthographicCamera(
      position: vm.Vector3(sin * forward, rise, -cos * forward) * 5000,
      target: vm.Vector3.zero(),
      up: flat ? vm.Vector3(0, 0, 1) : vm.Vector3(0, 1, 0),
      projection: fs.OrthographicProjection(
          size: fs.OrthographicSize.width(size.width / pixels),
          offset: vm.Vector2(-pan.dx / pixels, pan.dy / pixels),
          far: 12000),
    );
  }
  final Ocean ocean;
  final OceanTimeline timeline;
  final Size size;
  final bool flat;
  late final double height, pixels;
  late final fs.OrthographicCamera camera;
  double y(double level) => (level - .5) * height;
  vm.Vector3 position(OceanEvent e, [double? level]) =>
      vm.Vector3(ocean.x(e.lon), y(level ?? timeline.level(e)), e.lat);
  Offset screen(vm.Vector3 p) => camera.worldToScreen(p, size)!;
  Offset point(OceanEvent e) => screen(position(e));
  double railY(double level) => screen(vm.Vector3(0, y(level), 0)).dy;
  List<OceanEvent> hits(Offset tap) {
    final hits = <(OceanEvent, double)>[];
    for (final e in timeline.events) {
      final d = (point(e) - tap).distance;
      if (d <= 21) hits.add((e, d));
    }
    hits.sort((a, b) => a.$2.compareTo(b.$2));
    return [for (final h in hits) h.$1];
  }
}
