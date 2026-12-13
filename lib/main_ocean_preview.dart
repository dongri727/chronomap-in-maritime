// Offline preview of the two ocean tabs using the bundled dive observations.
// flutter run -t lib/main_ocean_preview.dart
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:acorn_client/acorn_client.dart';
import 'search/dive/dive_data.dart';
import 'search/ocean/ocean_data.dart';
import 'search/ocean/ocean_time_scene.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final principals = <Principal>[];
  final rows = <Map<String, dynamic>>[];
  for (final entry in divesByPrincipalId.entries) {
    final dive = entry.value;
    final point = parseDiveCsv(await rootBundle.loadString(dive.asset)).first;
    final date = point.time;
    final time =
        ((date.year - 1) * 366 + (date.month - 1) * 30.5 + date.day).round();
    final title = 'しんかい6500 · Dive ${dive.number}';
    principals.add(Principal(
        id: entry.key,
        period: 'AD',
        annee: '${date.year}',
        month: date.month,
        day: date.day,
        point: time,
        affair: title,
        location: '',
        precise: ''));
    rows.add({
      'principalId': entry.key,
      'name': title,
      'value': [
        point.longitude,
        point.latitude,
        5885 - 1000 * math.log(768600 - time) / math.ln10
      ]
    });
  }
  Future<List<dynamic>> layer(String name) async =>
      jsonDecode(await rootBundle.loadString('assets/json/$name.json')) as List;
  final coast = await layer('coastline'),
      ridges = await layer('ridge'),
      trenches = await layer('trench');
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: const Locale('ja'),
    supportedLocales: const [Locale('ja'), Locale('en'), Locale('fr')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData.dark(useMaterial3: true),
    home: DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
              title: const Text('Result View'),
              backgroundColor: const Color(0xff071827),
              bottom: const TabBar(
                  indicatorColor: Colors.amber,
                  labelColor: Colors.white,
                  tabs: [Tab(text: 'Atlantic'), Tab(text: 'Pacific')])),
          body: TabBarView(
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final ocean in Ocean.values)
                  OceanTimeScene(
                      key: ValueKey(ocean),
                      ocean: ocean,
                      rows: rows,
                      principals: principals,
                      coast: coast,
                      ridges: ridges,
                      trenches: trenches),
              ]),
        )),
  ));
}
