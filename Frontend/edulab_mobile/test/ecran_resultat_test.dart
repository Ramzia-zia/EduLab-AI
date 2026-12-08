import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:edulab_mobile/core/api_provisoire/modeles.dart';
import 'package:edulab_mobile/features/resultat/ecran_resultat.dart';

void main() {
  group('EcranResultat - Affichage des résultats', () {
    testWidgets('affiche message quand liste vide de mesures', (tester) async {
      final tentative = Tentative(
        id: 'test-1',
        experienceId: 'sol_constituants',
        versionExperience: 1,
        debut: DateTime.now().subtract(const Duration(hours: 1)),
        fin: DateTime.now(),
        statut: 'terminee',
        score: null,
        resultat: {
          'mesures': [],
          'erreurs': [],
          'resultat': {},
          'experience_titre': 'Test Expérience',
        },
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tentativeProvider('test-1').overrideWith((ref) async => tentative),
          ],
          child: const MaterialApp(
            home: EcranResultat(tentativeId: 'test-1'),
          ),
        ),
      );

      // Attendre le chargement asynchrone
      await tester.pumpAndSettle();

      expect(find.text('Aucune mesure enregistrée pour cette expérience.'), findsOneWidget);
    });

    testWidgets('affiche une mesure avec unité correctement', (tester) async {
      final tentative = Tentative(
        id: 'test-2',
        experienceId: 'sol_constituants',
        versionExperience: 1,
        debut: DateTime.now().subtract(const Duration(hours: 1)),
        fin: DateTime.now(),
        statut: 'terminee',
        score: null,
        resultat: {
          'mesures': [
            {'grandeur': 'hauteur_sable_cm', 'saisie': 4.8, 'unite': 'cm'},
          ],
          'erreurs': [],
          'resultat': {},
        },
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tentativeProvider('test-2').overrideWith((ref) async => tentative),
          ],
          child: const MaterialApp(
            home: EcranResultat(tentativeId: 'test-2'),
          ),
        ),
      );

      // Attendre le chargement asynchrone
      await tester.pumpAndSettle();

      // Vérifier que la mesure est affichée avec la valeur formatée (virgule décimale)
      expect(find.text('Hauteur sable cm'), findsOneWidget);
      expect(find.textContaining('4,80'), findsOneWidget);
      expect(find.textContaining('cm'), findsAtLeastNWidgets(1));
    });

    testWidgets('affiche message aucune erreur détectée', (tester) async {
      final tentative = Tentative(
        id: 'test-3',
        experienceId: 'titrage_acide_base',
        versionExperience: 1,
        debut: DateTime.now().subtract(const Duration(hours: 1)),
        fin: DateTime.now(),
        statut: 'terminee',
        score: 0,
        resultat: {
          'mesures': [
            {'grandeur': 'volume_equivalent_ml', 'saisie': 15.2, 'unite': 'mL'},
          ],
          'erreurs': [],
          'resultat': {'concentration_mol_l': 0.152},
        },
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tentativeProvider('test-3').overrideWith((ref) async => tentative),
          ],
          child: const MaterialApp(
            home: EcranResultat(tentativeId: 'test-3'),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Aucune erreur détectée.'), findsOneWidget);
    });

    testWidgets('affiche erreur avec nom lisible', (tester) async {
      final tentative = Tentative(
        id: 'test-4',
        experienceId: 'titrage_acide_base',
        versionExperience: 1,
        debut: DateTime.now().subtract(const Duration(hours: 1)),
        fin: DateTime.now(),
        statut: 'terminee',
        score: 2,
        resultat: {
          'mesures': [],
          'erreurs': [
            'lunettes_absentes',
            'volume_trop_verse',
          ],
          'resultat': {},
        },
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tentativeProvider('test-4').overrideWith((ref) async => tentative),
          ],
          child: const MaterialApp(
            home: EcranResultat(tentativeId: 'test-4'),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Lunettes absentes'), findsOneWidget);
      expect(find.text('Volume trop verse'), findsOneWidget);
      expect(find.byIcon(Icons.warning_amber), findsNWidgets(2));
    });

    testWidgets('affiche résultats calculés filtrés', (tester) async {
      final tentative = Tentative(
        id: 'test-5',
        experienceId: 'osmose_pomme_de_terre',
        versionExperience: 1,
        debut: DateTime.now().subtract(const Duration(hours: 1)),
        fin: DateTime.now(),
        statut: 'terminee',
        score: null,
        resultat: {
          'mesures': [],
          'erreurs': [],
          'resultat': {
            'longueur_moyenne_tube_1_cm': 5.2,
            'longueur_moyenne_tube_2_cm': 4.8,
          },
          'experience_titre': 'Osmose pomme de terre',
          'experience_matiere': 'svt',
        },
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tentativeProvider('test-5').overrideWith((ref) async => tentative),
          ],
          child: const MaterialApp(
            home: EcranResultat(tentativeId: 'test-5'),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.textContaining('Longueur moyenne tube 1 cm'), findsOneWidget);
      expect(find.textContaining('Longueur moyenne tube 2 cm'), findsOneWidget);
      // Les métadonnées ne doivent PAS apparaître dans le résultat
      expect(find.textContaining('experience_titre'), findsNothing);
      expect(find.textContaining('experience_matiere'), findsNothing);
    });

    testWidgets('affiche valeur attendue et verdict quand disponible', (tester) async {
      final tentative = Tentative(
        id: 'test-6',
        experienceId: 'sol_constituants',
        versionExperience: 1,
        debut: DateTime.now().subtract(const Duration(hours: 1)),
        fin: DateTime.now(),
        statut: 'terminee',
        score: null,
        resultat: {
          'mesures': [
            {
              'grandeur': 'hauteur_sable_cm',
              'saisie': 4.75,
              'unite': 'cm',
              'reelle': 4.8,
              'tolerance': 0.1,
            },
          ],
          'erreurs': [],
          'resultat': {},
        },
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tentativeProvider('test-6').overrideWith((ref) async => tentative),
          ],
          child: const MaterialApp(
            home: EcranResultat(tentativeId: 'test-6'),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Vérifier l'affichage de la mesure saisie (virgule décimale)
      expect(find.textContaining('4,75'), findsOneWidget);
      
      // Vérifier l'affichage de la valeur attendue (virgule décimale)
      expect(find.textContaining('Valeur attendue'), findsOneWidget);
      expect(find.textContaining('4,80'), findsOneWidget);
      
      // Vérifier l'affichage de la tolérance (virgule décimale)
      expect(find.textContaining('tolérance'), findsOneWidget);
      expect(find.textContaining('±0,10'), findsOneWidget);
      
      // Vérifier le verdict (correct car écart 0.05 < tolérance 0.1)
      expect(find.text('Correct'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
    });

    testWidgets('affiche écart quand mesure hors tolérance', (tester) async {
      final tentative = Tentative(
        id: 'test-7',
        experienceId: 'sol_constituants',
        versionExperience: 1,
        debut: DateTime.now().subtract(const Duration(hours: 1)),
        fin: DateTime.now(),
        statut: 'terminee',
        score: null,
        resultat: {
          'mesures': [
            {
              'grandeur': 'hauteur_limon_cm',
              'saisie': 2.5,
              'unite': 'cm',
              'reelle': 1.9,
              'tolerance': 0.1,
            },
          ],
          'erreurs': [],
          'resultat': {},
        },
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tentativeProvider('test-7').overrideWith((ref) async => tentative),
          ],
          child: const MaterialApp(
            home: EcranResultat(tentativeId: 'test-7'),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Vérifier l'affichage de la mesure saisie
      expect(find.textContaining('2,50'), findsOneWidget);
      
      // Vérifier l'affichage de la valeur attendue
      expect(find.textContaining('1,90'), findsOneWidget);
      
      // Vérifier l'affichage de l'écart (2.5 - 1.9 = 0.6)
      expect(find.textContaining('Écart'), findsOneWidget);
      expect(find.textContaining('0,60'), findsOneWidget);
      
      // Vérifier l'icône d'information (pas de check_circle)
      expect(find.byIcon(Icons.info), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsNothing);
    });
  });
}
