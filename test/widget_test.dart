import 'package:flutter_test/flutter_test.dart';
import 'package:party_games/main.dart';

void main() {
  testWidgets('affiche le titre de la phase 1', (WidgetTester tester) async {
    await tester.pumpWidget(const PartyGamesApp());

    expect(find.text('المرحلة 1: الشبكة'), findsOneWidget);
  });
}
