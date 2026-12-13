// Offline entry point for the dive experiment:
// flutter run -t lib/main_dive_preview.dart -d <device-id>
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'search/dive/dive_scene_page.dart';
import 'search/dive/dive_data.dart';

void main() {
  const principalId =
      int.fromEnvironment('DIVE_PRINCIPAL_ID', defaultValue: 47);
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: const Locale('ja'),
    supportedLocales: const [Locale('ja'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: DiveScenePage(dive: divesByPrincipalId[principalId] ?? dive1350),
  ));
}
