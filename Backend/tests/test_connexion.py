from app.dependances import (
    get_limiteur_connexion_identifiant,
    get_limiteur_connexion_ip,
)
from app.services.limiteur import LimiteurDebit
from tests.conftest import UTILISATEURS, verifier_erreur


def _preparer_compte(service_db, base, *, email="eleve@example.tg"):
    service_db.tables["profil"] = base.tables["profil"]
    service_db.utilisateurs[UTILISATEURS["eleve"]] = {"email": email}
    return next(
        profil["identifiant"]
        for profil in base.tables["profil"]
        if profil["role"] == "eleve"
    )


def test_connexion_par_identifiant_ne_renvoie_pas_l_adresse_email(
    client_comptes, service_db, base
):
    identifiant = _preparer_compte(service_db, base)
    base.sessions_auth[("eleve@example.tg", "mot-de-passe-valide")] = "refresh-token"

    reponse = client_comptes.post(
        "/connexion/identifiant",
        json={
            "identifiant": identifiant,
            "mot_de_passe": "mot-de-passe-valide",
        },
    )

    assert reponse.status_code == 200, reponse.text
    assert reponse.headers["cache-control"] == "no-store"
    assert reponse.json() == {"jeton_renouvellement": "refresh-token"}
    assert "eleve@example.tg" not in reponse.text
    assert base.authentifications == [
        ("eleve@example.tg", "mot-de-passe-valide")
    ]


def test_identifiant_inconnu_et_mot_de_passe_invalide_ont_la_meme_erreur(
    client_comptes, service_db, base
):
    identifiant = _preparer_compte(service_db, base)
    service_db.utilisateurs[UTILISATEURS["eleve"]] = {
        "email": "eleve@example.tg"
    }

    connu = client_comptes.post(
        "/connexion/identifiant",
        json={"identifiant": identifiant, "mot_de_passe": "incorrect"},
    )
    inconnu = client_comptes.post(
        "/connexion/identifiant",
        json={"identifiant": "EDU-INCONNU", "mot_de_passe": "incorrect"},
    )

    verifier_erreur(connu, 401, "non_authentifie")
    verifier_erreur(inconnu, 401, "non_authentifie")
    assert connu.json() == inconnu.json()
    assert base.authentifications[0] == ("eleve@example.tg", "incorrect")
    assert base.authentifications[1][0].endswith("@example.com")
    assert base.authentifications[1][0] != "eleve@example.tg"
    assert base.authentifications[1][1] == "incorrect"


def test_limite_de_tentatives_par_identifiant(client_comptes):
    limiteur = LimiteurDebit(1, 60.0)
    client_comptes.app.dependency_overrides[
        get_limiteur_connexion_identifiant
    ] = lambda: limiteur

    premiere = client_comptes.post(
        "/connexion/identifiant",
        json={"identifiant": "EDU-TEST", "mot_de_passe": "incorrect"},
    )
    seconde = client_comptes.post(
        "/connexion/identifiant",
        json={"identifiant": "EDU-TEST", "mot_de_passe": "incorrect"},
    )

    verifier_erreur(premiere, 401, "non_authentifie")
    verifier_erreur(seconde, 429, "limite_atteinte")


def test_limite_de_tentatives_par_adresse_ip(client_comptes):
    limiteur = LimiteurDebit(1, 60.0)
    client_comptes.app.dependency_overrides[
        get_limiteur_connexion_ip
    ] = lambda: limiteur

    premiere = client_comptes.post(
        "/connexion/identifiant",
        json={"identifiant": "EDU-PREMIER", "mot_de_passe": "incorrect"},
    )
    seconde = client_comptes.post(
        "/connexion/identifiant",
        json={"identifiant": "EDU-SECOND", "mot_de_passe": "incorrect"},
    )

    verifier_erreur(premiere, 401, "non_authentifie")
    verifier_erreur(seconde, 429, "limite_atteinte")
