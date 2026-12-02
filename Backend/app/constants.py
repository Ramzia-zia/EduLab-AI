DOMAINE_EMAIL_TECHNIQUE = "comptes.edulab.invalid"


def adresse_email_technique(identifiant: str) -> str:
    return f"{identifiant.lower()}@{DOMAINE_EMAIL_TECHNIQUE}"


def email_visible(email: str | None) -> str | None:
    if email is None:
        return None
    domaine = email.rpartition("@")[2]
    return None if domaine.casefold() == DOMAINE_EMAIL_TECHNIQUE else email
