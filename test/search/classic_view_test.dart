import 'package:acorn_client/acorn_client.dart';
import 'package:chronomap_in_maritime/search/classic_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Principal principal(int id) => Principal(
      id: id,
      period: 'AD',
      annee: '$id',
      month: 1,
      day: 2,
      point: 0,
      affair: 'Original $id',
      location: 'Location $id',
      precise: 'Precise $id',
    );

void expectCard(int id, String title) {
  final card =
      find.ancestor(of: find.text('$id-1-2'), matching: find.byType(Card));
  expect(card, findsOneWidget);
  expect(find.descendant(of: card, matching: find.text(title)), findsOneWidget);
  expect(
    find.descendant(
      of: card,
      matching: find.text('Location $id, Precise $id'),
    ),
    findsOneWidget,
  );
}

void main() {
  for (final prefix in ['Title', 'タイトル']) {
    testWidgets('Matches shuffled $prefix titles by principal ID',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: ClassicViewPage(
          listPrincipal: [47, 379, 385].map(principal).toList(),
          maritimeData: [
            for (final id in [385, 47, 379])
              {'principalId': id, 'name': '$prefix $id'},
          ],
        ),
      ));

      for (final id in [47, 379, 385]) {
        expectCard(id, '$prefix $id');
        expect(
            find.descendant(
                of: find.ancestor(
                    of: find.text('$id-1-2'), matching: find.byType(Card)),
                matching: find.byKey(ValueKey('dive-$id-button'))),
            findsOneWidget);
      }
    });
  }

  testWidgets('Missing title does not borrow another principal title',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: ClassicViewPage(
        listPrincipal: [47, 379, 385].map(principal).toList(),
        maritimeData: const [
          {'principalId': 385, 'name': 'Title 385'},
          {'principalId': 47, 'name': 'Title 47'},
        ],
      ),
    ));

    expectCard(47, 'Title 47');
    expectCard(379, 'N/A');
    expectCard(385, 'Title 385');
  });

  testWidgets('Null map data shows fallback', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: ClassicViewPage(listPrincipal: [principal(47)]),
    ));
    expectCard(47, 'N/A');
  });
}
