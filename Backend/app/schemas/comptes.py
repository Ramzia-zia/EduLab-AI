import re
from typing import Annotated, Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, StringConstraints, ValidationInfo, field_validator

TexteNom = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=150)]
TexteOptionnel = Annotated[str | None, StringConstraints(strip_whitespace=True, max_length=100)]
EmailSaisi = Annotated[
    str,
    StringConstraints(
        strip_whitespace=True,
        min_length=3,
        max_length=254,
        pattern=r"^[^@\s]+@[^@\s]+\.[^@\s]+$",
    ),
]
RoleUtilisateur = Literal["eleve", "enseignant"]
TelephoneSaisi = Annotated[
    str, StringConstraints(strip_whitespace=True, min_length=1, max_length=16)
]


def _verifier_telephone(telephone: str | None) -> None:
    if telephone is not None and not re.fullmatch(r"\+228[0-9]{8}", telephone):
        raise ValueError("Le numéro doit être au format +228 suivi de 8 chiffres.")


class EtablissementCreation(BaseModel):
    model_config = ConfigDict(extra="forbid")

    nom: TexteNom
    commune: TexteOptionnel = None
    region: TexteOptionnel = None
    nom_complet: TexteNom
    email: EmailSaisi
    telephone: TelephoneSaisi | None = None

    @field_validator("telephone")
    @classmethod
    def verifier_telephone(cls, telephone: str | None) -> str | None:
        _verifier_telephone(telephone)
        return telephone


class UtilisateurCreation(BaseModel):
    model_config = ConfigDict(extra="forbid")

    nom_complet: TexteNom
    email: EmailSaisi | None = None
    role: RoleUtilisateur
    telephone: TelephoneSaisi | None = None

    @field_validator("email", mode="before")
    @classmethod
    def email_vide_est_absent(cls, email: str | None) -> str | None:
        return None if isinstance(email, str) and not email.strip() else email

    @field_validator("telephone")
    @classmethod
    def verifier_telephone(
        cls, telephone: str | None, info: ValidationInfo
    ) -> str | None:
        if info.data.get("role") == "eleve" and telephone is not None:
            raise ValueError("Un compte élève ne peut pas avoir de numéro de téléphone.")
        _verifier_telephone(telephone)
        return telephone


class EtablissementResume(BaseModel):
    id: UUID
    nom: str
    commune: str | None = None
    region: str | None = None
    actif: bool


class UtilisateurResume(BaseModel):
    id: UUID
    nom_complet: str
    email: EmailSaisi | None = None
    identifiant: str
    role: RoleUtilisateur
    etablissement_id: UUID
    telephone: str | None = None


class EtablissementCree(EtablissementResume):
    email: EmailSaisi
    identifiant: str
    telephone: str | None = None
    mot_de_passe_provisoire: str
    nom_complet: str = ""  # Champ supplémentaire pour texte_a_copier

    def texte_a_copier(self, url_app: str | None = None) -> str:
        """Texte formaté pour le bouton 'Copier les deux'."""
        nom = self.nom_complet if self.nom_complet else "Établissement"
        texte = (
            f"Nom : {nom}\n"
            f"Identifiant : {self.identifiant}\n"
            f"Mot de passe : {self.mot_de_passe_provisoire}"
        )
        if url_app:
            texte += f"\nConnexion : {url_app}"
        return texte


class UtilisateurCree(UtilisateurResume):
    mot_de_passe_provisoire: str

    def texte_a_copier(self, url_app: str | None = None) -> str:
        """Texte formaté pour le bouton 'Copier les deux'."""
        texte = (
            f"Nom : {self.nom_complet}\n"
            f"Identifiant : {self.identifiant}\n"
            f"Mot de passe : {self.mot_de_passe_provisoire}"
        )
        if url_app:
            texte += f"\nConnexion : {url_app}"
        return texte


class ReponseEtablissements(BaseModel):
    elements: list[EtablissementResume]
    page: int
    taille: int
    total: int


class ReponseUtilisateurs(BaseModel):
    elements: list[UtilisateurResume]
    page: int
    taille: int
    total: int


class MotDePasseReinitialise(BaseModel):
    id: UUID
    nom_complet: str
    email: EmailSaisi | None = None
    identifiant: str
    mot_de_passe_provisoire: str

    def texte_a_copier(self, url_app: str | None = None) -> str:
        """Texte formaté pour le bouton 'Copier les deux'."""
        texte = (
            f"Nom : {self.nom_complet}\n"
            f"Identifiant : {self.identifiant}\n"
            f"Mot de passe : {self.mot_de_passe_provisoire}"
        )
        if url_app:
            texte += f"\nConnexion : {url_app}"
        return texte


class ChangementMotDePasse(BaseModel):
    model_config = ConfigDict(extra="forbid")

    nouveau_mot_de_passe: Annotated[
        str, StringConstraints(min_length=12, max_length=128)
    ]


class ChangementMotDePasseReponse(BaseModel):
    etat: Literal["ok"] = "ok"


