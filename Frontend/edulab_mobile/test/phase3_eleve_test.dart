import 'dart:convert';

import 'package:edulab_mobile/app.dart';
import 'package:edulab_mobile/core/api_provisoire/api.dart';
import 'package:edulab_mobile/core/api_provisoire/modeles.dart';
import 'package:edulab_mobile/core/fournisseurs.dart';
import 'package:edulab_mobile/core/widgets/vue_async.dart';
import 'package:edulab_mobile/features/cours/ecran_cours.dart';
import 'package:edulab_mobile/features/cours/etat_cours.dart';
import 'package:edulab_mobile/features/experiences/ecran_experiences.dart';
import 'package:edulab_mobile/features/messages/ecran_messages.dart';
import 'package:edulab_mobile/features/messages/etat_messages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/faux.dart';

Widget _enveloppe({
  required Widget enfant,
  required FauxServeur serveur,
  DepotMemoire? depot,
  DepotSessionMemoire? session,
  Size taille = const Size(390, 844),
}) {
  return ProviderScope(
    overrides: [
      apiProvider.overrideWithValue(serveur),
      depotLocalProvider.overrideWithValue(depot ?? DepotMemoire()),
      depotSessionProvider.overrideWithValue(
        session ?? DepotSessionMemoire(jetonInitial: 'jeton-eleve'),
      ),
    ],
    child: MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(size: taille),
        child: Scaffold(body: enfant),
      ),
    ),
  );
}

void main() {
  group('Mes cours', () {
    testWidgets('affiche etat vide quand aucun cours n est publie',
        (tester) async {
      final serveur = FauxServeur();
      await tester.pumpWidget(
        _enveloppe(enfant: const EcranCours(), serveur: serveur),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Ton enseignant n\'a pas encore publié de cours.'),
        findsOneWidget,
      );
      expect(serveur.urlsSigneesDemandees, isEmpty);
    });

    testWidgets(
        'classe par dossiers, filtre, affiche la taille et demande l url signee uniquement au clic',
        (tester) async {
      final serveur = FauxServeur()
        ..ressourcesListe = [
          RessourceEleve(
            id: 'r1',
            etablissementId: 'etab-1',
            enseignantId: 'prof-1',
            dossierId: 'dos-1',
            dossierNom: 'Chapitre 1 : Optique',
            enseignantNom: 'Prof. Mensah',
            type: 'cours',
            titre: 'Lentilles minces',
            consigne: 'Lire la fiche avant le TP.',
            creeLe: DateTime.utc(2026, 12, 1, 9),
            classes: const [
              ClasseRessourceEleve(
                  id: 'c1', nom: 'Première D', niveau: 'premiere'),
            ],
            fichiers: const [
              FichierRessourceEleve(
                id: 'f1',
                ressourceId: 'r1',
                nomOriginal: 'cours_optique.pdf',
                typeMime: 'application/pdf',
                tailleOctets: 2048,
              ),
            ],
          ),
          RessourceEleve(
            id: 'r2',
            etablissementId: 'etab-1',
            enseignantId: 'prof-1',
            type: 'exercice',
            titre: 'Exercice distance focale',
            dateLimite: DateTime.utc(2026, 12, 10, 18),
            creeLe: DateTime.utc(2026, 12, 2, 10),
          ),
        ];

      await tester.pumpWidget(
        _enveloppe(enfant: const EcranCours(), serveur: serveur),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chapitre 1 : Optique'), findsOneWidget);
      expect(find.text('Autres ressources'), findsOneWidget);
      expect(find.text('Lentilles minces'), findsOneWidget);
      expect(find.text('Exercice distance focale'), findsOneWidget);
      expect(find.textContaining('Prof. Mensah'), findsOneWidget);
      expect(find.textContaining('Non disponible'), findsWidgets);
      expect(find.text('PDF · 2,0 Ko'), findsOneWidget);
      expect(serveur.urlsSigneesDemandees, isEmpty);

      // Filtre Exercices
      await tester.tap(find.text('Exercices'));
      await tester.pumpAndSettle();
      expect(find.text('Exercice distance focale'), findsOneWidget);
      expect(find.text('Lentilles minces'), findsNothing);

      // Retour sur Tout puis clic sur Télécharger
      await tester.tap(find.text('Tout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Télécharger'));
      await tester.pumpAndSettle();

      expect(serveur.urlsSigneesDemandees, ['f1']);
      expect(find.text('Copier le lien'), findsOneWidget);
    });

    testWidgets('affiche messages d erreur distincts et bouton Reessayer',
        (tester) async {
      final serveur = FauxServeur()
        ..erreurRessources = const ErreurApi(
          code: 'non_authentifie',
          message: 'Jeton expiré',
          statutHttp: 401,
        );

      await tester.pumpWidget(
        _enveloppe(enfant: const EcranCours(), serveur: serveur),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Ta session a expiré. Reconnecte-toi.'),
        findsOneWidget,
      );
      expect(find.text('Réessayer'), findsOneWidget);
      expect(find.text('Me reconnecter'), findsOneWidget);

      serveur.erreurRessources = const ErreurApi(
        code: 'acces_refuse',
        message: 'Accès refusé.',
        statutHttp: 403,
      );
      await tester.tap(find.text('Réessayer'));
      await tester.pumpAndSettle();
      expect(find.text('Accès refusé.'), findsOneWidget);

      serveur.erreurRessources = const ErreurReseau();
      await tester.tap(find.text('Réessayer'));
      await tester.pumpAndSettle();
      expect(
        find.text('Tu es hors connexion. Vérifie ton réseau puis réessaie.'),
        findsOneWidget,
      );
    });

    test('regroupe correctement les dossiers par ordre alphabetique', () {
      final groupes = grouperRessourcesParDossier(const [
        RessourceEleve(
          id: '1',
          etablissementId: 'e',
          enseignantId: 'p',
          type: 'cours',
          titre: 'Sans dossier',
        ),
        RessourceEleve(
          id: '2',
          etablissementId: 'e',
          enseignantId: 'p',
          dossierId: 'd2',
          dossierNom: 'Chapitre B',
          type: 'cours',
          titre: 'B',
        ),
        RessourceEleve(
          id: '3',
          etablissementId: 'e',
          enseignantId: 'p',
          dossierId: 'd1',
          dossierNom: 'Chapitre A',
          type: 'cours',
          titre: 'A',
        ),
      ]);
      expect(
        groupes.map((g) => g.nom),
        ['Chapitre A', 'Chapitre B', 'Autres ressources'],
      );
    });
  });

  group('Experiences ouvertes', () {
    testWidgets('met en avant les experiences ouvertes avec classe et prof',
        (tester) async {
      final serveur = FauxServeur()
        ..catalogueExperiences = const [
          ExperienceResume(
            id: 'titrage_acide_base',
            matiere: 'chimie',
            niveau: 'terminale',
            titre: 'Dosage acide-base',
            dureeMin: null,
            difficulte: null,
            version: 1,
            etat: 'a_commencer',
          ),
          ExperienceResume(
            id: 'focale_lentille',
            matiere: 'physique',
            niveau: 'premiere',
            titre: 'Distance focale',
            dureeMin: null,
            difficulte: null,
            version: 1,
            etat: 'a_commencer',
          ),
        ]
        ..enseignantsListe = const [
          EnseignantEleve(
            id: 'prof-1',
            nomComplet: 'Mme Kossi',
            classeId: 'c1',
            classeNom: 'Terminale D',
          ),
        ]
        ..ouvertesListe = [
          ExperienceOuverteEleve(
            id: 'eo-1',
            experienceId: 'titrage_acide_base',
            classeId: 'c1',
            classeNom: 'Terminale D',
            enseignantId: 'prof-1',
            titre: 'Dosage acide-base',
            matiere: 'chimie',
            ouvertLe: DateTime.utc(2026, 12, 3),
          ),
        ];

      await tester.pumpWidget(
        _enveloppe(enfant: const EcranExperiences(), serveur: serveur),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ouvertes par ton enseignant'), findsOneWidget);
      expect(find.text('Catalogue complet'), findsOneWidget);
      expect(
        find.text('Classe : Terminale D · Enseignant : Mme Kossi'),
        findsOneWidget,
      );
    });

    testWidgets('affiche etat vide et erreur pour les experiences ouvertes',
        (tester) async {
      final serveur = FauxServeur()
        ..catalogueExperiences = const [
          ExperienceResume(
            id: 'focale_lentille',
            matiere: 'physique',
            niveau: 'premiere',
            titre: 'Distance focale',
            dureeMin: null,
            difficulte: null,
            version: 1,
            etat: 'a_commencer',
          ),
        ];

      await tester.pumpWidget(
        _enveloppe(enfant: const EcranExperiences(), serveur: serveur),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Aucune expérience ouverte pour le moment.'),
        findsOneWidget,
      );

      serveur.erreurOuvertes = const ErreurApi(
        code: 'erreur_serveur',
        message: 'Erreur interne',
        statutHttp: 500,
      );
      await tester.tap(find.byTooltip('Actualiser'));
      await tester.pumpAndSettle();
      expect(
        find.text(
            'Le serveur rencontre un problème. Réessaie dans un instant.'),
        findsOneWidget,
      );
    });
  });

  group('Messages', () {
    testWidgets('affiche etat vide, annonce lecture seule et reponse prof',
        (tester) async {
      final serveur = FauxServeur()
        ..profilCourant = const Profil(
          id: 'eleve-1',
          nom: 'Amina K.',
          role: 'eleve',
          etablissementId: 'etab-1',
        );
      await tester.pumpWidget(
        _enveloppe(enfant: const EcranMessages(), serveur: serveur),
      );
      await tester.pumpAndSettle();
      expect(find.text('Aucun message pour le moment.'), findsOneWidget);

      final annonce = ConversationEleve(
        id: 'conv-classe',
        etablissementId: 'etab-1',
        enseignantId: 'prof-1',
        enseignantNom: 'Prof. Mensah',
        destinataireType: 'classe',
        classeId: 'c1',
        classeNom: 'Terminale D',
        titre: 'Devoir lundi',
        dernierMessage: 'Révisez le titrage.',
        dernierMessageLe: DateTime.utc(2026, 12, 3, 10),
        nonLus: 1,
      );
      final privee = ConversationEleve(
        id: 'conv-eleve',
        etablissementId: 'etab-1',
        enseignantId: 'prof-1',
        enseignantNom: 'Prof. Mensah',
        destinataireType: 'eleve',
        eleveId: 'eleve-1',
        titre: 'Question TP',
        dernierMessage: 'Bonjour',
        dernierMessageLe: DateTime.utc(2026, 12, 3, 11),
        nonLus: 1,
      );
      serveur
        ..totalNonLus = 2
        ..conversationsListe = [annonce, privee]
        ..filsParId['conv-classe'] = FilConversationEleve(
          conversation: annonce.copyWithZeroUnread(),
          elements: [
            MessageEleve(
              id: 'm1',
              conversationId: 'conv-classe',
              auteurId: 'prof-1',
              auteurNom: 'Prof. Mensah',
              auteurRole: 'enseignant',
              contenu: 'Révisez le titrage.',
              creeLe: DateTime.utc(2026, 12, 3, 10),
            ),
          ],
          page: 1,
          taille: 50,
          total: 1,
        )
        ..filsParId['conv-eleve'] = FilConversationEleve(
          conversation: privee.copyWithZeroUnread(),
          elements: [
            MessageEleve(
              id: 'm2',
              conversationId: 'conv-eleve',
              auteurId: 'prof-1',
              auteurNom: 'Prof. Mensah',
              auteurRole: 'enseignant',
              contenu: 'Bonjour, quelle question ?',
              creeLe: DateTime.utc(2026, 12, 3, 11),
            ),
          ],
          page: 1,
          taille: 50,
          total: 1,
        );

      await tester.tap(find.byTooltip('Actualiser'));
      await tester.pumpAndSettle();

      expect(find.text('2 non lus'), findsOneWidget);
      expect(find.text('Devoir lundi'), findsOneWidget);

      // Ouvre l'annonce de classe -> lecture seule, pas de champ de réponse
      await tester.tap(find.text('Devoir lundi'));
      await tester.pumpAndSettle();
      expect(
        find.text(
            'Annonce de classe en lecture seule. Tu ne peux pas répondre à une annonce.'),
        findsOneWidget,
      );
      expect(find.text('Envoyer'), findsNothing);

      // Retour puis ouverture de la conversation individuelle
      await tester.tap(find.byTooltip('Retour aux messages'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Question TP'));
      await tester.pumpAndSettle();

      await tester.enterText(
          find.byType(TextField), 'Merci pour votre aide.');
      await tester.tap(find.text('Envoyer'));
      await tester.pumpAndSettle();

      expect(
        serveur.messagesEnvoyes,
        [('conv-eleve', 'Merci pour votre aide.')],
      );
      expect(find.text('Merci pour votre aide.'), findsOneWidget);
    });

    testWidgets('affiche erreurs distinctes dans Messages et cree un message',
        (tester) async {
      final serveur = FauxServeur()
        ..profilCourant = const Profil(
          id: 'eleve-1',
          nom: 'Amina K.',
          role: 'eleve',
          etablissementId: 'etab-1',
        )
        ..erreurConversations = const ErreurApi(
          code: 'non_authentifie',
          message: 'Session expirée',
          statutHttp: 401,
        );

      await tester.pumpWidget(
        _enveloppe(enfant: const EcranMessages(), serveur: serveur),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ta session a expiré. Reconnecte-toi.'), findsOneWidget);
      expect(find.text('Me reconnecter'), findsOneWidget);

      serveur
        ..erreurConversations = null
        ..enseignantsListe = const [
          EnseignantEleve(
            id: 'prof-1',
            nomComplet: 'Mme Kossi',
            classeId: 'c1',
            classeNom: 'Terminale D',
          ),
        ];

      await tester.tap(find.text('Réessayer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nouveau message'));
      await tester.pumpAndSettle();

      expect(find.text('Écrire à un enseignant'), findsOneWidget);
      expect(find.text('Mme Kossi (Terminale D)'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Message (texte uniquement)'),
        'Bonjour Madame, une question sur le TP.',
      );
      await tester.tap(find.text('Envoyer'));
      await tester.pumpAndSettle();

      expect(
        find.text('Bonjour Madame, une question sur le TP.'),
        findsOneWidget,
      );
    });

    test('deduplique les enseignants pour le choix de destinataire', () {
      final regroupes = regrouperEnseignants(const [
        EnseignantEleve(
          id: 'p1',
          nomComplet: 'Prof. Akakpo',
          classeId: 'c1',
          classeNom: '1ère D',
        ),
        EnseignantEleve(
          id: 'p1',
          nomComplet: 'Prof. Akakpo',
          classeId: 'c2',
          classeNom: 'Tle D',
        ),
      ]);
      expect(regroupes, hasLength(1));
      expect(regroupes.single.libelle, 'Prof. Akakpo (1ère D, Tle D)');
    });
  });

  group('Navigation et connexion', () {
    testWidgets(
        'affiche pastille non-lus dans la coquille et deconnecte proprement apres changement de mot de passe',
        (tester) async {
      final serveur = FauxServeur()
        ..profilCourant = const Profil(
          id: 'eleve-1',
          nom: 'Amina K.',
          role: 'eleve',
          etablissementId: 'etab-1',
          identifiant: 'EDU-001',
          etablissementNom: 'Lycée de Tokoin',
        )
        ..totalNonLus = 3;
      final session = DepotSessionMemoire(
        jetonInitial: 'jeton',
        doitChanger: true,
      );

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiProvider.overrideWithValue(serveur),
            depotLocalProvider.overrideWithValue(DepotMemoire()),
            depotSessionProvider.overrideWithValue(session),
          ],
          child: const EduLabApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Doit atterrir sur le changement de mot de passe obligatoire
      expect(find.text('Change ton mot de passe'), findsOneWidget);

      await tester.enterText(
          find.widgetWithText(TextFormField, 'Nouveau mot de passe'),
          'NouveauMotDePasse123!');
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Confirmer le mot de passe'),
          'NouveauMotDePasse123!');
      await tester.tap(find.text('Enregistrer le mot de passe'));
      await tester.pumpAndSettle();

      // Déconnecté avec le message clair sur l'écran de connexion (aucune boucle)
      expect(session.appelsDeconnexion, 1);
      expect(find.text('Accéder à mon espace'), findsOneWidget);
      expect(
        find.text(
            'Mot de passe modifié, reconnecte-toi avec ton nouveau mot de passe.'),
        findsOneWidget,
      );

      // Reconnexion avec le nouveau mot de passe -> Accueil + pastille non-lus
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Identifiant'), 'EDU-001');
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Mot de passe'),
          'NouveauMotDePasse123!');
      await tester.tap(find.text('Accéder à mon espace'));
      await tester.pumpAndSettle();

      expect(find.text('Bienvenue, Amina K.'), findsOneWidget);
      expect(find.text('Mes cours'), findsOneWidget);
      expect(find.text('Messages'), findsOneWidget);
      expect(find.text('Quiz'), findsNothing);
      expect(find.text('3'), findsOneWidget);

      // Navigation vers Mes cours, Expériences (lancement simulation) et Messages sur 360px
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Mes cours'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ton enseignant n\'a pas encore publié de cours.'),
          findsOneWidget);

      serveur
        ..catalogueExperiences = const [
          ExperienceResume(
            id: 'focale_lentille',
            matiere: 'physique',
            niveau: 'premiere',
            titre: 'Distance focale',
            dureeMin: null,
            difficulte: null,
            version: 1,
            etat: 'a_commencer',
          ),
        ]
        ..ouvertesListe = [
          ExperienceOuverteEleve(
            id: 'eo-1',
            experienceId: 'focale_lentille',
            classeId: 'c1',
            classeNom: '1ère D',
            enseignantId: 'prof-1',
            titre: 'Distance focale',
            matiere: 'physique',
            ouvertLe: DateTime.utc(2026, 12, 3),
          ),
        ];

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Expériences'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ouvertes par ton enseignant'), findsOneWidget);

      // Lancement d'une expérience ouverte -> EcranLaboratoire
      await tester.ensureVisible(find.text('Distance focale').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Distance focale').first);
      await tester.pumpAndSettle();
      expect(find.text('Laboratoire'), findsOneWidget);
    });

    test('messageErreur distingue 401, 403, 500 et hors connexion', () {
      expect(
        messageErreur(const ErreurApi(
            code: 'non_authentifie', message: 'expiré', statutHttp: 401)),
        'Ta session a expiré. Reconnecte-toi.',
      );
      expect(
        messageErreur(const ErreurApi(
            code: 'acces_refuse', message: '', statutHttp: 403)),
        'Accès refusé. Tu n\'as pas accès à ce contenu.',
      );
      expect(
        messageErreur(const ErreurApi(
            code: 'erreur_serveur', message: 'boom', statutHttp: 500)),
        'Le serveur rencontre un problème. Réessaie dans un instant.',
      );
      expect(
        messageErreur(const ErreurReseau()),
        'Tu es hors connexion. Vérifie ton réseau puis réessaie.',
      );
    });
  });

  group('ClientApiProvisoire routes phase 3', () {
    test('appelle les routes v0.7 avec le bon format', () async {
      final appels = <String>[];
      final client = ClientApiProvisoire(
        urlBase: 'https://api.example.test',
        jeton: () => 'jwt',
        client: MockClient((req) async {
          appels.add('${req.method} ${req.url.path}?${req.url.query}');
          if (req.url.path == '/eleve/ressources') {
            return http.Response(
              jsonEncode({'elements': [], 'page': 2, 'taille': 20, 'total': 0}),
              200,
            );
          }
          if (req.url.path == '/ressources/fichiers/f1/url') {
            return http.Response(
              jsonEncode({
                'url': 'https://signed.example.test/doc.pdf',
                'expire_dans_s': 300,
                'nom_original': 'doc.pdf',
                'type_mime': 'application/pdf',
              }),
              200,
            );
          }
          if (req.url.path == '/experiences/ouvertes') {
            return http.Response(jsonEncode([]), 200);
          }
          if (req.url.path == '/eleve/enseignants') {
            return http.Response(jsonEncode([]), 200);
          }
          if (req.url.path == '/messages/non-lus') {
            return http.Response(jsonEncode({'total_non_lus': 4}), 200);
          }
          return http.Response('{}', 404);
        }),
      );

      final res = await client.ressourcesEleve(type: 'cours', page: 2, taille: 20);
      expect(res.page, 2);
      final url = await client.urlSigneeFichier('f1');
      expect(url.expireDansS, 300);
      expect(await client.experiencesOuvertes(), isEmpty);
      expect(await client.enseignantsEleve(), isEmpty);
      expect(await client.nonLusMessages(), 4);
      expect(appels, [
        'GET /eleve/ressources?type=cours&page=2&taille=20',
        'GET /ressources/fichiers/f1/url?',
        'GET /experiences/ouvertes?',
        'GET /eleve/enseignants?',
        'GET /messages/non-lus?',
      ]);
    });
  });
}

extension on ConversationEleve {
  ConversationEleve copyWithZeroUnread() => ConversationEleve(
        id: id,
        etablissementId: etablissementId,
        enseignantId: enseignantId,
        enseignantNom: enseignantNom,
        destinataireType: destinataireType,
        classeId: classeId,
        classeNom: classeNom,
        eleveId: eleveId,
        eleveNom: eleveNom,
        titre: titre,
        dernierMessage: dernierMessage,
        dernierMessageLe: dernierMessageLe,
        nonLus: 0,
        creeLe: creeLe,
        modifieLe: modifieLe,
      );
}
