import asyncio
import logging
from uuid import UUID, uuid4

from fastapi import APIRouter, Depends, Query

from app.auth import Utilisateur, exige
from app.constants import adresse_email_technique, email_visible
from app.db import BaseDeDonnees, SupabaseServiceClient, select_tout
from app.dependances import get_db, get_service_db
from app.erreurs import ErreurApi
from app.routers.reponses import erreurs
from app.schemas.comptes import (
    EtablissementCree,
    EtablissementCreation,
    EtablissementResume,
    ChangementMotDePasse,
    ChangementMotDePasseReponse,
    MotDePasseReinitialise,
    ReponseEtablissements,
    ReponseUtilisateurs,
    UtilisateurCreation,
    UtilisateurCree,
    UtilisateurResume,
)
from app.services.identifiants import (
    generer_identifiant_base,
    generer_mot_de_passe_syllabique,
)

router = APIRouter(tags=["comptes"])
journal = logging.getLogger("edulab.comptes")


@router.post(
    "/mot-de-passe/initial",
    response_model=ChangementMotDePasseReponse,
    summary="Changer le mot de passe provisoire",
    description="Tout utilisateur authentifié peut remplacer son mot de passe provisoire.",
    responses=erreurs(401, 403, 422, 502, 503),
)
async def changer_mot_de_passe_initial(
    corps: ChangementMotDePasse,
    utilisateur: Utilisateur = Depends(exige("ministere", "etablissement", "enseignant", "eleve")),
    db: BaseDeDonnees = Depends(get_db),
    service_db: SupabaseServiceClient = Depends(get_service_db),
):
    await db.changer_mot_de_passe(utilisateur.jeton, corps.nouveau_mot_de_passe)
    await service_db.lever_obligation_mot_de_passe(utilisateur.id)
    await service_db.mettre_a_jour_profil(
        utilisateur.id, {"doit_changer_mot_de_passe": False}
    )
    return ChangementMotDePasseReponse()


def _page(elements: list, page: int, taille: int) -> tuple[list, int]:
    debut = (page - 1) * taille
    return elements[debut : debut + taille], len(elements)


async def _obtenir_identifiant_unique(
    service_db: SupabaseServiceClient, identifiant_base: str, max_tentatives: int = 100
) -> str:
    """
    Garantit l'unicité de l'identifiant en ajoutant un numéro si nécessaire.
    Réessaie en cas de conflit jusqu'à max_tentatives.
    """
    identifiant = identifiant_base
    for i in range(2, max_tentatives + 2):
        # Vérifie si l'identifiant existe déjà
        resultat = await service_db.select(
            "profil",
            {"identifiant": f"eq.{identifiant}", "select": "id", "limit": "1"},
        )
        if not resultat:
            # Identifiant libre
            return identifiant
        # Doublon détecté, essayer avec un numéro
        identifiant = f"{identifiant_base}{i}"
    
    raise ErreurApi(
        409,
        "conflit",
        f"Impossible de générer un identifiant unique après {max_tentatives} tentatives.",
    )


async def _nettoyer_creation(
    service_db: SupabaseServiceClient,
    utilisateur_id: str,
    etablissement_id: str | None = None,
) -> None:
    nettoyage_incomplet = False
    try:
        await service_db.supprimer_utilisateur_auth(utilisateur_id)
    except ErreurApi:
        nettoyage_incomplet = True
    if etablissement_id is not None:
        try:
            await service_db.supprimer_ligne("etablissement", etablissement_id)
        except ErreurApi:
            nettoyage_incomplet = True
    if nettoyage_incomplet:
        journal.error("Nettoyage incomplet après un échec de création de compte.")
        raise ErreurApi(
            502,
            "base_indisponible",
            "La création a échoué et le nettoyage du compte est incomplet. Contacte le ministère.",
            {"nettoyage_incomplet": True},
        )


@router.get(
    "/etablissements",
    response_model=ReponseEtablissements,
    summary="Lister les établissements",
    description="Rôle : ministere. Liste paginée des établissements.",
    responses=erreurs(401, 403, 422, 502, 503),
)
async def lister_etablissements(
    page: int = Query(default=1, ge=1),
    taille: int = Query(default=50, ge=1, le=100),
    utilisateur: Utilisateur = Depends(exige("ministere")),
    db: BaseDeDonnees = Depends(get_db),
):
    lignes = await select_tout(
        db,
        utilisateur.jeton,
        "etablissement",
        {
            "select": "id,nom,commune,region,actif",
            "order": "nom.asc,id.asc",
        },
    )
    page_lignes, total = _page(lignes, page, taille)
    return ReponseEtablissements(
        elements=[EtablissementResume(**ligne) for ligne in page_lignes],
        page=page,
        taille=taille,
        total=total,
    )


@router.post(
    "/etablissements",
    response_model=EtablissementCree,
    status_code=201,
    summary="Créer un établissement et son compte de connexion",
    description=(
        "Rôle : ministere. L'identifiant et le mot de passe provisoire sont renvoyés une seule fois."
    ),
    responses=erreurs(401, 403, 409, 413, 422, 502, 503),
)
async def creer_etablissement(
    corps: EtablissementCreation,
    utilisateur: Utilisateur = Depends(exige("ministere")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
):
    email = corps.email.lower()
    mot_de_passe = generer_mot_de_passe_syllabique()
    compte_auth = await service_db.creer_utilisateur_auth(
        email, mot_de_passe, corps.nom_complet, corps.telephone
    )
    utilisateur_id = str(compte_auth["id"])
    identifiant_base = generer_identifiant_base(corps.nom_complet)
    identifiant = await _obtenir_identifiant_unique(service_db, identifiant_base)
    etablissement_id = str(uuid4())

    try:
        etablissements = await service_db.insert(
            "etablissement",
            {
                "id": etablissement_id,
                "nom": corps.nom,
                "commune": corps.commune,
                "region": corps.region,
            },
        )
        if not etablissements:
            raise ErreurApi(
                502, "base_indisponible", "L'établissement n'a pas été créé."
            )
        profils = await service_db.insert(
            "profil",
            {
                "id": utilisateur_id,
                "role": "etablissement",
                "etablissement_id": etablissement_id,
                "nom_complet": corps.nom_complet,
                "identifiant": identifiant,
                "doit_changer_mot_de_passe": True,
            },
        )
        if not profils:
            raise ErreurApi(
                502, "base_indisponible", "Le profil de connexion n'a pas été créé."
            )
        if corps.telephone is not None:
            await service_db.insert(
                "profil_telephone",
                {"profil_id": utilisateur_id, "telephone": corps.telephone},
            )
    except ErreurApi:
        await _nettoyer_creation(service_db, utilisateur_id, etablissement_id)
        raise

    return EtablissementCree(
        id=etablissement_id,
        nom=corps.nom,
        commune=corps.commune,
        region=corps.region,
        actif=True,
        email=email,
        identifiant=identifiant,
        telephone=corps.telephone,
        mot_de_passe_provisoire=mot_de_passe,
        nom_complet=corps.nom_complet,
    )


@router.get(
    "/utilisateurs",
    response_model=ReponseUtilisateurs,
    summary="Lister les enseignants et élèves de l'établissement courant",
    description="Rôle : etablissement. Le rattachement vient du profil courant.",
    responses=erreurs(401, 403, 422, 502, 503),
)
async def lister_utilisateurs(
    page: int = Query(default=1, ge=1),
    taille: int = Query(default=50, ge=1, le=100),
    utilisateur: Utilisateur = Depends(exige("etablissement")),
    db: BaseDeDonnees = Depends(get_db),
    service_db: SupabaseServiceClient = Depends(get_service_db),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    profils = await select_tout(
        db,
        utilisateur.jeton,
        "profil",
        {
            "select": "id,nom_complet,role,etablissement_id,identifiant",
            "etablissement_id": f"eq.{utilisateur.etablissement_id}",
            "role": "in.(eleve,enseignant)",
            "order": "nom_complet.asc,id.asc",
        },
    )
    page_profils, total = _page(profils, page, taille)
    if page_profils:
        telephone_lignes = await select_tout(
            db,
            utilisateur.jeton,
            "profil_telephone",
            {
                "select": "profil_id,telephone",
                "profil_id": f"in.({','.join(str(p['id']) for p in page_profils)})",
                "order": "profil_id.asc",
            },
        )
    else:
        telephone_lignes = []
    telephones = {ligne["profil_id"]: ligne["telephone"] for ligne in telephone_lignes}
    semaphore = asyncio.Semaphore(10)

    async def lire_email(profil: dict) -> tuple[dict, str | None]:
        async with semaphore:
            compte = await service_db.lire_utilisateur_auth(str(profil["id"]))
        email = compte.get("email")
        if not isinstance(email, str):
            raise ErreurApi(502, "base_indisponible", "Une adresse e-mail de compte est absente.")
        return profil, email_visible(email)

    comptes = await asyncio.gather(*(lire_email(profil) for profil in page_profils))
    return ReponseUtilisateurs(
        elements=[
            UtilisateurResume(
                id=profil["id"],
                nom_complet=profil["nom_complet"],
                email=email,
                identifiant=profil["identifiant"],
                telephone=telephones.get(str(profil["id"])),
                role=profil["role"],
                etablissement_id=profil["etablissement_id"],
            )
            for profil, email in comptes
        ],
        page=page,
        taille=taille,
        total=total,
    )


@router.post(
    "/utilisateurs",
    response_model=UtilisateurCree,
    status_code=201,
    summary="Créer un enseignant ou un élève",
    description=(
        "Rôle : etablissement. L'établissement est fixé par le profil appelant; "
        "le mot de passe provisoire est renvoyé une seule fois."
    ),
    responses=erreurs(401, 403, 409, 413, 422, 502, 503),
)
async def creer_utilisateur(
    corps: UtilisateurCreation,
    utilisateur: Utilisateur = Depends(exige("etablissement")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    email = corps.email.lower() if corps.email else None
    identifiant_base = generer_identifiant_base(corps.nom_complet)
    identifiant = await _obtenir_identifiant_unique(service_db, identifiant_base)
    email_auth = email or adresse_email_technique(identifiant)
    mot_de_passe = generer_mot_de_passe_syllabique()
    compte_auth = await service_db.creer_utilisateur_auth(
        email_auth, mot_de_passe, corps.nom_complet, corps.telephone
    )
    utilisateur_id = str(compte_auth["id"])
    try:
        profils = await service_db.insert(
            "profil",
            {
                "id": utilisateur_id,
                "role": corps.role,
                "etablissement_id": utilisateur.etablissement_id,
                "nom_complet": corps.nom_complet,
                "identifiant": identifiant,
                "doit_changer_mot_de_passe": True,
            },
        )
        if not profils:
            raise ErreurApi(
                502, "base_indisponible", "Le profil de connexion n'a pas été créé."
            )
        if corps.telephone is not None:
            await service_db.insert(
                "profil_telephone",
                {"profil_id": utilisateur_id, "telephone": corps.telephone},
            )
    except ErreurApi:
        await _nettoyer_creation(service_db, utilisateur_id)
        raise

    return UtilisateurCree(
        id=utilisateur_id,
        nom_complet=corps.nom_complet,
        email=email,
        identifiant=identifiant,
        telephone=corps.telephone,
        role=corps.role,
        etablissement_id=utilisateur.etablissement_id,
        mot_de_passe_provisoire=mot_de_passe,
    )


@router.post(
    "/utilisateurs/{utilisateur_id}/reinitialiser-mot-de-passe",
    response_model=MotDePasseReinitialise,
    summary="Réinitialiser le mot de passe provisoire d'un compte",
    description="Rôle : etablissement. Le compte cible doit appartenir à l'établissement courant.",
    responses=erreurs(401, 403, 404, 422, 502, 503),
)
async def reinitialiser_mot_de_passe(
    utilisateur_id: UUID,
    utilisateur: Utilisateur = Depends(exige("etablissement")),
    db: BaseDeDonnees = Depends(get_db),
    service_db: SupabaseServiceClient = Depends(get_service_db),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    profils = await db.select(
        utilisateur.jeton,
        "profil",
        {
            "id": f"eq.{utilisateur_id}",
            "etablissement_id": f"eq.{utilisateur.etablissement_id}",
            "role": "in.(eleve,enseignant)",
            "select": "id,identifiant,nom_complet",
            "limit": "1",
        },
    )
    if not profils:
        raise ErreurApi(404, "introuvable", "Compte introuvable dans cet établissement.")
    compte = await service_db.lire_utilisateur_auth(str(utilisateur_id))
    email_auth = compte.get("email")
    if not isinstance(email_auth, str):
        raise ErreurApi(502, "base_indisponible", "L'adresse e-mail du compte est absente.")
    mot_de_passe = generer_mot_de_passe_syllabique()
    await service_db.reinitialiser_mot_de_passe_auth(
        str(utilisateur_id), mot_de_passe
    )
    await service_db.mettre_a_jour_profil(
        str(utilisateur_id), {"doit_changer_mot_de_passe": True}
    )
    return MotDePasseReinitialise(
        id=utilisateur_id,
        nom_complet=profils[0]["nom_complet"],
        email=email_visible(email_auth),
        identifiant=profils[0]["identifiant"],
        mot_de_passe_provisoire=mot_de_passe,
    )
