import hashlib
import secrets

from fastapi import APIRouter, Depends, Request, Response

from app.db import SupabaseClient, SupabaseServiceClient
from app.dependances import (
    get_db,
    get_limiteur_connexion_global,
    get_limiteur_connexion_identifiant,
    get_limiteur_connexion_ip,
    get_service_db,
)
from app.erreurs import ErreurApi
from app.routers.reponses import erreurs
from app.schemas.connexion import (
    ConnexionParIdentifiant,
    ConnexionParIdentifiantReponse,
)
from app.services.limiteur import LimiteurDebit

router = APIRouter(tags=["authentification"])
_ERREURS_CONNEXION = erreurs(401, 422, 429, 502, 503)
_ERREURS_CONNEXION[401]["description"] = (
    "Identifiant ou mot de passe incorrect."
)
_ERREURS_CONNEXION[503]["description"] = (
    "SUPABASE_CLE_SERVICE absente ou Supabase indisponible."
)
_REPONSES_CONNEXION = {
    **_ERREURS_CONNEXION,
    200: {
        "headers": {
            "Cache-Control": {
                "description": "no-store",
                "schema": {"type": "string"},
            }
        }
    },
}


def _verifier_limites(
    request: Request,
    identifiant: str,
    limiteur_global: LimiteurDebit,
    limiteur_ip: LimiteurDebit,
    limiteur_identifiant: LimiteurDebit,
) -> None:
    adresse_ip = request.client.host if request.client is not None else "inconnue"
    identifiant_hash = hashlib.sha256(
        identifiant.strip().casefold().encode("utf-8")
    ).hexdigest()
    attente = limiteur_global.verifier("connexion")
    if attente is None:
        attente = limiteur_ip.verifier(adresse_ip)
    if attente is None:
        attente = limiteur_identifiant.verifier(identifiant_hash)
    if attente is not None:
        raise ErreurApi(
            429,
            "limite_atteinte",
            "Trop de tentatives de connexion. Réessaie plus tard.",
            {"reessayer_dans_s": attente},
            {"Retry-After": str(attente)},
        )


@router.post(
    "/connexion/identifiant",
    response_model=ConnexionParIdentifiantReponse,
    summary="Se connecter avec un identifiant",
    description=(
        "Résout l'identifiant côté serveur et vérifie le mot de passe avec Supabase Auth. "
        "La réponse ne contient ni adresse e-mail ni jeton d'accès."
    ),
    responses=_REPONSES_CONNEXION,
)
async def connecter_par_identifiant(
    corps: ConnexionParIdentifiant,
    request: Request,
    response: Response,
    db: SupabaseClient = Depends(get_db),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur_global: LimiteurDebit = Depends(get_limiteur_connexion_global),
    limiteur_ip: LimiteurDebit = Depends(get_limiteur_connexion_ip),
    limiteur_identifiant: LimiteurDebit = Depends(
        get_limiteur_connexion_identifiant
    ),
) -> ConnexionParIdentifiantReponse:
    _verifier_limites(
        request,
        corps.identifiant,
        limiteur_global,
        limiteur_ip,
        limiteur_identifiant,
    )
    email = await service_db.resoudre_identifiant_auth(corps.identifiant)
    email_auth = email or f"{secrets.token_hex(16)}@example.com"
    jeton = await db.authentifier_par_email(
        email_auth, corps.mot_de_passe
    )
    if jeton is None:
        raise ErreurApi(
            401,
            "non_authentifie",
            "Identifiant ou mot de passe incorrect.",
        )
    response.headers["Cache-Control"] = "no-store"
    return ConnexionParIdentifiantReponse(jeton_renouvellement=jeton)
