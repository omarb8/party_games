import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:party_games/main.dart';

void main() {
  testWidgets('affiche les actions créer et rejoindre',
      (WidgetTester tester) async {
    await tester.pumpWidget(const PartyGamesApp());

    expect(find.text('إنشاء لعبة جديدة'), findsOneWidget);
    expect(find.text('الانضمام إلى اللعبة'), findsOneWidget);
    expect(find.byIcon(Icons.dark_mode), findsOneWidget);
  });

  testWidgets('permet de basculer en mode sombre', (WidgetTester tester) async {
    await tester.pumpWidget(const PartyGamesApp());

    await tester.tap(find.byIcon(Icons.dark_mode));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.light_mode), findsOneWidget);
  });
}
