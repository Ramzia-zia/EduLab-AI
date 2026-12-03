from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, Field, field_validator

DestinataireType = Literal["classe", "eleve"]
AuteurRole = Literal["enseignant", "eleve"]


class ConversationCreation(BaseModel):
    model_config = {"extra": "forbid"}

    destinataire_type: DestinataireType
    classe_id: UUID | None = None
    eleve_id: UUID | None = None
    enseignant_id: UUID | None = None
    titre: str | None = Field(default=None, max_length=200)
    message_initial: str | None = Field(default=None, min_length=1, max_length=2000)

    @field_validator("titre")
    @classmethod
    def _valider_titre(cls, valeur: str | None) -> str | None:
        if valeur is None:
            return None
        nettoye = valeur.strip()
        return nettoye or None

    @field_validator("message_initial")
    @classmethod
    def _valider_message_initial(cls, valeur: str | None) -> str | None:
        if valeur is None:
            return None
        nettoye = valeur.strip()
        if not nettoye:
            raise ValueError("Le message initial ne peut pas être vide.")
        return nettoye


class MessageCreation(BaseModel):
    model_config = {"extra": "forbid"}

    contenu: str = Field(min_length=1, max_length=2000)

    @field_validator("contenu")
    @classmethod
    def _valider_contenu(cls, valeur: str) -> str:
        nettoye = valeur.strip()
        if not nettoye:
            raise ValueError("Le contenu du message est obligatoire.")
        return nettoye


class ConversationResume(BaseModel):
    id: UUID
    etablissement_id: UUID
    enseignant_id: UUID
    enseignant_nom: str | None = None
    destinataire_type: DestinataireType
    classe_id: UUID | None = None
    classe_nom: str | None = None
    eleve_id: UUID | None = None
    eleve_nom: str | None = None
    titre: str | None = None
    dernier_message: str | None = None
    dernier_message_le: datetime | None = None
    non_lus: int = 0
    cree_le: datetime | None = None
    modifie_le: datetime | None = None


class PageConversations(BaseModel):
    elements: list[ConversationResume]
    page: int
    taille: int
    total: int


class MessageResume(BaseModel):
    id: UUID
    conversation_id: UUID
    auteur_id: UUID
    auteur_nom: str | None = None
    auteur_role: AuteurRole
    contenu: str
    cree_le: datetime | None = None


class PageMessages(BaseModel):
    conversation: ConversationResume
    elements: list[MessageResume]
    page: int
    taille: int
    total: int


class NonLusReponse(BaseModel):
    total_non_lus: int


class LigneJournalConsultationMessage(BaseModel):
    id: int
    conversation_id: UUID
    conversation_titre: str | None = None
    consulte_par: UUID
    consulte_par_nom: str | None = None
    consulte_le: datetime


class PageJournalConsultationMessage(BaseModel):
    elements: list[LigneJournalConsultationMessage]
    page: int
    taille: int
    total: int
