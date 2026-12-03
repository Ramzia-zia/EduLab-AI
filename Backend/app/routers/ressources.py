from datetime import datetime, timezone
from typing import Any
from uuid import UUID, uuid4

from fastapi import APIRouter, Depends, Query, Request

from app.auth import Utilisateur, exige
from app.config import (
    DUREE_URL_SIGNEE_S,
    QUOTA_ENSEIGNANT_OCTETS,
    QUOTA_ETABLISSEMENT_OCTETS,
    TAILLE_MAX_FICHIER_OCTETS,
    lire_bucket_ressources,
)
from app.db import BaseDeDonnees, SupabaseServiceClient, select_tout
from app.dependances import get_db, get_limiteur_fichiers, get_service_db
from app.erreurs import ErreurApi
from app.routers.reponses import erreurs
from app.schemas.ressources import (
    ClasseCiblee,
    DossierCreation,
    DossierModification,
    DossierResume,
    FichierRessourceResume,
    PageDossiers,
    PageRessources,
    QuotaStockageReponse,
    RessourceClassesMaj,
    RessourceCreation,
    RessourceDetail,
    RessourceModification,
    TypeRessource,
    UrlSigneeReponse,
)
from app.services.fichiers import generer_chemin_stockage, valider_et_detecter_fichier
from app.services.limiteur import LimiteurDebit

router = APIRouter(tags=["ressources"])

_COLONNES_DOSSIER = "id,etablissement_id,enseignant_id,nom,parent_id,ordre,cree_le,modifie_le"
_COLONNES_RESSOURCE = (
    "id,etablissement_id,dossier_id,enseignant_id,type,titre,consigne,date_limite,experience_id,cree_le,modifie_le"
)
_COLONNES_FICHIER = "id,ressource_id,etablissement_id,enseignant_id,nom_stockage,nom_original,type_mime,taille_octets,cree_le"


def _verifier_limite_fichier(limiteur: LimiteurDebit, utilisateur_id: str) -> None:
    attente = limiteur.verifier(f"fichier:{utilisateur_id}")
    if attente is not None:
        raise ErreurApi(
            429,
            "limite_depassee",
            "Trop de téléversements. Réessaie dans quelques instants.",
            {"reessayer_dans_s": attente},
            {"Retry-After": str(attente)},
        )


def _paginer(elements: list[Any], page: int, taille: int) -> tuple[list[Any], int]:
    debut = (page - 1) * taille
    return elements[debut : debut + taille], len(elements)


def _maintenant_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


async def _verifier_dossier_enseignant(
    db: BaseDeDonnees, utilisateur: Utilisateur, dossier_id: UUID
) -> dict[str, Any]:
    lignes = await db.select(
        utilisateur.jeton,
        "dossier_pedagogique",
        {
            "id": f"eq.{dossier_id}",
            "enseignant_id": f"eq.{utilisateur.id}",
            "etablissement_id": f"eq.{utilisateur.etablissement_id}",
            "select": _COLONNES_DOSSIER,
            "limit": "1",
        },
    )
    if not lignes:
        raise ErreurApi(404, "introuvable", "Dossier introuvable.")
    return lignes[0]


async def _verifier_classes_enseignant(
    db: BaseDeDonnees, utilisateur: Utilisateur, classe_ids: list[UUID]
) -> list[dict[str, Any]]:
    if not classe_ids:
        return []
    uniques = list(dict.fromkeys(str(cid) for cid in classe_ids))
    classes = await select_tout(
        db,
        utilisateur.jeton,
        "classe",
        {
            "id": f"in.({','.join(uniques)})",
            "enseignant_id": f"eq.{utilisateur.id}",
            "etablissement_id": f"eq.{utilisateur.etablissement_id}",
            "select": "id,nom,niveau",
            "order": "nom.asc,id.asc",
        },
    )
    if len(classes) != len(uniques):
        raise ErreurApi(
            403,
            "acces_refuse",
            "Une ou plusieurs classes sélectionnées ne t'appartiennent pas.",
        )
    return classes


async def _verifier_ressource_enseignant(
    db: BaseDeDonnees, utilisateur: Utilisateur, ressource_id: UUID
) -> dict[str, Any]:
    lignes = await db.select(
        utilisateur.jeton,
        "ressource_pedagogique",
        {
            "id": f"eq.{ressource_id}",
            "enseignant_id": f"eq.{utilisateur.id}",
            "etablissement_id": f"eq.{utilisateur.etablissement_id}",
            "select": _COLONNES_RESSOURCE,
            "limit": "1",
        },
    )
    if not lignes:
        raise ErreurApi(404, "introuvable", "Ressource introuvable.")
    return lignes[0]


async def _assembler_ressources(
    db: BaseDeDonnees,
    utilisateur: Utilisateur,
    lignes: list[dict[str, Any]],
    *,
    service_db: SupabaseServiceClient | None = None,
) -> list[RessourceDetail]:
    if not lignes:
        return []
    ressource_ids = [str(r["id"]) for r in lignes]
    liens = await select_tout(
        db,
        utilisateur.jeton,
        "ressource_classe",
        {
            "ressource_id": f"in.({','.join(ressource_ids)})",
            "select": "ressource_id,classe_id",
            "order": "ressource_id.asc,classe_id.asc",
        },
    )
    classe_ids = sorted({str(l["classe_id"]) for l in liens})
    classes_par_id: dict[str, dict[str, Any]] = {}
    if classe_ids:
        classes = await select_tout(
            db,
            utilisateur.jeton,
            "classe",
            {
                "id": f"in.({','.join(classe_ids)})",
                "select": "id,nom,niveau",
                "order": "nom.asc,id.asc",
            },
        )
        classes_par_id = {str(c["id"]): c for c in classes}

    fichiers = await select_tout(
        db,
        utilisateur.jeton,
        "fichier_ressource",
        {
            "ressource_id": f"in.({','.join(ressource_ids)})",
            "select": _COLONNES_FICHIER,
            "order": "cree_le.asc,id.asc",
        },
    )

    dossier_ids = sorted({str(r["dossier_id"]) for r in lignes if r.get("dossier_id")})
    dossiers_par_id: dict[str, str] = {}
    if dossier_ids:
        dossiers = await select_tout(
            db,
            utilisateur.jeton,
            "dossier_pedagogique",
            {
                "id": f"in.({','.join(dossier_ids)})",
                "select": "id,nom",
                "order": "id.asc",
            },
        )
        dossiers_par_id = {str(d["id"]): str(d["nom"]) for d in dossiers}

    enseignants_par_id: dict[str, str] = {}
    if service_db is not None:
        enseignant_ids = sorted({str(r["enseignant_id"]) for r in lignes})
        if enseignant_ids:
            profils = await service_db.select_tout(
                "profil",
                {
                    "id": f"in.({','.join(enseignant_ids)})",
                    "select": "id,nom_complet",
                    "order": "id.asc",
                },
            )
            enseignants_par_id = {str(p["id"]): str(p["nom_complet"]) for p in profils}

    classes_par_ressource: dict[str, list[ClasseCiblee]] = {}
    for lien in liens:
        c = classes_par_id.get(str(lien["classe_id"]))
        if c is not None:
            classes_par_ressource.setdefault(str(lien["ressource_id"]), []).append(
                ClasseCiblee(id=c["id"], nom=c["nom"], niveau=c["niveau"])
            )

    fichiers_par_ressource: dict[str, list[FichierRessourceResume]] = {}
    for f in fichiers:
        fichiers_par_ressource.setdefault(str(f["ressource_id"]), []).append(
            FichierRessourceResume(
                id=f["id"],
                ressource_id=f["ressource_id"],
                nom_original=f["nom_original"],
                type_mime=f["type_mime"],
                taille_octets=int(f["taille_octets"]),
                cree_le=f.get("cree_le"),
            )
        )

    return [
        RessourceDetail(
            id=r["id"],
            etablissement_id=r["etablissement_id"],
            enseignant_id=r["enseignant_id"],
            dossier_id=r.get("dossier_id"),
            dossier_nom=dossiers_par_id.get(str(r["dossier_id"])) if r.get("dossier_id") else None,
            enseignant_nom=enseignants_par_id.get(str(r["enseignant_id"])),
            type=r["type"],
            titre=r["titre"],
            consigne=r.get("consigne"),
            date_limite=r.get("date_limite"),
            experience_id=r.get("experience_id"),
            classes=classes_par_ressource.get(str(r["id"]), []),
            fichiers=fichiers_par_ressource.get(str(r["id"]), []),
            cree_le=r.get("cree_le"),
            modifie_le=r.get("modifie_le"),
        )
        for r in lignes
    ]


@router.get(
    "/ressources/quota",
    response_model=QuotaStockageReponse,
    summary="Lire l'utilisation et les quotas de stockage",
    description="Rôle : enseignant. Indique l'espace utilisé par l'enseignant et par son établissement sur la limite gratuite.",
    responses=erreurs(401, 403, 502, 503),
)
async def lire_quota_stockage(
    utilisateur: Utilisateur = Depends(exige("enseignant")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    fichiers_etab = await service_db.select_tout(
        "fichier_ressource",
        {
            "etablissement_id": f"eq.{utilisateur.etablissement_id}",
            "select": "id,enseignant_id,taille_octets",
            "order": "id.asc",
        },
    )
    utilise_etab = sum(int(f["taille_octets"]) for f in fichiers_etab)
    utilise_ens = sum(
        int(f["taille_octets"])
        for f in fichiers_etab
        if str(f["enseignant_id"]) == utilisateur.id
    )
    return QuotaStockageReponse(
        utilise_enseignant_octets=utilise_ens,
        quota_enseignant_octets=QUOTA_ENSEIGNANT_OCTETS,
        utilise_etablissement_octets=utilise_etab,
        quota_etablissement_octets=QUOTA_ETABLISSEMENT_OCTETS,
        taille_max_fichier_octets=TAILLE_MAX_FICHIER_OCTETS,
    )


@router.get(
    "/ressources/dossiers",
    response_model=PageDossiers,
    summary="Lister les dossiers pédagogiques de l'enseignant",
    description="Rôle : enseignant. Retourne les dossiers logiques de l'enseignant courant.",
    responses=erreurs(401, 403, 422, 502, 503),
)
async def lister_dossiers(
    page: int = Query(default=1, ge=1),
    taille: int = Query(default=50, ge=1, le=100),
    utilisateur: Utilisateur = Depends(exige("enseignant")),
    db: BaseDeDonnees = Depends(get_db),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    lignes = await select_tout(
        db,
        utilisateur.jeton,
        "dossier_pedagogique",
        {
            "enseignant_id": f"eq.{utilisateur.id}",
            "etablissement_id": f"eq.{utilisateur.etablissement_id}",
            "select": _COLONNES_DOSSIER,
            "order": "ordre.asc,nom.asc,id.asc",
        },
    )
    page_lignes, total = _paginer(lignes, page, taille)
    return PageDossiers(
        elements=[DossierResume(**l) for l in page_lignes],
        page=page,
        taille=taille,
        total=total,
    )


@router.post(
    "/ressources/dossiers",
    response_model=DossierResume,
    status_code=201,
    summary="Créer un dossier pédagogique logique",
    description="Rôle : enseignant. Crée un dossier logique pour regrouper cours et exercices.",
    responses=erreurs(401, 403, 404, 422, 502, 503),
)
async def creer_dossier(
    corps: DossierCreation,
    utilisateur: Utilisateur = Depends(exige("enseignant")),
    db: BaseDeDonnees = Depends(get_db),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    if corps.parent_id is not None:
        await _verifier_dossier_enseignant(db, utilisateur, corps.parent_id)
    lignes = await db.insert(
        utilisateur.jeton,
        "dossier_pedagogique",
        [
            {
                "id": str(uuid4()),
                "etablissement_id": utilisateur.etablissement_id,
                "enseignant_id": utilisateur.id,
                "nom": corps.nom,
                "parent_id": str(corps.parent_id) if corps.parent_id else None,
                "ordre": corps.ordre,
            }
        ],
    )
    return DossierResume(**lignes[0])


@router.patch(
    "/ressources/dossiers/{dossier_id}",
    response_model=DossierResume,
    summary="Renommer ou déplacer un dossier pédagogique",
    description="Rôle : enseignant. Modifie le nom, l'ordre ou le dossier parent d'un dossier appartenant à l'enseignant.",
    responses=erreurs(401, 403, 404, 422, 502, 503),
)
async def modifier_dossier(
    dossier_id: UUID,
    corps: DossierModification,
    utilisateur: Utilisateur = Depends(exige("enseignant")),
    db: BaseDeDonnees = Depends(get_db),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    actuel = await _verifier_dossier_enseignant(db, utilisateur, dossier_id)
    valeurs: dict[str, Any] = {}
    if "nom" in corps.model_fields_set:
        if corps.nom is None:
            raise ErreurApi(422, "donnees_invalides", "Le nom du dossier ne peut pas être vide.")
        valeurs["nom"] = corps.nom
    if "ordre" in corps.model_fields_set and corps.ordre is not None:
        valeurs["ordre"] = corps.ordre
    if "parent_id" in corps.model_fields_set:
        if corps.parent_id is not None:
            if corps.parent_id == dossier_id:
                raise ErreurApi(422, "donnees_invalides", "Un dossier ne peut pas être son propre parent.")
            await _verifier_dossier_enseignant(db, utilisateur, corps.parent_id)
            valeurs["parent_id"] = str(corps.parent_id)
        else:
            valeurs["parent_id"] = None

    if not valeurs:
        return DossierResume(**actuel)
    valeurs["modifie_le"] = _maintenant_iso()
    maj = await db.patch(
        utilisateur.jeton,
        "dossier_pedagogique",
        {"id": f"eq.{dossier_id}", "enseignant_id": f"eq.{utilisateur.id}"},
        valeurs,
    )
    return DossierResume(**(maj[0] if maj else {**actuel, **valeurs}))


@router.delete(
    "/ressources/dossiers/{dossier_id}",
    response_model=dict[str, str],
    summary="Supprimer un dossier pédagogique",
    description="Rôle : enseignant. Supprime le dossier ; les ressources qu'il contenait restent accessibles à la racine.",
    responses=erreurs(401, 403, 404, 422, 502, 503),
)
async def supprimer_dossier(
    dossier_id: UUID,
    utilisateur: Utilisateur = Depends(exige("enseignant")),
    db: BaseDeDonnees = Depends(get_db),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    await _verifier_dossier_enseignant(db, utilisateur, dossier_id)
    await db.delete(
        utilisateur.jeton,
        "dossier_pedagogique",
        {"id": f"eq.{dossier_id}", "enseignant_id": f"eq.{utilisateur.id}"},
    )
    return {"etat": "supprime"}


@router.get(
    "/ressources",
    response_model=PageRessources,
    summary="Lister les cours et exercices de l'enseignant",
    description="Rôle : enseignant. Liste paginée filtrable par type (cours ou exercice), dossier ou classe.",
    responses=erreurs(401, 403, 422, 502, 503),
)
async def lister_ressources(
    type: TypeRessource | None = None,
    dossier_id: UUID | None = None,
    classe_id: UUID | None = None,
    page: int = Query(default=1, ge=1),
    taille: int = Query(default=50, ge=1, le=100),
    utilisateur: Utilisateur = Depends(exige("enseignant")),
    db: BaseDeDonnees = Depends(get_db),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    filtres: dict[str, str] = {
        "enseignant_id": f"eq.{utilisateur.id}",
        "etablissement_id": f"eq.{utilisateur.etablissement_id}",
        "select": _COLONNES_RESSOURCE,
        "order": "cree_le.desc,id.asc",
    }
    if type is not None:
        filtres["type"] = f"eq.{type}"
    if dossier_id is not None:
        filtres["dossier_id"] = f"eq.{dossier_id}"
    lignes = await select_tout(db, utilisateur.jeton, "ressource_pedagogique", filtres)

    if classe_id is not None:
        await _verifier_classes_enseignant(db, utilisateur, [classe_id])
        liens = await select_tout(
            db,
            utilisateur.jeton,
            "ressource_classe",
            {
                "classe_id": f"eq.{classe_id}",
                "select": "ressource_id",
                "order": "ressource_id.asc,classe_id.asc",
            },
        )
        cibles = {str(l["ressource_id"]) for l in liens}
        lignes = [r for r in lignes if str(r["id"]) in cibles]

    page_lignes, total = _paginer(lignes, page, taille)
    details = await _assembler_ressources(db, utilisateur, page_lignes)
    return PageRessources(elements=details, page=page, taille=taille, total=total)


@router.post(
    "/ressources",
    response_model=RessourceDetail,
    status_code=201,
    summary="Créer un cours ou un exercice",
    description="Rôle : enseignant. Crée une ressource pédagogique avec son ciblage de classes.",
    responses=erreurs(401, 403, 404, 422, 502, 503),
)
async def creer_ressource(
    corps: RessourceCreation,
    utilisateur: Utilisateur = Depends(exige("enseignant")),
    db: BaseDeDonnees = Depends(get_db),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    if corps.dossier_id is not None:
        await _verifier_dossier_enseignant(db, utilisateur, corps.dossier_id)
    if corps.experience_id is not None:
        exps = await db.select(
            utilisateur.jeton,
            "experience",
            {"id": f"eq.{corps.experience_id}", "select": "id", "limit": "1"},
        )
        if not exps:
            raise ErreurApi(404, "introuvable", "Expérience associée introuvable.")
    await _verifier_classes_enseignant(db, utilisateur, corps.classe_ids)

    ressource_id = str(uuid4())
    creees = await db.insert(
        utilisateur.jeton,
        "ressource_pedagogique",
        [
            {
                "id": ressource_id,
                "etablissement_id": utilisateur.etablissement_id,
                "dossier_id": str(corps.dossier_id) if corps.dossier_id else None,
                "enseignant_id": utilisateur.id,
                "type": corps.type,
                "titre": corps.titre,
                "consigne": corps.consigne,
                "date_limite": corps.date_limite.isoformat() if corps.date_limite else None,
                "experience_id": corps.experience_id,
            }
        ],
    )
    uniques_classes = list(dict.fromkeys(str(cid) for cid in corps.classe_ids))
    if uniques_classes:
        await db.insert(
            utilisateur.jeton,
            "ressource_classe",
            [{"ressource_id": ressource_id, "classe_id": cid} for cid in uniques_classes],
            ignorer_doublons=True,
            cle_unique="ressource_id,classe_id",
        )
    details = await _assembler_ressources(db, utilisateur, creees)
    return details[0]


@router.patch(
    "/ressources/{ressource_id}",
    response_model=RessourceDetail,
    summary="Modifier, renommer ou déplacer un cours ou un exercice",
    description="Rôle : enseignant. Met à jour la ressource et éventuellement ses classes cibles.",
    responses=erreurs(401, 403, 404, 422, 502, 503),
)
async def modifier_ressource(
    ressource_id: UUID,
    corps: RessourceModification,
    utilisateur: Utilisateur = Depends(exige("enseignant")),
    db: BaseDeDonnees = Depends(get_db),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    actuelle = await _verifier_ressource_enseignant(db, utilisateur, ressource_id)
    valeurs: dict[str, Any] = {}

    if "titre" in corps.model_fields_set:
        if corps.titre is None:
            raise ErreurApi(422, "donnees_invalides", "Le titre ne peut pas être vide.")
        valeurs["titre"] = corps.titre
    if "consigne" in corps.model_fields_set:
        valeurs["consigne"] = corps.consigne
    if "date_limite" in corps.model_fields_set:
        valeurs["date_limite"] = corps.date_limite.isoformat() if corps.date_limite else None
    if "dossier_id" in corps.model_fields_set:
        if corps.dossier_id is not None:
            await _verifier_dossier_enseignant(db, utilisateur, corps.dossier_id)
            valeurs["dossier_id"] = str(corps.dossier_id)
        else:
            valeurs["dossier_id"] = None
    if "experience_id" in corps.model_fields_set:
        if corps.experience_id is not None:
            exps = await db.select(
                utilisateur.jeton,
                "experience",
                {"id": f"eq.{corps.experience_id}", "select": "id", "limit": "1"},
            )
            if not exps:
                raise ErreurApi(404, "introuvable", "Expérience associée introuvable.")
        valeurs["experience_id"] = corps.experience_id

    if "classe_ids" in corps.model_fields_set and corps.classe_ids is not None:
        await _verifier_classes_enseignant(db, utilisateur, corps.classe_ids)
        await db.delete(
            utilisateur.jeton,
            "ressource_classe",
            {"ressource_id": f"eq.{ressource_id}"},
        )
        uniques = list(dict.fromkeys(str(cid) for cid in corps.classe_ids))
        if uniques:
            await db.insert(
                utilisateur.jeton,
                "ressource_classe",
                [{"ressource_id": str(ressource_id), "classe_id": cid} for cid in uniques],
                ignorer_doublons=True,
                cle_unique="ressource_id,classe_id",
            )

    if valeurs:
        valeurs["modifie_le"] = _maintenant_iso()
        maj = await db.patch(
            utilisateur.jeton,
            "ressource_pedagogique",
            {"id": f"eq.{ressource_id}", "enseignant_id": f"eq.{utilisateur.id}"},
            valeurs,
        )
        ligne = maj[0] if maj else {**actuelle, **valeurs}
    else:
        ligne = actuelle

    details = await _assembler_ressources(db, utilisateur, [ligne])
    return details[0]


@router.put(
    "/ressources/{ressource_id}/classes",
    response_model=RessourceDetail,
    summary="Remplacer les classes ciblées par une ressource",
    description="Rôle : enseignant. Définit la liste exacte des classes destinataires de la ressource.",
    responses=erreurs(401, 403, 404, 422, 502, 503),
)
async def definir_classes_ressource(
    ressource_id: UUID,
    corps: RessourceClassesMaj,
    utilisateur: Utilisateur = Depends(exige("enseignant")),
    db: BaseDeDonnees = Depends(get_db),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    ligne = await _verifier_ressource_enseignant(db, utilisateur, ressource_id)
    await _verifier_classes_enseignant(db, utilisateur, corps.classe_ids)
    await db.delete(
        utilisateur.jeton,
        "ressource_classe",
        {"ressource_id": f"eq.{ressource_id}"},
    )
    uniques = list(dict.fromkeys(str(cid) for cid in corps.classe_ids))
    if uniques:
        await db.insert(
            utilisateur.jeton,
            "ressource_classe",
            [{"ressource_id": str(ressource_id), "classe_id": cid} for cid in uniques],
            ignorer_doublons=True,
            cle_unique="ressource_id,classe_id",
        )
    details = await _assembler_ressources(db, utilisateur, [ligne])
    return details[0]


@router.delete(
    "/ressources/{ressource_id}",
    response_model=dict[str, str],
    summary="Supprimer un cours ou un exercice",
    description="Rôle : enseignant. Supprime la ressource et tous ses fichiers associés du stockage privé.",
    responses=erreurs(401, 403, 404, 422, 502, 503),
)
async def supprimer_ressource(
    ressource_id: UUID,
    utilisateur: Utilisateur = Depends(exige("enseignant")),
    db: BaseDeDonnees = Depends(get_db),
    service_db: SupabaseServiceClient = Depends(get_service_db),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    await _verifier_ressource_enseignant(db, utilisateur, ressource_id)
    fichiers = await select_tout(
        db,
        utilisateur.jeton,
        "fichier_ressource",
        {
            "ressource_id": f"eq.{ressource_id}",
            "select": "id,nom_stockage",
            "order": "id.asc",
        },
    )
    bucket = lire_bucket_ressources()
    for fichier in fichiers:
        await service_db.supprimer_fichier_stockage(bucket, str(fichier["nom_stockage"]))
    await db.delete(
        utilisateur.jeton,
        "ressource_pedagogique",
        {"id": f"eq.{ressource_id}", "enseignant_id": f"eq.{utilisateur.id}"},
    )
    return {"etat": "supprime"}


@router.post(
    "/ressources/{ressource_id}/fichiers",
    response_model=FichierRessourceResume,
    status_code=201,
    summary="Téléverser un fichier joint sur un cours ou un exercice",
    description="Rôle : enseignant. Corps binaire brut (<= 10 Mo). Vérifie la signature réelle du fichier et les quotas.",
    responses=erreurs(401, 403, 404, 413, 422, 429, 502, 503),
)
async def televerser_fichier_ressource(
    ressource_id: UUID,
    request: Request,
    nom_fichier: str = Query(..., min_length=1, max_length=255),
    utilisateur: Utilisateur = Depends(exige("enseignant")),
    db: BaseDeDonnees = Depends(get_db),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur_fichiers),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    _verifier_limite_fichier(limiteur, utilisateur.id)
    await _verifier_ressource_enseignant(db, utilisateur, ressource_id)

    contenu = await request.body()
    nom_original, extension, type_mime = valider_et_detecter_fichier(nom_fichier, contenu)

    fichiers_etab = await service_db.select_tout(
        "fichier_ressource",
        {
            "etablissement_id": f"eq.{utilisateur.etablissement_id}",
            "select": "id,enseignant_id,taille_octets",
            "order": "id.asc",
        },
    )
    utilise_etab = sum(int(f["taille_octets"]) for f in fichiers_etab)
    utilise_ens = sum(
        int(f["taille_octets"])
        for f in fichiers_etab
        if str(f["enseignant_id"]) == utilisateur.id
    )
    taille = len(contenu)
    if utilise_ens + taille > QUOTA_ENSEIGNANT_OCTETS:
        raise ErreurApi(
            422,
            "donnees_invalides",
            "Ton quota de stockage enseignant (100 Mo) est atteint.",
            {
                "raison": "quota_depasse",
                "utilise_octets": utilise_ens,
                "quota_octets": QUOTA_ENSEIGNANT_OCTETS,
            },
        )
    if utilise_etab + taille > QUOTA_ETABLISSEMENT_OCTETS:
        raise ErreurApi(
            422,
            "donnees_invalides",
            "Le quota de stockage de ton établissement (250 Mo) est atteint.",
            {
                "raison": "quota_depasse",
                "utilise_octets": utilise_etab,
                "quota_octets": QUOTA_ETABLISSEMENT_OCTETS,
            },
        )

    bucket = lire_bucket_ressources()
    chemin_stockage = generer_chemin_stockage(
        utilisateur.etablissement_id,
        utilisateur.id,
        str(ressource_id),
        extension,
    )
    await service_db.televerser_fichier_stockage(bucket, chemin_stockage, contenu, type_mime)
    try:
        inseres = await service_db.insert(
            "fichier_ressource",
            {
                "id": str(uuid4()),
                "ressource_id": str(ressource_id),
                "etablissement_id": utilisateur.etablissement_id,
                "enseignant_id": utilisateur.id,
                "nom_stockage": chemin_stockage,
                "nom_original": nom_original,
                "type_mime": type_mime,
                "taille_octets": taille,
            },
        )
    except ErreurApi:
        await service_db.supprimer_fichier_stockage(bucket, chemin_stockage)
        raise
    ligne = inseres[0]
    return FichierRessourceResume(
        id=ligne["id"],
        ressource_id=ligne["ressource_id"],
        nom_original=ligne["nom_original"],
        type_mime=ligne["type_mime"],
        taille_octets=int(ligne["taille_octets"]),
        cree_le=ligne.get("cree_le"),
    )


@router.get(
    "/ressources/fichiers/{fichier_id}/url",
    response_model=UrlSigneeReponse,
    summary="Obtenir une URL signée temporaire pour lire un fichier",
    description="Rôles : enseignant auteur ou élève inscrit dans une classe ciblée par la ressource. Durée 300 s.",
    responses=erreurs(401, 403, 404, 422, 502, 503),
)
async def obtenir_url_signee_fichier(
    fichier_id: UUID,
    utilisateur: Utilisateur = Depends(exige("enseignant", "eleve")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    fichiers = await service_db.select(
        "fichier_ressource",
        {"id": f"eq.{fichier_id}", "select": _COLONNES_FICHIER, "limit": "1"},
    )
    if not fichiers:
        raise ErreurApi(404, "introuvable", "Fichier introuvable.")
    fichier = fichiers[0]
    if str(fichier["etablissement_id"]) != utilisateur.etablissement_id:
        raise ErreurApi(403, "acces_refuse", "Ce fichier appartient à un autre établissement.")

    if utilisateur.role == "enseignant":
        if str(fichier["enseignant_id"]) != utilisateur.id:
            raise ErreurApi(403, "acces_refuse", "Tu n'es pas l'auteur de ce fichier.")
    else:
        liens = await service_db.select_tout(
            "ressource_classe",
            {
                "ressource_id": f"eq.{fichier['ressource_id']}",
                "select": "classe_id",
                "order": "ressource_id.asc,classe_id.asc",
            },
        )
        classe_ids = [str(l["classe_id"]) for l in liens]
        if not classe_ids:
            raise ErreurApi(403, "acces_refuse", "Ce fichier n'est publié pour aucune classe.")
        inscriptions = await service_db.select_tout(
            "inscription",
            {
                "eleve_id": f"eq.{utilisateur.id}",
                "classe_id": f"in.({','.join(classe_ids)})",
                "select": "classe_id",
                "order": "classe_id.asc,eleve_id.asc",
            },
        )
        if not inscriptions:
            raise ErreurApi(403, "acces_refuse", "Tu n'es pas inscrit dans une classe destinataire de ce fichier.")

    bucket = lire_bucket_ressources()
    url_signee = await service_db.creer_url_signee(
        bucket, str(fichier["nom_stockage"]), DUREE_URL_SIGNEE_S
    )
    return UrlSigneeReponse(
        url=url_signee,
        expire_dans_s=DUREE_URL_SIGNEE_S,
        nom_original=fichier["nom_original"],
        type_mime=fichier["type_mime"],
    )


@router.delete(
    "/ressources/fichiers/{fichier_id}",
    response_model=dict[str, str],
    summary="Supprimer un fichier joint",
    description="Rôle : enseignant auteur. Supprime le fichier du stockage privé et de la base.",
    responses=erreurs(401, 403, 404, 422, 502, 503),
)
async def supprimer_fichier_ressource(
    fichier_id: UUID,
    utilisateur: Utilisateur = Depends(exige("enseignant")),
    db: BaseDeDonnees = Depends(get_db),
    service_db: SupabaseServiceClient = Depends(get_service_db),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    fichiers = await db.select(
        utilisateur.jeton,
        "fichier_ressource",
        {
            "id": f"eq.{fichier_id}",
            "enseignant_id": f"eq.{utilisateur.id}",
            "etablissement_id": f"eq.{utilisateur.etablissement_id}",
            "select": "id,nom_stockage",
            "limit": "1",
        },
    )
    if not fichiers:
        raise ErreurApi(404, "introuvable", "Fichier introuvable.")
    bucket = lire_bucket_ressources()
    await service_db.supprimer_fichier_stockage(bucket, str(fichiers[0]["nom_stockage"]))
    await db.delete(
        utilisateur.jeton,
        "fichier_ressource",
        {"id": f"eq.{fichier_id}", "enseignant_id": f"eq.{utilisateur.id}"},
    )
    return {"etat": "supprime"}


@router.get(
    "/eleve/ressources",
    response_model=PageRessources,
    summary="Lister les cours et exercices publiés pour les classes de l'élève",
    description="Rôle : eleve. Ne renvoie jamais les ressources d'une autre classe ou d'un autre établissement.",
    responses=erreurs(401, 403, 422, 502, 503),
)
async def lister_ressources_eleve(
    type: TypeRessource | None = None,
    dossier_id: UUID | None = None,
    page: int = Query(default=1, ge=1),
    taille: int = Query(default=50, ge=1, le=100),
    utilisateur: Utilisateur = Depends(exige("eleve")),
    db: BaseDeDonnees = Depends(get_db),
    service_db: SupabaseServiceClient = Depends(get_service_db),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    inscriptions = await select_tout(
        db,
        utilisateur.jeton,
        "inscription",
        {
            "eleve_id": f"eq.{utilisateur.id}",
            "select": "classe_id",
            "order": "classe_id.asc,eleve_id.asc",
        },
    )
    classe_ids = [str(item["classe_id"]) for item in inscriptions]
    if not classe_ids:
        return PageRessources(elements=[], page=page, taille=taille, total=0)

    liens = await select_tout(
        db,
        utilisateur.jeton,
        "ressource_classe",
        {
            "classe_id": f"in.({','.join(classe_ids)})",
            "select": "ressource_id",
            "order": "ressource_id.asc,classe_id.asc",
        },
    )
    ressource_ids = sorted({str(l["ressource_id"]) for l in liens})
    if not ressource_ids:
        return PageRessources(elements=[], page=page, taille=taille, total=0)

    filtres: dict[str, str] = {
        "id": f"in.({','.join(ressource_ids)})",
        "etablissement_id": f"eq.{utilisateur.etablissement_id}",
        "select": _COLONNES_RESSOURCE,
        "order": "cree_le.desc,id.asc",
    }
    if type is not None:
        filtres["type"] = f"eq.{type}"
    if dossier_id is not None:
        filtres["dossier_id"] = f"eq.{dossier_id}"
    lignes = await select_tout(db, utilisateur.jeton, "ressource_pedagogique", filtres)

    page_lignes, total = _paginer(lignes, page, taille)
    details = await _assembler_ressources(db, utilisateur, page_lignes, service_db=service_db)
    return PageRessources(elements=details, page=page, taille=taille, total=total)
