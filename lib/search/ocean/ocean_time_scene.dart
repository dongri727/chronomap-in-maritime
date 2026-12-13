import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:acorn_client/acorn_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_scene/scene.dart' as fs;
import '../dive/dive_data.dart';
import '../dive/dive_scene_page.dart';
import 'ocean_data.dart';
import 'ocean_render.dart';

const _cyan = Color(0xff88deed);
const _gold = Color(0xffffd154);

class OceanTimeScene extends StatefulWidget {
  const OceanTimeScene(
      {super.key,
      required this.ocean,
      required this.rows,
      required this.principals,
      required this.coast,
      required this.ridges,
      required this.trenches});
  final Ocean ocean;
  final List<Map<String, dynamic>> rows;
  final List<Principal> principals;
  final List<dynamic> coast, ridges, trenches;
  @override
  State<OceanTimeScene> createState() => _OceanTimeSceneState();
}

class _OceanTimeSceneState extends State<OceanTimeScene>
    with SingleTickerProviderStateMixin {
  late OceanTimeline timeline;
  late List<Path> layers;
  late final motion =
      AnimationController(vsync: this, lowerBound: 0, upperBound: 1, value: .5);
  OceanRenderer? renderer;
  ui.Image? image;
  OceanEvent? selected;
  bool flat = false, ridges = false, trenches = false;
  double yaw = -.14, tilt = .72, zoom = 1, startZoom = 1;
  Offset pan = Offset.zero;
  int generation = 0;

  String label(String ja, String en, String fr) =>
      switch (Localizations.localeOf(context).languageCode) {
        'ja' => ja,
        'fr' => fr,
        _ => en,
      };

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(OceanTimeScene old) {
    super.didUpdateWidget(old);
    if (old.ocean != widget.ocean ||
        old.rows != widget.rows ||
        old.principals != widget.principals ||
        old.coast != widget.coast ||
        old.ridges != widget.ridges ||
        old.trenches != widget.trenches) {
      reset();
      load();
    }
  }

  void load() {
    final id = ++generation;
    renderer?.scene.dispose();
    renderer = null;
    image?.dispose();
    image = null;
    timeline =
        OceanTimeline(OceanEvent.fromSearch(widget.rows, widget.principals));
    layers = [
      oceanPath(widget.coast, widget.ocean, 4),
      oceanPath(widget.ridges, widget.ocean, 16),
      oceanPath(widget.trenches, widget.ocean, 12)
    ];
    if (timeline.events.isNotEmpty) initialize(id);
  }

  Future<void> initialize(int id) async {
    ui.Image? map;
    try {
      map = await oceanImage(widget.ocean);
      if (!mounted || id != generation) return;
      await fs.Scene.initializeStaticResources();
      if (!mounted || id != generation) return;
      final texture = await fs.Texture2D.fromImage(map);
      if (!mounted || id != generation) return;
      renderer = OceanRenderer(texture, timeline.events);
    } catch (error) {
      debugPrint('Ocean map using canvas: $error');
    } finally {
      if (mounted && id == generation) {
        setState(() => image = map);
      } else {
        map?.dispose();
      }
    }
  }

  @override
  void dispose() {
    motion.dispose();
    renderer?.scene.dispose();
    image?.dispose();
    super.dispose();
  }

  void reset() {
    flat = false;
    yaw = -.14;
    tilt = .72;
    zoom = 1;
    pan = Offset.zero;
    selected = null;
    motion.value = .5;
  }

  void choose(OceanEvent? event) {
    setState(() => selected = event);
    if (event != null) {
      motion.animateTo(timeline.level(event),
          duration: const Duration(milliseconds: 550),
          curve: Curves.easeInOutCubic);
    }
  }

  Future<void> pick(Offset position, OceanView view) async {
    final hits = view.hits(position);
    if (hits.length < 2) {
      choose(hits.firstOrNull);
      return;
    }
    final event = await showModalBottomSheet<OceanEvent>(
        context: context,
        showDragHandle: true,
        useSafeArea: true,
        backgroundColor: const Color(0xff102535),
        builder: (context) => ListView.builder(
            shrinkWrap: true,
            itemCount: hits.length,
            itemBuilder: (_, i) => ListTile(
                title: Text(hits[i].title,
                    style: const TextStyle(color: Colors.white)),
                subtitle: Text('${hits[i].date}   ·   ${hits[i].coordinates}',
                    style: const TextStyle(color: _cyan)),
                onTap: () => Navigator.pop(context, hits[i]))));
    if (mounted && event != null && timeline.events.contains(event)) {
      choose(event);
    }
  }

  void gesture(ScaleUpdateDetails d, Size size) {
    setState(() {
      if (d.pointerCount > 1 || flat) {
        final next = (startZoom * d.scale).clamp(1.0, 7.0);
        final focal = d.localFocalPoint - size.center(Offset.zero);
        final delta = focal - (focal - pan - d.focalPointDelta) * (next / zoom);
        zoom = next;
        final bounds = size.center(Offset.zero) * (zoom - 1);
        pan = Offset(delta.dx.clamp(-bounds.dx, bounds.dx),
            delta.dy.clamp(-bounds.dy, bounds.dy));
      } else {
        yaw = (yaw + d.focalPointDelta.dx * .009) % (2 * math.pi);
        tilt = (tilt + d.focalPointDelta.dy * .005).clamp(.23, 1.28);
      }
    });
  }

  Widget toolbar() {
    final count = timeline.events.length;
    return SizedBox(
        height: 46,
        child: Row(children: [
          const SizedBox(width: 14),
          const Icon(Icons.scatter_plot_outlined, color: _cyan, size: 17),
          const SizedBox(width: 7),
          Expanded(
              child: Text(
                  label('$count件', '$count events', '$count événements'),
                  style:
                      const TextStyle(color: Color(0xffc2dae6), fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis)),
          PopupMenuButton<int>(
              tooltip: label('地図のレイヤー', 'Map layers', 'Couches'),
              icon: Icon(Icons.layers_outlined,
                  color: ridges || trenches ? _cyan : Colors.white70),
              onSelected: (i) => setState(() {
                    if (i == 0) {
                      ridges = !ridges;
                    } else {
                      trenches = !trenches;
                    }
                  }),
              itemBuilder: (_) => [
                    CheckedPopupMenuItem(
                        value: 0,
                        checked: ridges,
                        child: Text(label('海嶺', 'Ridges', 'Dorsales'),
                            style: const TextStyle(color: Color(0xff76ddba)))),
                    CheckedPopupMenuItem(
                        value: 1,
                        checked: trenches,
                        child: Text(label('海溝', 'Trenches', 'Fosses'),
                            style: const TextStyle(color: Color(0xffff8978)))),
                  ]),
          IconButton(
              tooltip: flat
                  ? label('時間軸に戻る', 'Time view', 'Vue temporelle')
                  : label('真上から見る', 'Top view', 'Vue de dessus'),
              icon: Icon(flat ? Icons.view_in_ar : Icons.map_outlined,
                  color: flat ? _cyan : Colors.white70),
              onPressed: () => setState(() {
                    flat = !flat;
                    zoom = 1;
                    pan = Offset.zero;
                  })),
          IconButton(
              tooltip: label('視点を戻す', 'Reset view', 'Réinitialiser'),
              icon: const Icon(Icons.restart_alt, color: Colors.white70),
              onPressed: () => setState(reset)),
        ]));
  }

  Widget details(OceanEvent e, double maxHeight) {
    final dive = divesByPrincipalId[e.id];
    return Container(
        constraints: BoxConstraints(maxHeight: maxHeight),
        decoration: const BoxDecoration(
            color: Color(0xff102536),
            border: Border(top: BorderSide(color: Color(0xff355468)))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
              child: SingleChildScrollView(
                  key: ObjectKey(e),
                  padding: const EdgeInsets.fromLTRB(17, 12, 4, 14),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.date,
                            style: const TextStyle(
                                color: _gold,
                                fontWeight: FontWeight.w600,
                                fontSize: 14)),
                        const SizedBox(height: 3),
                        Text(e.title,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                height: 1.35)),
                        const SizedBox(height: 5),
                        Text(e.coordinates,
                            style: const TextStyle(color: _cyan, fontSize: 12)),
                      ]))),
          if (dive != null)
            IconButton(
                tooltip:
                    label('潜航地点を3Dで見る', 'View dive in 3D', 'Plongée en 3D'),
                icon: const Icon(Icons.view_in_ar, color: _cyan),
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => DiveScenePage(dive: dive)))),
          IconButton(
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              icon: const Icon(Icons.close, size: 20, color: Colors.white70),
              onPressed: () => choose(null)),
        ]));
  }

  Widget rail(OceanView view) {
    // Keep the control reachable even when the user zooms into one period.
    final top = view.railY(1).clamp(15.0, view.size.height - 15);
    final bottom = view.railY(0).clamp(15.0, view.size.height - 15);
    if (bottom - top < 24) return const SizedBox.shrink();
    void scrub(Offset p) {
      final t = ((view.railY(0) - p.dy) / (view.railY(0) - view.railY(1)))
          .clamp(0.0, 1.0);
      if (selected != null) setState(() => selected = null);
      motion.value = t;
    }

    void snap() {
      motion.animateTo(timeline.level(timeline.closest(motion.value)),
          duration: const Duration(milliseconds: 180), curve: Curves.easeOut);
    }

    final events = timeline.events;
    final ticks = <OceanEvent>[];
    for (final e in [
      events.first,
      events.last,
      for (final t in [.5, .25, .75]) timeline.closest(t)
    ]) {
      final h = view.railY(timeline.level(e));
      if (h < top - 1 ||
          h > bottom + 1 ||
          ticks.any((a) => (h - view.railY(timeline.level(a))).abs() < 36)) {
        continue;
      }
      ticks.add(e);
    }
    final cursor = view.railY(motion.value);
    final nearest = timeline.closest(motion.value);
    final onDate = (timeline.level(nearest) - motion.value).abs() < .000001;
    final oneYear = events.first.year == events.last.year;
    Widget tick(OceanEvent e, double y, bool active) => Positioned(
        top: y - 12,
        left: 3,
        right: 13,
        height: 24,
        child: Align(
            alignment: Alignment.centerRight,
            child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(oneYear ? e.date : e.year,
                    style: TextStyle(
                        fontSize: 12,
                        color: active ? _gold : const Color(0xffb9cfdc),
                        fontWeight:
                            active ? FontWeight.bold : FontWeight.normal)))));
    return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          scrub(d.localPosition);
          snap();
        },
        onVerticalDragUpdate: (d) => scrub(d.localPosition),
        onVerticalDragEnd: (_) => snap(),
        child: Stack(children: [
          Positioned(
              top: top,
              bottom: view.size.height - bottom,
              right: 6,
              width: 1,
              child: const ColoredBox(color: Color(0x805e9db0))),
          for (final e in ticks)
            Positioned(
                top: view.railY(timeline.level(e)) - .5,
                right: 3,
                width: 7,
                height: 1,
                child: const ColoredBox(color: Color(0xff89b5c6))),
          for (final e in ticks)
            if (!onDate || (view.railY(timeline.level(e)) - cursor).abs() > 25)
              tick(e, view.railY(timeline.level(e)), false),
          if (onDate) tick(nearest, cursor, true),
          Positioned(
              top: cursor - 5,
              right: 1.5,
              child: const DecoratedBox(
                  decoration:
                      BoxDecoration(color: _gold, shape: BoxShape.circle),
                  child: SizedBox.square(dimension: 10))),
        ]));
  }

  Widget plot(Size size) {
    if (size.width < 90 || size.height < 40) return const SizedBox.shrink();
    final hasRail = !flat && timeline.span > 0;
    final railWidth = hasRail ? 60.0 : 0.0;
    final view = OceanView(widget.ocean, timeline,
        Size(size.width - railWidth, size.height), yaw, tilt, zoom, pan, flat);
    final gpu = renderer;
    gpu?.update(view, motion.value, selected);
    Widget overlay(bool fallback) => CustomPaint(
        painter: OceanOverlay(view, motion.value, layers, ridges, trenches,
            selected, fallback, image));
    return Row(children: [
      if (hasRail)
        SizedBox(width: railWidth, height: size.height, child: rail(view)),
      Expanded(
          child: ClipRect(
              child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) => pick(d.localPosition, view),
        onScaleStart: (_) => startZoom = zoom,
        onScaleUpdate: (d) => gesture(d, view.size),
        child: IgnorePointer(
            child: Stack(fit: StackFit.expand, children: [
          if (gpu != null)
            fs.SceneView(gpu.scene,
                camera: view.camera,
                maxFrameRate: 30,
                errorBuilder: (_, error, stack) => overlay(true)),
          overlay(gpu == null),
        ])),
      ))),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
        data: ThemeData.dark(useMaterial3: true),
        child: DecoratedBox(
          decoration: const BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                Color(0xff0d2335),
                Color(0xff06121f),
                Color(0xff030912)
              ])),
          child: SafeArea(
              top: false,
              child: timeline.events.isEmpty
                  ? Center(
                      child: Text(
                          label('位置情報のある記録はありません', 'No mapped events',
                              'Aucun événement localisé'),
                          style: const TextStyle(color: Colors.white70)))
                  : LayoutBuilder(builder: (_, bounds) {
                      final wide = bounds.maxWidth > 600 &&
                          bounds.maxWidth > bounds.maxHeight * 1.6;
                      final chart = Expanded(
                          child: LayoutBuilder(
                              builder: (_, box) => AnimatedBuilder(
                                  animation: motion,
                                  builder: (_, __) => plot(box.biggest))));
                      return Column(children: [
                        toolbar(),
                        if (wide)
                          Expanded(
                              child: Row(children: [
                            chart,
                            if (selected case final e?)
                              SizedBox(
                                  width: bounds.maxWidth * .34,
                                  child: details(e, bounds.maxHeight - 46)),
                          ]))
                        else ...[
                          chart,
                          if (selected case final e?)
                            details(e, bounds.maxHeight * .32),
                        ],
                      ]);
                    })),
        ));
  }
}
