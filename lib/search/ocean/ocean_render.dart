import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart' as fs;
import 'package:vector_math/vector_math.dart' as vm;
import 'package:vector_math/vector_math_64.dart' as vm64;
import 'ocean_data.dart';

/// Wrap the two halves of the existing equirectangular map at the chosen seam.
/// The same north-up image is available to the software fallback.
Future<ui.Image> oceanImage(Ocean ocean) async {
  const w = 2048, h = 1024;
  final data =
      await rootBundle.load('assets/images/world.topo.bathy.200401.jpg');
  final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      targetWidth: w,
      targetHeight: h);
  final frame = await codec.getNextFrame();
  codec.dispose();
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final paint = Paint()
    ..colorFilter = const ColorFilter.matrix([
      .36,
      .13,
      0,
      0,
      4,
      .16,
      .52,
      .10,
      0,
      24,
      .06,
      .35,
      .47,
      0,
      36,
      0,
      0,
      0,
      1,
      0,
    ]);
  final shift = w * ocean.center / 360;
  canvas.drawImage(frame.image, Offset(-shift, 0), paint);
  if (shift > 0) canvas.drawImage(frame.image, Offset(w - shift, 0), paint);
  final picture = recorder.endRecording();
  frame.image.dispose();
  try {
    return await picture.toImage(w, h);
  } finally {
    picture.dispose();
  }
}

class OceanRenderer {
  OceanRenderer(fs.Texture2D texture, List<OceanEvent> events) {
    // PlaneGeometry starts V at the south edge; the raster starts at north.
    final material = fs.UnlitMaterial(colorTexture: texture)
      ..baseColorTextureTransform = fs.TextureTransform(
          scale: vm.Vector2(1, -1), offset: vm.Vector2(0, 1))
      ..baseColorFactor = vm.Vector4(1, 1, 1, .79)
      ..doubleSided = true
      ..alphaMode = fs.AlphaMode.blend;
    plane = fs.Node(
        mesh: fs.Mesh(fs.PlaneGeometry(width: 360, depth: 180), material));
    scene.add(plane);
    final geometry = fs.SphereGeometry(radius: 1, segments: 14, rings: 10);
    fs.Mesh dot(double r, double g, double b) => fs.Mesh(
        geometry,
        fs.UnlitMaterial()
          ..displayReferred = true
          ..baseColorFactor = vm.Vector4(r, g, b, 1));
    white = dot(.95, .98, 1);
    muted = dot(.45, .62, .72);
    gold = dot(1, .8, .25);
    for (final e in events) {
      final node = fs.Node(mesh: white);
      nodes[e] = node;
      scene.add(node);
    }
  }
  final scene = fs.Scene();
  late final fs.Node plane;
  late final fs.Mesh white, muted, gold;
  final nodes = <OceanEvent, fs.Node>{};
  void update(OceanView view, double level, OceanEvent? selected) {
    plane.position = vm.Vector3(0, view.y(level), 0);
    for (final entry in nodes.entries) {
      final active = entry.key == selected;
      final mesh = active
          ? gold
          : selected == null
              ? white
              : muted;
      if (entry.value.mesh != mesh) entry.value.mesh = mesh;
      entry.value
        ..position = view.position(entry.key)
        ..scale = vm.Vector3.all((active ? 5 : 3.6) / view.pixels);
    }
  }
}

/// Precompute line work in longitude/latitude space, breaking at map seams
/// and gaps between unrelated geographic features.
Path oceanPath(List<dynamic> rows, Ocean ocean, double gap) {
  final path = Path();
  Offset? previous;
  for (final row in rows) {
    if (row is! List || row.length < 2 || row[0] is! num || row[1] is! num) {
      previous = null;
      continue;
    }
    final p = Offset(
        ocean.x((row[0] as num).toDouble()), -(row[1] as num).toDouble());
    if (previous == null || (p - previous).distance > gap) {
      path.moveTo(p.dx, p.dy);
    } else {
      path.lineTo(p.dx, p.dy);
    }
    previous = p;
  }
  return path;
}

class OceanOverlay extends CustomPainter {
  OceanOverlay(this.view, this.level, this.layers, this.ridges, this.trenches,
      this.selected, this.fallback, this.image);
  final OceanView view;
  final double level;
  final List<Path> layers;
  final bool ridges, trenches, fallback;
  final OceanEvent? selected;
  final ui.Image? image;

  @override
  void paint(Canvas canvas, Size size) {
    final y = view.y(level);
    final origin = view.screen(vm.Vector3(0, y, 0));
    final dx = (view.screen(vm.Vector3(180, y, 0)) - origin) / 180;
    final dy = (view.screen(vm.Vector3(0, y, -90)) - origin) / 90;
    canvas.save();
    canvas.transform(vm64.Matrix4(dx.dx, dx.dy, 0, 0, dy.dx, dy.dy, 0, 0, 0, 0,
            1, 0, origin.dx, origin.dy, 0, 1)
        .storage);
    const rect = Rect.fromLTRB(-180, -90, 180, 90);
    if (fallback) {
      canvas.drawRect(rect, Paint()..color = const Color(0xff113349));
      final map = image;
      if (map != null) {
        canvas.drawImageRect(
            map,
            Rect.fromLTWH(0, 0, map.width.toDouble(), map.height.toDouble()),
            rect,
            Paint()
              ..filterQuality = FilterQuality.medium
              ..color = Colors.white70);
      }
    }
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawRect(
        rect,
        stroke
          ..color = const Color(0x8875c5d9)
          ..strokeWidth = .9 / view.pixels);
    canvas.drawPath(
        layers[0],
        stroke
          ..color = const Color(0xa0abdfec)
          ..strokeWidth = .85 / view.pixels);
    stroke.strokeWidth = 1.5 / view.pixels;
    if (ridges) {
      canvas.drawPath(layers[1], stroke..color = const Color(0xff76ddba));
    }
    if (trenches) {
      canvas.drawPath(layers[2], stroke..color = const Color(0xffff8978));
    }
    canvas.restore();
    final active = selected;
    if (active != null) {
      final p = view.point(active);
      final foot = view.screen(view.position(active, level));
      stroke
        ..color = const Color(0xbfffd058)
        ..strokeWidth = 1.2;
      canvas.drawLine(p, foot, stroke);
      canvas.drawCircle(foot, 9, stroke);
      canvas.drawCircle(p, 14, Paint()..color = const Color(0x33ffcb42));
    }
    for (final event in view.timeline.events) {
      final p = view.point(event);
      if (!size.contains(p)) continue;
      canvas.drawCircle(
          p,
          4.3,
          stroke
            ..color = Colors.black54
            ..strokeWidth = 1.3);
      if (fallback) {
        canvas.drawCircle(p, 3.6,
            Paint()..color = active == null ? Colors.white : Colors.blueGrey);
      }
    }
    if (active != null) {
      canvas.drawCircle(
          view.point(active), 5, Paint()..color = const Color(0xffffd154));
    }
  }

  @override
  bool shouldRepaint(OceanOverlay old) => true;
}
