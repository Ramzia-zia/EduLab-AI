import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/ecran_changement_mot_de_passe.dart';
import '../../features/auth/ecran_connexion.dart';
import '../../features/comptes/ecran_comptes.dart';
import '../../features/enseignant/ecran_classes.dart';
import '../../features/enseignant/ecran_resultats_classe.dart';
import '../../features/enseignant/ecran_tableau_enseignant.dart';
import '../../features/etablissement/ecran_parametres.dart';
import '../../features/etablissement/ecran_rapports.dart';
import '../../features/ministere/ecran_etablissements.dart';
import '../../features/ministere/ecran_parametres.dart';
import '../../features/ministere/ecran_eleves.dart';
import '../../features/ministere/ecran_journal_acces.dart';
import '../../features/ministere/ecran_simulations.dart';
import '../../features/ministere/ecran_detail_etablissement.dart';
import '../../features/ministere/ecran_rapports.dart';
import '../../features/ministere/ecran_tableau_ministere.dart';
import '../auth/session.dart';
import '../widgets/coquille.dart';
import '../widgets/ecran_a_venir.dart';

GoRoute _page(String chemin, Widget Function(GoRouterState) construire) =>
    GoRoute(
      path: chemin,
      pageBuilder: (context, state) =>
          NoTransitionPage(key: state.pageKey, child: construire(state)),
    );

const cheminMotDePasseObligatoire = '/mot-de-passe-obligatoire';

/// Décide la prochaine adresse. Retourne null pour rester sur [lieu].
///
/// Quand le mot de passe doit changer, la seule adresse autorisée est
/// [cheminMotDePasseObligatoire] : on n'en sort pas vers l'accueil, sinon
/// l'accueil renverrait de nouveau ici (boucle).
String? redirectionSession(Session? session, String lieu) {
  if (session == null) return lieu == '/connexion' ? null : '/connexion';
  if (session.doitChangerMotDePasse) {
    return lieu == cheminMotDePasseObligatoire
        ? null
        : cheminMotDePasseObligatoire;
  }
  final accueil = session.role.accueil;
  final horsEspace = lieu == '/connexion' ||
      lieu == cheminMotDePasseObligatoire ||
      lieu == '/' ||
      !lieu.startsWith('/${session.role.prefixe}');
  if (!horsEspace) return null;
  return lieu == accueil ? null : accueil;
}

Widget _aVenir(String titre, String note) =>
    EcranAVenir(titre: titre, note: note);

final routeurProvider = Provider<GoRouter>((ref) {
  final ecoute = ValueNotifier<Session?>(ref.read(sessionProvider));
  ref.listen<Session?>(sessionProvider, (_, nouveau) => ecoute.value = nouveau);
  ref.onDispose(ecoute.dispose);

  return GoRouter(
    initialLocation: '/connexion',
    refreshListenable: ecoute,
    redirect: (context, state) =>
        redirectionSession(ref.read(sessionProvider), state.matchedLocation),
    routes: [
      GoRoute(
        path: '/connexion',
        builder: (context, state) => const EcranConnexion(),
      ),
      GoRoute(
        path: cheminMotDePasseObligatoire,
        builder: (context, state) => const EcranChangementMotDePasse(),
      ),
      ShellRoute(
        builder: (context, state, enfant) =>
            Coquille(chemin: state.uri.path, enfant: enfant),
        routes: [
          // Enseignant
          _page('/enseignant/tableau_de_bord',
              (_) => const EcranTableauEnseignant()),
          _page(
              '/enseignant/classes',
              (_) => const EcranClasses(
                  titre: 'Mes classes',
                  sous_titre: 'Choisis une classe pour voir ses résultats.')),
          _page('/enseignant/classes/:id',
              (s) => EcranResultatsClasse(classe_id: s.pathParameters['id']!)),
          _page(
              '/enseignant/cours',
              (_) => _aVenir(
                  'Mes cours', 'Route des cours à ajouter au contrat.')),
          _page(
              '/enseignant/exercices',
              (_) => _aVenir('Mes exercices',
                  'Route des exercices à ajouter au contrat.')),
          _page(
              '/enseignant/experiences',
              (_) => _aVenir('Mes expériences',
                  'Choix des expériences ouvertes à une classe : route à ajouter.')),
          _page(
              '/enseignant/resultats',
              (_) => const EcranClasses(
                  titre: 'Résultats des élèves',
                  sous_titre: 'Choisis une classe pour voir les résultats.')),
          _page(
              '/enseignant/messages',
              (_) => _aVenir(
                  'Messages', 'Route de messagerie à ajouter au contrat.')),
          _page(
              '/enseignant/profil',
              (_) => _aVenir('Profil',
                  'Le profil vient de GET /moi, écran détaillé à prévoir.')),

          // Ministere (jamais de noms d'eleves)
          _page('/ministere/tableau_de_bord',
              (_) => const EcranTableauMinistere()),
          _page(
              '/ministere/politiques',
              (_) => _aVenir('Politiques éducatives',
                  'Aucune route de politiques dans le contrat v0.1.')),
          _page(
              '/ministere/etablissements', (_) => const EcranEtablissements()),
          _page(
              '/ministere/etablissements/:id',
              (state) => EcranDetailEtablissement(
                    etablissementId: state.pathParameters['id']!,
                  )),
          _page(
              '/ministere/enseignants',
              (_) => _aVenir('Suivi des enseignants',
                  'Indicateurs agrégés par enseignant : route à ajouter, sans données nominatives.')),
          _page('/ministere/eleves', (_) => const EcranElevesMinistere()),
          _page('/ministere/journal-acces',
              (_) => const EcranJournalAccesMinistere()),
          _page('/ministere/simulations',
              (_) => const EcranSimulationsMinistere()),
          _page('/ministere/rapports', (_) => const EcranRapportsMinistere()),
          _page(
              '/ministere/parametres', (_) => const EcranParametresMinistere()),

          // Etablissement : c'est lui qui cree les comptes des enseignants et des eleves
          _page(
              '/etablissement/mon_etablissement',
              (_) => const EcranDetailEtablissement(pourSoi: true)),
          _page(
              '/etablissement/enseignants',
              (_) => const EcranComptes(
                  role_compte: 'enseignant',
                  peut_creer: true,
                  titre: 'Gestion des enseignants')),
          _page(
              '/etablissement/eleves',
              (_) => const EcranComptes(
                  role_compte: 'eleve',
                  peut_creer: true,
                  titre: 'Gestion des élèves')),
          _page('/etablissement/rapports',
              (_) => const EcranRapportsEtablissement()),
          _page(
              '/etablissement/contenus',
              (_) => _aVenir('Contenus pédagogiques',
                  'Aucune route de contenus dans le contrat v0.1.')),
          _page('/etablissement/parametres',
              (_) => const EcranParametresEtablissement()),
        ],
      ),
    ],
  );
});
