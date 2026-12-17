import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:party_games/main.dart';

void main() {
  testWidgets('affiche la phase 1 et permet le mode sombre', (WidgetTester tester) async {
    await tester.pumpWidget(const PartyGamesApp());

    expect(find.text('المرحلة 1: الشبكة'), findsOneWidget);
    expect(find.byIcon(Icons.dark_mode), findsOneWidget);

    await tester.tap(find.byIcon(Icons.dark_mode));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.light_mode), findsOneWidget);
  });
}
