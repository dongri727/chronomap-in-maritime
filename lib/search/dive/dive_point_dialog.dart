import 'package:flutter/material.dart';
import 'dive_data.dart';

class DivePointDialog extends StatelessWidget {
  const DivePointDialog(
      {super.key,
      required this.points,
      required this.japanese,
      this.areaSideMeters});

  final List<DivePoint> points;
  final bool japanese;
  final int? areaSideMeters;

  String _details(DivePoint point) {
    final depth = '−${point.depth.toStringAsFixed(0)} m';
    if (!point.hasTime) {
      return "${japanese ? '時刻不明' : 'Time unknown'}  ·  $depth";
    }
    final time = point.time;
    final clock =
        time.toIso8601String().substring(11, time.second == 0 ? 16 : 19);
    final zone = point.shipTime ? (japanese ? '船内時刻' : 'Ship time') : 'UTC';
    return '$clock $zone  ·  $depth';
  }

  @override
  Widget build(BuildContext context) {
    final side = areaSideMeters;
    final sharedDetails = points.length > 1 &&
        points.every((p) => !p.hasTime && p.depth == points.first.depth);
    return AlertDialog(
      title: Text(side != null
          ? (japanese
              ? '約$side m四方での観測'
              : 'Observations within ~$side × $side m')
          : points.length > 1
              ? (japanese ? '同じ地点での観測' : 'Observations at this location')
              : (japanese ? '観測地点' : 'Observation')),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (sharedDetails) ...[
            Text(_details(points.first)),
            const SizedBox(height: 16),
          ],
          for (var i = 0; i < points.length; i++) ...[
            if (i > 0) const Divider(height: 24),
            Text(points[i].title,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            if (!sharedDetails) ...[
              const SizedBox(height: 8),
              Text(_details(points[i])),
            ],
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(japanese ? '閉じる' : 'Close'),
        ),
      ],
    );
  }
}
