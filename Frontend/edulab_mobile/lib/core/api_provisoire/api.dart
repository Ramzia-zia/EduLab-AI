// COUCHE PROVISOIRE (voir modeles.dart) : implémente à la main les routes de
// CONTRAT.md. À remplacer par un adaptateur sur le client généré.
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'modeles.dart';

/// Seule porte d'entrée du serveur pour les écrans.
abstract interface class ApiEdulab {
  Future<String> connecterParIdentifiant(
      String identifiant, String motDePasse);
  Future<Profil> moi(); // GET /moi
  Future<void> changerMotDePasseInitial(String nouveauMotDePasse);
  Future<List<ExperienceResume>> experiences({String? matiere, String? niveau});
  Future<ExperiencePack> pack(String id); // GET /experiences/{id}
  Future<List<ResultatSync>> sync(
      SyncLot lot); // POST /tentatives, then /tentatives/sync
  Future<PageListe<Tentative>> tentatives({int page = 1, int taille = 50});
  Future<AssistantReponse> assistant(
      AssistantDemande demande); // POST /assistant/question
  Future<QuizReponse> quiz(QuizDemande demande); // POST /assistant/quiz
  Future<PageListe<RessourceEleve>> ressourcesEleve({
    String? type,
    String? dossierId,
    int page = 1,
    int taille = 50,
  }); // GET /eleve/ressources
  Future<UrlSigneeEleve> urlSigneeFichier(
      String fichierId); // GET /ressources/fichiers/{fichier_id}/url
  Future<List<ExperienceOuverteEleve>> experiencesOuvertes(
      {String? classeId}); // GET /experiences/ouvertes
  Future<List<EnseignantEleve>> enseignantsEleve(); // GET /eleve/enseignants
  Future<int> nonLusMessages(); // GET /messages/non-lus
  Future<PageListe<ConversationEleve>> conversations(
      {int page = 1, int taille = 50}); // GET /messages/conversations
  Future<ConversationEleve> creerConversation({
    required String enseignantId,
    String? titre,
    String? messageInitial,
  }); // POST /messages/conversations
  Future<FilConversationEleve> lireConversation(
    String conversationId, {
    int page = 1,
    int taille = 50,
  }); // GET /messages/conversations/{id}
  Future<MessageEleve> envoyerMessage(
    String conversationId,
    String contenu,
  ); // POST /messages/conversations/{id}/messages
}

class ClientApiProvisoire implements ApiEdulab {
  ClientApiProvisoire({
    required this.urlBase,
    required this.jeton,
    http.Client? client,
    this.delai = const Duration(seconds: 65),
  }) : _client = client ?? http.Client();

  final String urlBase;
  final String? Function() jeton;
  final http.Client _client;
  final Duration delai;

  Future<dynamic> _appeler(
    String methode,
    String chemin, {
    Map<String, String>? requete,
    Object? corps,
    bool avecJeton = true,
  }) async {
    final uri = Uri.parse('${urlBase.replaceFirst(RegExp(r'/+$'), '')}$chemin')
        .replace(
            queryParameters:
                requete == null || requete.isEmpty ? null : requete);
    final entetes = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    final t = avecJeton ? jeton() : null;
    if (t != null) entetes['Authorization'] = 'Bearer $t';

    final http.Response reponse;
    try {
      final appel = methode == 'GET'
          ? _client.get(uri, headers: entetes)
          : _client.post(uri, headers: entetes, body: jsonEncode(corps));
      reponse = await appel.timeout(delai);
    } on http.ClientException {
      throw const ErreurReseau();
    } on TimeoutException {
      throw const ErreurReseau(
        message:
            'Le serveur se réveille, patiente quelques secondes puis réessaie.',
      );
    }

    final texte = utf8.decode(reponse.bodyBytes);
    final json = texte.isEmpty ? null : jsonDecode(texte);
    if (reponse.statusCode >= 200 && reponse.statusCode < 300) return json;
    if (json is Map<String, dynamic>) {
      throw ErreurApi.depuisJson(json, reponse.statusCode);
    }
    throw ErreurApi(
      code: 'erreur_serveur',
      message: 'Une erreur est survenue.',
      statutHttp: reponse.statusCode,
    );
  }

  // « liste d'X » : le contrat montre aussi l'enveloppe {elements,...} pour les listes.
  List<dynamic> _elements(dynamic json) =>
      json is List ? json : (json as Map<String, dynamic>)['elements'] as List;

  PageListe<T> _pageListe<T>(
    dynamic json,
    T Function(Map<String, dynamic>) parseur, {
    required int pageDefaut,
    required int tailleDefaut,
  }) {
    final liste = _elements(json);
    final enveloppe =
        json is Map<String, dynamic> ? json : const <String, dynamic>{};
    return PageListe(
      elements: [for (final item in liste) parseur(item as Map<String, dynamic>)],
      page: (enveloppe['page'] as num?)?.toInt() ?? pageDefaut,
      taille: (enveloppe['taille'] as num?)?.toInt() ?? tailleDefaut,
      total: (enveloppe['total'] as num?)?.toInt() ?? liste.length,
    );
  }

  @override
  Future<String> connecterParIdentifiant(
      String identifiant, String motDePasse) async {
    final resultat = await _appeler(
      'POST',
      '/connexion/identifiant',
      corps: {
        'identifiant': identifiant,
        'mot_de_passe': motDePasse,
      },
      avecJeton: false,
    );
    if (resultat is Map<String, dynamic> &&
        resultat['jeton_renouvellement'] is String &&
        (resultat['jeton_renouvellement'] as String).isNotEmpty) {
      return resultat['jeton_renouvellement'] as String;
    }
    throw const ErreurApi(
      code: 'erreur_serveur',
      message: 'Réponse de connexion invalide.',
      statutHttp: 502,
    );
  }

  @override
  Future<Profil> moi() async =>
      Profil.fromJson(await _appeler('GET', '/moi') as Map<String, dynamic>);

  @override
  Future<void> changerMotDePasseInitial(String nouveauMotDePasse) async {
    await _appeler(
      'POST',
      '/mot-de-passe/initial',
      corps: {'nouveau_mot_de_passe': nouveauMotDePasse},
    );
  }

  @override
  Future<List<ExperienceResume>> experiences(
      {String? matiere, String? niveau}) async {
    final json = await _appeler('GET', '/experiences', requete: {
      if (matiere != null) 'matiere': matiere,
      if (niveau != null) 'niveau': niveau,
    });
    return [
      for (final e in _elements(json))
        ExperienceResume.fromJson(e as Map<String, dynamic>),
    ];
  }

  @override
  Future<ExperiencePack> pack(String id) async => ExperiencePack.fromJson(
        await _appeler('GET', '/experiences/$id') as Map<String, dynamic>,
      );

  @override
  Future<List<ResultatSync>> sync(SyncLot lot) async {
    final resultats = <ResultatSync>[];
    for (final tentative in lot.tentatives) {
      await _appeler('POST', '/tentatives', corps: {
        'id': tentative.id,
        'experience_id': tentative.experienceId,
        'classe_id': null,
        'debut_le': tentative.debut.toUtc().toIso8601String(),
        'fin_le': tentative.fin?.toUtc().toIso8601String(),
        'resultat': tentative.resultat,
      });
      resultats.add(ResultatSync(
        id: tentative.id,
        statut: 'accepte',
      ));
    }

    for (var debut = 0; debut < lot.evenements.length; debut += 50) {
      final lotEvenements = lot.evenements.skip(debut).take(50);
      if (lotEvenements.isEmpty) continue;
      final json = await _appeler(
        'POST',
        '/tentatives/sync',
        corps: {
          'evenements': [
            for (final evenement in lotEvenements)
              {
                'id': evenement.id,
                'tentative_id': evenement.tentativeId,
                'type': evenement.action,
                'charge': evenement.valeurs,
                'survenu_le': evenement.horodatage.toUtc().toIso8601String(),
              },
          ],
        },
      ) as Map<String, dynamic>;
      resultats.addAll([
        for (final r in json['resultats'] as List)
          ResultatSync(
            id: (r as Map<String, dynamic>)['evenement_id'] as String,
            statut: switch (r['statut'] as String) {
              'accepte' when r['doublon'] == true => 'deja_recu',
              'accepte' => 'accepte',
              _ => 'refuse',
            },
            code: r['code'] as String?,
          ),
      ]);
    }
    return resultats;
  }

  @override
  Future<PageListe<Tentative>> tentatives(
      {int page = 1, int taille = 50}) async {
    final json = await _appeler('GET', '/tentatives',
        requete: {'page': '$page', 'taille': '$taille'});
    return _pageListe(
      json,
      Tentative.fromJson,
      pageDefaut: page,
      tailleDefaut: taille,
    );
  }

  @override
  Future<AssistantReponse> assistant(AssistantDemande demande) async =>
      AssistantReponse.fromJson(
        await _appeler('POST', '/assistant/question', corps: demande.toJson())
            as Map<String, dynamic>,
      );

  @override
  Future<QuizReponse> quiz(QuizDemande demande) async =>
      QuizReponse.fromJson(
        await _appeler('POST', '/assistant/quiz', corps: demande.toJson())
            as Map<String, dynamic>,
      );

  @override
  Future<PageListe<RessourceEleve>> ressourcesEleve({
    String? type,
    String? dossierId,
    int page = 1,
    int taille = 50,
  }) async {
    final json = await _appeler('GET', '/eleve/ressources', requete: {
      if (type != null) 'type': type,
      if (dossierId != null) 'dossier_id': dossierId,
      'page': '$page',
      'taille': '$taille',
    });
    return _pageListe(
      json,
      RessourceEleve.fromJson,
      pageDefaut: page,
      tailleDefaut: taille,
    );
  }

  @override
  Future<UrlSigneeEleve> urlSigneeFichier(String fichierId) async =>
      UrlSigneeEleve.fromJson(
        await _appeler('GET', '/ressources/fichiers/$fichierId/url')
            as Map<String, dynamic>,
      );

  @override
  Future<List<ExperienceOuverteEleve>> experiencesOuvertes(
      {String? classeId}) async {
    final json = await _appeler('GET', '/experiences/ouvertes', requete: {
      if (classeId != null) 'classe_id': classeId,
    });
    return [
      for (final item in _elements(json))
        ExperienceOuverteEleve.fromJson(item as Map<String, dynamic>),
    ];
  }

  @override
  Future<List<EnseignantEleve>> enseignantsEleve() async {
    final json = await _appeler('GET', '/eleve/enseignants');
    return [
      for (final item in _elements(json))
        EnseignantEleve.fromJson(item as Map<String, dynamic>),
    ];
  }

  @override
  Future<int> nonLusMessages() async {
    final json =
        await _appeler('GET', '/messages/non-lus') as Map<String, dynamic>;
    return (json['total_non_lus'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<PageListe<ConversationEleve>> conversations(
      {int page = 1, int taille = 50}) async {
    final json = await _appeler('GET', '/messages/conversations',
        requete: {'page': '$page', 'taille': '$taille'});
    return _pageListe(
      json,
      ConversationEleve.fromJson,
      pageDefaut: page,
      tailleDefaut: taille,
    );
  }

  @override
  Future<ConversationEleve> creerConversation({
    required String enseignantId,
    String? titre,
    String? messageInitial,
  }) async {
    final json = await _appeler(
      'POST',
      '/messages/conversations',
      corps: {
        'destinataire_type': 'eleve',
        'enseignant_id': enseignantId,
        if (titre != null && titre.trim().isNotEmpty) 'titre': titre.trim(),
        if (messageInitial != null && messageInitial.trim().isNotEmpty)
          'message_initial': messageInitial.trim(),
      },
    ) as Map<String, dynamic>;
    return ConversationEleve.fromJson(json);
  }

  @override
  Future<FilConversationEleve> lireConversation(
    String conversationId, {
    int page = 1,
    int taille = 50,
  }) async {
    final json = await _appeler(
      'GET',
      '/messages/conversations/$conversationId',
      requete: {'page': '$page', 'taille': '$taille'},
    ) as Map<String, dynamic>;
    return FilConversationEleve.fromJson(json);
  }

  @override
  Future<MessageEleve> envoyerMessage(
      String conversationId, String contenu) async {
    final json = await _appeler(
      'POST',
      '/messages/conversations/$conversationId/messages',
      corps: {'contenu': contenu},
    ) as Map<String, dynamic>;
    return MessageEleve.fromJson(json);
  }
}
