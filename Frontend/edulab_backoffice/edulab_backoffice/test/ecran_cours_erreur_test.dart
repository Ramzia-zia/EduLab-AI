import 'package:edulab_backoffice/core/donnees/depot.dart';
import 'package:edulab_backoffice/core/donnees/modeles_provisoires.dart';
import 'package:edulab_backoffice/features/enseignant/ecran_cours.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('EcranCoursEnseignant affiche message simple + code technique',
      (tester) async {
    final conteneur = ProviderContainer(
      overrides: [
        ressourcesProvider.overrideWith((ref) {
          return Future.error(
            StateError('Erreur de connexion'),
            StackTrace.current,
          );
        }),
        dossiersProvider
            .overrideWith((ref) async => const <DossierPedagogique>[]),
        classesProvider
            .overrideWith((ref) async => const <ClasseResume>[]),
        quotaStockageProvider.overrideWith((ref) async =>
            const QuotaStockage(
              utiliseEnseignantOctets: 0,
              quotaEnseignantOctets: 100000000,
              utiliseEtablissementOctets: 0,
              quotaEtablissementOctets: 1000000000,
              tailleMaxFichierOctets: 10485760,
            )),
        catalogueExperiencesProvider
            .overrideWith((ref) async => const <ExperienceCatalogue>[]),
      ],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: conteneur,
        child: const MaterialApp(home: EcranCoursEnseignant()),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Erreur de connexion'), findsOneWidget);
    expect(find.textContaining('Bad state: Erreur de connexion'), findsOneWidget);
    expect(find.text('Reessayer'), findsOneWidget);
  });

  testWidgets('EcranCoursEnseignant affiche message par defaut si erreur non StateError',
      (tester) async {
    final conteneur = ProviderContainer(
      overrides: [
        ressourcesProvider.overrideWith((ref) {
          return Future.error(
            Exception('Timeout reseau'),
            StackTrace.current,
          );
        }),
        dossiersProvider
            .overrideWith((ref) async => const <DossierPedagogique>[]),
        classesProvider
            .overrideWith((ref) async => const <ClasseResume>[]),
        quotaStockageProvider.overrideWith((ref) async =>
            const QuotaStockage(
              utiliseEnseignantOctets: 0,
              quotaEnseignantOctets: 100000000,
              utiliseEtablissementOctets: 0,
              quotaEtablissementOctets: 1000000000,
              tailleMaxFichierOctets: 10485760,
            )),
        catalogueExperiencesProvider
            .overrideWith((ref) async => const <ExperienceCatalogue>[]),
      ],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: conteneur,
        child: const MaterialApp(home: EcranCoursEnseignant()),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Impossible de charger vos cours.'), findsOneWidget);
    expect(find.textContaining('Exception: Timeout reseau'), findsOneWidget);
    expect(find.text('Reessayer'), findsOneWidget);
  });
}
