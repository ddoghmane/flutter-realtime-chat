import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/main.dart';

void main() {
  testWidgets('Affiche la page de connexion au démarrage', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp(loggedIn: false));

    expect(find.text('Créer un compte'), findsOneWidget);
    expect(find.byType(TextField), findsWidgets);
    expect(find.byType(ElevatedButton), findsWidgets);
  });
}
