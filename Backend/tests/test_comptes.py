from app.constants import DOMAINE_EMAIL_TECHNIQUE, adresse_email_technique
from tests.conftest import ETAB, UTILISATEURS, entetes, verifier_erreur


def test_ministere_liste_les_etablissements_sans_cle_service(client, base):
    reponse = client.get(
        "/etablissements?page=1&taille=10",
        headers=entetes("ministere"),
    )

    assert reponse.status_code == 200, reponse.text
    assert reponse.json()["total"] == 1
    assert reponse.json()["elements"][0]["id"] == ETAB
    assert "etablissement" in base.tables_lues()


def test_eleve_et_enseignant_peuvent_etre_crees_sans_email_reel(
    client_comptes, service_db
):
    emails_auth = []
    for role, champ_email in (("eleve", {}), ("enseignant", {"email": ""})):
        reponse = client_comptes.post(
            "/utilisateurs",
            headers=entetes("etablissement"),
            json={
                "nom_complet": f"Compte {role}",
                "role": role,
                **champ_email,
            },
        )

        assert reponse.status_code == 201, reponse.text
        compte = reponse.json()
        assert compte["email"] is None
        profil = next(
            ligne
            for ligne in service_db.tables["profil"]
            if ligne["id"] == compte["id"]
        )
        email_auth = service_db.utilisateurs[compte["id"]]["email"]
        assert email_auth == adresse_email_technique(profil["identifiant"])
        assert email_auth.endswith(f"@{DOMAINE_EMAIL_TECHNIQUE}")
        assert email_auth not in reponse.text
        emails_auth.append(email_auth)

    assert emails_auth[0] != emails_auth[1]


def test_creation_etablissement_exige_un_email(client_comptes, service_db):
    reponse = client_comptes.post(
        "/etablissements",
        headers=entetes("ministere"),
        json={
            "nom": "Lycée exemple",
            "nom_complet": "Responsable exemple",
        },
    )

    verifier_erreur(reponse, 422, "donnees_invalides")
    assert service_db.utilisateurs == {}


def test_email_technique_est_masque_dans_la_liste_et_la_reinitialisation(
    client_comptes, base, service_db
):
    creation = client_comptes.post(
        "/utilisateurs",
        headers=entetes("etablissement"),
        json={"nom_complet": "Élève Exemple", "role": "eleve"},
    )
    assert creation.status_code == 201, creation.text
    profil = service_db.tables["profil"][0]
    base.tables["profil"][:] = [
        ligne for ligne in base.tables["profil"] if ligne["role"] == "etablissement"
    ]
    base.tables["profil"].append(profil)

    liste = client_comptes.get(
        "/utilisateurs", headers=entetes("etablissement")
    )
    assert liste.status_code == 200, liste.text
    assert liste.json()["elements"][0]["email"] is None
    assert DOMAINE_EMAIL_TECHNIQUE not in liste.text

    reinitialisation = client_comptes.post(
        f"/utilisateurs/{profil['id']}/reinitialiser-mot-de-passe",
        headers=entetes("etablissement"),
        json={},
    )
    assert reinitialisation.status_code == 200, reinitialisation.text
    assert reinitialisation.json()["email"] is None
    assert reinitialisation.json()["nom_complet"] == "Élève Exemple"
    assert DOMAINE_EMAIL_TECHNIQUE not in reinitialisation.text


def test_un_eleve_ne_peut_pas_creer_de_compte(client_comptes, service_db):
    reponse = client_comptes.post(
        "/utilisateurs",
        headers=entetes("eleve"),
        json={
            "nom_complet": "Élève Exemple",
            "email": "eleve.nouveau@example.tg",
            "role": "eleve",
        },
    )
    verifier_erreur(reponse, 403, "acces_refuse")
    assert service_db.utilisateurs == {}


def test_etablissement_cree_un_utilisateur_uniquement_chez_lui(
    client_comptes, service_db
):
    reponse = client_comptes.post(
        "/utilisateurs",
        headers=entetes("etablissement"),
        json={
            "nom_complet": "Enseignant Exemple",
            "email": "enseignant@example.tg",
            "role": "enseignant",
            "etablissement_id": "00000000-0000-4000-8000-0000000000e2",
        },
    )
    verifier_erreur(reponse, 422, "donnees_invalides")
    assert service_db.utilisateurs == {}

    reponse = client_comptes.post(
        "/utilisateurs",
        headers=entetes("etablissement"),
        json={
            "nom_complet": "Enseignant Exemple",
            "email": "enseignant@example.tg",
            "role": "enseignant",
        },
    )
    assert reponse.status_code == 201, reponse.text
    profil = service_db.tables["profil"][0]
    assert profil["etablissement_id"] == ETAB
    assert profil["id"] == reponse.json()["id"]
    assert reponse.json()["etablissement_id"] == ETAB
    assert reponse.json()["identifiant"] == profil["identifiant"]
    assert profil["doit_changer_mot_de_passe"] is True
    assert reponse.json()["mot_de_passe_provisoire"]
    assert service_db.utilisateurs[profil["id"]]["app_metadata"][
        "doit_changer_mot_de_passe"
    ]


def test_etablissement_liste_uniquement_ses_utilisateurs(
    client_comptes, base, service_db
):
    for profil in base.tables["profil"]:
        if (
            profil["role"] in ("eleve", "enseignant")
            and profil["etablissement_id"] == ETAB
        ):
            service_db.utilisateurs[profil["id"]] = {
                "id": profil["id"],
                "email": f'{profil["role"]}@exemple.tg',
            }
    profil_autre = "10000000-0000-4000-8000-000000000099"
    base.ajouter(
        "profil",
        {
            "id": profil_autre,
            "role": "eleve",
            "etablissement_id": "00000000-0000-4000-8000-0000000000e2",
            "nom_complet": "Autre établissement",
            "identifiant": "EDU-AUTRE",
        },
        {
            "id": "10000000-0000-4000-8000-000000000098",
            "role": "eleve",
            "etablissement_id": ETAB,
            "nom_complet": "Élève du lycée",
            "identifiant": "EDU-LOCAL",
        },
    )
    service_db.utilisateurs[profil_autre] = {"email": "autre@example.tg"}
    service_db.utilisateurs["10000000-0000-4000-8000-000000000098"] = {
        "email": "eleve@example.tg"
    }

    reponse = client_comptes.get(
        "/utilisateurs", headers=entetes("etablissement")
    )
    assert reponse.status_code == 200, reponse.text
    resultat = reponse.json()
    assert resultat["total"] == 3
    assert all(
        ligne["etablissement_id"] == ETAB for ligne in resultat["elements"]
    )
    assert "autre@example.tg" not in {
        ligne["email"] for ligne in resultat["elements"]
    }


def test_ministere_cree_un_etablissement(client_comptes, service_db):
    reponse = client_comptes.post(
        "/etablissements",
        headers=entetes("ministere"),
        json={
            "nom": "Lycée Exemple",
            "commune": "Lomé",
            "region": "Maritime",
            "nom_complet": "Responsable Exemple",
            "email": "responsable@example.tg",
        },
    )
    assert reponse.status_code == 201, reponse.text
    corps = reponse.json()
    etablissement = service_db.tables["etablissement"][0]
    profil = service_db.tables["profil"][0]
    assert etablissement["id"] == corps["id"]
    assert etablissement["nom"] == "Lycée Exemple"
    assert profil["role"] == "etablissement"
    assert profil["etablissement_id"] == corps["id"]
    assert profil["id"] == next(iter(service_db.utilisateurs))
    assert corps["mot_de_passe_provisoire"]


def test_un_role_inconnu_est_refuse(client_comptes, base, service_db):
    uid = UTILISATEURS["enseignant"]
    for profil in base.tables["profil"]:
        if profil["id"] == uid:
            profil["role"] = "role_inconnu"
    reponse = client_comptes.post(
        "/utilisateurs",
        headers=entetes("enseignant"),
        json={
            "nom_complet": "Élève Exemple",
            "email": "eleve@example.tg",
            "role": "eleve",
        },
    )
    verifier_erreur(reponse, 403, "acces_refuse")
    assert service_db.utilisateurs == {}


def test_etablissement_ne_peut_reinitialiser_un_compte_d_un_autre_etablissement(
    client_comptes, base, service_db
):
    identifiant_autre = "00000000-0000-4000-8000-0000000000e2"
    profil_id = "10000000-0000-4000-8000-000000000099"
    base.ajouter(
        "profil",
        {
            "id": profil_id,
            "role": "eleve",
            "etablissement_id": identifiant_autre,
            "nom_complet": "Autre élève",
        },
    )
    service_db.utilisateurs[profil_id] = {"id": profil_id, "email": "autre@example.tg"}
    reponse = client_comptes.post(
        f"/utilisateurs/{profil_id}/reinitialiser-mot-de-passe",
        headers=entetes("etablissement"),
    )
    verifier_erreur(reponse, 404, "introuvable")
    assert "mot_de_passe" not in service_db.utilisateurs[profil_id]


def test_changement_mot_de_passe_initial(client_comptes, base, service_db):
    service_db.utilisateurs[UTILISATEURS["eleve"]] = {
        "id": UTILISATEURS["eleve"],
        "email": "eleve@example.tg",
        "app_metadata": {"doit_changer_mot_de_passe": True},
    }
    reponse = client_comptes.post(
        "/mot-de-passe/initial",
        headers=entetes("eleve"),
        json={"nouveau_mot_de_passe": "mot-de-passe-solide-123"},
    )
    assert reponse.status_code == 200
    assert reponse.json() == {"etat": "ok"}
    assert ("changer_mot_de_passe", "jeton_eleve", "mot-de-passe-solide-123") in base.appels
    assert (
        "lever_obligation_mot_de_passe",
        UTILISATEURS["eleve"],
        None,
    ) in service_db.appels
    assert "mot-de-passe-solide-123" not in str(service_db.appels)
    assert service_db.utilisateurs[UTILISATEURS["eleve"]]["app_metadata"][
        "doit_changer_mot_de_passe"
    ] is False
    moi = client_comptes.get("/moi", headers=entetes("eleve"))
    assert moi.status_code == 200
    verifier_erreur(
        client_comptes.post(
            "/mot-de-passe/initial",
            headers=entetes("eleve"),
            json={"nouveau_mot_de_passe": "court"},
        ),
        422,
        "donnees_invalides",
    )


def test_un_eleve_avec_un_numero_est_refuse(client_comptes, service_db):
    reponse = client_comptes.post(
        "/utilisateurs",
        headers=entetes("etablissement"),
        json={
            "nom_complet": "Élève Exemple",
            "email": "eleve.telephone@example.tg",
            "role": "eleve",
            "telephone": "+22890000001",
        },
    )
    erreur = verifier_erreur(reponse, 422, "donnees_invalides")
    assert "compte élève ne peut pas" in str(erreur["details"])
    assert service_db.utilisateurs == {}


def test_un_enseignant_avec_un_numero_e164_est_accepte(
    client_comptes, service_db
):
    reponse = client_comptes.post(
        "/utilisateurs",
        headers=entetes("etablissement"),
        json={
            "nom_complet": "Enseignant Exemple",
            "email": "enseignant.telephone@example.tg",
            "role": "enseignant",
            "telephone": "+22890000002",
        },
    )
    assert reponse.status_code == 201, reponse.text
    compte = reponse.json()
    assert compte["telephone"] == "+22890000002"
    assert service_db.tables["profil_telephone"] == [
        {"profil_id": compte["id"], "telephone": "+22890000002"}
    ]
    assert service_db.utilisateurs[compte["id"]]["phone"] == "+22890000002"


def test_un_numero_de_telephone_deja_utilise_est_refuse(
    client_comptes, service_db
):
    corps = {
        "nom_complet": "Enseignant Exemple",
        "email": "enseignant.telephone@example.tg",
        "role": "enseignant",
        "telephone": "+22890000003",
    }
    premiere_reponse = client_comptes.post(
        "/utilisateurs", headers=entetes("etablissement"), json=corps
    )
    assert premiere_reponse.status_code == 201, premiere_reponse.text

    corps["email"] = "autre.enseignant@example.tg"
    verifier_erreur(
        client_comptes.post(
            "/utilisateurs", headers=entetes("etablissement"), json=corps
        ),
        409,
        "conflit",
    )



def test_creation_utilisateur_identifiants_lisibles(client_comptes, service_db):
    """Les nouveaux comptes utilisent prenom.nom avec gestion des doublons."""
    from tests.conftest import entetes
    
    service_db.utilisateurs = {}
    service_db.profils = []

    # Premier compte : mariam.tchacondoh
    reponse1 = client_comptes.post(
        "/utilisateurs",
        json={"nom_complet": "Mariam Tchacondoh", "role": "eleve"},
        headers=entetes("etablissement"),
    )
    assert reponse1.status_code == 201
    identifiant1 = reponse1.json()["identifiant"]
    mdp1 = reponse1.json()["mot_de_passe_provisoire"]
    assert identifiant1 == "mariam.tchacondoh"
    assert len(mdp1) == 8  # 3 syllabes CV + 2 chiffres
    # Format syllabique vérifié
    import re
    assert re.match(r"^([bcdfghjkmnprstvwz][aeiu]){3}[23456789]{2}$", mdp1)

    # Deuxième compte même nom : mariam.tchacondoh2
    service_db.profils.append({"identifiant": "mariam.tchacondoh"})
    reponse2 = client_comptes.post(
        "/utilisateurs",
        json={"nom_complet": "Mariam Tchacondoh", "role": "eleve"},
        headers=entetes("etablissement"),
    )
    assert reponse2.status_code == 201
    identifiant2 = reponse2.json()["identifiant"]
    assert identifiant2 == "mariam.tchacondoh2"

    # Accents et espaces normalisés
    reponse3 = client_comptes.post(
        "/utilisateurs",
        json={"nom_complet": "Élève François", "role": "enseignant", "email": "e.francois@example.tg"},
        headers=entetes("etablissement"),
    )
    assert reponse3.status_code == 201
    assert reponse3.json()["identifiant"] == "eleve.francois"


def test_creation_etablissement_identifiants_lisibles(client_comptes, service_db):
    """Les établissements utilisent aussi le nouveau format."""
    from tests.conftest import entetes
    
    service_db.utilisateurs = {}
    service_db.profils = []

    reponse = client_comptes.post(
        "/etablissements",
        json={
            "nom": "Lycée de Lomé",
            "commune": "Lomé",
            "nom_complet": "Christopher Papadopoulos",
            "email": "c.papadopoulos@example.tg",
        },
        headers=entetes("ministere"),
    )
    assert reponse.status_code == 201
    identifiant = reponse.json()["identifiant"]
    mdp = reponse.json()["mot_de_passe_provisoire"]
    # Nom long : initiale nécessaire
    assert identifiant == "c.papadopoulos"
    assert len(mdp) == 8
    
    # Vérifie la méthode texte_a_copier
    from app.schemas.comptes import EtablissementCree
    cree = EtablissementCree(**reponse.json())
    texte = cree.texte_a_copier("https://edulab.tg")
    assert "Christopher Papadopoulos" in texte
    assert identifiant in texte
    assert mdp in texte
    assert "https://edulab.tg" in texte


def test_reinitialisation_mot_de_passe_syllabique(client_comptes, service_db):
    """La réinitialisation génère un mot de passe syllabique."""
    from tests.conftest import entetes, UTILISATEURS
    
    service_db.utilisateurs[UTILISATEURS["eleve"]] = {
        "id": UTILISATEURS["eleve"],
        "email": "eleve@comptes.edulab.invalid",
        "app_metadata": {},
    }
    
    reponse = client_comptes.post(
        f"/utilisateurs/{UTILISATEURS['eleve']}/reinitialiser-mot-de-passe",
        headers=entetes("etablissement"),
    )
    assert reponse.status_code == 200
    mdp = reponse.json()["mot_de_passe_provisoire"]
    assert len(mdp) == 8
    import re
    assert re.match(r"^([bcdfghjkmnprstvwz][aeiu]){3}[23456789]{2}$", mdp)
