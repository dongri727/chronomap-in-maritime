import 'package:acorn_client/acorn_client.dart';
//import 'package:chronomap_in_maritime/search/search_model.dart';
import 'package:flutter/material.dart';
import 'dive/dive_scene_page.dart';
import 'dive/dive_data.dart';

class ClassicViewPage extends StatelessWidget {
  final List<Principal> listPrincipal;
  final List<int>? principalIds;
  final List<Map<String, dynamic>>? maritimeData;
  const ClassicViewPage(
      {super.key,
      required this.listPrincipal,
      this.principalIds,
      this.maritimeData});

  @override
  Widget build(BuildContext context) {
    // API responses may have different ordering; join titles by principal ID.
    final namesByPrincipalId = <int, String>{
      for (final data in maritimeData ?? <Map<String, dynamic>>[])
        if (data['principalId'] is int && data['name'] is String)
          data['principalId'] as int: data['name'] as String,
    };
    return Scaffold(
      body: Container(
        constraints: const BoxConstraints.expand(),
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/images/sea.png'),
            fit: BoxFit.cover,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              const SizedBox(height: 20),
              // 取得されたListをListTileとして表示
              Expanded(
                child: ListView.builder(
                  itemCount: listPrincipal.length,
                  itemBuilder: (context, index) {
                    final principalId = listPrincipal[index].id;
                    final dive = divesByPrincipalId[principalId];
                    return Card(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Row(children: [
                          Expanded(
                              child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${listPrincipal[index].annee}-${listPrincipal[index].month}-${listPrincipal[index].day}',
                                style: const TextStyle(fontSize: 14),
                              ),
                              const SizedBox(
                                height: 4,
                              ),
                              Text(
                                namesByPrincipalId[principalId] ?? 'N/A',
                              ),
                              const SizedBox(
                                height: 2,
                              ),
                              Text(
                                '${listPrincipal[index].location}, ${listPrincipal[index].precise}',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          )),
                          if (dive != null)
                            IconButton(
                              key: ValueKey('dive-$principalId-button'),
                              tooltip: Localizations.localeOf(context)
                                          .languageCode ==
                                      'ja'
                                  ? '潜航地点を3Dで見る'
                                  : 'View dive in 3D',
                              icon: const Icon(Icons.view_in_ar),
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                    builder: (_) => DiveScenePage(dive: dive)),
                              ),
                            ),
                        ]),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
