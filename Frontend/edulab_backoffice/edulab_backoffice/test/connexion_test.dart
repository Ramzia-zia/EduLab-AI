import 'package:edulab_backoffice/main.dart';
import 'package:edulab_backoffice/core/auth/session.dart';
import 'package:edulab_backoffice/core/donnees/depot.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('connexion puis tableau de bord etablissement', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authentificationProvider.overrideWithValue(_FausseAuthentification()),
          depotProvider.overrideWithValue(DepotDemo()),
        ],
        child: const EduLabApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Connexion'), findsWidgets);
    expect(
      find.text('Identifiant, e-mail ou numéro de téléphone'),
      findsOneWidget,
    );
    expect(find.text('Créer un compte'), findsNothing);

    await tester.enterText(find.byType(TextFormField).first, 'a@b.tg');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(find.text('Mon établissement'), findsWidgets);
    expect(find.text('Contenus pédagogiques'), findsNothing);
    expect(find.text('Lycée Moderne de Lomé'), findsOneWidget);
    expect(find.text('Simulations réalisées'), findsOneWidget);
    expect(find.text('Désactiver'), findsNothing);
    expect(find.text('Réinitialiser le mot de passe'), findsNothing);
  });

  testWidgets('premiere connexion ne boucle pas sur le mot de passe',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authentificationProvider.overrideWithValue(
            _FausseAuthentification(Role.etablissement, true),
          ),
          depotProvider.overrideWithValue(DepotDemo()),
        ],
        child: const EduLabApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'lycee.01');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(find.text('Changez votre mot de passe'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('les pages ministère rapports et paramètres sont raccordées',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authentificationProvider
              .overrideWithValue(_FausseAuthentification(Role.ministere)),
          depotProvider.overrideWithValue(DepotDemo()),
        ],
        child: const EduLabApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byType(TextFormField).first, 'ministere@example.tg');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    await tester.tap(find.text('Rapports & Analyses'));
    await tester.pumpAndSettle();
    expect(find.text('Détail des indicateurs'), findsOneWidget);
    expect(find.text('Exporter CSV'), findsOneWidget);
    expect(find.textContaining('Route de rapports à ajouter'), findsNothing);

    await tester.tap(find.text('Paramètres').first);
    await tester.pumpAndSettle();
    expect(find.text('Informations du compte et sécurité.'), findsOneWidget);
    expect(find.text('Confirmer le mot de passe'), findsOneWidget);
    expect(find.textContaining('Aucune route de paramètres'), findsNothing);
    expect(find.byTooltip('Notifications'), findsNothing);
  });

  testWidgets('le changement obligatoire remplace le jeton avant l accueil',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final authentification = _AuthQuiRenouvelle();
    final container = ProviderContainer(
      overrides: [
        authentificationProvider.overrideWithValue(authentification),
        depotProvider.overrideWithValue(DepotDemo()),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const EduLabApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'lycee.01');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(find.text('Changez votre mot de passe'), findsOneWidget);
    await tester.enterText(
        find.byType(TextFormField).first, 'mot-de-passe-solide');
    await tester.enterText(
        find.byType(TextFormField).at(1), 'mot-de-passe-solide');
    await tester.tap(find.text('Enregistrer le nouveau mot de passe'));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(find.text('Changez votre mot de passe'), findsNothing);
    expect(find.text('Mon établissement'), findsWidgets);
    expect(authentification.identifiantRecu, 'lycee.01');
    expect(authentification.motDePasseRecu, 'mot-de-passe-solide');
    expect(container.read(sessionProvider)?.jeton, 'jeton-neuf');
    expect(container.read(sessionProvider)?.doitChangerMotDePasse, isFalse);
  });
}

class _AuthQuiRenouvelle extends _FausseAuthentification {
  _AuthQuiRenouvelle() : super(Role.etablissement, true);

  String? identifiantRecu;
  String? motDePasseRecu;

  @override
  Future<Session> changerMotDePasseInitial(
    String identifiant,
    String nouveauMotDePasse,
  ) async {
    identifiantRecu = identifiant;
    motDePasseRecu = nouveauMotDePasse;
    return Session(
      nom: 'Lycée Moderne',
      email: identifiant,
      role: role,
      jeton: 'jeton-neuf',
      identifiantSaisi: identifiant,
    );
  }
}

class _FausseAuthentification extends AuthentificationEdulab {
  _FausseAuthentification([
    this.role = Role.etablissement,
    this.doitChangerMotDePasse = false,
  ]);

  final Role role;
  final bool doitChangerMotDePasse;

  @override
  Future<Session> connecter(
    String identifiant,
    String motDePasse,
  ) async =>
      Session(
        nom: 'Lycée Moderne',
        email: identifiant,
        role: role,
        jeton: 'test',
        identifiantSaisi: identifiant,
        doitChangerMotDePasse: doitChangerMotDePasse,
      );
}
