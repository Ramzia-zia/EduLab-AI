import 'package:edulab_mobile/core/api_provisoire/api.dart';
import 'package:edulab_mobile/core/api_provisoire/modeles.dart';
import 'package:edulab_mobile/features/connexion/depot_session.dart';
import 'package:edulab_mobile/features/horsligne/depot_local.dart';

class DepotSessionMemoire implements DepotSession {
  DepotSessionMemoire({
    this.jetonInitial,
    this.doitChanger = false,
  }) : _jeton = jetonInitial;

  final String? jetonInitial;
  String? _jeton;
  bool doitChanger;
  int appelsDeconnexion = 0;

  @override
  String? get jeton => _jeton;

  @override
  bool get doitChangerMotDePasse => doitChanger;

  @override
  Future<void> connecter(String identifiant, String motDePasse) async {
    _jeton = 'jeton-test';
  }

  @override
  Future<void> deconnecter() async {
    appelsDeconnexion++;
    _jeton = null;
    doitChanger = false;
  }
}

class DepotMemoire implements DepotLocal {
  final tentatives = <String, Tentative>{};
  final evenements = <EvenementTentative>[];
  final envoyes = <String>{};
  final refuses = <String, String>{};
  final packs = <String, ExperiencePack>{};
  List<ExperienceResume> resumes = [];
  Profil? profil;

  @override
  Future<void> creerTentative(Tentative t) async => tentatives[t.id] = t;

  @override
  Future<void> terminerTentative({
    required String id,
    required DateTime fin,
    required String statut,
    int? score,
    Map<String, dynamic>? resultat,
  }) async =>
      tentatives[id] = tentatives[id]!
          .copyWith(fin: fin, statut: statut, score: score, resultat: resultat);

  @override
  Future<void> ajouterEvenement(EvenementTentative e) async =>
      evenements.add(e);

  @override
  Future<int> prochainRang(String tentativeId) async =>
      evenements.where((e) => e.tentativeId == tentativeId).length + 1;

  @override
  Future<Tentative?> lireTentative(String id) async => tentatives[id];

  @override
  Future<List<Tentative>> historique() async => tentatives.values.toList();

  @override
  Future<List<ElementEnvoi>> enAttente(int limite) async {
    final pretes = tentatives.values
        .where((t) => t.statut != 'en_cours' && !envoyes.contains(t.id))
        .toList()
      ..sort((a, b) => a.debut.compareTo(b.debut));
    final elements = <ElementEnvoi>[
      for (final t in pretes.take(limite)) ElementTentative(t),
    ];
    final reste = limite - elements.length;
    if (reste > 0) {
      final ids = {
        for (final t in tentatives.values)
          if (t.statut != 'en_cours') t.id,
      };
      final evs = evenements
          .where((e) => ids.contains(e.tentativeId) && !envoyes.contains(e.id))
          .toList()
        ..sort((a, b) {
          final c = a.tentativeId.compareTo(b.tentativeId);
          return c != 0 ? c : a.rang.compareTo(b.rang);
        });
      elements.addAll(evs.take(reste).map(ElementEvenement.new));
    }
    return elements;
  }

  @override
  Future<int> appliquer(List<ResultatSync> resultats) async {
    var comptes = 0;
    for (final r in resultats) {
      if (envoyes.add(r.id)) comptes++;
      if (r.statut == 'refuse') refuses[r.id] = r.code ?? 'refuse';
    }
    return comptes;
  }

  @override
  Future<int> nombreEnAttente() async => (await enAttente(1 << 30)).length;

  @override
  Future<void> sauverResumes(List<ExperienceResume> r) async => resumes = r;

  @override
  Future<List<ExperienceResume>> lireResumes() async => resumes;

  @override
  Future<void> sauverPack(ExperiencePack pack) async => packs[pack.id] = pack;

  @override
  Future<ExperiencePack?> lirePack(String id) async => packs[id];

  @override
  Future<void> sauverProfil(Profil p) async => profil = p;

  @override
  Future<Profil?> lireProfil() async => profil;
}

/// Faux serveur : accepte tout par défaut, avec des cas préparables.
class FauxServeur implements ApiEdulab {
  final lots = <SyncLot>[];
  final dejaRecus = <String>{};
  final refuses = <String, String>{};
  bool horsLigne = false;
  int? coupureApresLots;

  Profil? profilCourant;
  List<ExperienceResume> catalogueExperiences = const [];
  List<Tentative> tentativesListe = const [];
  List<RessourceEleve> ressourcesListe = const [];
  List<ExperienceOuverteEleve> ouvertesListe = const [];
  List<EnseignantEleve> enseignantsListe = const [];
  int totalNonLus = 0;
  List<ConversationEleve> conversationsListe = const [];
  final Map<String, FilConversationEleve> filsParId = {};
  final List<String> urlsSigneesDemandees = [];
  final List<(String convId, String contenu)> messagesEnvoyes = [];

  Object? erreurRessources;
  Object? erreurOuvertes;
  Object? erreurNonLus;
  Object? erreurConversations;
  Object? erreurEnvoiMessage;
  UrlSigneeEleve? urlSigneeReponse;

  @override
  Future<String> connecterParIdentifiant(
          String identifiant, String motDePasse) async =>
      'faux-refresh-token';

  @override
  Future<List<ResultatSync>> sync(SyncLot lot) async {
    if (horsLigne ||
        (coupureApresLots != null && lots.length >= coupureApresLots!)) {
      throw const ErreurReseau();
    }
    lots.add(lot);
    final ids = [
      for (final t in lot.tentatives) t.id,
      for (final e in lot.evenements) e.id,
    ];
    return [
      for (final id in ids)
        if (refuses.containsKey(id))
          ResultatSync(id: id, statut: 'refuse', code: refuses[id])
        else if (dejaRecus.contains(id))
          ResultatSync(id: id, statut: 'deja_recu')
        else
          ResultatSync(id: id, statut: 'accepte'),
    ];
  }

  @override
  Future<void> changerMotDePasseInitial(String nouveauMotDePasse) async {}

  @override
  Future<AssistantReponse> assistant(AssistantDemande demande) async =>
      AssistantReponse(
          reponse: 'Ralentis près de l\'équivalence.',
          niveauIndice: demande.niveauIndice,
          source: 'ia');

  @override
  Future<QuizReponse> quiz(QuizDemande demande) async => const QuizReponse(
        questions: [
          QuestionQuiz(
            q: 'Question test ?',
            o: ['A', 'B', 'C'],
            c: 0,
            e: 'Explication test.',
          ),
        ],
      );

  @override
  Future<Profil> moi() async {
    if (profilCourant != null) return profilCourant!;
    throw UnimplementedError();
  }

  @override
  Future<List<ExperienceResume>> experiences(
      {String? matiere, String? niveau}) async {
    return [
      for (final e in catalogueExperiences)
        if ((matiere == null || e.matiere == matiere) &&
            (niveau == null || e.niveau == niveau))
          e,
    ];
  }

  @override
  Future<ExperiencePack> pack(String id) async => throw UnimplementedError();

  @override
  Future<PageListe<Tentative>> tentatives(
          {int page = 1, int taille = 50}) async =>
      PageListe(
        elements: tentativesListe,
        page: page,
        taille: taille,
        total: tentativesListe.length,
      );

  @override
  Future<PageListe<RessourceEleve>> ressourcesEleve({
    String? type,
    String? dossierId,
    int page = 1,
    int taille = 50,
  }) async {
    if (erreurRessources != null) throw erreurRessources!;
    final filtrees = [
      for (final r in ressourcesListe)
        if ((type == null || r.type == type) &&
            (dossierId == null || r.dossierId == dossierId))
          r,
    ];
    final debut = (page - 1) * taille;
    final tranche = filtrees.skip(debut).take(taille).toList();
    return PageListe(
      elements: tranche,
      page: page,
      taille: taille,
      total: filtrees.length,
    );
  }

  @override
  Future<UrlSigneeEleve> urlSigneeFichier(String fichierId) async {
    urlsSigneesDemandees.add(fichierId);
    if (urlSigneeReponse != null) return urlSigneeReponse!;
    return const UrlSigneeEleve(
      url: 'https://storage.example.test/sign/doc.pdf',
      expireDansS: 300,
      nomOriginal: 'doc.pdf',
      typeMime: 'application/pdf',
    );
  }

  @override
  Future<List<ExperienceOuverteEleve>> experiencesOuvertes(
      {String? classeId}) async {
    if (erreurOuvertes != null) throw erreurOuvertes!;
    return [
      for (final o in ouvertesListe)
        if (classeId == null || o.classeId == classeId) o,
    ];
  }

  @override
  Future<List<EnseignantEleve>> enseignantsEleve() async => enseignantsListe;

  @override
  Future<int> nonLusMessages() async {
    if (erreurNonLus != null) throw erreurNonLus!;
    return totalNonLus;
  }

  @override
  Future<PageListe<ConversationEleve>> conversations(
      {int page = 1, int taille = 50}) async {
    if (erreurConversations != null) throw erreurConversations!;
    final debut = (page - 1) * taille;
    final tranche = conversationsListe.skip(debut).take(taille).toList();
    return PageListe(
      elements: tranche,
      page: page,
      taille: taille,
      total: conversationsListe.length,
    );
  }

  @override
  Future<ConversationEleve> creerConversation({
    required String enseignantId,
    String? titre,
    String? messageInitial,
  }) async {
    final ens = enseignantsListe.firstWhere((e) => e.id == enseignantId);
    final conv = ConversationEleve(
      id: 'conv-creee-${conversationsListe.length + 1}',
      etablissementId: 'etab-1',
      enseignantId: enseignantId,
      enseignantNom: ens.nomComplet,
      destinataireType: 'eleve',
      eleveId: 'eleve-1',
      titre: titre,
      dernierMessage: messageInitial,
      dernierMessageLe: DateTime.utc(2026, 12, 4, 12),
      nonLus: 0,
    );
    conversationsListe = [conv, ...conversationsListe];
    filsParId[conv.id] = FilConversationEleve(
      conversation: conv,
      elements: [
        if (messageInitial != null)
          MessageEleve(
            id: 'msg-init',
            conversationId: conv.id,
            auteurId: 'eleve-1',
            auteurNom: 'Moi',
            auteurRole: 'eleve',
            contenu: messageInitial,
            creeLe: DateTime.utc(2026, 12, 4, 12),
          ),
      ],
      page: 1,
      taille: 50,
      total: messageInitial != null ? 1 : 0,
    );
    return conv;
  }

  @override
  Future<FilConversationEleve> lireConversation(
    String conversationId, {
    int page = 1,
    int taille = 50,
  }) async {
    final fil = filsParId[conversationId];
    if (fil == null) {
      throw const ErreurApi(
        code: 'introuvable',
        message: 'Conversation introuvable.',
        statutHttp: 404,
      );
    }
    if (fil.conversation.nonLus > 0 && totalNonLus >= fil.conversation.nonLus) {
      totalNonLus -= fil.conversation.nonLus;
    }
    return fil;
  }

  @override
  Future<MessageEleve> envoyerMessage(
      String conversationId, String contenu) async {
    if (erreurEnvoiMessage != null) throw erreurEnvoiMessage!;
    messagesEnvoyes.add((conversationId, contenu));
    final msg = MessageEleve(
      id: 'msg-${messagesEnvoyes.length}',
      conversationId: conversationId,
      auteurId: 'eleve-1',
      auteurNom: 'Moi',
      auteurRole: 'eleve',
      contenu: contenu,
      creeLe: DateTime.utc(2026, 12, 4, 12, 5),
    );
    final existant = filsParId[conversationId];
    if (existant != null) {
      filsParId[conversationId] = FilConversationEleve(
        conversation: existant.conversation,
        elements: [...existant.elements, msg],
        page: 1,
        taille: 50,
        total: existant.total + 1,
      );
    }
    return msg;
  }
}

Tentative tentativeTerminee(String id, DateTime debut) => Tentative(
      id: id,
      experienceId: 'titrage_acide_base',
      versionExperience: 1,
      debut: debut,
      fin: debut.add(const Duration(minutes: 5)),
      statut: 'terminee',
    );

EvenementTentative evenement(String tentativeId, int rang) =>
    EvenementTentative(
      id: '$tentativeId-ev$rang',
      tentativeId: tentativeId,
      rang: rang,
      horodatage: DateTime.utc(2026, 11, 11, 8, 0, rang),
      action: 'placer_materiel',
      valeurs: const {'materiel_id': 'lunettes'},
    );
