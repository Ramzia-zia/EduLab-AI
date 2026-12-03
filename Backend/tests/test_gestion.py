from datetime import datetime, timezone

from tests.conftest import ETAB, UTILISATEURS, verifier_erreur


ELEVE_ID = UTILISATEURS["eleve"]
ETAB_AUTRE = "00000000-0000-4000-8000-0000000000e2"


def _ajouter_eleve(service_db, *, etablissement_id=ETAB, nom="Awa Test"):
    service_db.tables["etablissement"] = [
        {"id": ETAB, "nom": "Lycée de test", "actif": True},
        {"id": ETAB_AUTRE, "nom": "Autre lycée", "actif": True},
    ]
    service_db.tables["profil"] = [
        {
            "id": ELEVE_ID,
            "role": "eleve",
            "etablissement_id": etablissement_id,
            "nom_complet": nom,
            "identifiant": "EDU-0001",
            "actif": True,
        }
    ]
    service_db.tables["experience"] = [
        {"id": "titrage", "titre": "Titrage", "matiere": "chimie"}
    ]


def test_resultats_ministere_journalise_avant_de_lire_les_tentatives(
    client_comptes, service_db
):
    _ajouter_eleve(service_db)
    service_db.tables["tentative"] = [
        {
            "id": "40000000-0000-4000-8000-000000000001",
            "eleve_id": ELEVE_ID,
            "experience_id": "titrage",
            "classe_id": None,
            "debut_le": "2026-12-01T10:00:00Z",
            "fin_le": "2026-12-01T10:10:00Z",
            "score": 80,
            "resultat": {},
        }
    ]

    reponse = client_comptes.get(
        f"/ministere/eleves/{ELEVE_ID}/resultats",
        headers={"Authorization": "Bearer jeton_ministere"},
    )

    assert reponse.status_code == 200, reponse.text
    assert reponse.json()["total"] == 1
    assert len(service_db.tables["journal_acces_eleve"]) == 1
    index_journal = next(
        index
        for index, appel in enumerate(service_db.appels)
        if appel[0] == "insert" and appel[1] == "journal_acces_eleve"
    )
    index_tentatives = next(
        index
        for index, appel in enumerate(service_db.appels)
        if appel[0] == "select" and appel[1] == "tentative"
    )
    assert index_journal < index_tentatives


def test_recherche_ministere_journalise_les_eleves_affiches(
    client_comptes, service_db
):
    _ajouter_eleve(service_db)

    reponse = client_comptes.get(
        "/ministere/eleves",
        params={"recherche": "Awa"},
        headers={"Authorization": "Bearer jeton_ministere"},
    )

    assert reponse.status_code == 200, reponse.text
    assert [item["id"] for item in reponse.json()["elements"]] == [ELEVE_ID]
    assert service_db.tables["journal_acces_eleve"][0]["eleve_id"] == ELEVE_ID


def test_etablissement_ne_peut_pas_lire_les_resultats_d_un_autre(
    client_comptes, service_db
):
    _ajouter_eleve(service_db, etablissement_id=ETAB_AUTRE)

    reponse = client_comptes.get(
        f"/etablissement/eleves/{ELEVE_ID}/resultats",
        headers={"Authorization": "Bearer jeton_etablissement"},
    )

    verifier_erreur(reponse, 404, "introuvable")


def test_coordonnees_ne_revelent_pas_le_mail_technique(
    client_comptes, service_db
):
    _ajouter_eleve(service_db)
    service_db.utilisateurs[ELEVE_ID] = {
        "id": ELEVE_ID,
        "email": "edu-0001@comptes.edulab.invalid",
    }

    reponse = client_comptes.get(
        f"/utilisateurs/{ELEVE_ID}",
        headers={"Authorization": "Bearer jeton_etablissement"},
    )

    assert reponse.status_code == 200, reponse.text
    assert reponse.json()["email"] is None
    assert "comptes.edulab.invalid" not in reponse.text


def test_suppression_eleve_avec_historique_est_refusee(
    client_comptes, service_db
):
    _ajouter_eleve(service_db)
    service_db.tables["tentative"] = [
        {"id": "40000000-0000-4000-8000-000000000001", "eleve_id": ELEVE_ID}
    ]
    service_db.utilisateurs[ELEVE_ID] = {"id": ELEVE_ID}

    reponse = client_comptes.delete(
        f"/utilisateurs/{ELEVE_ID}",
        headers={"Authorization": "Bearer jeton_etablissement"},
    )

    verifier_erreur(reponse, 409, "conflit")
    assert ELEVE_ID in service_db.utilisateurs


def test_desactivation_etablissement_conserve_le_motif(
    client_comptes, service_db
):
    service_db.tables["etablissement"] = [
        {"id": ETAB, "nom": "Lycée de test", "actif": True}
    ]

    reponse = client_comptes.patch(
        f"/etablissements/{ETAB}/etat",
        json={"actif": False, "motif": "Fermeture temporaire"},
        headers={"Authorization": "Bearer jeton_ministere"},
    )

    assert reponse.status_code == 200, reponse.text
    assert reponse.json()["actif"] is False
    assert reponse.json()["motif_desactivation"] == "Fermeture temporaire"
    assert service_db.tables["etablissement"][0]["actif"] is False


def test_tableau_ministere_ne_compte_que_les_comptes_actifs(
    client_comptes, service_db
):
    _ajouter_eleve(service_db)
    service_db.tables["etablissement"][1]["actif"] = False
    enseignant_id = "10000000-0000-4000-8000-000000000002"
    service_db.tables["profil"].extend(
        [
            {
                "id": enseignant_id,
                "role": "enseignant",
                "etablissement_id": ETAB,
                "actif": True,
            },
            {
                "id": "10000000-0000-4000-8000-000000000005",
                "role": "eleve",
                "etablissement_id": ETAB,
                "actif": False,
            },
        ]
    )
    service_db.tables["tentative"] = [
        {
            "id": "40000000-0000-4000-8000-000000000001",
            "eleve_id": ELEVE_ID,
            "experience_id": "titrage",
            "classe_id": None,
            "debut_le": datetime.now(timezone.utc).isoformat(),
            "fin_le": datetime.now(timezone.utc).isoformat(),
            "score": 80,
            "resultat": {},
        }
    ]

    reponse = client_comptes.get(
        "/ministere/tableau-de-bord",
        headers={"Authorization": "Bearer jeton_ministere"},
    )

    assert reponse.status_code == 200, reponse.text
    assert reponse.json()["etablissements_actifs"] == 1
    assert reponse.json()["etablissements_desactives"] == 1
    assert reponse.json()["eleves"] == 1
    assert reponse.json()["enseignants"] == 1
    assert reponse.json()["simulations_realisees"] == 1
    assert reponse.json()["score_moyen_national"] == 80


def test_catalogue_ministere_inclut_les_simulations_sans_tentatives(
    client_comptes, service_db
):
    _ajouter_eleve(service_db)
    service_db.tables["experience"].append(
        {"id": "simulation-vierge", "titre": "Simulation vierge", "matiere": "physique"}
    )
    service_db.tables["tentative"] = [
        {"eleve_id": ELEVE_ID, "experience_id": "titrage", "score": 70}
    ]

    reponse = client_comptes.get(
        "/ministere/simulations",
        headers={"Authorization": "Bearer jeton_ministere"},
    )

    assert reponse.status_code == 200, reponse.text
    resultats = {item["experience_id"]: item for item in reponse.json()}
    assert resultats["titrage"]["nombre_tentatives"] == 1
    assert resultats["simulation-vierge"]["nombre_tentatives"] == 0


def test_rapport_ministere_filtre_les_dates_et_agrège(
    client_comptes, service_db
):
    _ajouter_eleve(service_db)
    service_db.tables["tentative"] = [
        {
            "eleve_id": ELEVE_ID,
            "experience_id": "titrage",
            "debut_le": "2026-12-01T10:00:00Z",
            "score": 60,
        },
        {
            "eleve_id": ELEVE_ID,
            "experience_id": "titrage",
            "debut_le": "2026-12-03T10:00:00Z",
            "score": 90,
        },
    ]

    reponse = client_comptes.get(
        "/ministere/rapports",
        params={"date_debut": "2026-12-01", "date_fin": "2026-12-01"},
        headers={"Authorization": "Bearer jeton_ministere"},
    )

    assert reponse.status_code == 200, reponse.text
    assert reponse.json() == [
        {
            "etablissement_id": ETAB,
            "nom_etablissement": "Lycée de test",
            "matiere": "chimie",
            "nombre_tentatives": 1,
            "score_moyen": 60,
        }
    ]


def test_compte_desactive_est_refuse_par_les_routes(client, base):
    profil = next(
        ligne
        for ligne in base.tables["profil"]
        if ligne["role"] == "eleve"
    )
    profil["actif"] = False

    reponse = client.get(
        "/experiences",
        headers={"Authorization": "Bearer jeton_eleve"},
    )

    verifier_erreur(reponse, 403, "acces_refuse")


def test_compte_est_refuse_si_son_etablissement_est_desactive(client, base):
    base.tables["etablissement"][0]["actif"] = False

    reponse = client.get(
        "/experiences",
        headers={"Authorization": "Bearer jeton_eleve"},
    )

    verifier_erreur(reponse, 403, "acces_refuse")


def test_liste_eleves_etablissement_isole_les_compteurs(
    client_comptes, service_db
):
    _ajouter_eleve(service_db)
    autre_eleve = "10000000-0000-4000-8000-000000000099"
    service_db.tables["profil"].append(
        {
            "id": autre_eleve,
            "role": "eleve",
            "etablissement_id": ETAB_AUTRE,
            "nom_complet": "Autre élève",
            "identifiant": "EDU-AUTRE",
            "actif": True,
        }
    )
    service_db.tables["classe"] = [
        {
            "id": "30000000-0000-4000-8000-000000000099",
            "etablissement_id": ETAB,
            "enseignant_id": "10000000-0000-4000-8000-000000000002",
            "nom": "Terminale D",
            "niveau": "terminale",
        }
    ]
    service_db.tables["inscription"] = [
        {"classe_id": "30000000-0000-4000-8000-000000000099", "eleve_id": ELEVE_ID}
    ]
    service_db.tables["tentative"] = [
        {
            "id": "40000000-0000-4000-8000-000000000001",
            "eleve_id": ELEVE_ID,
            "experience_id": "titrage",
            "classe_id": "30000000-0000-4000-8000-000000000099",
            "debut_le": "2026-12-03T10:00:00Z",
            "fin_le": "2026-12-03T10:10:00Z",
            "score": 80,
        }
    ]

    reponse = client_comptes.get(
        f"/etablissements/{ETAB}/eleves",
        headers={"Authorization": "Bearer jeton_ministere"},
    )

    assert reponse.status_code == 200, reponse.text
    assert reponse.json()["total"] == 1
    eleve = reponse.json()["elements"][0]
    assert eleve["nom_complet"] == "Awa Test"
    assert eleve["classes"] == ["Terminale D"]
    assert eleve["simulations_realisees"] == 1
    assert eleve["jours_activite"] == 1
    assert not any(
        appel[0] == "insert" and appel[1] == "journal_acces_eleve"
        for appel in service_db.appels
    )


def test_usage_etablissement_compte_les_tentatives_par_jour(
    client_comptes, service_db
):
    _ajouter_eleve(service_db)
    service_db.tables["classe"] = [
        {
            "id": "30000000-0000-4000-8000-000000000099",
            "etablissement_id": ETAB,
            "enseignant_id": "10000000-0000-4000-8000-000000000002",
            "nom": "Terminale D",
            "niveau": "terminale",
        }
    ]
    service_db.tables["tentative"] = [
        {
            "id": "40000000-0000-4000-8000-000000000001",
            "eleve_id": ELEVE_ID,
            "experience_id": "titrage",
            "classe_id": "30000000-0000-4000-8000-000000000099",
            "debut_le": datetime.now(timezone.utc).isoformat(),
            "fin_le": datetime.now(timezone.utc).isoformat(),
            "score": 75,
        }
    ]

    reponse = client_comptes.get(
        f"/etablissements/{ETAB}/usage",
        params={"granularity": "jour", "jours": 30},
        headers={"Authorization": "Bearer jeton_ministere"},
    )

    assert reponse.status_code == 200, reponse.text
    corps = reponse.json()
    assert corps["simulations_realisees"] == 1
    assert sum(jour["nombre_tentatives"] for jour in corps["par_jour_semaine"]) == 1
    assert len(corps["par_classe"]) == 1
    assert corps["par_classe"][0]["simulations_realisees"] == 1


def test_route_detail_refuse_eleve_et_enseignant(client_comptes):
    reponse_eleve = client_comptes.get(
        f"/etablissements/{ETAB}/eleves",
        headers={"Authorization": "Bearer jeton_eleve"},
    )
    reponse_enseignant = client_comptes.get(
        f"/etablissements/{ETAB}/usage",
        headers={"Authorization": "Bearer jeton_enseignant"},
    )
    reponse_etablissement = client_comptes.get(
        f"/etablissements/{ETAB}/enseignants",
        headers={"Authorization": "Bearer jeton_etablissement"},
    )
    verifier_erreur(reponse_eleve, 403, "acces_refuse")
    verifier_erreur(reponse_enseignant, 403, "acces_refuse")
    verifier_erreur(reponse_etablissement, 403, "acces_refuse")


def test_etablissement_ne_voit_que_ses_eleves(client_comptes, service_db):
    _ajouter_eleve(service_db)
    service_db.tables["profil"].append(
        {
            "id": "10000000-0000-4000-8000-000000000099",
            "role": "eleve",
            "etablissement_id": ETAB_AUTRE,
            "nom_complet": "Kofi Autre",
            "identifiant": "EDU-AUTRE",
            "actif": True,
        }
    )

    reponse = client_comptes.get(
        "/mon-etablissement/eleves",
        headers={"Authorization": "Bearer jeton_etablissement"},
    )

    assert reponse.status_code == 200, reponse.text
    noms = [item["nom_complet"] for item in reponse.json()["elements"]]
    assert noms == ["Awa Test"]


def test_tentative_sans_fin_compte_comme_simulation(client_comptes, service_db):
    _ajouter_eleve(service_db)
    maintenant = datetime.now(timezone.utc).isoformat()
    service_db.tables["tentative"] = [
        {
            "id": "40000000-0000-4000-8000-000000000001",
            "eleve_id": ELEVE_ID,
            "experience_id": "titrage",
            "classe_id": None,
            "debut_le": maintenant,
            "fin_le": None,
            "score": None,
        },
        {
            "id": "40000000-0000-4000-8000-000000000002",
            "eleve_id": ELEVE_ID,
            "experience_id": "titrage",
            "classe_id": None,
            "debut_le": maintenant,
            "fin_le": maintenant,
            "score": 40,
        },
    ]

    reponse = client_comptes.get(
        f"/etablissements/{ETAB}/eleves",
        headers={"Authorization": "Bearer jeton_ministere"},
    )
    assert reponse.status_code == 200, reponse.text
    assert reponse.json()["elements"][0]["simulations_realisees"] == 2

    usage = client_comptes.get(
        f"/etablissements/{ETAB}/usage",
        params={"granularity": "jour", "jours": 7},
        headers={"Authorization": "Bearer jeton_ministere"},
    )
    assert usage.status_code == 200, usage.text
    corps = usage.json()
    assert corps["simulations_realisees"] == 2
    assert sum(jour["nombre_tentatives"] for jour in corps["par_jour_semaine"]) == 2
