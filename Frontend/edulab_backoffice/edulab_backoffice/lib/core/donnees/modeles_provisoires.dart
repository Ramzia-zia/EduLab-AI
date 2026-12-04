// PROVISOIRE. Ces classes seront remplacees par le client Dart genere depuis
// openapi.json des que la route correspondante existe dans le serveur.
// Les noms suivent docs/CONTRAT.md v0.1. Ce qui est marque [AJOUT] n'existe
// pas dans le contrat : voir le document Word des ajouts.
import 'package:flutter/material.dart';

class Activite {
  const Activite(
      {required this.texte, required this.il_y_a, required this.icone});
  final String texte;
  final String il_y_a;
  final IconData icone;
}

/// Tableau historique non raccordé à une route active.
class TableauMinistereHistorique {
  const TableauMinistereHistorique({
    required this.nb_etablissements,
    required this.nb_enseignants,
    required this.nb_eleves,
    required this.taux_utilisation,
    required this.evolution_libelles,
    required this.evolution_valeurs,
    required this.repartition_regions,
    required this.activites,
  });
  final int nb_etablissements;
  final int nb_enseignants;
  final int nb_eleves;
  final double taux_utilisation;
  final List<String> evolution_libelles;
  final List<double> evolution_valeurs;
  final List<PartRegion> repartition_regions;
  final List<Activite> activites;
}

class PartRegion {
  const PartRegion({required this.nom, required this.pourcentage});
  final String nom;
  final double pourcentage;
}

/// [AJOUT] GET /enseignant/tableau_de_bord
class TableauEnseignant {
  const TableauEnseignant({
    required this.nb_classes,
    required this.nb_cours,
    required this.nb_eleves,
    this.taux_reussite,
    required this.classes,
    required this.activites,
  });
  final int nb_classes;
  final int? nb_cours;
  final int nb_eleves;
  final double? taux_reussite;
  final List<ClasseResume> classes;
  final List<Activite> activites;
}

/// Contrat : GET /classes (champs Classe). nb_eleves est un [AJOUT].
class ClasseResume {
  const ClasseResume(
      {required this.id,
      required this.nom,
      required this.abreviation,
      this.nb_eleves,
      this.niveau = ''});
  final String id;
  final String nom;
  final String abreviation;
  final int? nb_eleves;
  final String niveau;
}

/// [AJOUT] GET /ministere/tableau_de_bord
class TableauMinistere {
  const TableauMinistere({
    required this.nb_etablissements,
    required this.nb_enseignants,
    required this.nb_eleves,
    required this.taux_utilisation,
    required this.performance_regions,
    this.etablissements_actifs,
    this.etablissements_desactives,
    this.simulations_realisees,
    this.score_moyen_national,
    this.eleves_actifs_30_jours,
    this.activite = const [],
    this.par_matiere = const [],
    this.classement_etablissements = const [],
    this.etablissements_sans_activite = const [],
    this.simulations_populaires = const [],
  });
  final int nb_etablissements;
  final int? nb_enseignants;
  final int? nb_eleves;
  final double? taux_utilisation;
  final List<PartRegion> performance_regions;
  final int? etablissements_actifs;
  final int? etablissements_desactives;
  final int? simulations_realisees;
  final double? score_moyen_national;
  final int? eleves_actifs_30_jours;
  final List<ActivitePeriode> activite;
  final List<StatMatiere> par_matiere;
  final List<ClassementEtablissement> classement_etablissements;
  final List<ClassementEtablissement> etablissements_sans_activite;
  final List<SimulationPopulaire> simulations_populaires;
}

class ActivitePeriode {
  const ActivitePeriode({required this.periode, required this.nombre});
  final String periode;
  final int nombre;
}

class StatMatiere {
  const StatMatiere({
    required this.matiere,
    required this.nombre_tentatives,
    this.score_moyen,
  });
  final String matiere;
  final int nombre_tentatives;
  final double? score_moyen;
}

class ClassementEtablissement {
  const ClassementEtablissement({
    required this.id,
    required this.nom,
    required this.nombre_tentatives,
  });
  final String id;
  final String nom;
  final int nombre_tentatives;
}

class SimulationPopulaire {
  const SimulationPopulaire({
    required this.id,
    required this.titre,
    required this.nombre_tentatives,
    this.score_moyen,
  });
  final String id;
  final String titre;
  final int nombre_tentatives;
  final double? score_moyen;
}

/// [AJOUT] GET /etablissements/{id}
class TableauEtablissement {
  const TableauEtablissement({
    required this.nom,
    required this.actif,
    required this.nb_enseignants,
    required this.nb_eleves,
    required this.activites,
    this.nombre_classes,
    this.simulations_realisees,
    this.score_moyen,
    this.activite_par_classe = const [],
    this.eleves_actifs = const [],
    this.eleves_moins_actifs = const [],
  });
  final String nom;
  final bool actif;
  final int? nb_enseignants;
  final int? nb_eleves;
  final List<Activite> activites;
  final int? nombre_classes;
  final int? simulations_realisees;
  final double? score_moyen;
  final List<ActiviteClasse> activite_par_classe;
  final List<EleveActivite> eleves_actifs;
  final List<EleveActivite> eleves_moins_actifs;
}

class ActiviteClasse {
  const ActiviteClasse({
    required this.id,
    required this.nom,
    required this.nombre_tentatives,
  });
  final String id;
  final String nom;
  final int nombre_tentatives;
}

class EleveActivite {
  const EleveActivite({
    required this.id,
    required this.nom,
    required this.identifiant,
    required this.nombre_tentatives,
  });
  final String id;
  final String nom;
  final String identifiant;
  final int nombre_tentatives;
}

class EleveRechercheMinistere {
  const EleveRechercheMinistere({
    required this.id,
    required this.nom,
    required this.identifiant,
    required this.actif,
    required this.etablissementId,
    required this.etablissementNom,
  });
  final String id;
  final String nom;
  final String identifiant;
  final bool actif;
  final String etablissementId;
  final String etablissementNom;
}

class LigneJournalAcces {
  const LigneJournalAcces({
    required this.id,
    required this.nomMinistere,
    required this.nomEleve,
    required this.consulteLe,
  });
  final int id;
  final String nomMinistere;
  final String nomEleve;
  final String consulteLe;
}

/// [AJOUT] GET /etablissements (liste). region n'existe pas dans le contrat.
class EtablissementLigne {
  const EtablissementLigne({
    required this.id,
    required this.nom,
    required this.commune,
    required this.region,
    this.nb_eleves,
    required this.actif,
  });
  final String id;
  final String nom;
  final String commune;
  final String region;
  final int? nb_eleves;
  final bool actif;
}

class EtablissementCreation {
  const EtablissementCreation({
    required this.nom,
    required this.commune,
    required this.region,
    required this.nom_complet,
    required this.email,
    this.telephone,
  });
  final String nom;
  final String? commune;
  final String? region;
  final String nom_complet;
  final String email;
  final String? telephone;
}

class EtablissementCree {
  const EtablissementCree({
    required this.etablissement,
    required this.identifiants,
  });
  final EtablissementLigne etablissement;
  final IdentifiantsCompte identifiants;
}

class IdentifiantsCompte {
  const IdentifiantsCompte({
    required this.nom,
    required this.email,
    required this.identifiant,
    this.telephone,
    required this.mot_de_passe_provisoire,
  });
  final String nom;
  final String email;
  final String identifiant;
  final String? telephone;
  final String mot_de_passe_provisoire;
}

class CompteCree {
  const CompteCree({required this.compte, required this.identifiants});
  final Compte compte;
  final IdentifiantsCompte identifiants;
}

/// [AJOUT] Compte enseignant ou eleve cree par l'etablissement.
/// role : 'eleve' ou 'enseignant' (valeurs du contrat).
class Compte {
  const Compte({
    required this.id,
    required this.nom,
    required this.email,
    this.identifiant = '',
    required this.role,
    this.classe,
    this.telephone,
    this.actif = true,
  });
  final String id;
  final String nom;
  final String email;
  final String identifiant;
  final String role;
  final String? classe;
  final String? telephone;
  final bool actif;

  Compte copie({
    String? nom,
    String? email,
    String? identifiant,
    String? role,
    String? classe,
    String? telephone,
    bool? actif,
  }) =>
      Compte(
        id: id,
        nom: nom ?? this.nom,
        email: email ?? this.email,
        identifiant: identifiant ?? this.identifiant,
        role: role ?? this.role,
        classe: classe ?? this.classe,
        telephone: telephone ?? this.telephone,
        actif: actif ?? this.actif,
      );
}

/// Contrat : modele ResultatsClasse.
class ResultatsClasse {
  const ResultatsClasse(
      {required this.classe_nom,
      required this.eleves,
      required this.erreurs_frequentes,
      this.synthese = false,
      this.nb_eleves = 0,
      this.nb_tentatives = 0,
      this.nb_tentatives_terminees = 0,
      this.score_moyen,
      this.par_experience = const []});
  final String classe_nom;
  final List<ResultatEleve> eleves;
  final List<ErreurFrequente> erreurs_frequentes;
  final bool synthese;
  final int nb_eleves;
  final int nb_tentatives;
  final int nb_tentatives_terminees;
  final double? score_moyen;
  final List<BilanExperience> par_experience;
}

class BilanExperience {
  const BilanExperience({
    required this.experience_id,
    required this.nombre_tentatives,
    this.score_moyen,
    this.titre,
    this.matiere,
  });
  final String experience_id;
  final int nombre_tentatives;
  final double? score_moyen;
  final String? titre;
  final String? matiere;
}

class ResultatEleve {
  const ResultatEleve({
    this.profil_id = '',
    required this.nom,
    required this.experiences_faites,
    required this.score_moyen,
    required this.derniere_activite,
  });
  final String profil_id;
  final String nom;
  final int experiences_faites;
  final double? score_moyen;
  final DateTime? derniere_activite;
}

class ErreurFrequente {
  const ErreurFrequente({required this.code, required this.nb});
  final String code;
  final int nb;
}

class ProfilDetail {
  const ProfilDetail({
    required this.id,
    required this.nom,
    required this.role,
    required this.identifiant,
    this.etablissementId,
    this.etablissementNom,
    this.etablissementActif,
  });
  final String id;
  final String nom;
  final String role;
  final String identifiant;
  final String? etablissementId;
  final String? etablissementNom;
  final bool? etablissementActif;
}

class EleveClasse {
  const EleveClasse({
    required this.id,
    required this.nomComplet,
    required this.identifiant,
  });
  final String id;
  final String nomComplet;
  final String identifiant;
}

class DossierPedagogique {
  const DossierPedagogique({
    required this.id,
    required this.nom,
    this.parentId,
    this.ordre = 0,
    this.creeLe,
  });
  final String id;
  final String nom;
  final String? parentId;
  final int ordre;
  final DateTime? creeLe;
}

class FichierRessource {
  const FichierRessource({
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
}

class RessourcePedagogique {
  const RessourcePedagogique({
    required this.id,
    required this.type,
    required this.titre,
    this.consigne,
    this.dateLimite,
    this.dossierId,
    this.dossierNom,
    this.experienceId,
    this.classes = const [],
    this.fichiers = const [],
    this.creeLe,
    this.modifieLe,
  });
  final String id;
  final String type;
  final String titre;
  final String? consigne;
  final DateTime? dateLimite;
  final String? dossierId;
  final String? dossierNom;
  final String? experienceId;
  final List<ClasseResume> classes;
  final List<FichierRessource> fichiers;
  final DateTime? creeLe;
  final DateTime? modifieLe;
}

class PageRessourcesResultat {
  const PageRessourcesResultat({
    required this.elements,
    required this.total,
  });
  final List<RessourcePedagogique> elements;
  final int total;
}

class QuotaStockage {
  const QuotaStockage({
    required this.utiliseEnseignantOctets,
    required this.quotaEnseignantOctets,
    required this.utiliseEtablissementOctets,
    required this.quotaEtablissementOctets,
    required this.tailleMaxFichierOctets,
  });
  final int utiliseEnseignantOctets;
  final int quotaEnseignantOctets;
  final int utiliseEtablissementOctets;
  final int quotaEtablissementOctets;
  final int tailleMaxFichierOctets;
}

class UrlSignee {
  const UrlSignee({
    required this.url,
    required this.expireDansS,
    required this.nomOriginal,
    required this.typeMime,
  });
  final String url;
  final int expireDansS;
  final String nomOriginal;
  final String typeMime;
}

class ExperienceCatalogue {
  const ExperienceCatalogue({
    required this.id,
    required this.matiere,
    required this.titre,
    required this.niveau,
    required this.version,
  });
  final String id;
  final String matiere;
  final String titre;
  final String niveau;
  final int version;
}

class ExperienceOuverte {
  const ExperienceOuverte({
    required this.id,
    required this.experienceId,
    required this.classeId,
    this.classeNom,
    this.titre,
    this.matiere,
    this.ouvertLe,
  });
  final String id;
  final String experienceId;
  final String classeId;
  final String? classeNom;
  final String? titre;
  final String? matiere;
  final DateTime? ouvertLe;
}

class Conversation {
  const Conversation({
    required this.id,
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
  final String enseignantId;
  final String? enseignantNom;
  final String destinataireType;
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
}

class MessageItem {
  const MessageItem({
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
  final String auteurRole;
  final String contenu;
  final DateTime? creeLe;
}

class FilConversation {
  const FilConversation({
    required this.conversation,
    required this.messages,
    required this.total,
  });
  final Conversation conversation;
  final List<MessageItem> messages;
  final int total;
}

class JournalConsultationMessage {
  const JournalConsultationMessage({
    required this.id,
    required this.conversationId,
    this.conversationTitre,
    required this.consultePar,
    this.consulteParNom,
    required this.consulteLe,
  });
  final int id;
  final String conversationId;
  final String? conversationTitre;
  final String consultePar;
  final String? consulteParNom;
  final DateTime consulteLe;
}

/// Contrat : modele StatEtablissement (GET /stats/etablissements).
class StatEtablissement {
  const StatEtablissement({
    required this.nom,
    required this.commune,
    required this.nb_eleves_actifs,
    required this.taux_reussite,
    required this.progression_moyenne,
    this.etablissement_id,
    this.matiere,
    this.nombre_tentatives,
    this.score_moyen,
  });
  final String nom;
  final String commune;
  final int? nb_eleves_actifs;
  final double taux_reussite;
  final double progression_moyenne;
  final String? etablissement_id;
  final String? matiere;
  final int? nombre_tentatives;
  final double? score_moyen;
}
