from tests.conftest import CLASSE_ID, ETAB, EXPERIENCE_ID, UTILISATEURS, entetes, nouvel_uuid, verifier_erreur


def test_experiences_ouvertes_par_classe_et_isolation(client, base):
    autre_classe = nouvel_uuid()
    autre_prof = nouvel_uuid()
    autre_eleve = nouvel_uuid()
    base.ajouter(
        "classe",
        {"id": CLASSE_ID, "etablissement_id": ETAB, "enseignant_id": UTILISATEURS["enseignant"], "nom": "Tle D", "niveau": "terminale"},
        {"id": autre_classe, "etablissement_id": ETAB, "enseignant_id": autre_prof, "nom": "1ere S", "niveau": "premiere"},
    )
    base.ajouter("inscription", {"classe_id": CLASSE_ID, "eleve_id": UTILISATEURS["eleve"]})
    base.ajouter(
        "profil",
        {"id": autre_eleve, "role": "eleve", "etablissement_id": ETAB, "nom_complet": "Autre élève", "identifiant": "EDU-A", "actif": True},
    )
    base.jetons["jeton_autre_eleve"] = {"id": autre_eleve}

    # Un élève ou le ministère ne peut pas ouvrir une expérience
    for role in ("eleve", "etablissement", "ministere"):
        verifier_erreur(
            client.post(
                "/experiences/ouvertes",
                json={"experience_id": EXPERIENCE_ID, "classe_id": CLASSE_ID},
                headers=entetes(role),
            ),
            403,
            "acces_refuse",
        )

    # Un enseignant ne peut pas ouvrir pour la classe d'un autre enseignant
    verifier_erreur(
        client.post(
            "/experiences/ouvertes",
            json={"experience_id": EXPERIENCE_ID, "classe_id": autre_classe},
            headers=entetes("enseignant"),
        ),
        404,
        "introuvable",
    )

    # Ouverture valide pour sa classe
    r_open = client.post(
        "/experiences/ouvertes",
        json={"experience_id": EXPERIENCE_ID, "classe_id": CLASSE_ID},
        headers=entetes("enseignant"),
    )
    assert r_open.status_code == 201, r_open.text
    assert r_open.json()["experience_id"] == EXPERIENCE_ID
    assert r_open.json()["classe_nom"] == "Tle D"

    # Aucune tentative n'a été créée par l'ouverture/démonstration
    assert base.tables.get("tentative", []) == []

    # L'élève inscrit dans la classe voit l'expérience ouverte ; l'autre élève non inscrit ne la voit pas
    r_eleve = client.get("/experiences/ouvertes", headers=entetes("eleve"))
    assert r_eleve.status_code == 200
    assert [x["experience_id"] for x in r_eleve.json()] == [EXPERIENCE_ID]

    r_autre = client.get("/experiences/ouvertes", headers={"Authorization": "Bearer jeton_autre_eleve"})
    assert r_autre.status_code == 200
    assert r_autre.json() == []

    # L'enseignant ferme l'expérience pour la classe
    r_close = client.delete(
        f"/experiences/ouvertes/{CLASSE_ID}/{EXPERIENCE_ID}",
        headers=entetes("enseignant"),
    )
    assert r_close.status_code == 200
    assert r_close.json() == {"etat": "fermee"}
    assert client.get("/experiences/ouvertes", headers=entetes("eleve")).json() == []


def test_enseignant_ne_cree_pas_de_tentative(client):
    verifier_erreur(
        client.post(
            "/tentatives",
            json={
                "id": nouvel_uuid(),
                "experience_id": EXPERIENCE_ID,
                "debut_le": "2026-12-03T10:00:00Z",
            },
            headers=entetes("enseignant"),
        ),
        403,
        "acces_refuse",
    )
