import 'package:edulab_backoffice/core/donnees/depot.dart';
import 'package:edulab_backoffice/core/donnees/modeles_provisoires.dart';
import 'package:edulab_backoffice/core/theme/theme.dart';
import 'package:edulab_backoffice/core/widgets/cartes.dart';
import 'package:edulab_backoffice/features/ministere/ecran_simulations.dart';
import 'package:edulab_backoffice/features/ministere/ecran_tableau_ministere.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Tableau ministère affiche score moyen national avec définition',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tableauMinistereProvider.overrideWith(
            (ref) async => const TableauMinistere(
              nb_etablissements: 5,
              nb_enseignants: 25,
              nb_eleves: 150,
              taux_utilisation: null,
              performance_regions: [],
              etablissements_actifs: 5,
              etablissements_desactives: 0,
              simulations_realisees: 42,
              score_moyen_national: 73.5,
              eleves_actifs_30_jours: 120,
              par_matiere: [],
              classement_etablissements: [],
              etablissements_sans_activite: [],
              simulations_populaires: [],
            ),
          ),
        ],
        child: MaterialApp(
          theme: construireTheme(),
          home: const Scaffold(body: EcranTableauMinistere()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Score moyen national'), findsOneWidget);
    expect(
        find.text('Moyenne des scores de toutes les expériences terminées'),
        findsOneWidget);
    expect(find.text('73.5 %'), findsOneWidget);
  });

  testWidgets(
      'Tableau ministère affiche Non disponible si score moyen national null',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tableauMinistereProvider.overrideWith(
            (ref) async => const TableauMinistere(
              nb_etablissements: 5,
              nb_enseignants: 25,
              nb_eleves: 150,
              taux_utilisation: null,
              performance_regions: [],
              etablissements_actifs: 5,
              etablissements_desactives: 0,
              simulations_realisees: 0,
              score_moyen_national: null,
              eleves_actifs_30_jours: 0,
              par_matiere: [],
              classement_etablissements: [],
              etablissements_sans_activite: [],
              simulations_populaires: [],
            ),
          ),
        ],
        child: MaterialApp(
          theme: construireTheme(),
          home: const Scaffold(body: EcranTableauMinistere()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Score moyen national'), findsOneWidget);
    // Vérifie "Non disponible" dans la tuile, pas dans le graphique
    final tuiles = find.byType(TuileStat);
    var trouveNonDispo = false;
    for (var i = 0; i < tester.widgetList(tuiles).length; i++) {
      final tuile = tester.widget<TuileStat>(tuiles.at(i));
      if (tuile.libelle == 'Score moyen national' &&
          tuile.valeur == 'Non disponible') {
        trouveNonDispo = true;
        break;
      }
    }
    expect(trouveNonDispo, isTrue);
  });

  testWidgets(
      'Tableau ministère affiche message guide si graphique sans données',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tableauMinistereProvider.overrideWith(
            (ref) async => const TableauMinistere(
              nb_etablissements: 5,
              nb_enseignants: 25,
              nb_eleves: 150,
              taux_utilisation: null,
              performance_regions: [],
              etablissements_actifs: 5,
              etablissements_desactives: 0,
              simulations_realisees: 0,
              score_moyen_national: null,
              eleves_actifs_30_jours: 0,
              par_matiere: [],
              classement_etablissements: [],
              etablissements_sans_activite: [],
              simulations_populaires: [],
            ),
          ),
        ],
        child: MaterialApp(
          theme: construireTheme(),
          home: const Scaffold(body: EcranTableauMinistere()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
        find.text(
            'Pas encore de données. Les graphiques apparaîtront quand des élèves auront terminé des expériences.'),
        findsOneWidget);
  });

  testWidgets('Simulations affiche catalogue et bouton Essayer',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          catalogueExperiencesProvider.overrideWith((ref) async => const [
                ExperienceCatalogue(
                  id: 'titrage_acide_base',
                  matiere: 'chimie',
                  titre: 'Dosage acide-base',
                  niveau: 'terminale',
                  version: 1,
                ),
                ExperienceCatalogue(
                  id: 'focale_lentille',
                  matiere: 'physique',
                  titre: 'Focale d\'une lentille',
                  niveau: 'premiere',
                  version: 1,
                ),
              ]),
        ],
        child: MaterialApp(
          theme: construireTheme(),
          home: const Scaffold(body: EcranSimulationsMinistere()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Dosage acide-base'), findsOneWidget);
    expect(find.text('Focale d\'une lentille'), findsOneWidget);
    expect(find.text('Essayer'), findsNWidgets(2));
  });

  testWidgets('Simulations affiche bandeau Mode essai après clic Essayer',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          catalogueExperiencesProvider.overrideWith((ref) async => const [
                ExperienceCatalogue(
                  id: 'titrage_acide_base',
                  matiere: 'chimie',
                  titre: 'Dosage acide-base',
                  niveau: 'terminale',
                  version: 1,
                ),
              ]),
        ],
        child: MaterialApp(
          theme: construireTheme(),
          home: const Scaffold(body: EcranSimulationsMinistere()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Essayer'));
    await tester.pumpAndSettle();
    expect(find.text('Mode essai'), findsOneWidget);
    expect(find.text('Mode essai : rien n\'est enregistr\u00e9.'), findsOneWidget);
  });
}
