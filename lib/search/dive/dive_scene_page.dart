import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart' as fs;
import 'package:vector_math/vector_math.dart' as vm;
import 'dive_data.dart';
import 'dive_point_dialog.dart';
import '../../utils/theme.dart';

class DiveScenePage extends StatefulWidget {
  const DiveScenePage({super.key, this.dive = dive1350});
  final DiveDefinition dive;
  @override
  State<DiveScenePage> createState() => _DiveScenePageState();
}

class _DiveScenePageState extends State<DiveScenePage> {
  fs.Scene? _scene;
  DiveLayout? _layout;
  List<DivePoint> _selected = [];
  String? _error;
  double _yaw = -.35, _pitch = .12, _zoom = 1, _startZoom = 1;
  bool _closeUp = false;
  bool get _ja => Localizations.localeOf(context).languageCode == 'ja';
  String _text(String ja, String en) => _ja ? ja : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    fs.Scene? pending;
    try {
      final points =
          parseDiveCsv(await rootBundle.loadString(widget.dive.asset));
      await fs.Scene.initializeStaticResources();
      if (!mounted) return;
      final layout = DiveLayout(points);
      final scene = pending = fs.Scene();
      _buildOcean(scene, layout);
      final geometry = fs.SphereGeometry(radius: .29, segments: 24, rings: 16);
      final white = fs.PhysicallyBasedMaterial()
        ..baseColorFactor = vm.Vector4(1, 1, 1, 1)
        ..roughnessFactor = .65
        ..metallicFactor = 0
        ..emissiveFactor = vm.Vector4(.35, .35, .35, 1);
      for (final marker in layout.markers) {
        scene.add(fs.Node(mesh: fs.Mesh(geometry, white))
          ..position = layout.position(marker.first));
      }
      setState(() {
        _scene = scene;
        _layout = layout;
      });
      pending = null;
    } catch (e, stack) {
      pending?.dispose();
      debugPrint('Dive scene initialization failed: $e\n$stack');
      if (mounted) setState(() => _error = e.toString());
    }
  }

  fs.UnlitMaterial _flat(double r, double g, double b) => fs.UnlitMaterial()
    ..baseColorFactor = vm.Vector4(r, g, b, 1)
    ..displayReferred = true
    ..doubleSided = true;

  void _box(fs.Scene scene, vm.Vector3 size, vm.Vector3 position,
      fs.Material material) {
    scene.add(fs.Node(mesh: fs.Mesh(fs.CuboidGeometry(size), material))
      ..position = position);
  }

  void _buildOcean(fs.Scene scene, DiveLayout layout) {
    final halfWidth = layout.halfWidth;
    final halfDepth = layout.halfDepth;
    // Keep all four sides open so the translucent bottom remains visible
    // from every orbit angle. The page background supplies the deep-water dark.
    // Only the 0 m outline remains; there is no filled surface plane.
    final waterline = _flat(.48, .69, .76);
    for (final z in [-halfDepth, halfDepth]) {
      _box(scene, vm.Vector3(halfWidth * 2, .05, .05), vm.Vector3(0, 0, z),
          waterline);
    }
    for (final x in [-halfWidth, halfWidth]) {
      _box(scene, vm.Vector3(.05, .05, halfDepth * 2), vm.Vector3(x, 0, 0),
          waterline);
    }
    // A flat reference plane at the deepest CSV observation, not terrain.
    final bottom = _flat(.30, .38, .44)
      ..displayReferred = false
      ..alphaMode = fs.AlphaMode.blend
      ..baseColorFactor = vm.Vector4(.30, .38, .44, .4);
    scene.add(fs.Node(
        mesh: fs.Mesh(
            fs.PlaneGeometry(width: halfWidth * 2, depth: halfDepth * 2),
            bottom))
      ..position = vm.Vector3(0, -layout.deepestDepth / 100, 0));
    final edge = _flat(.12, .27, .34);
    for (final x in [-halfWidth, halfWidth]) {
      for (final z in [-halfDepth, halfDepth]) {
        _box(scene, vm.Vector3(.025, 70, .025), vm.Vector3(x, -35, z), edge);
      }
    }
    for (final depth in [1000, 2000, 3000, 4000, 5000, 6000, 7000]) {
      _box(scene, vm.Vector3(halfWidth * 2, .02, .02),
          vm.Vector3(0, -depth / 100, halfDepth), edge);
      _box(scene, vm.Vector3(.02, .02, halfDepth * 2),
          vm.Vector3(-halfWidth, -depth / 100, 0), edge);
    }
  }

  fs.OrthographicCamera _camera() {
    final target =
        vm.Vector3(0, _closeUp ? -_layout!.focusDepth / 100 : -35, 0);
    return fs.OrthographicCamera(
      position: target +
          vm.Vector3(85 * math.sin(_yaw), 85 * _pitch, -85 * math.cos(_yaw)),
      target: target,
      projection: fs.OrthographicProjection(
          size: fs.OrthographicSize.contain(
              _layout!.viewWidth, _closeUp ? 16 : 76),
          zoom: _zoom,
          far: 250),
    );
  }

  void _pick(Offset tap, Size size, fs.Camera camera) {
    final layout = _layout!;
    DivePoint? nearest;
    double distance = 24; // A finger-sized target even in the full-depth view.
    for (final marker in layout.markers) {
      final p = marker.first;
      final screen = camera.worldToScreen(layout.position(p), size);
      if (screen == null) continue;
      final d = (screen - tap).distance;
      if (d < distance) {
        distance = d;
        nearest = p;
      }
    }
    if (nearest != null) _showObservations(nearest);
  }

  Future<void> _showObservations(DivePoint point) async {
    if (_selected.isNotEmpty) return;
    final layout = _layout!;
    final selected = layout.nearby(point);
    setState(() => _selected = [
          for (final marker in layout.markers)
            if (selected.contains(marker.first)) marker.first,
        ]);
    await showDialog<void>(
      context: context,
      builder: (_) => Theme(
        data: ThemeData.dark(useMaterial3: true),
        child: DivePointDialog(
            points: selected,
            japanese: _ja,
            areaSideMeters: widget.dive.areaSideMeters),
      ),
    );
    if (mounted) setState(() => _selected = []);
  }

  @override
  void dispose() {
    _scene?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData.dark(useMaterial3: true),
      child: Scaffold(
        backgroundColor: const Color(0xff030811),
        appBar: AppBar(
          backgroundColor: const Color(0xff07121f),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                  _text('しんかい6500 · Dive ${widget.dive.number}',
                      'SHINKAI 6500 · Dive ${widget.dive.number}'),
                  style: MaritimeTheme.textTheme.headlineMedium
                      ?.copyWith(fontSize: 17)),
              Text(widget.dive.dateLabel(_ja),
                  style: MaritimeTheme.textTheme.headlineMedium
                      ?.copyWith(fontSize: 12)),
            ],
          ),
          actions: [
            IconButton(
              tooltip: _closeUp
                  ? _text('全深度', 'Full depth')
                  : _text('地点を拡大', 'Inspect points'),
              icon: Icon(_closeUp ? Icons.zoom_out_map : Icons.zoom_in),
              onPressed: () => setState(() {
                _closeUp = !_closeUp;
                _zoom = 1;
              }),
            ),
            IconButton(
                tooltip: _text('視点を戻す', 'Reset view'),
                icon: const Icon(Icons.restart_alt),
                onPressed: () => setState(() {
                      _yaw = -.35;
                      _pitch = .12;
                      _zoom = 1;
                      _closeUp = false;
                    }))
          ],
        ),
        body: SafeArea(
          child: _scene == null
              ? Center(
                  child: _error == null
                      ? const CircularProgressIndicator()
                      : Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                              '${_text('3D表示を開始できませんでした。アプリを再起動してください。', 'Could not start the 3D view. Restart the app.')}\n\n$_error')))
              : LayoutBuilder(builder: (context, constraints) {
                  final size = constraints.biggest;
                  final camera = _camera();
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (event) =>
                        _pick(event.localPosition, size, camera),
                    onScaleStart: (_) => _startZoom = _zoom,
                    onScaleUpdate: (event) => setState(() {
                      if (event.pointerCount > 1) {
                        _zoom = (_startZoom * event.scale).clamp(.7, 2.5);
                      } else {
                        _yaw = (_yaw + event.focalPointDelta.dx * .008) %
                            (2 * math.pi);
                        _pitch = (_pitch + event.focalPointDelta.dy * .002)
                            .clamp(.04, .35);
                      }
                    }),
                    child: Stack(fit: StackFit.expand, children: [
                      IgnorePointer(
                        child: CustomPaint(painter: _OceanBackground(camera)),
                      ),
                      fs.SceneView(_scene!,
                          camera: camera,
                          // Keep rendering while GPU resources finish loading.
                          maxFrameRate: 30,
                          errorBuilder: (context, error, stack) => Center(
                              child: Text(_text('3D描画エラー: $error',
                                  '3D rendering error: $error')))),
                      IgnorePointer(
                          child: CustomPaint(
                              painter: _DepthLabels(
                                  camera, _layout!, _selected, _closeUp))),
                      for (final marker in _layout!.markers)
                        if (marker.length > 1)
                          if (camera.worldToScreen(
                                  _layout!.position(marker.first), size)
                              case final screen?)
                            Positioned(
                              left: screen.dx + 4,
                              top: screen.dy - 34,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _showObservations(marker.first),
                                child: Padding(
                                  padding: const EdgeInsets.all(9),
                                  child: Text('×${marker.length}',
                                      style: const TextStyle(
                                          color: Color(0xffc3d6df),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600)),
                                ),
                              ),
                            ),
                    ]),
                  );
                }),
        ),
      ),
    );
  }
}

/// A screen background, never a 3D wall: it cannot occlude the bottom.
class _OceanBackground extends CustomPainter {
  _OceanBackground(this.camera);
  final fs.Camera camera;
  static const deepWater = Color(0xff030811);

  @override
  void paint(Canvas canvas, Size size) {
    final surface = camera.worldToScreen(vm.Vector3.zero(), size);
    final twilightEnd = camera.worldToScreen(vm.Vector3(0, -2, 0), size);
    final paint = Paint()..color = deepWater;
    if (surface != null && twilightEnd != null && twilightEnd.dy > surface.dy) {
      // Project the 0 m and -200 m levels using the same camera as the scene.
      // Clamp extends muted blue above the surface and navy below -200 m, including
      // when the entire transition is off-screen in the close-up view.
      paint.shader = ui.Gradient.linear(
        Offset(0, surface.dy),
        Offset(0, twilightEnd.dy),
        const [
          Color(0xff78b2c6),
          Color(0xff3f839b),
          Color(0xff0b2e40),
          deepWater
        ],
        const [0, .35, .7, 1],
        TileMode.clamp,
      );
    }
    canvas.drawRect(Offset.zero & size, paint);
  }

  @override
  bool shouldRepaint(covariant _OceanBackground oldDelegate) =>
      oldDelegate.camera != camera;
}

class _DepthLabels extends CustomPainter {
  _DepthLabels(this.camera, this.layout, this.selected, this.closeUp);
  final fs.Camera camera;
  final DiveLayout layout;
  final List<DivePoint> selected;
  final bool closeUp;

  Color _textColor(double screenY, Size size, {bool north = false}) {
    final surface = camera.worldToScreen(vm.Vector3.zero(), size);
    final deep = camera.worldToScreen(vm.Vector3(0, -2, 0), size);
    final onBlue = surface != null &&
        deep != null &&
        screenY < surface.dy + (deep.dy - surface.dy) * .4;
    if (onBlue) {
      return north ? const Color(0xff064957) : const Color(0xff12313e);
    }
    return north ? const Color(0xff8ce4f3) : const Color(0xffc3d6df);
  }

  void _label(Canvas canvas, Size size, double depth, String text) {
    // The ruler remains at the screen's left edge while its heights track
    // the corresponding depth in the 3D scene.
    final p = camera.worldToScreen(vm.Vector3(0, -depth / 100, 0), size);
    if (p == null || p.dy < 0 || p.dy > size.height - 16) return;
    final painter = TextPainter(
        text: TextSpan(
            text: text,
            style: TextStyle(fontSize: 11, color: _textColor(p.dy + 6, size))),
        textDirection: TextDirection.ltr)
      ..layout();
    painter.paint(canvas, Offset(4, p.dy));
  }

  void _drawCompass(Canvas canvas, Size size) {
    for (final direction in layout.compassPositions.entries) {
      final point = camera.worldToScreen(direction.value, size);
      if (point == null) continue;
      final label = TextPainter(
        text: TextSpan(
          text: direction.key,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: _textColor(point.dy, size, north: direction.key == 'N'),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final origin = point - Offset(label.width / 2, label.height / 2);
      if (origin.dx < 0 ||
          origin.dy < 0 ||
          origin.dx + label.width > size.width ||
          origin.dy + label.height > size.height) {
        continue;
      }
      label.paint(canvas, origin);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (!closeUp) {
      _drawCompass(canvas, size);
      for (final depth in [0, 1000, 2000, 3000, 4000, 5000, 6000, 7000]) {
        _label(canvas, size, depth.toDouble(),
            depth == 0 ? 'Depth(km)' : '−${depth ~/ 1000}');
      }
    }
    for (final p in selected) {
      final screen = camera.worldToScreen(layout.position(p), size);
      if (screen != null) {
        canvas.drawCircle(
            screen,
            10,
            Paint()
              ..color = const Color(0xff8ce4f3)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DepthLabels oldDelegate) => true;
}
