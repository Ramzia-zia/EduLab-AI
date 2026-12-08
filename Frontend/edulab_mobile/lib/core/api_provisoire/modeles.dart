// COUCHE PROVISOIRE : écart assumé avec la règle « jamais de modèle écrit à la main ».
// Ces classes recopient CONTRAT.md v0.1 (chapitre 3, « Modèles ») faute d'openapi.json.
// À SUPPRIMER dès que le client Dart généré (edulab_api) est disponible :
// seul ce dossier change, les écrans n'en dépendent qu'à travers api.dart.

DateTime _date(Object? v) => DateTime.parse(v as String).toUtc();
String _iso(DateTime d) => d.toUtc().toIso8601String();

class Profil {
  const Profil({
    required this.id,
    required this.nom,
    required this.role,
    this.etablissementId,
    this.identifiant,
    this.etablissementNom,
    this.doitChangerMotDePasse = false,
  });

  final String id;
  final String nom;
  final String role;
  final String? etablissementId;
  final String? identifiant;
  final String? etablissementNom;
  final bool doitChangerMotDePasse;

  factory Profil.fromJson(Map<String, dynamic> j) => Profil(
        id: j['id'] as String,
        nom: j['nom'] as String,
        role: j['role'] as String,
        etablissementId: j['etablissement_id'] as String?,
        identifiant: j['identifiant'] as String?,
        etablissementNom: j['etablissement_nom'] as String?,
        doitChangerMotDePasse: j['doit_changer_mot_de_passe'] == true,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'nom': nom,
        'role': role,
        'etablissement_id': etablissementId,
        if (identifiant != null) 'identifiant': identifiant,
        if (etablissementNom != null) 'etablissement_nom': etablissementNom,
        'doit_changer_mot_de_passe': doitChangerMotDePasse,
      };
}

class ExperienceResume {
  const ExperienceResume({
    required this.id,
    required this.matiere,
    required this.niveau,
    required this.titre,
    required this.dureeMin,
    required this.difficulte,
    required this.version,
    required this.etat,
  });

  final String id;
  final String matiere;
  final String niveau;
  final String titre;
  final int? dureeMin;
  final String? difficulte;
  final int version;
  final String etat; // a_commencer | en_cours | termine

  factory ExperienceResume.fromJson(Map<String, dynamic> j) => ExperienceResume(
        id: j['id'] as String,
        matiere: j['matiere'] as String,
        niveau: j['niveau'] as String? ?? '',
        titre: j['titre'] as String,
        dureeMin: j['duree_min'] as int?,
        difficulte: j['difficulte'] as String?,
        version: j['version'] as int? ?? 1,
        etat: j['etat'] as String? ?? 'a_commencer',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'matiere': matiere,
        'niveau': niveau,
        'titre': titre,
        'duree_min': dureeMin,
        'difficulte': difficulte,
        'version': version,
        'etat': etat,
      };
}

class ExperiencePack {
  const ExperiencePack({
    required this.id,
    required this.version,
    required this.definition,
  });

  final String id;
  final int version;
  final Map<String, dynamic> definition;

  factory ExperiencePack.fromJson(Map<String, dynamic> j) => ExperiencePack(
        id: j['id'] as String,
        version: j['version'] as int? ?? 1,
        definition: ((j['definition'] ?? j['parametres']) as Map)
            .cast<String, dynamic>(),
      );

  Map<String, dynamic> toJson() =>
      {'id': id, 'version': version, 'definition': definition};
}

class Tentative {
  const Tentative({
    required this.id,
    required this.experienceId,
    required this.versionExperience,
    required this.debut,
    this.fin,
    required this.statut,
    this.score,
    this.resultat,
  });

  final String id;
  final String experienceId;
  final int versionExperience;
  final DateTime debut;
  final DateTime? fin;
  final String statut; // en_cours | terminee | abandonnee
  final int? score;
  final Map<String, dynamic>? resultat;

  Tentative copyWith({
    DateTime? fin,
    String? statut,
    int? score,
    Map<String, dynamic>? resultat,
  }) =>
      Tentative(
        id: id,
        experienceId: experienceId,
        versionExperience: versionExperience,
        debut: debut,
        fin: fin ?? this.fin,
        statut: statut ?? this.statut,
        score: score ?? this.score,
        resultat: resultat ?? this.resultat,
      );

  factory Tentative.fromJson(Map<String, dynamic> j) {
    final fin = j['fin'] ?? j['fin_le'];
    return Tentative(
      id: j['id'] as String,
      experienceId: j['experience_id'] as String,
      versionExperience: j['version_experience'] as int? ?? 1,
      debut: _date(j['debut'] ?? j['debut_le']),
      fin: fin == null ? null : _date(fin),
      statut: j['statut'] as String? ?? (fin == null ? 'en_cours' : 'terminee'),
      score: (j['score'] as num?)?.round(),
      resultat: (j['resultat'] as Map?)?.cast<String, dynamic>(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'experience_id': experienceId,
        'version_experience': versionExperience,
        'debut': _iso(debut),
        'fin': fin == null ? null : _iso(fin!),
        'statut': statut,
        'score': score,
        'resultat': resultat,
      };
}

class EvenementTentative {
  const EvenementTentative({
    required this.id,
    required this.tentativeId,
    required this.rang,
    required this.horodatage,
    required this.action,
    required this.valeurs,
  });

  final String id;
  final String tentativeId;
  final int rang;
  final DateTime horodatage;
  final String action;
  final Map<String, dynamic> valeurs;

  factory EvenementTentative.fromJson(Map<String, dynamic> j) =>
      EvenementTentative(
        id: j['id'] as String,
        tentativeId: j['tentative_id'] as String,
        rang: j['rang'] as int,
        horodatage: _date(j['horodatage']),
        action: j['action'] as String,
        valeurs: (j['valeurs'] as Map).cast<String, dynamic>(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'tentative_id': tentativeId,
        'rang': rang,
        'horodatage': _iso(horodatage),
        'action': action,
        'valeurs': valeurs,
      };
}

class SyncLot {
  const SyncLot({required this.tentatives, required this.evenements});

  final List<Tentative> tentatives;
  final List<EvenementTentative> evenements;

  Map<String, dynamic> toJson() => {
        'tentatives': [for (final t in tentatives) t.toJson()],
        'evenements': [for (final e in evenements) e.toJson()],
      };
}

class ResultatSync {
  const ResultatSync({required this.id, required this.statut, this.code});

  final String id;
  final String statut; // accepte | refuse | deja_recu
  final String? code;

  factory ResultatSync.fromJson(Map<String, dynamic> j) => ResultatSync(
        id: j['id'] as String,
        statut: j['statut'] as String,
        code: j['code'] as String?,
      );
}

class MessageAssistant {
  const MessageAssistant({required this.role, required this.contenu});

  final String role;
  final String contenu;

  Map<String, dynamic> toJson() => {'role': role, 'contenu': contenu};
}

class AssistantDemande {
  const AssistantDemande({
    required this.experienceId,
    required this.tentativeId,
    required this.niveauIndice,
    required this.message,
    required this.historique,
    required this.etatExperience,
    this.derniereErreur,
  });

  final String experienceId;
  final String tentativeId;
  final int niveauIndice;
  final String message; // 1000 caractères au plus
  final List<MessageAssistant> historique; // 6 messages au plus
  final Map<String, dynamic> etatExperience;
  final String? derniereErreur;

  Map<String, dynamic> toJson() => {
        'experience_id': experienceId,
        'tentative_id': tentativeId,
        'niveau_indice': niveauIndice,
        'message': message,
        'historique': [for (final m in historique) m.toJson()],
        'etat_experience': etatExperience,
        'derniere_erreur': derniereErreur,
      };
}

class AssistantReponse {
  const AssistantReponse({
    required this.reponse,
    required this.niveauIndice,
    required this.source,
  });

  final String reponse; // 120 mots au plus
  final int niveauIndice;
  final String source; // ia | regles

  factory AssistantReponse.fromJson(Map<String, dynamic> j) => AssistantReponse(
        reponse: j['reponse'] as String,
        niveauIndice: j['niveau_indice'] as int,
        source: (j['source'] as String?) ?? 'ia',
      );
}

class QuizDemande {
  const QuizDemande({
    required this.experienceId,
    required this.nombre,
    required this.progression,
  });

  final String experienceId;
  final int nombre; // 3 à 5
  final Map<String, dynamic> progression; // 2000 caractères au plus

  Map<String, dynamic> toJson() => {
        'experience_id': experienceId,
        'nombre': nombre,
        'progression': progression,
      };
}

class QuestionQuiz {
  const QuestionQuiz({
    required this.q,
    required this.o,
    required this.c,
    required this.e,
  });

  final String q;
  final List<String> o;
  final int c;
  final String e;

  factory QuestionQuiz.fromJson(Map<String, dynamic> j) => QuestionQuiz(
        q: j['q'] as String,
        o: (j['o'] as List<dynamic>).cast<String>(),
        c: j['c'] as int,
        e: j['e'] as String,
      );
}

class QuizReponse {
  const QuizReponse({required this.questions});

  final List<QuestionQuiz> questions;

  factory QuizReponse.fromJson(Map<String, dynamic> j) => QuizReponse(
        questions: (j['questions'] as List<dynamic>)
            .map((q) => QuestionQuiz.fromJson(q as Map<String, dynamic>))
            .toList(),
      );
}

class PageListe<T> {
  const PageListe({
    required this.elements,
    required this.page,
    required this.taille,
    required this.total,
  });

  final List<T> elements;
  final int page;
  final int taille;
  final int total;
}

/// Format d'erreur unique du contrat : {code, message, details}.
class ErreurApi implements Exception {
  const ErreurApi({
    required this.code,
    required this.message,
    this.details = const {},
    this.statutHttp,
  });

  final String code;
  final String message;
  final Map<String, dynamic> details;
  final int? statutHttp;

  factory ErreurApi.depuisJson(Map<String, dynamic> j, int statutHttp) =>
      ErreurApi(
        code: j['code'] as String? ?? 'erreur_serveur',
        message: j['message'] as String? ?? 'Une erreur est survenue.',
        details: (j['details'] as Map?)?.cast<String, dynamic>() ?? const {},
        statutHttp: statutHttp,
      );

  @override
  String toString() => 'ErreurApi($code: $message)';
}

/// Pas de réseau (ou serveur injoignable) : on bascule en mode hors-ligne.
class ErreurReseau implements Exception {
  const ErreurReseau({this.message});

  final String? message;

  @override
  String toString() => message ?? 'ErreurReseau';
}


DateTime? _dateOuNull(Object? v) =>
    v is String && v.isNotEmpty ? DateTime.parse(v).toUtc() : null;

class ClasseRessourceEleve {
  const ClasseRessourceEleve({
    required this.id,
    required this.nom,
    required this.niveau,
  });

  final String id;
  final String nom;
  final String niveau;

  factory ClasseRessourceEleve.fromJson(Map<String, dynamic> j) =>
      ClasseRessourceEleve(
        id: j['id'] as String,
        nom: j['nom'] as String,
        niveau: j['niveau'] as String? ?? '',
      );
}

class FichierRessourceEleve {
  const FichierRessourceEleve({
    required this.id,
    required this.ressourceId,
    required this.nomOriginal,
    required this.typeMime,
    required this.tailleOctets,
    this.creeLe,
  });

  final String id;
  final String ressourceId;
  final String nomOriginal;
  final String typeMime;
  final int tailleOctets;
  final DateTime? creeLe;

  factory FichierRessourceEleve.fromJson(Map<String, dynamic> j) =>
      FichierRessourceEleve(
        id: j['id'] as String,
        ressourceId: j['ressource_id'] as String,
        nomOriginal: j['nom_original'] as String,
        typeMime: j['type_mime'] as String? ?? 'application/octet-stream',
        tailleOctets: (j['taille_octets'] as num?)?.toInt() ?? 0,
        creeLe: _dateOuNull(j['cree_le']),
      );
}

class RessourceEleve {
  const RessourceEleve({
    required this.id,
    required this.etablissementId,
    required this.enseignantId,
    this.dossierId,
    this.dossierNom,
    this.enseignantNom,
    required this.type,
    required this.titre,
    this.consigne,
    this.dateLimite,
    this.experienceId,
    this.classes = const [],
    this.fichiers = const [],
    this.creeLe,
    this.modifieLe,
  });

  final String id;
  final String etablissementId;
  final String enseignantId;
  final String? dossierId;
  final String? dossierNom;
  final String? enseignantNom;
  final String type; // cours | exercice
  final String titre;
  final String? consigne;
  final DateTime? dateLimite;
  final String? experienceId;
  final List<ClasseRessourceEleve> classes;
  final List<FichierRessourceEleve> fichiers;
  final DateTime? creeLe;
  final DateTime? modifieLe;

  factory RessourceEleve.fromJson(Map<String, dynamic> j) => RessourceEleve(
        id: j['id'] as String,
        etablissementId: j['etablissement_id'] as String,
        enseignantId: j['enseignant_id'] as String,
        dossierId: j['dossier_id'] as String?,
        dossierNom: j['dossier_nom'] as String?,
        enseignantNom: j['enseignant_nom'] as String?,
        type: j['type'] as String,
        titre: j['titre'] as String,
        consigne: j['consigne'] as String?,
        dateLimite: _dateOuNull(j['date_limite']),
        experienceId: j['experience_id'] as String?,
        classes: [
          for (final c in (j['classes'] as List? ?? const []))
            ClasseRessourceEleve.fromJson(c as Map<String, dynamic>),
        ],
        fichiers: [
          for (final f in (j['fichiers'] as List? ?? const []))
            FichierRessourceEleve.fromJson(f as Map<String, dynamic>),
        ],
        creeLe: _dateOuNull(j['cree_le']),
        modifieLe: _dateOuNull(j['modifie_le']),
      );
}

class UrlSigneeEleve {
  const UrlSigneeEleve({
    required this.url,
    required this.expireDansS,
    required this.nomOriginal,
    required this.typeMime,
  });

  final String url;
  final int expireDansS;
  final String nomOriginal;
  final String typeMime;

  factory UrlSigneeEleve.fromJson(Map<String, dynamic> j) => UrlSigneeEleve(
        url: j['url'] as String,
        expireDansS: (j['expire_dans_s'] as num?)?.toInt() ?? 300,
        nomOriginal: j['nom_original'] as String? ?? 'document',
        typeMime: j['type_mime'] as String? ?? 'application/octet-stream',
      );
}

class ExperienceOuverteEleve {
  const ExperienceOuverteEleve({
    required this.id,
    required this.experienceId,
    required this.classeId,
    this.classeNom,
    required this.enseignantId,
    this.titre,
    this.matiere,
    this.niveau,
    this.version,
    this.ouvertLe,
  });

  final String id;
  final String experienceId;
  final String classeId;
  final String? classeNom;
  final String enseignantId;
  final String? titre;
  final String? matiere;
  final String? niveau;
  final int? version;
  final DateTime? ouvertLe;

  factory ExperienceOuverteEleve.fromJson(Map<String, dynamic> j) =>
      ExperienceOuverteEleve(
        id: j['id'] as String,
        experienceId: j['experience_id'] as String,
        classeId: j['classe_id'] as String,
        classeNom: j['classe_nom'] as String?,
        enseignantId: j['enseignant_id'] as String,
        titre: j['titre'] as String?,
        matiere: j['matiere'] as String?,
        niveau: j['niveau'] as String?,
        version: (j['version'] as num?)?.toInt(),
        ouvertLe: _dateOuNull(j['ouvert_le']),
      );
}

class EnseignantEleve {
  const EnseignantEleve({
    required this.id,
    required this.nomComplet,
    required this.classeId,
    required this.classeNom,
  });

  final String id;
  final String nomComplet;
  final String classeId;
  final String classeNom;

  factory EnseignantEleve.fromJson(Map<String, dynamic> j) => EnseignantEleve(
        id: j['id'] as String,
        nomComplet: j['nom_complet'] as String,
        classeId: j['classe_id'] as String,
        classeNom: j['classe_nom'] as String,
      );
}

class ConversationEleve {
  const ConversationEleve({
    required this.id,
    required this.etablissementId,
    required this.enseignantId,
    this.enseignantNom,
    required this.destinataireType,
    this.classeId,
    this.classeNom,
    this.eleveId,
    this.eleveNom,
    this.titre,
    this.dernierMessage,
    this.dernierMessageLe,
    this.nonLus = 0,
    this.creeLe,
    this.modifieLe,
  });

  final String id;
  final String etablissementId;
  final String enseignantId;
  final String? enseignantNom;
  final String destinataireType; // classe | eleve
  final String? classeId;
  final String? classeNom;
  final String? eleveId;
  final String? eleveNom;
  final String? titre;
  final String? dernierMessage;
  final DateTime? dernierMessageLe;
  final int nonLus;
  final DateTime? creeLe;
  final DateTime? modifieLe;

  bool get estAnnonceClasse => destinataireType == 'classe';

  factory ConversationEleve.fromJson(Map<String, dynamic> j) =>
      ConversationEleve(
        id: j['id'] as String,
        etablissementId: j['etablissement_id'] as String,
        enseignantId: j['enseignant_id'] as String,
        enseignantNom: j['enseignant_nom'] as String?,
        destinataireType: j['destinataire_type'] as String,
        classeId: j['classe_id'] as String?,
        classeNom: j['classe_nom'] as String?,
        eleveId: j['eleve_id'] as String?,
        eleveNom: j['eleve_nom'] as String?,
        titre: j['titre'] as String?,
        dernierMessage: j['dernier_message'] as String?,
        dernierMessageLe: _dateOuNull(j['dernier_message_le']),
        nonLus: (j['non_lus'] as num?)?.toInt() ?? 0,
        creeLe: _dateOuNull(j['cree_le']),
        modifieLe: _dateOuNull(j['modifie_le']),
      );
}

class MessageEleve {
  const MessageEleve({
    required this.id,
    required this.conversationId,
    required this.auteurId,
    this.auteurNom,
    required this.auteurRole,
    required this.contenu,
    this.creeLe,
  });

  final String id;
  final String conversationId;
  final String auteurId;
  final String? auteurNom;
  final String auteurRole; // enseignant | eleve
  final String contenu;
  final DateTime? creeLe;

  factory MessageEleve.fromJson(Map<String, dynamic> j) => MessageEleve(
        id: j['id'] as String,
        conversationId: j['conversation_id'] as String,
        auteurId: j['auteur_id'] as String,
        auteurNom: j['auteur_nom'] as String?,
        auteurRole: j['auteur_role'] as String,
        contenu: j['contenu'] as String,
        creeLe: _dateOuNull(j['cree_le']),
      );
}

class FilConversationEleve {
  const FilConversationEleve({
    required this.conversation,
    required this.elements,
    required this.page,
    required this.taille,
    required this.total,
  });

  final ConversationEleve conversation;
  final List<MessageEleve> elements;
  final int page;
  final int taille;
  final int total;

  factory FilConversationEleve.fromJson(Map<String, dynamic> j) =>
      FilConversationEleve(
        conversation: ConversationEleve.fromJson(
          j['conversation'] as Map<String, dynamic>,
        ),
        elements: [
          for (final m in (j['elements'] as List? ?? const []))
            MessageEleve.fromJson(m as Map<String, dynamic>),
        ],
        page: (j['page'] as num?)?.toInt() ?? 1,
        taille: (j['taille'] as num?)?.toInt() ?? 50,
        total: (j['total'] as num?)?.toInt() ?? 0,
      );
}
