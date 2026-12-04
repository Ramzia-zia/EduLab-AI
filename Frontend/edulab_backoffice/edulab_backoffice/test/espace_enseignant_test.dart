import 'dart:convert';

import 'package:edulab_backoffice/core/auth/session.dart';
import 'package:edulab_backoffice/core/donnees/depot.dart';
import 'package:edulab_backoffice/core/donnees/modeles_provisoires.dart';
import 'package:edulab_backoffice/core/routes/menu.dart';
import 'package:edulab_backoffice/core/theme/theme.dart';
import 'package:edulab_backoffice/features/enseignant/ecran_classes.dart';
import 'package:edulab_backoffice/features/enseignant/ecran_cours.dart';
import 'package:edulab_backoffice/features/enseignant/ecran_experiences.dart';
import 'package:edulab_backoffice/features/enseignant/ecran_messages.dart';
import 'package:edulab_backoffice/features/enseignant/ecran_profil.dart';
import 'package:edulab_backoffice/features/enseignant/ecran_resultats_classe.dart';
import 'package:edulab_backoffice/features/enseignant/ecran_tableau_enseignant.dart';
import 'package:edulab_backoffice/features/etablissement/ecran_messages_etablissement.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _sessionEnseignant = Session(
  nom: 'Prof Chimie',
  email: 'prof@exemple.tg',
  role: Role.enseignant,
  jeton: 'jeton-test',
  identifiantSaisi: 'EDU-PROF',
  etablissementNom: 'Lycée Moderne de Lomé',
  etablissementActif: true,
);

void main() {
  test('le menu enseignant contient exactement les 7 entrées attendues', () {
    final items = menuPour(Role.enseignant);
    expect(items.map((e) => e.libelle).toList(), [
      'Tableau de bord',
      'Mes classes',
      'Mes cours',
      'Mes expériences',
      'Résultats des élèves',
      'Messages',
      'Profil',
    ]);
    expect(items.any((e) => e.chemin == '/enseignant/exercices'), isFalse);
  });

  test('le menu établissement inclut la consultation des messages', () {
    final items = menuPour(Role.etablissement);
    expect(items.any((e) => e.chemin == '/etablissement/messages'), isTrue);
  });

  test('le menu ministère ne contient pas les routes orphelines retirées', () {
    final items = menuPour(Role.ministere);
    expect(items.any((e) => e.chemin == '/ministere/politiques'), isFalse);
    expect(items.any((e) => e.chemin == '/ministere/enseignants'), isFalse);
  });

  test('DepotConnecte décode ressources, expériences, messages et gère les erreurs',
      () async {
    final client = MockClient((req) async {
      if (req.url.path == '/moi') {
        return http.Response(
          jsonEncode({
            'id': 'u1',
            'nom': 'Prof Chimie',
            'role': 'enseignant',
            'identifiant': 'EDU-001',
            'etablissement_id': 'e1',
            'etablissement_nom': 'Lycée de Lomé',
            'etablissement_actif': true,
          }),
          200,
        );
      }
      if (req.url.path == '/classes') {
        return http.Response(
          jsonEncode([
            {'id': 'c1', 'nom': 'Tle D', 'niveau': 'Terminale'},
          ]),
          200,
        );
      }
      if (req.url.path == '/classes/c1/bilan') {
        return http.Response(
          jsonEncode({
            'classe_id': 'c1',
            'nombre_eleves': 12,
            'nombre_tentatives': 0,
            'nombre_tentatives_terminees': 0,
            'score_moyen': null,
            'par_experience': [],
          }),
          200,
        );
      }
      if (req.url.path == '/ressources') {
        return http.Response(
          jsonEncode({
            'elements': [
              {
                'id': 'r1',
                'type': 'cours',
                'titre': 'Ondes',
                'classes': [],
                'fichiers': [],
                'cree_le': '2026-12-03T10:00:00Z',
              }
            ],
            'page': 1,
            'taille': 5,
            'total': 1,
          }),
          200,
        );
      }
      if (req.url.path == '/experiences/ouvertes') {
        return http.Response(jsonEncode([]), 200);
      }
      if (req.url.path == '/messages/non-lus') {
        return http.Response(jsonEncode({'total_non_lus': 3}), 200);
      }
      if (req.url.path == '/ressources/quota') {
        return http.Response(
            jsonEncode({'code': 'non_authentifie', 'message': 'Expiré'}), 401);
      }
      if (req.url.path == '/etablissement/messages/conversations') {
        return http.Response(
          jsonEncode({
            'elements': [
              {
                'id': 'conv1',
                'enseignant_id': 'p1',
                'enseignant_nom': 'Prof Chimie',
                'destinataire_type': 'eleve',
                'eleve_id': 'el1',
                'eleve_nom': 'Kodjo',
                'titre': 'Suivi TP',
                'non_lus': 0,
              }
            ],
            'page': 1,
            'taille': 50,
            'total': 1,
          }),
          200,
        );
      }
      return http.Response('non trouvé', 404);
    });

    final depot = DepotConnecte(_sessionEnseignant,
        client: client, urlApi: 'https://api.test');
    final profil = await depot.profilCourant();
    expect(profil.nom, 'Prof Chimie');
    expect(profil.identifiant, 'EDU-001');
    expect(profil.etablissementNom, 'Lycée de Lomé');
    expect(await depot.nonLusMessages(), 3);

    final tableau = await depot.tableauEnseignant();
    expect(tableau.nb_classes, 1);
    expect(tableau.nb_cours, 1);
    expect(tableau.nb_eleves, 12);
    expect(tableau.taux_reussite, isNull);
    expect(tableau.activites, hasLength(1));

    final convs = await depot.conversationsEtablissement();
    expect(convs, hasLength(1));
    expect(convs.first.eleveNom, 'Kodjo');

    await expectLater(
      depot.quotaStockage(),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('session a expiré'),
        ),
      ),
    );
  });

  testWidgets('EcranTableauEnseignant affiche Non disponible si nb_cours et score nuls',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(() => _SessionFixe(_sessionEnseignant)),
          tableauEnseignantProvider.overrideWith(
            (ref) async => const TableauEnseignant(
              nb_classes: 1,
              nb_cours: null,
              nb_eleves: 0,
              taux_reussite: null,
              classes: [],
              activites: [],
            ),
          ),
        ],
        child: MaterialApp(
          theme: construireTheme(),
          home: const Scaffold(body: EcranTableauEnseignant()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Non disponible'), findsNWidgets(2));
    expect(
        find.text('Aucune activité récente enregistrée.'), findsOneWidget);
  });

  testWidgets('EcranProfilEnseignant affiche les données de GET /moi',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          profilCourantProvider.overrideWith(
            (ref) async => const ProfilDetail(
              id: 'u1',
              nom: 'Kodjo Mensah',
              role: 'enseignant',
              identifiant: 'EDU-PROF-01',
              etablissementId: 'e1',
              etablissementNom: 'Lycée Moderne',
              etablissementActif: true,
            ),
          ),
        ],
        child: MaterialApp(
          theme: construireTheme(),
          home: const Scaffold(body: EcranProfilEnseignant()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Kodjo Mensah'), findsOneWidget);
    expect(find.text('EDU-PROF-01'), findsOneWidget);
    expect(find.text('Lycée Moderne'), findsOneWidget);
    expect(find.text('Enseignant'), findsOneWidget);
  });

  testWidgets('EcranCoursEnseignant réunit cours et exercices avec filtres',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dossiersProvider.overrideWith((ref) async => const [
                DossierPedagogique(id: 'd1', nom: 'Chapitre 1'),
              ]),
          classesProvider.overrideWith((ref) async => const [
                ClasseResume(id: 'c1', nom: 'Tle D', abreviation: 'TD'),
              ]),
          catalogueExperiencesProvider.overrideWith((ref) async => const []),
          quotaStockageProvider.overrideWith(
            (ref) async => const QuotaStockage(
              utiliseEnseignantOctets: 1024,
              quotaEnseignantOctets: 100 * 1024 * 1024,
              utiliseEtablissementOctets: 2048,
              quotaEtablissementOctets: 250 * 1024 * 1024,
              tailleMaxFichierOctets: 10 * 1024 * 1024,
            ),
          ),
          ressourcesProvider.overrideWith(
            (ref) async => const PageRessourcesResultat(
              total: 2,
              elements: [
                RessourcePedagogique(
                  id: 'r1',
                  type: 'cours',
                  titre: 'Acides et bases',
                  dossierId: 'd1',
                  dossierNom: 'Chapitre 1',
                ),
                RessourcePedagogique(
                  id: 'r2',
                  type: 'exercice',
                  titre: 'TP Titrage',
                  consigne: 'Faire le dosage',
                ),
              ],
            ),
          ),
        ],
        child: MaterialApp(
          theme: construireTheme(),
          home: const Scaffold(body: EcranCoursEnseignant()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Acides et bases'), findsOneWidget);
    expect(find.text('TP Titrage'), findsOneWidget);

    await tester.ensureVisible(find.text('Exercices'));
    await tester.tap(find.text('Exercices'));
    await tester.pumpAndSettle();
    expect(find.text('Acides et bases'), findsNothing);
    expect(find.text('TP Titrage'), findsOneWidget);
  });

  testWidgets('EcranExperiencesEnseignant affiche catalogue et classes',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          classesProvider.overrideWith((ref) async => const [
                ClasseResume(id: 'c1', nom: 'Tle D', abreviation: 'TD'),
              ]),
          experiencesOuvertesProvider.overrideWith((ref) async => const [
                ExperienceOuverte(
                  id: 'eo1',
                  experienceId: 'titrage_acide_base',
                  classeId: 'c1',
                ),
              ]),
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
          home: const Scaffold(body: EcranExperiencesEnseignant()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Dosage acide-base'), findsOneWidget);
    expect(find.text('Démonstration en classe'), findsOneWidget);
    expect(find.text('Tle D'), findsOneWidget);
  });

  testWidgets('EcranMessagesEnseignant affiche les conversations et le bouton Actualiser',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          classesProvider.overrideWith((ref) async => const []),
          nonLusMessagesProvider.overrideWith((ref) async => 2),
          conversationsProvider.overrideWith((ref) async => const [
                Conversation(
                  id: 'conv1',
                  enseignantId: 'p1',
                  destinataireType: 'classe',
                  classeId: 'c1',
                  classeNom: 'Tle D',
                  titre: 'Rappel TP',
                  dernierMessage: 'Relisez la fiche.',
                  nonLus: 2,
                ),
              ]),
        ],
        child: MaterialApp(
          theme: construireTheme(),
          home: const Scaffold(body: EcranMessagesEnseignant()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Actualiser'), findsOneWidget);
    expect(find.text('Rappel TP · Classe : Tle D'), findsOneWidget);
  });

  testWidgets('EcranClasses et EcranResultatsClasse affichent les résultats réels',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          classesProvider.overrideWith((ref) async => const [
                ClasseResume(
                    id: 'c1',
                    nom: 'Tle D',
                    abreviation: 'TD',
                    niveau: 'Terminale'),
              ]),
        ],
        child: MaterialApp(
          theme: construireTheme(),
          home: const Scaffold(
            body: EcranClasses(
                titre: 'Mes classes', sous_titre: 'Vos classes.'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tle D'), findsOneWidget);
    expect(find.text('Niveau Terminale'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          resultatsClasseProvider('c1').overrideWith(
            (ref) async => ResultatsClasse(
              classe_nom: 'Tle D',
              synthese: true,
              nb_eleves: 1,
              nb_tentatives: 2,
              nb_tentatives_terminees: 2,
              score_moyen: 80.0,
              eleves: [
                ResultatEleve(
                  profil_id: 'el1',
                  nom: 'Koffi Dossou',
                  experiences_faites: 2,
                  score_moyen: 80.0,
                  derniere_activite: DateTime.utc(2026, 12, 3, 10, 0),
                ),
              ],
              erreurs_frequentes: const [
                ErreurFrequente(code: 'lunettes_oubliees', nb: 3),
              ],
            ),
          ),
        ],
        child: MaterialApp(
          theme: construireTheme(),
          home: const Scaffold(body: EcranResultatsClasse(classe_id: 'c1')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tle D'), findsOneWidget);
    expect(find.text('Koffi Dossou'), findsOneWidget);
    expect(find.text('Lunettes oubliées'), findsOneWidget);
  });

  testWidgets(
      'EcranMessagesEtablissement affiche conversations et journal des consultations',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          conversationsEtablissementProvider.overrideWith((ref) async => const [
                Conversation(
                  id: 'conv1',
                  enseignantId: 'p1',
                  enseignantNom: 'Prof Chimie',
                  destinataireType: 'eleve',
                  eleveId: 'el1',
                  eleveNom: 'Koffi',
                  titre: 'Devoir maison',
                ),
              ]),
          journalMessagesEtablissementProvider.overrideWith(
            (ref) async => [
              JournalConsultationMessage(
                id: 1,
                conversationId: 'conv1',
                conversationTitre: 'Devoir maison',
                consultePar: 'dir1',
                consulteParNom: 'Proviseur',
                consulteLe: DateTime.utc(2026, 12, 3, 11, 30),
              ),
            ],
          ),
        ],
        child: MaterialApp(
          theme: construireTheme(),
          home: const Scaffold(body: EcranMessagesEtablissement()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Prof Chimie -> Koffi'), findsOneWidget);
    expect(find.text('Consulter'), findsOneWidget);

    await tester.tap(find.text('Journal des consultations'));
    await tester.pumpAndSettle();
    expect(find.text('Devoir maison'), findsOneWidget);
    expect(find.text('Consultée par Proviseur'), findsOneWidget);
  });
}

class _SessionFixe extends SessionNotifier {
  _SessionFixe(this._session);
  final Session _session;

  @override
  Session? build() => _session;
}
