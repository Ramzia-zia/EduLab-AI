from datetime import date, datetime
from typing import Annotated, Any, Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, StringConstraints

from app.schemas.comptes import EmailSaisi, TelephoneSaisi, TexteNom, TexteOptionnel


class ModificationEtablissement(BaseModel):
    model_config = ConfigDict(extra="forbid")

    nom: TexteNom | None = None
    commune: TexteOptionnel = None
    region: TexteOptionnel = None
    nom_complet: TexteNom | None = None
    email: EmailSaisi | None = None
    telephone: TelephoneSaisi | None = None


class EtatEtablissement(BaseModel):
    model_config = ConfigDict(extra="forbid")

    actif: bool
    motif: Annotated[
        str, StringConstraints(strip_whitespace=True, min_length=1, max_length=500)
    ] | None = None


class ModificationUtilisateur(BaseModel):
    model_config = ConfigDict(extra="forbid")

    nom_complet: TexteNom | None = None
    email: EmailSaisi | None = None
    telephone: TelephoneSaisi | None = None


class EtatUtilisateur(BaseModel):
    model_config = ConfigDict(extra="forbid")

    actif: bool


class EleveEtablissement(BaseModel):
    id: UUID
    nom_complet: str
    identifiant: str
    actif: bool
    classes: list[str]
    classe_ids: list[UUID] = []
    simulations_realisees: int
    jours_activite: int
    derniere_activite: datetime | None = None


class PageElevesEtablissement(BaseModel):
    elements: list[EleveEtablissement]
    page: int
    taille: int
    total: int


class EnseignantEtablissement(BaseModel):
    id: UUID
    nom_complet: str
    identifiant: str
    actif: bool
    classes: list[str]
    activite: str | None = None


class PageEnseignantsEtablissement(BaseModel):
    elements: list[EnseignantEtablissement]
    page: int
    taille: int
    total: int


class ActiviteJourSemaine(BaseModel):
    jour: Literal["lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi", "dimanche"]
    nombre_tentatives: int


class ActiviteDansTemps(BaseModel):
    periode: str
    nombre_tentatives: int


class ActiviteMatiere(BaseModel):
    matiere: str
    nombre_tentatives: int
    simulations_realisees: int


class ActiviteClasseUsage(BaseModel):
    classe_id: UUID
    nom: str
    nombre_tentatives: int
    simulations_realisees: int


class ClasseCreation(BaseModel):
    model_config = ConfigDict(extra="forbid")

    nom: TexteNom
    niveau: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=40)]
    enseignant_id: UUID


class ClasseModification(BaseModel):
    model_config = ConfigDict(extra="forbid")

    nom: TexteNom | None = None
    niveau: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=40)] | None = None
    enseignant_id: UUID | None = None


class AffectationEleves(BaseModel):
    model_config = ConfigDict(extra="forbid")

    eleve_ids: list[UUID]


class EleveRecherche(BaseModel):
    id: UUID
    nom_complet: str
    identifiant: str
    actif: bool
    etablissement_id: UUID
    nom_etablissement: str
    classe: str | None = None


class PageElevesRecherche(BaseModel):
    elements: list[EleveRecherche]
    page: int
    taille: int
    total: int


class TentativeEleve(BaseModel):
    id: UUID
    experience_id: str
    titre_experience: str | None = None
    matiere: str | None = None
    debut_le: datetime
    fin_le: datetime | None = None
    score: float | None = None
    duree_s: float | None = None


class RapportTentative(TentativeEleve):
    eleve_id: UUID
    nom_eleve: str
    classe_id: UUID | None = None
    nom_classe: str | None = None


class FicheResultatsEleve(BaseModel):
    eleve: EleveRecherche
    tentatives: list[TentativeEleve]
    page: int
    taille: int
    total: int


class LigneJournalAcces(BaseModel):
    id: int
    ministere_id: UUID
    nom_ministere: str
    eleve_id: UUID
    nom_eleve: str
    consulte_le: datetime


class PageJournalAcces(BaseModel):
    elements: list[LigneJournalAcces]
    page: int
    taille: int
    total: int


class StatMatiere(BaseModel):
    matiere: str
    nombre_tentatives: int
    score_moyen: float | None = None


class ActivitePeriode(BaseModel):
    periode: date
    nombre_tentatives: int


class ClassementEtablissement(BaseModel):
    etablissement_id: UUID
    nom: str
    nombre_tentatives: int
    derniere_activite: datetime | None = None


class SimulationPopulaire(BaseModel):
    experience_id: str
    titre: str
    nombre_tentatives: int
    score_moyen: float | None = None


class UsageEtablissement(BaseModel):
    simulations_realisees: int
    derniere_activite: datetime | None = None
    par_jour_semaine: list[ActiviteJourSemaine]
    dans_temps: list[ActiviteDansTemps]
    par_matiere: list[ActiviteMatiere]
    simulations_plus_utilisees: list[SimulationPopulaire]
    par_classe: list[ActiviteClasseUsage]


class TableauMinistereComplet(BaseModel):
    etablissements_actifs: int
    etablissements_desactives: int
    enseignants: int
    eleves: int
    simulations_realisees: int
    score_moyen_national: float | None = None
    eleves_actifs_30_jours: int
    activite: list[ActivitePeriode]
    par_matiere: list[StatMatiere]
    classement_etablissements: list[ClassementEtablissement]
    etablissements_sans_activite: list[ClassementEtablissement]
    simulations_populaires: list[SimulationPopulaire]


class StatistiquesEtablissement(BaseModel):
    nombre_eleves: int
    nombre_enseignants: int
    nombre_classes: int
    simulations_realisees: int
    score_moyen: float | None = None
    derniere_activite: datetime | None = None
    par_matiere: list[StatMatiere]


class ActiviteClasse(BaseModel):
    classe_id: UUID
    nom: str
    nombre_tentatives: int


class EleveActif(BaseModel):
    id: UUID
    nom_complet: str
    identifiant: str
    nombre_tentatives: int


class TableauEtablissementComplet(BaseModel):
    statistiques: StatistiquesEtablissement
    activite_par_classe: list[ActiviteClasse]
    eleves_actifs: list[EleveActif]
    eleves_moins_actifs: list[EleveActif]


class EtablissementDetail(BaseModel):
    id: UUID
    nom: str
    commune: str | None = None
    region: str | None = None
    actif: bool
    motif_desactivation: str | None = None
    statistiques: StatistiquesEtablissement
    responsable: dict[str, Any]
    enseignants: list[dict[str, Any]]
    classes: list[dict[str, Any]]


class RapportEtablissement(BaseModel):
    statistiques: StatistiquesEtablissement
    tentatives: list[RapportTentative]
    page: int
    taille: int
    total: int


class RapportNationalLigne(BaseModel):
    etablissement_id: UUID
    nom_etablissement: str
    matiere: str
    nombre_tentatives: int
    score_moyen: float | None = None


class PersonnelEtablissement(BaseModel):
    id: UUID
    nom_complet: str
    identifiant: str
    role: Literal["eleve", "enseignant"]
    actif: bool
    classes: list[str]


class ContactCompteEtablissement(BaseModel):
    id: UUID
    nom_complet: str
    identifiant: str
    role: Literal["eleve", "enseignant"]
    actif: bool
    email: str | None = None
    telephone: str | None = None
