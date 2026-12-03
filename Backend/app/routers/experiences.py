from uuid import UUID, uuid4

from fastapi import APIRouter, Depends, Query

from app.auth import ROLES, Utilisateur, exige
from app.colonnes import EXPERIENCE_DETAIL, EXPERIENCE_RESUME
from app.db import BaseDeDonnees, select_tout
from app.dependances import get_db
from app.erreurs import ErreurApi
from app.routers.reponses import erreurs
from app.schemas.commun import ExperienceId, Matiere
from app.schemas.experiences import ExperienceDetail, ExperienceResume
from app.schemas.ressources import ExperienceOuverteCreation, ExperienceOuverteResume

router = APIRouter(prefix="/experiences", tags=["experiences"])


@router.get(
    "",
    response_model=list[ExperienceResume],
    summary="Lister les expériences",
    description="Catalogue des expériences. Tous les rôles connectés. Le corrigé n'est jamais renvoyé.",
    responses=erreurs(401, 502, 503),
)
async def lister_experiences(
    matiere: Matiere | None = None,
    niveau: str | None = Query(default=None, min_length=1, max_length=40),
    utilisateur: Utilisateur = Depends(exige(*ROLES)), db: BaseDeDonnees = Depends(get_db)
):
    filtres = {"select": EXPERIENCE_RESUME, "order": "titre.asc"}
    if matiere is not None:
        filtres["matiere"] = f"eq.{matiere}"
    if niveau is not None:
        filtres["niveau"] = f"eq.{niveau}"
    return await db.select(utilisateur.jeton, "experience", filtres)


@router.get(
    "/ouvertes",
    response_model=list[ExperienceOuverteResume],
    summary="Lister les expériences ouvertes aux classes",
    description="Rôles : enseignant (ses classes) ou eleve (uniquement ses classes d'inscription). Ne crée aucune tentative.",
    responses=erreurs(401, 403, 422, 502, 503),
)
async def lister_experiences_ouvertes(
    classe_id: UUID | None = None,
    utilisateur: Utilisateur = Depends(exige("enseignant", "eleve")),
    db: BaseDeDonnees = Depends(get_db),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")

    if utilisateur.role == "enseignant":
        classes_filtre = {
            "select": "id,nom",
            "enseignant_id": f"eq.{utilisateur.id}",
            "etablissement_id": f"eq.{utilisateur.etablissement_id}",
            "order": "nom.asc,id.asc",
        }
        if classe_id is not None:
            classes_filtre["id"] = f"eq.{classe_id}"
        classes = await select_tout(db, utilisateur.jeton, "classe", classes_filtre)
        if classe_id is not None and not classes:
            raise ErreurApi(404, "introuvable", "Classe introuvable.")
    else:
        inscriptions_filtre = {
            "select": "classe_id",
            "eleve_id": f"eq.{utilisateur.id}",
            "order": "classe_id.asc,eleve_id.asc",
        }
        if classe_id is not None:
            inscriptions_filtre["classe_id"] = f"eq.{classe_id}"
        inscriptions = await select_tout(db, utilisateur.jeton, "inscription", inscriptions_filtre)
        classe_ids = [str(item["classe_id"]) for item in inscriptions]
        if classe_id is not None and not classe_ids:
            raise ErreurApi(403, "acces_refuse", "Tu n'es pas inscrit dans cette classe.")
        if not classe_ids:
            return []
        classes = await select_tout(
            db,
            utilisateur.jeton,
            "classe",
            {
                "id": f"in.({','.join(classe_ids)})",
                "etablissement_id": f"eq.{utilisateur.etablissement_id}",
                "select": "id,nom",
                "order": "nom.asc,id.asc",
            },
        )

    if not classes:
        return []
    classe_par_id = {str(c["id"]): c for c in classes}
    ouvertes = await select_tout(
        db,
        utilisateur.jeton,
        "experience_ouverte_classe",
        {
            "classe_id": f"in.({','.join(classe_par_id)})",
            "etablissement_id": f"eq.{utilisateur.etablissement_id}",
            "select": "id,experience_id,classe_id,enseignant_id,ouvert_le",
            "order": "ouvert_le.desc,id.asc",
        },
    )
    if not ouvertes:
        return []
    experiences = await select_tout(
        db,
        utilisateur.jeton,
        "experience",
        {"select": EXPERIENCE_RESUME, "order": "titre.asc,id.asc"},
    )
    exp_par_id = {str(exp["id"]): exp for exp in experiences}

    return [
        ExperienceOuverteResume(
            id=ligne["id"],
            experience_id=ligne["experience_id"],
            classe_id=ligne["classe_id"],
            classe_nom=classe_par_id.get(str(ligne["classe_id"]), {}).get("nom"),
            enseignant_id=ligne["enseignant_id"],
            titre=exp_par_id.get(str(ligne["experience_id"]), {}).get("titre"),
            matiere=exp_par_id.get(str(ligne["experience_id"]), {}).get("matiere"),
            niveau=exp_par_id.get(str(ligne["experience_id"]), {}).get("niveau"),
            version=exp_par_id.get(str(ligne["experience_id"]), {}).get("version"),
            ouvert_le=ligne.get("ouvert_le"),
        )
        for ligne in ouvertes
    ]


@router.post(
    "/ouvertes",
    response_model=ExperienceOuverteResume,
    status_code=201,
    summary="Ouvrir une expérience pour une classe",
    description="Rôle : enseignant. Autorise les élèves de cette classe à accéder à l'expérience. Ne crée aucune tentative.",
    responses=erreurs(401, 403, 404, 422, 502, 503),
)
async def ouvrir_experience_classe(
    corps: ExperienceOuverteCreation,
    utilisateur: Utilisateur = Depends(exige("enseignant")),
    db: BaseDeDonnees = Depends(get_db),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    classes = await db.select(
        utilisateur.jeton,
        "classe",
        {
            "id": f"eq.{corps.classe_id}",
            "enseignant_id": f"eq.{utilisateur.id}",
            "etablissement_id": f"eq.{utilisateur.etablissement_id}",
            "select": "id,nom",
            "limit": "1",
        },
    )
    if not classes:
        raise ErreurApi(404, "introuvable", "Classe introuvable parmi tes classes.")
    experiences = await db.select(
        utilisateur.jeton,
        "experience",
        {"id": f"eq.{corps.experience_id}", "select": EXPERIENCE_RESUME, "limit": "1"},
    )
    if not experiences:
        raise ErreurApi(404, "introuvable", "Expérience introuvable.")
    existantes = await db.select(
        utilisateur.jeton,
        "experience_ouverte_classe",
        {
            "experience_id": f"eq.{corps.experience_id}",
            "classe_id": f"eq.{corps.classe_id}",
            "select": "id,experience_id,classe_id,enseignant_id,ouvert_le",
            "limit": "1",
        },
    )
    if existantes:
        ligne = existantes[0]
    else:
        creees = await db.insert(
            utilisateur.jeton,
            "experience_ouverte_classe",
            [
                {
                    "id": str(uuid4()),
                    "etablissement_id": utilisateur.etablissement_id,
                    "experience_id": corps.experience_id,
                    "classe_id": str(corps.classe_id),
                    "enseignant_id": utilisateur.id,
                }
            ],
        )
        ligne = creees[0]
    exp = experiences[0]
    return ExperienceOuverteResume(
        id=ligne["id"],
        experience_id=ligne["experience_id"],
        classe_id=ligne["classe_id"],
        classe_nom=classes[0]["nom"],
        enseignant_id=ligne["enseignant_id"],
        titre=exp.get("titre"),
        matiere=exp.get("matiere"),
        niveau=exp.get("niveau"),
        version=exp.get("version"),
        ouvert_le=ligne.get("ouvert_le"),
    )


@router.delete(
    "/ouvertes/{classe_id}/{experience_id}",
    response_model=dict[str, str],
    summary="Fermer une expérience pour une classe",
    description="Rôle : enseignant. Retire l'ouverture de l'expérience pour une de ses classes.",
    responses=erreurs(401, 403, 404, 422, 502, 503),
)
async def fermer_experience_classe(
    classe_id: UUID,
    experience_id: ExperienceId,
    utilisateur: Utilisateur = Depends(exige("enseignant")),
    db: BaseDeDonnees = Depends(get_db),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    classes = await db.select(
        utilisateur.jeton,
        "classe",
        {
            "id": f"eq.{classe_id}",
            "enseignant_id": f"eq.{utilisateur.id}",
            "etablissement_id": f"eq.{utilisateur.etablissement_id}",
            "select": "id",
            "limit": "1",
        },
    )
    if not classes:
        raise ErreurApi(404, "introuvable", "Classe introuvable parmi tes classes.")
    existantes = await db.select(
        utilisateur.jeton,
        "experience_ouverte_classe",
        {
            "classe_id": f"eq.{classe_id}",
            "experience_id": f"eq.{experience_id}",
            "select": "id",
            "limit": "1",
        },
    )
    if not existantes:
        raise ErreurApi(404, "introuvable", "Cette expérience n'est pas ouverte pour cette classe.")
    await db.delete(
        utilisateur.jeton,
        "experience_ouverte_classe",
        {
            "classe_id": f"eq.{classe_id}",
            "experience_id": f"eq.{experience_id}",
            "enseignant_id": f"eq.{utilisateur.id}",
        },
    )
    return {"etat": "fermee"}


@router.get(
    "/{experience_id}",
    response_model=ExperienceDetail,
    summary="Détail d'une expérience",
    description="Titre, matière et paramètres de la simulation. Tous les rôles connectés. Sans corrigé.",
    responses=erreurs(401, 404, 422, 502, 503),
)
async def lire_experience(
    experience_id: ExperienceId,
    utilisateur: Utilisateur = Depends(exige(*ROLES)),
    db: BaseDeDonnees = Depends(get_db),
):
    lignes = await db.select(
        utilisateur.jeton, "experience", {"id": f"eq.{experience_id}", "select": EXPERIENCE_DETAIL, "limit": "1"}
    )
    if not lignes:
        raise ErreurApi(404, "introuvable", "Expérience introuvable.")
    return lignes[0]
