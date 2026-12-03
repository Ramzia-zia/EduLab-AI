from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, Field, field_validator

from app.schemas.commun import ExperienceId

TypeRessource = Literal["cours", "exercice"]


class DossierCreation(BaseModel):
    model_config = {"extra": "forbid"}

    nom: str = Field(min_length=1, max_length=200)
    parent_id: UUID | None = None
    ordre: int = Field(default=0, ge=0, le=1000)

    @field_validator("nom")
    @classmethod
    def _valider_nom(cls, valeur: str) -> str:
        nettoye = valeur.strip()
        if not nettoye:
            raise ValueError("Le nom du dossier est obligatoire.")
        return nettoye


class DossierModification(BaseModel):
    model_config = {"extra": "forbid"}

    nom: str | None = Field(default=None, min_length=1, max_length=200)
    parent_id: UUID | None = None
    ordre: int | None = Field(default=None, ge=0, le=1000)

    @field_validator("nom")
    @classmethod
    def _valider_nom(cls, valeur: str | None) -> str | None:
        if valeur is None:
            return None
        nettoye = valeur.strip()
        if not nettoye:
            raise ValueError("Le nom du dossier ne peut pas être vide.")
        return nettoye


class DossierResume(BaseModel):
    id: UUID
    etablissement_id: UUID
    enseignant_id: UUID
    nom: str
    parent_id: UUID | None = None
    ordre: int
    cree_le: datetime | None = None
    modifie_le: datetime | None = None


class PageDossiers(BaseModel):
    elements: list[DossierResume]
    page: int
    taille: int
    total: int


class ClasseCiblee(BaseModel):
    id: UUID
    nom: str
    niveau: str


class FichierRessourceResume(BaseModel):
    id: UUID
    ressource_id: UUID
    nom_original: str
    type_mime: str
    taille_octets: int
    cree_le: datetime | None = None


class UrlSigneeReponse(BaseModel):
    url: str
    expire_dans_s: int
    nom_original: str
    type_mime: str


class QuotaStockageReponse(BaseModel):
    utilise_enseignant_octets: int
    quota_enseignant_octets: int
    utilise_etablissement_octets: int
    quota_etablissement_octets: int
    taille_max_fichier_octets: int


class RessourceCreation(BaseModel):
    model_config = {"extra": "forbid"}

    type: TypeRessource
    titre: str = Field(min_length=1, max_length=200)
    consigne: str | None = Field(default=None, max_length=5000)
    date_limite: datetime | None = None
    dossier_id: UUID | None = None
    experience_id: ExperienceId | None = None
    classe_ids: list[UUID] = Field(default_factory=list, max_length=100)

    @field_validator("titre")
    @classmethod
    def _valider_titre(cls, valeur: str) -> str:
        nettoye = valeur.strip()
        if not nettoye:
            raise ValueError("Le titre est obligatoire.")
        return nettoye

    @field_validator("consigne")
    @classmethod
    def _valider_consigne(cls, valeur: str | None) -> str | None:
        if valeur is None:
            return None
        nettoye = valeur.strip()
        return nettoye or None


class RessourceModification(BaseModel):
    model_config = {"extra": "forbid"}

    titre: str | None = Field(default=None, min_length=1, max_length=200)
    consigne: str | None = Field(default=None, max_length=5000)
    date_limite: datetime | None = None
    dossier_id: UUID | None = None
    experience_id: ExperienceId | None = None
    classe_ids: list[UUID] | None = Field(default=None, max_length=100)

    @field_validator("titre")
    @classmethod
    def _valider_titre(cls, valeur: str | None) -> str | None:
        if valeur is None:
            return None
        nettoye = valeur.strip()
        if not nettoye:
            raise ValueError("Le titre ne peut pas être vide.")
        return nettoye

    @field_validator("consigne")
    @classmethod
    def _valider_consigne(cls, valeur: str | None) -> str | None:
        if valeur is None:
            return None
        nettoye = valeur.strip()
        return nettoye or None


class RessourceClassesMaj(BaseModel):
    model_config = {"extra": "forbid"}

    classe_ids: list[UUID] = Field(max_length=100)


class RessourceDetail(BaseModel):
    id: UUID
    etablissement_id: UUID
    enseignant_id: UUID
    dossier_id: UUID | None = None
    dossier_nom: str | None = None
    enseignant_nom: str | None = None
    type: TypeRessource
    titre: str
    consigne: str | None = None
    date_limite: datetime | None = None
    experience_id: ExperienceId | None = None
    classes: list[ClasseCiblee] = Field(default_factory=list)
    fichiers: list[FichierRessourceResume] = Field(default_factory=list)
    cree_le: datetime | None = None
    modifie_le: datetime | None = None


class PageRessources(BaseModel):
    elements: list[RessourceDetail]
    page: int
    taille: int
    total: int


class ExperienceOuverteCreation(BaseModel):
    model_config = {"extra": "forbid"}

    experience_id: ExperienceId
    classe_id: UUID


class ExperienceOuverteResume(BaseModel):
    id: UUID
    experience_id: ExperienceId
    classe_id: UUID
    classe_nom: str | None = None
    enseignant_id: UUID
    titre: str | None = None
    matiere: str | None = None
    niveau: str | None = None
    version: int | None = None
    ouvert_le: datetime | None = None
