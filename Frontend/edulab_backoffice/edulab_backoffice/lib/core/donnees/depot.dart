// PROVISOIRE : donnees de demonstration, tirees de la maquette.
// A remplacer par le client Dart genere depuis openapi.json.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../auth/session.dart';
import 'modeles_provisoires.dart';

abstract class DepotDonnees {
  Future<TableauMinistereHistorique> tableauMinistereHistorique();
  Future<TableauEnseignant> tableauEnseignant();
  Future<TableauMinistere> tableauMinistere();
  Future<TableauEtablissement> tableauEtablissement();
  Future<List<ClasseResume>> classes();
  Future<ResultatsClasse> resultatsClasse(String id);
  Future<List<StatEtablissement>> statsEtablissements();
  Future<List<EtablissementLigne>> etablissements();
  Future<List<Compte>> comptes();
  Future<EtablissementCree> creerEtablissement(EtablissementCreation demande);
  Future<CompteCree> creerCompte(Compte compte);
  Future<IdentifiantsCompte> reinitialiserMotDePasse(String id);
  Future<void> changerEtatEtablissement(String id, bool actif, {String? motif});
  Future<void> changerEtatCompte(String id, bool actif);
  Future<void> supprimerCompte(String id);
  Future<Map<String, dynamic>> monEtablissement();
  Future<List<EleveRechercheMinistere>> rechercherEleves(String recherche);
  Future<Map<String, dynamic>> resultatsEleve(String id);
  Future<List<LigneJournalAcces>> journalAcces();
  Future<List<StatEtablissement>> rapportsMinistere();
  Future<Map<String, dynamic>> rapportsEtablissement();
  Future<List<SimulationPopulaire>> simulationsMinistere();
  Future<Map<String, dynamic>> ficheEtablissement(String id);
  Future<Map<String, dynamic>> elevesEtablissement(
    String id, {
    String recherche = '',
    String? classeId,
    String tri = 'nom',
    int page = 1,
    int taille = 50,
  });
  Future<Map<String, dynamic>> enseignantsEtablissement(
    String id, {
    String recherche = '',
    int page = 1,
    int taille = 50,
  });
  Future<Map<String, dynamic>> usageEtablissement(
    String id, {
    String granularity = 'jour',
    int jours = 30,
  });
  Future<Map<String, dynamic>> ficheMonEtablissement();
  Future<Map<String, dynamic>> elevesMonEtablissement({
    String recherche = '',
    String? classeId,
    String tri = 'nom',
    int page = 1,
    int taille = 50,
  });
  Future<Map<String, dynamic>> enseignantsMonEtablissement({
    String recherche = '',
    int page = 1,
    int taille = 50,
  });
  Future<Map<String, dynamic>> usageMonEtablissement({
    String granularity = 'jour',
    int jours = 30,
  });
  Future<void> modifierEtablissement(String id, Map<String, dynamic> champs);
  Future<void> modifierMonEtablissement(Map<String, dynamic> champs);
  Future<Map<String, dynamic>> reinitialiserEtablissement(String id);
  Future<Map<String, dynamic>> resultatsEleveEtablissement(String id);
  Future<Map<String, dynamic>> creerClasse({
    required String nom,
    required String niveau,
    required String enseignantId,
  });
  Future<void> affecterElevesClasse(String classeId, List<String> eleveIds);
}

class DepotDemo implements DepotDonnees {
  Future<T> _attendre<T>(T valeur) =>
      Future<T>.delayed(const Duration(milliseconds: 300), () => valeur);

  @override
  Future<TableauMinistereHistorique> tableauMinistereHistorique() =>
      _attendre(const TableauMinistereHistorique(
        nb_etablissements: 24,
        nb_enseignants: 1250,
        nb_eleves: 48730,
        taux_utilisation: 92,
        evolution_libelles: ['Jan', 'Fév', 'Mar', 'Avr', 'Mai', 'Juin'],
        evolution_valeurs: [25, 38, 48, 60, 69, 82],
        repartition_regions: [
          PartRegion(nom: 'Maritime', pourcentage: 28),
          PartRegion(nom: 'Plateaux', pourcentage: 24),
          PartRegion(nom: 'Centrale', pourcentage: 20),
          PartRegion(nom: 'Kara', pourcentage: 15),
          PartRegion(nom: 'Savanes', pourcentage: 13),
        ],
        activites: [
          Activite(
              texte: 'Nouvel établissement ajouté : Lycée Moderne de Lomé',
              il_y_a: 'Il y a 2 h',
              icone: Icons.add_business_outlined),
          Activite(
              texte: '12 nouveaux enseignants inscrits',
              il_y_a: 'Il y a 3 h',
              icone: Icons.person_add_alt_1_outlined),
          Activite(
              texte: 'Mise à jour du contenu : Physique – Terminale',
              il_y_a: 'Il y a 1 j',
              icone: Icons.task_alt_outlined),
        ],
      ));

  @override
  Future<TableauEnseignant> tableauEnseignant() =>
      _attendre(const TableauEnseignant(
        nb_classes: 3,
        nb_cours: 12,
        nb_eleves: 92,
        taux_reussite: 87,
        classes: _classes,
        activites: [
          Activite(
              texte: 'Cours « Ondes et lumière » publié',
              il_y_a: 'Aujourd\'hui, 09:20',
              icone: Icons.check_box_outlined),
          Activite(
              texte: 'Exercice « Forces et énergie » corrigé',
              il_y_a: 'Hier, 16:40',
              icone: Icons.check_box_outlined),
        ],
      ));

  @override
  Future<TableauMinistere> tableauMinistere() =>
      _attendre(const TableauMinistere(
        nb_etablissements: 246,
        nb_enseignants: 12540,
        nb_eleves: 482700,
        taux_utilisation: 88,
        performance_regions: [
          PartRegion(nom: 'Maritime', pourcentage: 92),
          PartRegion(nom: 'Plateaux', pourcentage: 87),
          PartRegion(nom: 'Centrale', pourcentage: 85),
          PartRegion(nom: 'Kara', pourcentage: 90),
          PartRegion(nom: 'Savanes', pourcentage: 84),
        ],
      ));

  @override
  Future<TableauEtablissement> tableauEtablissement() =>
      _attendre(const TableauEtablissement(
        nom: 'Lycée Moderne de Lomé',
        actif: true,
        nb_enseignants: 24,
        nb_eleves: 620,
        activites: [
          Activite(
              texte: 'Compte enseignant créé : Mme Adjo',
              il_y_a: 'Il y a 1 h',
              icone: Icons.person_add_alt_1_outlined),
          Activite(
              texte: 'Compte élève ajouté : Koffi D.',
              il_y_a: 'Il y a 2 h',
              icone: Icons.person_add_alt_1_outlined),
          Activite(
              texte: 'Cours publié : Chimie – Seconde',
              il_y_a: 'Il y a 1 jour',
              icone: Icons.description_outlined),
        ],
      ));

  static const _classes = [
    ClasseResume(id: 'c1', nom: '2nde A', abreviation: '2A', nb_eleves: 32),
    ClasseResume(id: 'c2', nom: '1ère C', abreviation: '1C', nb_eleves: 28),
    ClasseResume(id: 'c3', nom: 'Tle D', abreviation: 'TD', nb_eleves: 32),
  ];

  @override
  Future<List<ClasseResume>> classes() => _attendre(_classes);

  @override
  Future<ResultatsClasse> resultatsClasse(String id) {
    final classe =
        _classes.firstWhere((c) => c.id == id, orElse: () => _classes.first);
    return _attendre(ResultatsClasse(
      classe_nom: classe.nom,
      eleves: [
        ResultatEleve(
            nom: 'Koffi Dossou',
            experiences_faites: 3,
            score_moyen: 72,
            derniere_activite: DateTime.utc(2026, 11, 24, 7, 30)),
        ResultatEleve(
            nom: 'Akouavi Mensah',
            experiences_faites: 5,
            score_moyen: 88,
            derniere_activite: DateTime.utc(2026, 11, 23, 15, 10)),
        ResultatEleve(
            nom: 'Yao Agbeko',
            experiences_faites: 1,
            score_moyen: 54,
            derniere_activite: DateTime.utc(2026, 11, 20, 9, 5)),
      ],
      erreurs_frequentes: const [
        ErreurFrequente(code: 'debit_trop_rapide', nb: 12),
        ErreurFrequente(code: 'lunettes_oubliees', nb: 7),
        ErreurFrequente(code: 'lecture_burette', nb: 4),
      ],
    ));
  }

  @override
  Future<List<StatEtablissement>> statsEtablissements() => _attendre(const [
        StatEtablissement(
            nom: 'Lycée Moderne de Lomé',
            commune: 'Lomé',
            nb_eleves_actifs: 128,
            taux_reussite: 0.78,
            progression_moyenne: 0.12),
        StatEtablissement(
            nom: 'Lycée de Kara',
            commune: 'Kara',
            nb_eleves_actifs: 96,
            taux_reussite: 0.84,
            progression_moyenne: 0.09),
        StatEtablissement(
            nom: 'Lycée d\'Atakpamé',
            commune: 'Atakpamé',
            nb_eleves_actifs: 74,
            taux_reussite: 0.71,
            progression_moyenne: 0.15),
      ]);

  @override
  Future<List<EtablissementLigne>> etablissements() => Future.error(
      StateError('Connecte-toi pour consulter les établissements.'));

  @override
  Future<List<Compte>> comptes() =>
      Future.error(StateError('Connecte-toi pour consulter les comptes.'));

  @override
  Future<EtablissementCree> creerEtablissement(EtablissementCreation demande) =>
      Future.error(StateError('Connecte-toi pour créer un établissement.'));

  @override
  Future<CompteCree> creerCompte(Compte compte) =>
      Future.error(StateError('Connecte-toi pour créer un compte.'));

  @override
  Future<IdentifiantsCompte> reinitialiserMotDePasse(String id) => Future.error(
      StateError('Connecte-toi pour réinitialiser ce mot de passe.'));
  @override
  Future<void> changerEtatEtablissement(String id, bool actif,
          {String? motif}) =>
      Future.error(StateError('Connecte-toi pour modifier cet établissement.'));
  @override
  Future<void> changerEtatCompte(String id, bool actif) =>
      Future.error(StateError('Connecte-toi pour modifier ce compte.'));
  @override
  Future<void> supprimerCompte(String id) =>
      Future.error(StateError('Connecte-toi pour supprimer ce compte.'));
  @override
  Future<Map<String, dynamic>> monEtablissement() => Future.error(
      StateError('Connecte-toi pour consulter votre établissement.'));
  @override
  Future<List<EleveRechercheMinistere>> rechercherEleves(String recherche) =>
      Future.error(StateError('Connecte-toi pour rechercher un élève.'));
  @override
  Future<Map<String, dynamic>> resultatsEleve(String id) =>
      Future.error(StateError('Connecte-toi pour consulter cet élève.'));
  @override
  Future<List<LigneJournalAcces>> journalAcces() =>
      Future.error(StateError('Connecte-toi pour consulter le journal.'));
  @override
  Future<List<StatEtablissement>> rapportsMinistere() async =>
      const <StatEtablissement>[];
  @override
  Future<Map<String, dynamic>> rapportsEtablissement() =>
      Future.error(StateError('Connecte-toi pour consulter les rapports.'));
  @override
  Future<List<SimulationPopulaire>> simulationsMinistere() =>
      Future.error(StateError('Connecte-toi pour consulter les simulations.'));
  @override
  Future<Map<String, dynamic>> ficheEtablissement(String id) => Future.error(
      StateError('Connecte-toi pour consulter cet établissement.'));
  @override
  Future<Map<String, dynamic>> elevesEtablissement(
    String id, {
    String recherche = '',
    String? classeId,
    String tri = 'nom',
    int page = 1,
    int taille = 50,
  }) =>
      Future.error(StateError('Connecte-toi pour consulter les élèves.'));
  @override
  Future<Map<String, dynamic>> enseignantsEtablissement(
    String id, {
    String recherche = '',
    int page = 1,
    int taille = 50,
  }) =>
      Future.error(StateError('Connecte-toi pour consulter les enseignants.'));
  @override
  Future<Map<String, dynamic>> usageEtablissement(
    String id, {
    String granularity = 'jour',
    int jours = 30,
  }) =>
      Future.error(StateError('Connecte-toi pour consulter les statistiques.'));
  @override
  Future<Map<String, dynamic>> ficheMonEtablissement() => _attendre({
        'id': 'demo',
        'nom': 'Lycée Moderne de Lomé',
        'commune': 'Lomé',
        'region': 'Maritime',
        'actif': true,
        'statistiques': const {
          'nombre_eleves': null,
          'nombre_enseignants': null,
          'nombre_classes': null,
          'simulations_realisees': null,
          'score_moyen': null,
          'derniere_activite': null,
        },
        'responsable': const <String, dynamic>{},
        'enseignants': const <Map<String, dynamic>>[],
        'classes': const <Map<String, dynamic>>[],
      });
  @override
  Future<Map<String, dynamic>> elevesMonEtablissement({
    String recherche = '',
    String? classeId,
    String tri = 'nom',
    int page = 1,
    int taille = 50,
  }) =>
      _attendre({
        'elements': const <Map<String, dynamic>>[],
        'page': page,
        'taille': taille,
        'total': 0,
      });
  @override
  Future<Map<String, dynamic>> enseignantsMonEtablissement({
    String recherche = '',
    int page = 1,
    int taille = 50,
  }) =>
      _attendre({
        'elements': const <Map<String, dynamic>>[],
        'page': page,
        'taille': taille,
        'total': 0,
      });
  @override
  Future<Map<String, dynamic>> usageMonEtablissement({
    String granularity = 'jour',
    int jours = 30,
  }) =>
      _attendre(const {
        'par_jour_semaine': <Map<String, dynamic>>[],
        'dans_temps': <Map<String, dynamic>>[],
        'par_matiere': <Map<String, dynamic>>[],
        'par_classe': <Map<String, dynamic>>[],
        'simulations_plus_utilisees': <Map<String, dynamic>>[],
      });
  @override
  Future<void> modifierEtablissement(String id, Map<String, dynamic> champs) =>
      Future.error(StateError('Connecte-toi pour modifier cet établissement.'));
  @override
  Future<void> modifierMonEtablissement(Map<String, dynamic> champs) =>
      Future.error(StateError('Connecte-toi pour modifier cet établissement.'));
  @override
  Future<Map<String, dynamic>> reinitialiserEtablissement(String id) =>
      Future.error(
          StateError('Connecte-toi pour réinitialiser le mot de passe.'));
  @override
  Future<Map<String, dynamic>> resultatsEleveEtablissement(String id) =>
      Future.error(StateError('Connecte-toi pour consulter cet élève.'));
  @override
  Future<Map<String, dynamic>> creerClasse({
    required String nom,
    required String niveau,
    required String enseignantId,
  }) =>
      Future.error(StateError('Connecte-toi pour créer une classe.'));
  @override
  Future<void> affecterElevesClasse(String classeId, List<String> eleveIds) =>
      Future.error(StateError('Connecte-toi pour affecter les élèves.'));
}

final depotProvider = Provider<DepotDonnees>((ref) {
  final session = ref.watch(sessionProvider);
  return session == null ? DepotDemo() : DepotConnecte(session);
});

class DepotConnecte extends DepotDemo {
  DepotConnecte(this._session, {http.Client? client})
      : _client = client ?? http.Client();

  final Session _session;
  final http.Client _client;
  static const _urlApi = String.fromEnvironment('URL_API');

  Future<dynamic> _requete(
    String methode,
    String chemin, {
    Map<String, dynamic>? corps,
  }) async {
    if (_urlApi.trim().isEmpty) {
      throw StateError('URL_API n’est pas configurée.');
    }
    final uri = Uri.parse('${_urlApi.replaceFirst(RegExp(r'/+$'), '')}$chemin');
    final http.Response response;
    try {
      final requete = http.Request(methode, uri)
        ..headers.addAll({
          'Accept': 'application/json',
          'Authorization': 'Bearer ${_session.jeton}',
          if (corps != null) 'Content-Type': 'application/json',
        });
      if (corps != null) requete.body = jsonEncode(corps);
      final reponseFlux =
          await _client.send(requete).timeout(const Duration(seconds: 45));
      response = await http.Response.fromStream(reponseFlux)
          .timeout(const Duration(seconds: 45));
    } on http.ClientException {
      throw StateError('Impossible de joindre le serveur EduLab.');
    } on TimeoutException {
      throw StateError(
          'Le serveur se réveille, patiente quelques secondes puis réessaie.');
    }
    final Object? body;
    try {
      body = response.body.isEmpty ? null : jsonDecode(response.body);
    } on FormatException {
      throw StateError('Le serveur EduLab a renvoyé une réponse invalide.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = body is Map<String, dynamic>
          ? body['message'] as String? ?? 'Erreur du serveur EduLab.'
          : 'Erreur du serveur EduLab.';
      throw StateError(message);
    }
    return body;
  }

  Future<dynamic> _get(String chemin) => _requete('GET', chemin);

  Future<dynamic> _post(String chemin, Map<String, dynamic> corps) =>
      _requete('POST', chemin, corps: corps);

  Future<dynamic> _patch(String chemin, Map<String, dynamic> corps) =>
      _requete('PATCH', chemin, corps: corps);

  Future<dynamic> _delete(String chemin) => _requete('DELETE', chemin);

  List<Map<String, dynamic>> _lignes(Object? body) {
    if (body is! List) throw StateError('Réponse de liste invalide.');
    return [for (final row in body) (row as Map).cast<String, dynamic>()];
  }

  Map<String, dynamic> _objet(Object? body) {
    if (body is! Map) throw StateError('Réponse objet invalide.');
    return body.cast<String, dynamic>();
  }

  @override
  Future<List<ClasseResume>> classes() async => [
        for (final row in _lignes(await _get('/classes')))
          ClasseResume(
            id: row['id'] as String,
            nom: row['nom'] as String,
            abreviation: (row['nom'] as String)
                .split(RegExp(r'\s+'))
                .take(2)
                .map((part) => part.isEmpty ? '' : part[0])
                .join()
                .toUpperCase(),
            niveau: row['niveau'] as String,
          ),
      ];

  Future<Map<String, dynamic>> _bilan(String id) async =>
      _objet(await _get('/classes/$id/bilan'));

  @override
  Future<TableauEnseignant> tableauEnseignant() async {
    final liste = await classes();
    final bilans = await Future.wait([for (final c in liste) _bilan(c.id)]);
    final scores = [
      for (final bilan in bilans)
        if (bilan['score_moyen'] != null)
          (bilan['score_moyen'] as num).toDouble(),
    ];
    return TableauEnseignant(
      nb_classes: liste.length,
      nb_cours: null,
      nb_eleves: bilans.fold(
        0,
        (total, bilan) => total + (bilan['nombre_eleves'] as int),
      ),
      taux_reussite:
          scores.isEmpty ? 0 : scores.reduce((a, b) => a + b) / scores.length,
      classes: [
        for (var i = 0; i < liste.length; i++)
          ClasseResume(
            id: liste[i].id,
            nom: liste[i].nom,
            abreviation: liste[i].abreviation,
            niveau: liste[i].niveau,
            nb_eleves: bilans[i]['nombre_eleves'] as int,
          ),
      ],
      activites: const [],
    );
  }

  @override
  Future<ResultatsClasse> resultatsClasse(String id) async {
    final classes = await this.classes();
    final bilan = await _bilan(id);
    final correspondantes = classes.where((classe) => classe.id == id);
    return ResultatsClasse(
      classe_nom: correspondantes.isEmpty ? id : correspondantes.first.nom,
      eleves: const [],
      erreurs_frequentes: const [],
      synthese: true,
      nb_eleves: bilan['nombre_eleves'] as int,
      nb_tentatives: bilan['nombre_tentatives'] as int,
      nb_tentatives_terminees: bilan['nombre_tentatives_terminees'] as int,
      score_moyen: (bilan['score_moyen'] as num?)?.toDouble(),
      par_experience: [
        for (final row in (bilan['par_experience'] as List))
          BilanExperience(
            experience_id:
                (row as Map<String, dynamic>)['experience_id'] as String,
            nombre_tentatives: row['nombre_tentatives'] as int,
            score_moyen: (row['score_moyen'] as num?)?.toDouble(),
            titre: row['titre'] as String?,
            matiere: row['matiere'] as String?,
          ),
      ],
    );
  }

  @override
  Future<List<StatEtablissement>> statsEtablissements() async {
    final pourMinistere = _session.role == Role.ministere;
    final etablissements =
        pourMinistere ? await this.etablissements() : <EtablissementLigne>[];
    final etablissementsParId = {
      for (final etablissement in etablissements)
        etablissement.id: etablissement,
    };
    final route = pourMinistere ? '/stats/ministere' : '/stats/etablissement';
    final stats = [
      for (final row in _lignes(await _get(route)))
        StatEtablissement(
          nom: row['nom_etablissement'] as String? ??
              _session.etablissementNom ??
              'Mon établissement',
          commune: etablissementsParId[row['etablissement_id']]?.commune ?? '—',
          nb_eleves_actifs: row['nombre_eleves_actifs'] as int?,
          taux_reussite: 0,
          progression_moyenne: 0,
          etablissement_id: row['etablissement_id'] as String?,
          matiere: row['matiere'] as String,
          nombre_tentatives: row['nombre_tentatives'] as int,
          score_moyen: (row['score_moyen'] as num?)?.toDouble(),
        ),
    ];
    if (!pourMinistere) return stats;

    final avecActivite = {
      for (final stat in stats)
        if (stat.etablissement_id != null) stat.etablissement_id!,
    };
    stats.addAll([
      for (final etablissement in etablissements)
        if (!avecActivite.contains(etablissement.id))
          StatEtablissement(
            nom: etablissement.nom,
            commune: etablissement.commune,
            nb_eleves_actifs: null,
            taux_reussite: 0,
            progression_moyenne: 0,
            etablissement_id: etablissement.id,
          ),
    ]);
    stats.sort((a, b) {
      final nom = a.nom.compareTo(b.nom);
      if (nom != 0) return nom;
      return (a.matiere ?? '').compareTo(b.matiere ?? '');
    });
    return stats;
  }

  @override
  Future<TableauMinistere> tableauMinistere() async {
    if (_session.role != Role.ministere) {
      throw StateError('Cette route est réservée au ministère.');
    }
    final row = _objet(await _get('/ministere/tableau-de-bord'));
    final parMatiere = <StatMatiere>[
      for (final item in (row['par_matiere'] as List? ?? const []))
        StatMatiere(
          matiere: (item as Map)['matiere'] as String,
          nombre_tentatives: item['nombre_tentatives'] as int,
          score_moyen: (item['score_moyen'] as num?)?.toDouble(),
        ),
    ];
    return TableauMinistere(
      nb_etablissements: (row['etablissements_actifs'] as int? ?? 0) +
          (row['etablissements_desactives'] as int? ?? 0),
      nb_enseignants: row['enseignants'] as int?,
      nb_eleves: row['eleves'] as int?,
      taux_utilisation: null,
      performance_regions: [
        for (final item in parMatiere)
          PartRegion(
            nom: item.matiere,
            pourcentage: item.score_moyen ?? 0,
          ),
      ],
      etablissements_actifs: row['etablissements_actifs'] as int?,
      etablissements_desactives: row['etablissements_desactives'] as int?,
      simulations_realisees: row['simulations_realisees'] as int?,
      score_moyen_national: (row['score_moyen_national'] as num?)?.toDouble(),
      eleves_actifs_30_jours: row['eleves_actifs_30_jours'] as int?,
      activite: [
        for (final item in (row['activite'] as List? ?? const []))
          ActivitePeriode(
            periode: (item as Map)['periode'] as String,
            nombre: item['nombre_tentatives'] as int,
          ),
      ],
      par_matiere: parMatiere,
      classement_etablissements: [
        for (final item
            in (row['classement_etablissements'] as List? ?? const []))
          ClassementEtablissement(
            id: (item as Map)['etablissement_id'] as String,
            nom: item['nom'] as String,
            nombre_tentatives: item['nombre_tentatives'] as int,
          ),
      ],
      etablissements_sans_activite: [
        for (final item
            in (row['etablissements_sans_activite'] as List? ?? const []))
          ClassementEtablissement(
            id: (item as Map)['etablissement_id'] as String,
            nom: item['nom'] as String,
            nombre_tentatives: item['nombre_tentatives'] as int,
          ),
      ],
      simulations_populaires: [
        for (final item in (row['simulations_populaires'] as List? ?? const []))
          SimulationPopulaire(
            id: (item as Map)['experience_id'] as String,
            titre: item['titre'] as String,
            nombre_tentatives: item['nombre_tentatives'] as int,
            score_moyen: (item['score_moyen'] as num?)?.toDouble(),
          ),
      ],
    );
  }

  @override
  Future<TableauEtablissement> tableauEtablissement() async {
    if (_session.role != Role.etablissement) {
      throw StateError('Cette route est réservée à un établissement.');
    }
    final row = _objet(await _get('/etablissement/tableau-de-bord'));
    final stats = row['statistiques'] as Map<String, dynamic>;
    return TableauEtablissement(
      nom: _session.etablissementNom ?? 'Mon établissement',
      actif: _session.etablissementActif ?? true,
      nb_enseignants: stats['nombre_enseignants'] as int?,
      nb_eleves: stats['nombre_eleves'] as int?,
      activites: const [],
      nombre_classes: stats['nombre_classes'] as int?,
      simulations_realisees: stats['simulations_realisees'] as int?,
      score_moyen: (stats['score_moyen'] as num?)?.toDouble(),
      activite_par_classe: [
        for (final item in (row['activite_par_classe'] as List? ?? const []))
          ActiviteClasse(
            id: (item as Map)['classe_id'] as String,
            nom: item['nom'] as String,
            nombre_tentatives: item['nombre_tentatives'] as int,
          ),
      ],
      eleves_actifs: [
        for (final item in (row['eleves_actifs'] as List? ?? const []))
          EleveActivite(
            id: (item as Map)['id'] as String,
            nom: item['nom_complet'] as String,
            identifiant: item['identifiant'] as String,
            nombre_tentatives: item['nombre_tentatives'] as int,
          ),
      ],
      eleves_moins_actifs: [
        for (final item in (row['eleves_moins_actifs'] as List? ?? const []))
          EleveActivite(
            id: (item as Map)['id'] as String,
            nom: item['nom_complet'] as String,
            identifiant: item['identifiant'] as String,
            nombre_tentatives: item['nombre_tentatives'] as int,
          ),
      ],
    );
  }

  @override
  Future<TableauMinistereHistorique> tableauMinistereHistorique() =>
      Future.error(StateError(
          'Le tableau de bord historique du ministère n’a pas de route API.'));

  @override
  Future<List<EtablissementLigne>> etablissements() async {
    final resultat = <EtablissementLigne>[];
    var page = 1;
    var total = 0;
    do {
      final reponse =
          _objet(await _get('/etablissements?page=$page&taille=100'));
      total = reponse['total'] as int;
      resultat.addAll([
        for (final row in _lignes(reponse['elements']))
          EtablissementLigne(
            id: row['id'] as String,
            nom: row['nom'] as String,
            commune: row['commune'] as String? ?? '',
            region: row['region'] as String? ?? '',
            actif: row['actif'] as bool,
          ),
      ]);
      page++;
    } while (resultat.length < total);
    return resultat;
  }

  @override
  Future<EtablissementCree> creerEtablissement(
      EtablissementCreation demande) async {
    final row = _objet(await _post('/etablissements', {
      'nom': demande.nom,
      'commune': demande.commune,
      'region': demande.region,
      'nom_complet': demande.nom_complet,
      'email': demande.email,
      'telephone': demande.telephone,
    }));
    final etablissement = EtablissementLigne(
      id: row['id'] as String,
      nom: row['nom'] as String,
      commune: row['commune'] as String? ?? '',
      region: row['region'] as String? ?? '',
      actif: row['actif'] as bool,
    );
    return EtablissementCree(
      etablissement: etablissement,
      identifiants: IdentifiantsCompte(
        nom: demande.nom_complet,
        email: row['email'] as String,
        identifiant: row['identifiant'] as String,
        telephone: row['telephone'] as String?,
        mot_de_passe_provisoire: row['mot_de_passe_provisoire'] as String,
      ),
    );
  }

  @override
  Future<List<Compte>> comptes() async {
    final reponse = _objet(await _get('/utilisateurs?page=1&taille=100'));
    return [
      for (final row in _lignes(reponse['elements']))
        Compte(
          id: row['id'] as String,
          nom: row['nom_complet'] as String,
          email: row['email'] as String? ?? '',
          identifiant: row['identifiant'] as String,
          role: row['role'] as String,
          telephone: row['telephone'] as String?,
          actif: row['actif'] as bool? ?? true,
        ),
    ];
  }

  @override
  Future<CompteCree> creerCompte(Compte compte) async {
    final row = _objet(await _post('/utilisateurs', {
      'nom_complet': compte.nom,
      if (compte.email.trim().isNotEmpty) 'email': compte.email.trim(),
      'role': compte.role,
      'telephone': compte.telephone,
    }));
    final cree = Compte(
      id: row['id'] as String,
      nom: row['nom_complet'] as String,
      email: row['email'] as String? ?? '',
      identifiant: row['identifiant'] as String,
      role: row['role'] as String,
      telephone: row['telephone'] as String?,
    );
    return CompteCree(
      compte: cree,
      identifiants: IdentifiantsCompte(
        nom: cree.nom,
        email: cree.email,
        identifiant: cree.identifiant,
        telephone: cree.telephone,
        mot_de_passe_provisoire: row['mot_de_passe_provisoire'] as String,
      ),
    );
  }

  @override
  Future<IdentifiantsCompte> reinitialiserMotDePasse(String id) async {
    final row = _objet(await _post(
      '/utilisateurs/$id/reinitialiser-mot-de-passe',
      {},
    ));
    return IdentifiantsCompte(
      nom: row['nom_complet'] as String,
      email: row['email'] as String? ?? '',
      identifiant: row['identifiant'] as String,
      mot_de_passe_provisoire: row['mot_de_passe_provisoire'] as String,
    );
  }

  @override
  Future<Map<String, dynamic>> monEtablissement() async {
    if (_session.role != Role.etablissement) {
      throw StateError('Cette route est réservée à un établissement.');
    }
    return _objet(await _get('/mon-etablissement'));
  }

  @override
  Future<List<EleveRechercheMinistere>> rechercherEleves(
    String recherche,
  ) async {
    if (_session.role != Role.ministere) {
      throw StateError('Cette route est réservée au ministère.');
    }
    final encoded = Uri.encodeQueryComponent(recherche.trim());
    final row = _objet(await _get(
      '/ministere/eleves?recherche=$encoded&page=1&taille=50',
    ));
    return [
      for (final item in _lignes(row['elements']))
        EleveRechercheMinistere(
          id: item['id'] as String,
          nom: item['nom_complet'] as String,
          identifiant: item['identifiant'] as String,
          actif: item['actif'] as bool? ?? true,
          etablissementId: item['etablissement_id'] as String,
          etablissementNom: item['nom_etablissement'] as String? ?? '',
        ),
    ];
  }

  @override
  Future<Map<String, dynamic>> resultatsEleve(String id) async {
    if (_session.role != Role.ministere) {
      throw StateError('Cette route est réservée au ministère.');
    }
    return _objet(await _get(
      '/ministere/eleves/$id/resultats?page=1&taille=100',
    ));
  }

  @override
  Future<List<LigneJournalAcces>> journalAcces() async {
    if (_session.role != Role.ministere) {
      throw StateError('Cette route est réservée au ministère.');
    }
    final row = _objet(await _get(
      '/ministere/journal-acces?page=1&taille=100',
    ));
    return [
      for (final item in _lignes(row['elements']))
        LigneJournalAcces(
          id: item['id'] as int,
          nomMinistere: item['nom_ministere'] as String,
          nomEleve: item['nom_eleve'] as String,
          consulteLe: item['consulte_le'] as String,
        ),
    ];
  }

  @override
  Future<List<StatEtablissement>> rapportsMinistere() async {
    if (_session.role != Role.ministere) {
      throw StateError('Cette route est réservée au ministère.');
    }
    return [
      for (final item in _lignes(await _get('/ministere/rapports')))
        StatEtablissement(
          nom: item['nom_etablissement'] as String,
          commune: '',
          nb_eleves_actifs: null,
          taux_reussite: 0,
          progression_moyenne: 0,
          etablissement_id: item['etablissement_id'] as String?,
          matiere: item['matiere'] as String?,
          nombre_tentatives: item['nombre_tentatives'] as int?,
          score_moyen: (item['score_moyen'] as num?)?.toDouble(),
        ),
    ];
  }

  @override
  Future<Map<String, dynamic>> rapportsEtablissement() async {
    if (_session.role != Role.etablissement) {
      throw StateError('Cette route est réservée à un établissement.');
    }
    return _objet(await _get(
      '/etablissement/rapports?page=1&taille=100',
    ));
  }

  @override
  Future<List<SimulationPopulaire>> simulationsMinistere() async {
    if (_session.role != Role.ministere) {
      throw StateError('Cette route est réservée au ministère.');
    }
    return [
      for (final item in _lignes(await _get('/ministere/simulations')))
        SimulationPopulaire(
          id: item['experience_id'] as String,
          titre: item['titre'] as String,
          nombre_tentatives: item['nombre_tentatives'] as int,
          score_moyen: (item['score_moyen'] as num?)?.toDouble(),
        ),
    ];
  }

  @override
  Future<Map<String, dynamic>> ficheEtablissement(String id) async {
    if (_session.role != Role.ministere) {
      throw StateError('Cette route est réservée au ministère.');
    }
    return _objet(await _get('/etablissements/$id/fiche'));
  }

  @override
  Future<Map<String, dynamic>> elevesEtablissement(
    String id, {
    String recherche = '',
    String? classeId,
    String tri = 'nom',
    int page = 1,
    int taille = 50,
  }) async {
    if (_session.role != Role.ministere) {
      throw StateError('Cette route est réservée au ministère.');
    }
    final params = <String>[
      'page=$page',
      'taille=$taille',
      'tri=$tri',
      'recherche=${Uri.encodeQueryComponent(recherche)}',
      if (classeId != null) 'classe_id=$classeId',
    ];
    return _objet(await _get(
      '/etablissements/$id/eleves?${params.join('&')}',
    ));
  }

  @override
  Future<Map<String, dynamic>> enseignantsEtablissement(
    String id, {
    String recherche = '',
    int page = 1,
    int taille = 50,
  }) async {
    if (_session.role != Role.ministere) {
      throw StateError('Cette route est réservée au ministère.');
    }
    return _objet(await _get(
      '/etablissements/$id/enseignants'
      '?recherche=${Uri.encodeQueryComponent(recherche)}'
      '&page=$page&taille=$taille',
    ));
  }

  @override
  Future<Map<String, dynamic>> usageEtablissement(
    String id, {
    String granularity = 'jour',
    int jours = 30,
  }) async {
    if (_session.role != Role.ministere) {
      throw StateError('Cette route est réservée au ministère.');
    }
    return _objet(await _get(
      '/etablissements/$id/usage'
      '?granularity=$granularity&jours=$jours',
    ));
  }

  @override
  Future<Map<String, dynamic>> ficheMonEtablissement() async {
    if (_session.role != Role.etablissement) {
      throw StateError('Cette route est réservée à un établissement.');
    }
    return _objet(await _get('/mon-etablissement'));
  }

  @override
  Future<Map<String, dynamic>> elevesMonEtablissement({
    String recherche = '',
    String? classeId,
    String tri = 'nom',
    int page = 1,
    int taille = 50,
  }) async {
    if (_session.role != Role.etablissement) {
      throw StateError('Cette route est réservée à un établissement.');
    }
    final params = <String>[
      'page=$page',
      'taille=$taille',
      'tri=$tri',
      'recherche=${Uri.encodeQueryComponent(recherche)}',
      if (classeId != null) 'classe_id=$classeId',
    ];
    return _objet(await _get(
      '/mon-etablissement/eleves?${params.join('&')}',
    ));
  }

  @override
  Future<Map<String, dynamic>> enseignantsMonEtablissement({
    String recherche = '',
    int page = 1,
    int taille = 50,
  }) async {
    if (_session.role != Role.etablissement) {
      throw StateError('Cette route est réservée à un établissement.');
    }
    return _objet(await _get(
      '/mon-etablissement/enseignants'
      '?recherche=${Uri.encodeQueryComponent(recherche)}'
      '&page=$page&taille=$taille',
    ));
  }

  @override
  Future<Map<String, dynamic>> usageMonEtablissement({
    String granularity = 'jour',
    int jours = 30,
  }) async {
    if (_session.role != Role.etablissement) {
      throw StateError('Cette route est réservée à un établissement.');
    }
    return _objet(await _get(
      '/mon-etablissement/usage'
      '?granularity=$granularity&jours=$jours',
    ));
  }

  @override
  Future<void> modifierEtablissement(
      String id, Map<String, dynamic> champs) async {
    await _patch('/etablissements/$id', champs);
  }

  @override
  Future<void> modifierMonEtablissement(Map<String, dynamic> champs) async {
    if (_session.role != Role.etablissement) {
      throw StateError('Cette route est réservée à un établissement.');
    }
    await _patch('/mon-etablissement', champs);
  }

  @override
  Future<Map<String, dynamic>> resultatsEleveEtablissement(String id) async {
    if (_session.role != Role.etablissement) {
      throw StateError('Cette route est réservée à un établissement.');
    }
    return _objet(await _get(
      '/etablissement/eleves/$id/resultats?page=1&taille=100',
    ));
  }

  @override
  Future<Map<String, dynamic>> creerClasse({
    required String nom,
    required String niveau,
    required String enseignantId,
  }) async {
    if (_session.role != Role.etablissement) {
      throw StateError('Cette route est réservée à un établissement.');
    }
    return _objet(await _post('/classes', {
      'nom': nom,
      'niveau': niveau,
      'enseignant_id': enseignantId,
    }));
  }

  @override
  Future<void> affecterElevesClasse(
    String classeId,
    List<String> eleveIds,
  ) async {
    if (_session.role != Role.etablissement) {
      throw StateError('Cette route est réservée à un établissement.');
    }
    await _requete('PUT', '/classes/$classeId/eleves', corps: {
      'eleve_ids': eleveIds,
    });
  }

  @override
  Future<Map<String, dynamic>> reinitialiserEtablissement(
    String id,
  ) async {
    return _objet(await _post(
      '/etablissements/$id/reinitialiser-mot-de-passe',
      {},
    ));
  }

  @override
  Future<void> changerEtatEtablissement(
    String id,
    bool actif, {
    String? motif,
  }) async {
    await _patch('/etablissements/$id/etat', {
      'actif': actif,
      if (!actif && motif != null) 'motif': motif,
    });
  }

  @override
  Future<void> changerEtatCompte(String id, bool actif) async {
    await _patch('/utilisateurs/$id/etat', {'actif': actif});
  }

  @override
  Future<void> supprimerCompte(String id) async {
    await _delete('/utilisateurs/$id');
  }
}

final tableauMinistereHistoriqueProvider = FutureProvider(
    (ref) => ref.watch(depotProvider).tableauMinistereHistorique());
final tableauEnseignantProvider =
    FutureProvider((ref) => ref.watch(depotProvider).tableauEnseignant());
final tableauMinistereProvider =
    FutureProvider((ref) => ref.watch(depotProvider).tableauMinistere());
final tableauEtablissementProvider =
    FutureProvider((ref) => ref.watch(depotProvider).tableauEtablissement());
final classesProvider =
    FutureProvider((ref) => ref.watch(depotProvider).classes());
final resultatsClasseProvider = FutureProvider.family(
    (ref, String id) => ref.watch(depotProvider).resultatsClasse(id));
final statsEtablissementsProvider =
    FutureProvider((ref) => ref.watch(depotProvider).statsEtablissements());
final rapportsMinistereProvider =
    FutureProvider((ref) => ref.watch(depotProvider).rapportsMinistere());
final rapportsEtablissementProvider =
    FutureProvider((ref) => ref.watch(depotProvider).rapportsEtablissement());
final simulationsMinistereProvider =
    FutureProvider((ref) => ref.watch(depotProvider).simulationsMinistere());
final etablissementsProvider =
    FutureProvider((ref) => ref.watch(depotProvider).etablissements());
final monEtablissementProvider =
    FutureProvider((ref) => ref.watch(depotProvider).monEtablissement());
final rechercheElevesMinistereProvider =
    FutureProvider.family<List<EleveRechercheMinistere>, String>(
  (ref, recherche) => ref.watch(depotProvider).rechercherEleves(recherche),
);
final journalAccesMinistereProvider =
    FutureProvider((ref) => ref.watch(depotProvider).journalAcces());

final ficheEtablissementProvider =
    FutureProvider.family<Map<String, dynamic>, String>(
  (ref, id) => ref.watch(depotProvider).ficheEtablissement(id),
);
final ficheMonEtablissementProvider = FutureProvider<Map<String, dynamic>>(
  (ref) => ref.watch(depotProvider).ficheMonEtablissement(),
);

/// Liste des comptes de l'etablissement, avec creation, modification et suppression.
class ComptesNotifier extends AsyncNotifier<List<Compte>> {
  @override
  Future<List<Compte>> build() => ref.read(depotProvider).comptes();

  Future<CompteCree> creer(Compte compte) =>
      ref.read(depotProvider).creerCompte(compte);

  Future<IdentifiantsCompte> reinitialiserMotDePasse(String id) =>
      ref.read(depotProvider).reinitialiserMotDePasse(id);

  Future<void> changerEtat(String id, bool actif) =>
      ref.read(depotProvider).changerEtatCompte(id, actif);

  Future<void> supprimer(String id) =>
      ref.read(depotProvider).supprimerCompte(id);
}

final comptesProvider =
    AsyncNotifierProvider<ComptesNotifier, List<Compte>>(ComptesNotifier.new);
