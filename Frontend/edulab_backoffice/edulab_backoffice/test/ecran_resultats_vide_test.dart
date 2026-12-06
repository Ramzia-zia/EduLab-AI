import 'package:edulab_backoffice/core/donnees/depot.dart';
import 'package:edulab_backoffice/core/donnees/modeles_provisoires.dart';
import 'package:edulab_backoffice/features/enseignant/ecran_resultats_classe.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('EcranResultatsClasse affiche message guide si classe vide',
      (tester) async {
    final conteneur = ProviderContainer(
      overrides: [
        resultatsClasseProvider('classe1').overrideWith((ref) async {
          return ResultatsClasse(
            classe_nom: 'Classe Test',
            synthese: false,
            nb_eleves: 0,
            nb_tentatives: 0,
            nb_tentatives_terminees: 0,
            score_moyen: null,
            eleves: const [],
            par_experience: const [],
            erreurs_frequentes: const [],
          );
        }),
      ],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: conteneur,
        child: const MaterialApp(
            home: EcranResultatsClasse(classe_id: 'classe1')),
      ),
    );

    await tester.pumpAndSettle();

    expect(
        find.text(
            'Cette classe n\'a pas encore d\'élèves. Allez dans « Classes » pour ajouter des élèves.'),
        findsOneWidget);
  });

  testWidgets(
      'EcranResultatsClasse affiche message guide si aucune tentative',
      (tester) async {
    final conteneur = ProviderContainer(
      overrides: [
        resultatsClasseProvider('classe1').overrideWith((ref) async {
          return ResultatsClasse(
            classe_nom: 'Classe Test',
            synthese: true,
            nb_eleves: 5,
            nb_tentatives: 0,
            nb_tentatives_terminees: 0,
            score_moyen: null,
            eleves: [
              ResultatEleve(
                profil_id: 'eleve1',
                nom: 'Eleve 1',
                experiences_faites: 0,
                score_moyen: null,
                derniere_activite: null,
              ),
            ],
            par_experience: const [],
            erreurs_frequentes: const [],
          );
        }),
      ],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: conteneur,
        child: const MaterialApp(
            home: EcranResultatsClasse(classe_id: 'classe1')),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Aucune tentative enregistrée pour le moment.'),
        findsOneWidget);
    expect(
        find.text(
            'Les élèves n\'ont pas encore commencé d\'expérience. Envoyez-leur un message avec une simulation depuis « Messages ».'),
        findsOneWidget);
  });
}
