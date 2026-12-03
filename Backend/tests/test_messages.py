from tests.conftest import CLASSE_ID, ETAB, UTILISATEURS, entetes, nouvel_uuid, verifier_erreur


def _preparer_messagerie(base, service_db):
    autre_etab = nouvel_uuid()
    autre_eleve = nouvel_uuid()
    eleve_externe = nouvel_uuid()
    prof_externe = nouvel_uuid()
    service_db.tables["classe"] = [
        {"id": CLASSE_ID, "etablissement_id": ETAB, "enseignant_id": UTILISATEURS["enseignant"], "nom": "Tle D", "niveau": "terminale"}
    ]
    service_db.tables["inscription"] = [
        {"classe_id": CLASSE_ID, "eleve_id": UTILISATEURS["eleve"]},
    ]
    service_db.tables["profil"] = [
        {"id": UTILISATEURS["enseignant"], "etablissement_id": ETAB, "role": "enseignant", "nom_complet": "Prof Physique", "actif": True},
        {"id": UTILISATEURS["eleve"], "etablissement_id": ETAB, "role": "eleve", "nom_complet": "Koffi A.", "actif": True},
        {"id": UTILISATEURS["etablissement"], "etablissement_id": ETAB, "role": "etablissement", "nom_complet": "Proviseur", "actif": True},
        {"id": autre_eleve, "etablissement_id": ETAB, "role": "eleve", "nom_complet": "Camarade Sans Classe", "actif": True},
        {"id": eleve_externe, "etablissement_id": autre_etab, "role": "eleve", "nom_complet": "Élève Externe", "actif": True},
        {"id": prof_externe, "etablissement_id": autre_etab, "role": "enseignant", "nom_complet": "Prof Externe", "actif": True},
    ]
    base.ajouter(
        "profil",
        {"id": autre_eleve, "role": "eleve", "etablissement_id": ETAB, "nom_complet": "Camarade", "identifiant": "EDU-C", "actif": True},
        {"id": eleve_externe, "role": "eleve", "etablissement_id": autre_etab, "nom_complet": "Externe", "identifiant": "EDU-E", "actif": True},
    )
    base.ajouter("etablissement", {"id": autre_etab, "nom": "Lycée Externe", "actif": True})
    base.jetons["jeton_autre_eleve"] = {"id": autre_eleve}
    base.jetons["jeton_eleve_externe"] = {"id": eleve_externe}
    return autre_eleve, eleve_externe, prof_externe


def test_messagerie_annonce_classe_et_protection_mineurs(client_comptes, base, service_db):
    autre_eleve, eleve_externe, prof_externe = _preparer_messagerie(base, service_db)

    # Le ministère est refusé sur toutes les routes de messagerie
    for chemin in (
        "/messages/non-lus",
        "/messages/conversations",
        "/etablissement/messages/conversations",
        "/etablissement/messages/journal",
    ):
        verifier_erreur(client_comptes.get(chemin, headers=entetes("ministere")), 403, "acces_refuse")

    # Enseignant crée une annonce pour sa classe
    r_annonce = client_comptes.post(
        "/messages/conversations",
        json={
            "destinataire_type": "classe",
            "classe_id": CLASSE_ID,
            "titre": "Devoir de lundi",
            "message_initial": "Révisez le chapitre sur les dosages.",
        },
        headers=entetes("enseignant"),
    )
    assert r_annonce.status_code == 201, r_annonce.text
    conv_classe = r_annonce.json()

    # L'élève de la classe voit 1 message non lu, le lit, puis le compteur repasse à 0
    assert client_comptes.get("/messages/non-lus", headers=entetes("eleve")).json() == {"total_non_lus": 1}
    r_msgs = client_comptes.get(
        f"/messages/conversations/{conv_classe['id']}", headers=entetes("eleve")
    )
    assert r_msgs.status_code == 200
    assert len(r_msgs.json()["elements"]) == 1
    assert client_comptes.get("/messages/non-lus", headers=entetes("eleve")).json() == {"total_non_lus": 0}

    # Un élève ne peut PAS répondre dans une annonce de classe (évite les échanges entre élèves)
    verifier_erreur(
        client_comptes.post(
            f"/messages/conversations/{conv_classe['id']}/messages",
            json={"contenu": "Salut les amis !"},
            headers=entetes("eleve"),
        ),
        403,
        "acces_refuse",
    )

    # Un élève ne peut PAS envoyer une annonce à une classe ni écrire à un autre élève ni à un prof externe
    verifier_erreur(
        client_comptes.post(
            "/messages/conversations",
            json={"destinataire_type": "classe", "classe_id": CLASSE_ID},
            headers=entetes("eleve"),
        ),
        403,
        "acces_refuse",
    )
    verifier_erreur(
        client_comptes.post(
            "/messages/conversations",
            json={"destinataire_type": "eleve", "enseignant_id": autre_eleve},
            headers=entetes("eleve"),
        ),
        403,
        "acces_refuse",
    )
    verifier_erreur(
        client_comptes.post(
            "/messages/conversations",
            json={"destinataire_type": "eleve", "enseignant_id": prof_externe},
            headers=entetes("eleve"),
        ),
        403,
        "acces_refuse",
    )

    # L'enseignant ne peut pas écrire à un élève hors de ses classes ni externe
    verifier_erreur(
        client_comptes.post(
            "/messages/conversations",
            json={"destinataire_type": "eleve", "eleve_id": autre_eleve},
            headers=entetes("enseignant"),
        ),
        403,
        "acces_refuse",
    )
    verifier_erreur(
        client_comptes.post(
            "/messages/conversations",
            json={"destinataire_type": "eleve", "eleve_id": eleve_externe},
            headers=entetes("enseignant"),
        ),
        403,
        "acces_refuse",
    )


def test_messagerie_tete_a_tete_et_consultation_journalisee_etablissement(client_comptes, base, service_db):
    _preparer_messagerie(base, service_db)

    # L'élève peut initier une conversation avec son propre enseignant
    r_ens = client_comptes.get("/eleve/enseignants", headers=entetes("eleve"))
    assert r_ens.status_code == 200
    assert len(r_ens.json()) == 1

    r_conv = client_comptes.post(
        "/messages/conversations",
        json={
            "destinataire_type": "eleve",
            "enseignant_id": UTILISATEURS["enseignant"],
            "titre": "Question sur la consigne",
            "message_initial": "Bonjour monsieur, quelle pipette utiliser ?",
        },
        headers=entetes("eleve"),
    )
    assert r_conv.status_code == 201, r_conv.text
    conv_id = r_conv.json()["id"]

    # Enseignant répond
    r_rep = client_comptes.post(
        f"/messages/conversations/{conv_id}/messages",
        json={"contenu": "Utilise la pipette jaugée de 20 mL."},
        headers=entetes("enseignant"),
    )
    assert r_rep.status_code == 201

    # L'établissement liste les conversations (sans journalisation) puis en consulte une (journalisation obligatoire)
    r_etab_list = client_comptes.get(
        "/etablissement/messages/conversations", headers=entetes("etablissement")
    )
    assert r_etab_list.status_code == 200
    assert r_etab_list.json()["total"] == 1
    assert service_db.tables.get("journal_consultation_message", []) == []

    # Si l'écriture dans le journal échoue, les messages ne sont jamais renvoyés
    service_db.echouer_journal_messages = True
    verifier_erreur(
        client_comptes.get(
            f"/etablissement/messages/conversations/{conv_id}",
            headers=entetes("etablissement"),
        ),
        502,
        "base_indisponible",
    )
    service_db.echouer_journal_messages = False

    r_etab_detail = client_comptes.get(
        f"/etablissement/messages/conversations/{conv_id}",
        headers=entetes("etablissement"),
    )
    assert r_etab_detail.status_code == 200
    assert len(r_etab_detail.json()["elements"]) == 2
    assert len(service_db.tables["journal_consultation_message"]) == 1

    r_journal = client_comptes.get(
        "/etablissement/messages/journal", headers=entetes("etablissement")
    )
    assert r_journal.status_code == 200
    assert r_journal.json()["total"] == 1
    assert r_journal.json()["elements"][0]["consulte_par_nom"] == "Proviseur"


def test_messagerie_longueur_max_et_limiteur_debit(client_comptes, base, service_db):
    _preparer_messagerie(base, service_db)
    conv = client_comptes.post(
        "/messages/conversations",
        json={"destinataire_type": "eleve", "eleve_id": UTILISATEURS["eleve"]},
        headers=entetes("enseignant"),
    ).json()

    verifier_erreur(
        client_comptes.post(
            f"/messages/conversations/{conv['id']}/messages",
            json={"contenu": "a" * 2001},
            headers=entetes("enseignant"),
        ),
        422,
        "donnees_invalides",
    )

    for i in range(19):
        r = client_comptes.post(
            f"/messages/conversations/{conv['id']}/messages",
            json={"contenu": f"Message {i}"},
            headers=entetes("enseignant"),
        )
        assert r.status_code == 201

    verifier_erreur(
        client_comptes.post(
            f"/messages/conversations/{conv['id']}/messages",
            json={"contenu": "Message de trop"},
            headers=entetes("enseignant"),
        ),
        429,
        "limite_depassee",
    )
