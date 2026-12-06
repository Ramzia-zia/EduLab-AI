import 'package:edulab_backoffice/features/enseignant/widgets/bloc_demarrage_enseignant.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
      'BlocDemarrageEnseignant affiche 3 etapes quand aLanceExperience=false et non masque',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BlocDemarrageEnseignant(aLanceExperience: false),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Bienvenue dans Edulab'), findsOneWidget);
    expect(find.text('Créez vos classes'), findsOneWidget);
    expect(find.text('Ajoutez des cours ou exercices'), findsOneWidget);
    expect(find.text('Envoyez un message avec une expérience'), findsOneWidget);
    expect(find.text('Masquer'), findsOneWidget);
  });

  testWidgets(
      'BlocDemarrageEnseignant ne s affiche pas quand aLanceExperience=true',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BlocDemarrageEnseignant(aLanceExperience: true),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Bienvenue dans Edulab'), findsNothing);
  });

  testWidgets('BlocDemarrageEnseignant masque apres clic sur Masquer',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BlocDemarrageEnseignant(aLanceExperience: false),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Bienvenue dans Edulab'), findsOneWidget);

    await tester.tap(find.text('Masquer'));
    await tester.pumpAndSettle();

    expect(find.text('Bienvenue dans Edulab'), findsNothing);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('onboarding_enseignant_masque'), true);
  });

  testWidgets(
      'BlocDemarrageEnseignant ne s affiche pas si deja masque en preference',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'onboarding_enseignant_masque': true});

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BlocDemarrageEnseignant(aLanceExperience: false),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Bienvenue dans Edulab'), findsNothing);
  });
}
