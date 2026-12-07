from typing import Annotated, Any, Literal
from pydantic import BaseModel, Field, StringConstraints, field_validator

from app.schemas.commun import ExperienceId

Texte1000 = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=1000)]
Texte2000 = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=2000)]


class MessageHistorique(BaseModel):
    role: Literal["eleve", "assistant"]
    contenu: Texte1000


class QuestionAssistant(BaseModel):
    experience_id: ExperienceId
    message: Texte1000
    historique: list[MessageHistorique] = Field(default_factory=list, max_length=6, description="6 messages maximum")
    niveau_indice: int = Field(default=1, ge=1, le=3, description="1 = question, 2 = piste de méthode, 3 = indice précis")
    etat_experience: dict[str, Any] = Field(default_factory=dict, description="État courant de la simulation")
    derniere_erreur: str | None = Field(default=None, max_length=500)


class ReponseAssistant(BaseModel):
    reponse: str = Field(description="120 mots maximum")
    niveau_indice: int
    source: Literal["ia", "regles"] = Field(default="ia", description="Source de la réponse")


class QuizDemande(BaseModel):
    experience_id: ExperienceId
    nombre: int = Field(default=5, ge=3, le=5, description="Nombre de questions (3 à 5)")
    progression: dict[str, Any] = Field(
        default_factory=dict,
        description="État de progression de l'élève dans l'expérience (2000 caractères maximum)"
    )

    @field_validator("progression", mode="before")
    @classmethod
    def valider_taille_progression(cls, v: dict[str, Any]) -> dict[str, Any]:
        import json
        if len(json.dumps(v, ensure_ascii=False)) > 2000:
            raise ValueError("Le champ progression ne doit pas dépasser 2000 caractères")
        return v


class QuestionQuiz(BaseModel):
    q: str = Field(description="Question")
    o: list[str] = Field(description="3 options de réponse", min_length=3, max_length=3)
    c: int = Field(description="Indice de la bonne réponse (0 à 2)", ge=0, le=2)
    e: str = Field(description="Explication de la bonne réponse")


class QuizReponse(BaseModel):
    questions: list[QuestionQuiz] = Field(description="Liste de questions", min_length=3, max_length=5)
