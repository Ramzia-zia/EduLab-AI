from collections import Counter, defaultdict
from datetime import datetime, timezone
from statistics import mean
from typing import Any
from uuid import UUID

from fastapi import APIRouter, Depends

from app.auth import Utilisateur, exige
from app.colonnes import CLASSE
from app.db import BaseDeDonnees, SupabaseServiceClient, select_tout
from app.dependances import get_db, get_service_db
from app.erreurs import ErreurApi
from app.routers.reponses import erreurs
from app.schemas.classes import (
    BilanClasse,
    ClasseEnteteResultat,
    ClasseResume,
    EleveClasseResume,
    ErreurFrequenteClasse,
    ResultatEleveClasse,
    ResultatsClasse,
)
from app.services.bilans import calculer_bilan

router = APIRouter(prefix="/classes", tags=["classes"])


async def _verifier_classe_accessible(
    db: BaseDeDonnees,
    utilisateur: Utilisateur,
    classe_id: UUID,
) -> dict[str, Any]:
    classes = await db.select(
        utilisateur.jeton,
        "classe",
        {
            "id": f"eq.{classe_id}",
            "select": "id,etablissement_id,enseignant_id,nom,niveau",
            "limit": "1",
        },
    )
    if not classes:
        raise ErreurApi(404, "introuvable", "Classe introuvable.")
    classe = classes[0]
    if utilisateur.role == "enseignant" and str(classe["enseignant_id"]) != utilisateur.id:
        raise ErreurApi(403, "acces_refuse", "Cette classe ne t'est pas rattachée.")
    if (
        utilisateur.etablissement_id is not None
        and str(classe["etablissement_id"]) != utilisateur.etablissement_id
    ):
        raise ErreurApi(403, "acces_refuse", "Cette classe appartient à un autre établissement.")
    return classe


def _instant_utc(valeur: Any) -> datetime:
    instant = datetime.fromisoformat(str(valeur).replace("Z", "+00:00"))
    if instant.tzinfo is None:
        return instant.replace(tzinfo=timezone.utc)
    return instant.astimezone(timezone.utc)


@router.get(
    "",
    response_model=list[ClasseResume],
    summary="Lister les classes",
    description="Rôles : enseignant (ses classes), etablissement (les classes de l'établissement).",
    responses=erreurs(401, 403, 502, 503),
)
async def lister_classes(
    utilisateur: Utilisateur = Depends(exige("enseignant", "etablissement")),
    db: BaseDeDonnees = Depends(get_db),
):
    filtres = {"select": CLASSE, "order": "nom.asc,id.asc"}
    if utilisateur.role == "enseignant":
        filtres["enseignant_id"] = f"eq.{utilisateur.id}"
    if utilisateur.etablissement_id is not None:
        filtres["etablissement_id"] = f"eq.{utilisateur.etablissement_id}"
    return await select_tout(db, utilisateur.jeton, "classe", filtres)


@router.get(
    "/{classe_id}/bilan",
    response_model=BilanClasse,
    summary="Bilan d'une classe",
    description="Rôles : enseignant, etablissement. Nombre d'élèves, de tentatives et score moyen, par expérience.",
    responses=erreurs(401, 403, 404, 422, 502, 503),
)
async def bilan_classe(
    classe_id: UUID,
    utilisateur: Utilisateur = Depends(exige("enseignant", "etablissement")),
    db: BaseDeDonnees = Depends(get_db),
):
    await _verifier_classe_accessible(db, utilisateur, classe_id)
    inscriptions = await select_tout(
        db,
        utilisateur.jeton,
        "inscription",
        {
            "classe_id": f"eq.{classe_id}",
            "select": "eleve_id",
            "order": "classe_id.asc,eleve_id.asc",
        },
    )
    tentatives = await select_tout(
        db,
        utilisateur.jeton,
        "tentative",
        {"classe_id": f"eq.{classe_id}", "select": "id,experience_id,fin_le,score", "order": "id.asc"},
    )
    experiences = await select_tout(
        db, utilisateur.jeton, "experience", {"select": "id,titre,matiere", "order": "id.asc"}
    )
    details_experiences = {
        str(ligne["id"]): {"titre": ligne["titre"], "matiere": ligne["matiere"]}
        for ligne in experiences
    }
    return calculer_bilan(str(classe_id), len(inscriptions), tentatives, details_experiences)


@router.get(
    "/{classe_id}/resultats",
    response_model=ResultatsClasse,
    summary="Résultats détaillés des élèves d'une classe",
    description="Rôles : enseignant (ses classes uniquement), etablissement (son établissement). Retourne les statistiques par élève et les erreurs fréquentes.",
    responses=erreurs(401, 403, 404, 422, 502, 503),
)
async def resultats_classe(
    classe_id: UUID,
    utilisateur: Utilisateur = Depends(exige("enseignant", "etablissement")),
    db: BaseDeDonnees = Depends(get_db),
    service_db: SupabaseServiceClient = Depends(get_service_db),
):
    classe = await _verifier_classe_accessible(db, utilisateur, classe_id)
    inscriptions = await select_tout(
        db,
        utilisateur.jeton,
        "inscription",
        {
            "classe_id": f"eq.{classe_id}",
            "select": "eleve_id",
            "order": "classe_id.asc,eleve_id.asc",
        },
    )
    eleve_ids = [str(item["eleve_id"]) for item in inscriptions]
    if not eleve_ids:
        return ResultatsClasse(
            classe=ClasseEnteteResultat(id=classe["id"], nom=classe["nom"], niveau=classe["niveau"]),
            eleves=[],
            erreurs_frequentes=[],
        )

    profils = await service_db.select_tout(
        "profil",
        {
            "id": f"in.({','.join(eleve_ids)})",
            "etablissement_id": f"eq.{classe['etablissement_id']}",
            "role": "eq.eleve",
            "select": "id,nom_complet",
            "order": "nom_complet.asc,id.asc",
        },
    )
    tentatives = await select_tout(
        db,
        utilisateur.jeton,
        "tentative",
        {
            "classe_id": f"eq.{classe_id}",
            "select": "id,eleve_id,debut_le,fin_le,score,resultat",
            "order": "id.asc",
        },
    )

    par_eleve: dict[str, list[dict[str, Any]]] = defaultdict(list)
    compteur_erreurs: Counter[str] = Counter()
    for tentative in tentatives:
        par_eleve[str(tentative["eleve_id"])].append(tentative)
        res = tentative.get("resultat")
        if isinstance(res, dict):
            erreurs_liste = res.get("erreurs")
            if isinstance(erreurs_liste, list):
                for code in erreurs_liste:
                    if isinstance(code, str) and code.strip():
                        compteur_erreurs[code.strip()] += 1

    eleves_resultats: list[ResultatEleveClasse] = []
    for profil in profils:
        pid = str(profil["id"])
        lignes = par_eleve.get(pid, [])
        terminees = [l for l in lignes if l.get("fin_le") is not None]
        scores = [float(l["score"]) for l in lignes if l.get("score") is not None]
        dates = [
            _instant_utc(l.get("fin_le") or l["debut_le"])
            for l in lignes
            if l.get("fin_le") or l.get("debut_le")
        ]
        eleves_resultats.append(
            ResultatEleveClasse(
                profil_id=profil["id"],
                nom=profil["nom_complet"],
                experiences_faites=len(terminees),
                score_moyen=round(mean(scores), 2) if scores else None,
                derniere_activite=max(dates) if dates else None,
            )
        )

    return ResultatsClasse(
        classe=ClasseEnteteResultat(id=classe["id"], nom=classe["nom"], niveau=classe["niveau"]),
        eleves=eleves_resultats,
        erreurs_frequentes=[
            ErreurFrequenteClasse(code=code, nb=nb)
            for code, nb in compteur_erreurs.most_common(10)
        ],
    )


@router.get(
    "/{classe_id}/eleves",
    response_model=list[EleveClasseResume],
    summary="Lister les élèves inscrits dans une classe",
    description="Rôles : enseignant (ses classes uniquement), etablissement (son établissement).",
    responses=erreurs(401, 403, 404, 422, 502, 503),
)
async def lister_eleves_classe(
    classe_id: UUID,
    utilisateur: Utilisateur = Depends(exige("enseignant", "etablissement")),
    db: BaseDeDonnees = Depends(get_db),
    service_db: SupabaseServiceClient = Depends(get_service_db),
):
    classe = await _verifier_classe_accessible(db, utilisateur, classe_id)
    inscriptions = await select_tout(
        db,
        utilisateur.jeton,
        "inscription",
        {
            "classe_id": f"eq.{classe_id}",
            "select": "eleve_id",
            "order": "classe_id.asc,eleve_id.asc",
        },
    )
    eleve_ids = [str(item["eleve_id"]) for item in inscriptions]
    if not eleve_ids:
        return []
    profils = await service_db.select_tout(
        "profil",
        {
            "id": f"in.({','.join(eleve_ids)})",
            "etablissement_id": f"eq.{classe['etablissement_id']}",
            "role": "eq.eleve",
            "select": "id,nom_complet,identifiant",
            "order": "nom_complet.asc,id.asc",
        },
    )
    return [EleveClasseResume(**profil) for profil in profils]
