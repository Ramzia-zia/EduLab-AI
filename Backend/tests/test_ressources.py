import io
import zipfile

from app.config import QUOTA_ENSEIGNANT_OCTETS, TAILLE_MAX_FICHIER_OCTETS
from tests.conftest import CLASSE_ID, ETAB, EXPERIENCE_ID, UTILISATEURS, entetes, nouvel_uuid, verifier_erreur


def _zip_ooxml(dossier: str) -> bytes:
    tampon = io.BytesIO()
    with zipfile.ZipFile(tampon, "w") as archive:
        archive.writestr("[Content_Types].xml", "<Types></Types>")
        archive.writestr(f"{dossier}/document.xml", "<doc/>")
    return tampon.getvalue()


def _preparer_classes(base, service_db):
    service_db.tables = base.tables
    autre_classe = nouvel_uuid()
    autre_etab = nouvel_uuid()
    autre_enseignant = nouvel_uuid()
    autre_eleve = nouvel_uuid()
    base.ajouter(
        "classe",
        {"id": CLASSE_ID, "etablissement_id": ETAB, "enseignant_id": UTILISATEURS["enseignant"], "nom": "Tle D", "niveau": "terminale"},
        {"id": autre_classe, "etablissement_id": ETAB, "enseignant_id": autre_enseignant, "nom": "1ere C", "niveau": "premiere"},
    )
    base.ajouter("inscription", {"classe_id": CLASSE_ID, "eleve_id": UTILISATEURS["eleve"]})
    base.ajouter(
        "profil",
        {"id": autre_eleve, "role": "eleve", "etablissement_id": autre_etab, "nom_complet": "Externe", "identifiant": "EDU-EXT", "actif": True},
        {"id": autre_enseignant, "role": "enseignant", "etablissement_id": ETAB, "nom_complet": "Autre Prof", "identifiant": "EDU-P2", "actif": True},
    )
    for profil in base.tables["profil"]:
        if profil["id"] == UTILISATEURS["enseignant"]:
            profil["nom_complet"] = "Prof Chimie"
        elif profil["id"] == UTILISATEURS["eleve"]:
            profil["nom_complet"] = "Amina K."
    base.ajouter("etablissement", {"id": autre_etab, "nom": "Lycée B", "actif": True})
    base.jetons["jeton_eleve_externe"] = {"id": autre_eleve}
    base.jetons["jeton_autre_prof"] = {"id": autre_enseignant}
    return autre_classe, autre_eleve


def test_dossiers_crud_et_roles(client_comptes, base, service_db):
    _preparer_classes(base, service_db)
    for role in ("eleve", "etablissement", "ministere"):
        verifier_erreur(client_comptes.get("/ressources/dossiers", headers=entetes(role)), 403, "acces_refuse")
        verifier_erreur(
            client_comptes.post("/ressources/dossiers", json={"nom": "Chapitre 1"}, headers=entetes(role)),
            403,
            "acces_refuse",
        )

    r_create = client_comptes.post(
        "/ressources/dossiers",
        json={"nom": "Chapitre 1 : Dosages", "ordre": 1},
        headers=entetes("enseignant"),
    )
    assert r_create.status_code == 201, r_create.text
    dossier = r_create.json()
    assert dossier["nom"] == "Chapitre 1 : Dosages"

    r_list = client_comptes.get("/ressources/dossiers", headers=entetes("enseignant"))
    assert r_list.status_code == 200
    assert r_list.json()["total"] == 1

    r_patch = client_comptes.patch(
        f"/ressources/dossiers/{dossier['id']}",
        json={"nom": "Chapitre 1 : Titrages"},
        headers=entetes("enseignant"),
    )
    assert r_patch.status_code == 200
    assert r_patch.json()["nom"] == "Chapitre 1 : Titrages"

    # Un autre enseignant ne peut ni modifier ni supprimer
    verifier_erreur(
        client_comptes.patch(
            f"/ressources/dossiers/{dossier['id']}",
            json={"nom": "Pirate"},
            headers={"Authorization": "Bearer jeton_autre_prof"},
        ),
        404,
        "introuvable",
    )

    r_del = client_comptes.delete(f"/ressources/dossiers/{dossier['id']}", headers=entetes("enseignant"))
    assert r_del.status_code == 200
    assert r_del.json() == {"etat": "supprime"}


def test_cours_et_exercices_ciblage_et_isolation_eleve(client_comptes, base, service_db):
    autre_classe, _ = _preparer_classes(base, service_db)
    dossier = client_comptes.post(
        "/ressources/dossiers", json={"nom": "Chapitre 2"}, headers=entetes("enseignant")
    ).json()

    # Impossible de cibler une classe d'un autre enseignant
    verifier_erreur(
        client_comptes.post(
            "/ressources",
            json={"type": "cours", "titre": "Cours interdit", "classe_ids": [autre_classe]},
            headers=entetes("enseignant"),
        ),
        403,
        "acces_refuse",
    )

    r_cours = client_comptes.post(
        "/ressources",
        json={
            "type": "cours",
            "titre": "Introduction aux dosages",
            "dossier_id": dossier["id"],
            "classe_ids": [CLASSE_ID],
        },
        headers=entetes("enseignant"),
    )
    assert r_cours.status_code == 201, r_cours.text
    cours = r_cours.json()
    assert cours["dossier_nom"] == "Chapitre 2"
    assert [c["id"] for c in cours["classes"]] == [CLASSE_ID]

    r_exo = client_comptes.post(
        "/ressources",
        json={
            "type": "exercice",
            "titre": "TP Dosage acide-base",
            "consigne": "Réaliser le dosage jusqu'à l'équivalence.",
            "date_limite": "2026-12-20T18:00:00Z",
            "dossier_id": dossier["id"],
            "experience_id": EXPERIENCE_ID,
            "classe_ids": [CLASSE_ID],
        },
        headers=entetes("enseignant"),
    )
    assert r_exo.status_code == 201, r_exo.text
    exo = r_exo.json()
    assert exo["experience_id"] == EXPERIENCE_ID

    # Déplacer l'exercice hors du dossier (dossier_id=null)
    r_deplace = client_comptes.patch(
        f"/ressources/{exo['id']}",
        json={"dossier_id": None, "titre": "TP Dosage modifié"},
        headers=entetes("enseignant"),
    )
    assert r_deplace.status_code == 200
    assert r_deplace.json()["dossier_id"] is None
    assert r_deplace.json()["titre"] == "TP Dosage modifié"

    # L'élève inscrit voit les ressources de sa classe, un élève externe ne voit rien
    r_eleve = client_comptes.get("/eleve/ressources", headers=entetes("eleve"))
    assert r_eleve.status_code == 200, r_eleve.text
    assert r_eleve.json()["total"] == 2
    assert r_eleve.json()["elements"][0]["enseignant_nom"] == "Prof Chimie"

    r_externe = client_comptes.get("/eleve/ressources", headers={"Authorization": "Bearer jeton_eleve_externe"})
    assert r_externe.status_code == 200
    assert r_externe.json()["total"] == 0

    # Filtre exercice
    r_filtre = client_comptes.get("/ressources?type=exercice", headers=entetes("enseignant"))
    assert r_filtre.status_code == 200
    assert r_filtre.json()["total"] == 1


def test_televersement_fichiers_validation_reelle_taille_quota_et_url_signee(client_comptes, base, service_db):
    _preparer_classes(base, service_db)
    ressource = client_comptes.post(
        "/ressources",
        json={"type": "cours", "titre": "Support PDF", "classe_ids": [CLASSE_ID]},
        headers=entetes("enseignant"),
    ).json()
    rid = ressource["id"]

    # 1. Extension interdite
    verifier_erreur(
        client_comptes.post(
            f"/ressources/{rid}/fichiers?nom_fichier=virus.exe",
            content=b"MZ\x90\x00",
            headers=entetes("enseignant"),
        ),
        422,
        "donnees_invalides",
    )

    # 2. Extension falsifiée (.pdf contenant du HTML)
    verifier_erreur(
        client_comptes.post(
            f"/ressources/{rid}/fichiers?nom_fichier=piege.pdf",
            content=b"<html><script>alert(1)</script></html>",
            headers=entetes("enseignant"),
        ),
        422,
        "donnees_invalides",
    )

    # 3. Fichier trop volumineux (> 10 Mo)
    verifier_erreur(
        client_comptes.post(
            f"/ressources/{rid}/fichiers?nom_fichier=gros.pdf",
            content=b"%PDF-" + b"0" * TAILLE_MAX_FICHIER_OCTETS,
            headers=entetes("enseignant"),
        ),
        413,
        "corps_trop_gros",
    )

    # 4. Fichiers valides (PDF, PNG, DOCX, PPTX)
    r_pdf = client_comptes.post(
        f"/ressources/{rid}/fichiers?nom_fichier=C:\\fakepath\\cours_ch1.pdf",
        content=b"%PDF-1.7\ncontenu",
        headers=entetes("enseignant"),
    )
    assert r_pdf.status_code == 201, r_pdf.text
    fichier_pdf = r_pdf.json()
    assert fichier_pdf["nom_original"] == "cours_ch1.pdf"
    assert fichier_pdf["type_mime"] == "application/pdf"

    r_png = client_comptes.post(
        f"/ressources/{rid}/fichiers?nom_fichier=schema.png",
        content=b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR",
        headers=entetes("enseignant"),
    )
    assert r_png.status_code == 201, r_png.text

    r_docx = client_comptes.post(
        f"/ressources/{rid}/fichiers?nom_fichier=fiche.docx",
        content=_zip_ooxml("word"),
        headers=entetes("enseignant"),
    )
    assert r_docx.status_code == 201, r_docx.text

    r_pptx = client_comptes.post(
        f"/ressources/{rid}/fichiers?nom_fichier=slides.pptx",
        content=_zip_ooxml("ppt"),
        headers=entetes("enseignant"),
    )
    assert r_pptx.status_code == 201, r_pptx.text

    # 5. URL signée : autorisée pour enseignant auteur et élève de la classe ciblée ; refusée aux autres
    r_url_ens = client_comptes.get(
        f"/ressources/fichiers/{fichier_pdf['id']}/url", headers=entetes("enseignant")
    )
    assert r_url_ens.status_code == 200
    assert "sign/" in r_url_ens.json()["url"]
    assert r_url_ens.json()["expire_dans_s"] == 300

    r_url_eleve = client_comptes.get(
        f"/ressources/fichiers/{fichier_pdf['id']}/url", headers=entetes("eleve")
    )
    assert r_url_eleve.status_code == 200

    verifier_erreur(
        client_comptes.get(
            f"/ressources/fichiers/{fichier_pdf['id']}/url",
            headers={"Authorization": "Bearer jeton_eleve_externe"},
        ),
        403,
        "acces_refuse",
    )
    verifier_erreur(
        client_comptes.get(
            f"/ressources/fichiers/{fichier_pdf['id']}/url",
            headers=entetes("ministere"),
        ),
        403,
        "acces_refuse",
    )

    # 6. Quota dépassé
    service_db.tables["fichier_ressource"].append(
        {
            "id": nouvel_uuid(),
            "ressource_id": rid,
            "etablissement_id": ETAB,
            "enseignant_id": UTILISATEURS["enseignant"],
            "nom_stockage": "fake/key.pdf",
            "nom_original": "ancien.pdf",
            "type_mime": "application/pdf",
            "taille_octets": QUOTA_ENSEIGNANT_OCTETS - 5,
        }
    )
    corps_quota = verifier_erreur(
        client_comptes.post(
            f"/ressources/{rid}/fichiers?nom_fichier=trop_quota.pdf",
            content=b"%PDF-1.4\n123456",
            headers=entetes("enseignant"),
        ),
        422,
        "donnees_invalides",
    )
    assert corps_quota["details"]["raison"] == "quota_depasse"

    # 7. Suppression de la ressource nettoie le stockage
    r_del = client_comptes.delete(f"/ressources/{rid}", headers=entetes("enseignant"))
    assert r_del.status_code == 200
    assert service_db.stockage == {}
