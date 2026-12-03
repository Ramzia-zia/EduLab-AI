"""Accès à Supabase AVEC LE JETON DE L'UTILISATEUR : les règles RLS s'appliquent.

Aucune clé service_role ici. La clé « anon » est la clé publique du projet.
"""
import logging
import re
from typing import Any, Protocol

import httpx

from app.erreurs import ErreurApi

journal = logging.getLogger("edulab.db")
_SECRET = re.compile(
    r"(bearer\s+\S+|apikey|service_role|password|mot_de_passe|eyJ[A-Za-z0-9_\-]{10,})",
    re.IGNORECASE,
)

TAILLE_PAGE = 1000  # limite par défaut de PostgREST (Supabase)


class BaseDeDonnees(Protocol):
    async def utilisateur(self, jeton: str) -> dict[str, Any] | None: ...

    async def select(self, jeton: str, table: str, params: dict[str, str]) -> list[dict[str, Any]]: ...

    async def changer_mot_de_passe(self, jeton: str, mot_de_passe: str) -> None: ...

    async def insert(
        self,
        jeton: str,
        table: str,
        lignes: list[dict[str, Any]],
        *,
        ignorer_doublons: bool = False,
        cle_unique: str = "id",
    ) -> list[dict[str, Any]]: ...

    async def patch(
        self,
        jeton: str,
        table: str,
        filtres: dict[str, str],
        valeurs: dict[str, Any],
    ) -> list[dict[str, Any]]: ...

    async def delete(
        self,
        jeton: str,
        table: str,
        filtres: dict[str, str],
    ) -> None: ...

    async def upsert(
        self,
        jeton: str,
        table: str,
        lignes: list[dict[str, Any]],
        *,
        cle_unique: str = "id",
    ) -> list[dict[str, Any]]: ...


def _corps_json(reponse: httpx.Response) -> dict[str, Any]:
    try:
        corps = reponse.json()
    except ValueError:
        return {}
    return corps if isinstance(corps, dict) else {}


def _assainir(texte: str) -> str:
    texte = " ".join(texte.split())
    if _SECRET.search(texte):
        return "message masqué"
    return texte[:180]


def _verifier(reponse: httpx.Response) -> None:
    if reponse.is_success:
        return
    if reponse.status_code == 401:
        raise ErreurApi(401, "non_authentifie", "Jeton invalide ou expiré.")
    if reponse.status_code == 403:
        raise ErreurApi(403, "acces_refuse", "Accès refusé par les règles de sécurité.")
    corps = _corps_json(reponse)
    code_pg = corps.get("error_code") or corps.get("code")
    code_pg = str(code_pg).strip() if code_pg is not None else None
    if code_pg == "":
        code_pg = None
    if code_pg == "42501":
        raise ErreurApi(403, "acces_refuse", "Accès refusé par les règles de sécurité.")
    if code_pg == "23503":
        raise ErreurApi(
            422, "donnees_invalides", "Une référence envoyée n'existe pas.", {"raison": "reference_inconnue"}
        )
    if code_pg == "23505":
        raise ErreurApi(409, "conflit", "Cette adresse ou ce numéro est déjà associé à un compte.")
    if code_pg == "23514":
        raise ErreurApi(
            422,
            "donnees_invalides",
            "Le numéro doit être au format +228 suivi de 8 chiffres et ne peut pas être associé à un élève.",
        )
    message = next(
        (
            str(corps[cle]).strip()
            for cle in ("message", "msg", "error_description", "error")
            if isinstance(corps.get(cle), str) and str(corps[cle]).strip()
        ),
        None,
    )
    details: dict[str, Any] = {"statut_base": reponse.status_code}
    if code_pg and len(code_pg) <= 40 and not _SECRET.search(code_pg):
        details["code_base"] = code_pg
    if message:
        details["message_base"] = _assainir(message)
    journal.warning(
        "Réponse base refusée statut=%s code=%s message=%s",
        reponse.status_code,
        details.get("code_base"),
        details.get("message_base"),
    )
    raise ErreurApi(
        502, "base_indisponible", "La base de données a répondu avec une erreur.", details
    )


class SupabaseClient:
    def __init__(self, http: httpx.AsyncClient, url: str, cle_anon: str) -> None:
        self._http = http
        self._url = url.rstrip("/")
        self._cle_anon = cle_anon

    async def _envoyer(self, methode: str, chemin: str, jeton: str, **options: Any) -> httpx.Response:
        entetes = {"apikey": self._cle_anon, "Authorization": f"Bearer {jeton}"}
        entetes.update(options.pop("entetes", {}))
        try:
            return await self._http.request(methode, f"{self._url}{chemin}", headers=entetes, **options)
        except httpx.HTTPError as exc:
            raise ErreurApi(503, "base_indisponible", "La base de données ne répond pas.") from exc

    async def utilisateur(self, jeton: str) -> dict[str, Any] | None:
        """Vérifie le jeton auprès de Supabase. Renvoie None si le jeton est refusé."""
        reponse = await self._envoyer("GET", "/auth/v1/user", jeton)
        if reponse.status_code in (400, 401, 403):
            return None
        _verifier(reponse)
        return reponse.json()

    async def authentifier_par_email(
        self, email: str, mot_de_passe: str
    ) -> str | None:
        """Vérifie les identifiants via Auth et ne conserve que le jeton de renouvellement."""
        reponse = await self._envoyer(
            "POST",
            "/auth/v1/token",
            self._cle_anon,
            params={"grant_type": "password"},
            json={"email": email, "password": mot_de_passe},
        )
        if reponse.status_code in (400, 401, 422, 429):
            return None
        _verifier(reponse)
        session = reponse.json()
        jeton = session.get("refresh_token") if isinstance(session, dict) else None
        if not isinstance(jeton, str) or not jeton:
            raise ErreurApi(502, "base_indisponible", "Réponse de connexion invalide.")
        return jeton

    async def changer_mot_de_passe(self, jeton: str, mot_de_passe: str) -> None:
        """Change le mot de passe avec le jeton de la session courante.

        L'API admin révoque toutes les sessions. L'API utilisateur conserve
        celle qui présente ce jeton.
        """
        reponse = await self._envoyer(
            "PUT",
            "/auth/v1/user",
            jeton,
            json={"password": mot_de_passe},
        )
        _verifier(reponse)

    async def select(self, jeton: str, table: str, params: dict[str, str]) -> list[dict[str, Any]]:
        reponse = await self._envoyer("GET", f"/rest/v1/{table}", jeton, params=params)
        _verifier(reponse)
        return reponse.json()

    async def insert(
        self,
        jeton: str,
        table: str,
        lignes: list[dict[str, Any]],
        *,
        ignorer_doublons: bool = False,
        cle_unique: str = "id",
    ) -> list[dict[str, Any]]:
        """Insère des lignes et renvoie celles qui ont VRAIMENT été insérées."""
        entetes = {"Prefer": "return=representation"}
        params: dict[str, str] = {}
        if ignorer_doublons:
            entetes["Prefer"] = "resolution=ignore-duplicates,return=representation"
            params["on_conflict"] = cle_unique
        reponse = await self._envoyer("POST", f"/rest/v1/{table}", jeton, json=lignes, params=params, entetes=entetes)
        _verifier(reponse)
        return reponse.json()

    async def patch(
        self,
        jeton: str,
        table: str,
        filtres: dict[str, str],
        valeurs: dict[str, Any],
    ) -> list[dict[str, Any]]:
        reponse = await self._envoyer(
            "PATCH",
            f"/rest/v1/{table}",
            jeton,
            params=filtres,
            json=valeurs,
            entetes={"Prefer": "return=representation"},
        )
        _verifier(reponse)
        return reponse.json()

    async def delete(
        self,
        jeton: str,
        table: str,
        filtres: dict[str, str],
    ) -> None:
        reponse = await self._envoyer(
            "DELETE",
            f"/rest/v1/{table}",
            jeton,
            params=filtres,
            entetes={"Prefer": "return=minimal"},
        )
        _verifier(reponse)

    async def upsert(
        self,
        jeton: str,
        table: str,
        lignes: list[dict[str, Any]],
        *,
        cle_unique: str = "id",
    ) -> list[dict[str, Any]]:
        if not lignes:
            return []
        reponse = await self._envoyer(
            "POST",
            f"/rest/v1/{table}",
            jeton,
            json=lignes,
            params={"on_conflict": cle_unique},
            entetes={"Prefer": "resolution=merge-duplicates,return=representation"},
        )
        _verifier(reponse)
        return reponse.json()

class SupabaseServiceClient:
    """Opérations privilégiées Supabase; cette clé ne quitte jamais le backend."""

    def __init__(self, http: httpx.AsyncClient, url: str, cle_service: str) -> None:
        self._http = http
        self._url = url.rstrip("/")
        self._cle_service = cle_service

    async def _envoyer(self, methode: str, chemin: str, **options: Any) -> httpx.Response:
        entetes = {
            "apikey": self._cle_service,
            "Authorization": f"Bearer {self._cle_service}",
        }
        entetes.update(options.pop("headers", {}))
        try:
            return await self._http.request(
                methode, f"{self._url}{chemin}", headers=entetes, **options
            )
        except httpx.HTTPError as exc:
            raise ErreurApi(503, "base_indisponible", "Supabase ne répond pas.") from exc

    async def resoudre_identifiant_auth(self, identifiant: str) -> str | None:
        reponse = await self._envoyer(
            "POST",
            "/rest/v1/rpc/resoudre_identifiant",
            json={"p_identifiant": identifiant},
        )
        _verifier(reponse)
        email = reponse.json()
        return email if isinstance(email, str) and email else None

    async def creer_utilisateur_auth(
        self,
        email: str,
        mot_de_passe: str,
        nom_complet: str,
        telephone: str | None = None,
    ) -> dict[str, Any]:
        reponse = await self._envoyer(
            "POST",
            "/auth/v1/admin/users",
            json={
                "email": email,
                "password": mot_de_passe,
                "email_confirm": True,
                **(
                    {"phone": telephone, "phone_confirm": True}
                    if telephone is not None
                    else {}
                ),
                "user_metadata": {
                    "nom_complet": nom_complet,
                },
                "app_metadata": {"doit_changer_mot_de_passe": True},
            },
        )
        if reponse.status_code in (400, 409, 422):
            try:
                erreur = reponse.json()
            except ValueError:
                erreur = {}
            code = str(erreur.get("code", "")) if isinstance(erreur, dict) else ""
            message = str(erreur.get("msg", "")) if isinstance(erreur, dict) else ""
            if code in ("email_exists", "user_already_exists") or "already been registered" in message.lower():
                raise ErreurApi(409, "conflit", "Cette adresse e-mail est déjà utilisée.")
            if code in ("phone_exists", "phone_already_exists"):
                raise ErreurApi(
                    409,
                    "conflit",
                    "Ce numéro de téléphone est déjà associé à un compte.",
                )
            if reponse.status_code == 422:
                raise ErreurApi(422, "donnees_invalides", "L'adresse e-mail n'est pas valide.")
        _verifier(reponse)
        utilisateur = reponse.json()
        if not isinstance(utilisateur, dict) or not utilisateur.get("id"):
            raise ErreurApi(502, "base_indisponible", "Supabase n'a pas renvoyé le compte créé.")
        return utilisateur

    async def lire_utilisateur_auth(self, utilisateur_id: str) -> dict[str, Any]:
        reponse = await self._envoyer(
            "GET", f"/auth/v1/admin/users/{utilisateur_id}"
        )
        if reponse.status_code == 404:
            raise ErreurApi(502, "base_indisponible", "Le compte Auth associé est introuvable.")
        _verifier(reponse)
        utilisateur = reponse.json()
        if not isinstance(utilisateur, dict):
            raise ErreurApi(502, "base_indisponible", "Réponse de compte Auth invalide.")
        return utilisateur

    async def reinitialiser_mot_de_passe_auth(
        self, utilisateur_id: str, mot_de_passe: str
    ) -> None:
        reponse = await self._envoyer(
            "PUT",
            f"/auth/v1/admin/users/{utilisateur_id}",
            json={
                "password": mot_de_passe,
                "app_metadata": {"doit_changer_mot_de_passe": True},
            },
        )
        _verifier(reponse)

    async def lever_obligation_mot_de_passe(self, utilisateur_id: str) -> None:
        """Lève le drapeau provisoire sans toucher au mot de passe.

        Un mot de passe envoyé à l'API admin révoque toutes les sessions.
        """
        reponse = await self._envoyer(
            "PUT",
            f"/auth/v1/admin/users/{utilisateur_id}",
            json={"app_metadata": {"doit_changer_mot_de_passe": False}},
        )
        _verifier(reponse)

    async def supprimer_utilisateur_auth(self, utilisateur_id: str) -> None:
        reponse = await self._envoyer(
            "DELETE", f"/auth/v1/admin/users/{utilisateur_id}"
        )
        _verifier(reponse)

    async def mettre_a_jour_utilisateur_auth(
        self, utilisateur_id: str, valeurs: dict[str, Any]
    ) -> dict[str, Any]:
        reponse = await self._envoyer(
            "PUT",
            f"/auth/v1/admin/users/{utilisateur_id}",
            json=valeurs,
        )
        _verifier(reponse)
        utilisateur = reponse.json()
        if not isinstance(utilisateur, dict) or not utilisateur.get("id"):
            raise ErreurApi(502, "base_indisponible", "Réponse de compte Auth invalide.")
        return utilisateur

    async def select(
        self, table: str, params: dict[str, str]
    ) -> list[dict[str, Any]]:
        reponse = await self._envoyer(
            "GET", f"/rest/v1/{table}", params=params
        )
        _verifier(reponse)
        donnees = reponse.json()
        if not isinstance(donnees, list):
            raise ErreurApi(502, "base_indisponible", "Réponse de liste invalide.")
        return donnees

    async def select_tout(
        self, table: str, params: dict[str, str]
    ) -> list[dict[str, Any]]:
        if "order" not in params:
            raise ValueError("select_tout exige un paramètre 'order'")
        lignes: list[dict[str, Any]] = []
        decalage = 0
        while True:
            page = await self.select(
                table,
                {**params, "limit": str(TAILLE_PAGE), "offset": str(decalage)},
            )
            lignes.extend(page)
            if len(page) < TAILLE_PAGE:
                return lignes
            decalage += TAILLE_PAGE

    async def mettre_a_jour(
        self, table: str, filtres: dict[str, str], valeurs: dict[str, Any]
    ) -> list[dict[str, Any]]:
        reponse = await self._envoyer(
            "PATCH",
            f"/rest/v1/{table}",
            params=filtres,
            json=valeurs,
            headers={"Prefer": "return=representation"},
        )
        _verifier(reponse)
        donnees = reponse.json()
        if not isinstance(donnees, list):
            raise ErreurApi(502, "base_indisponible", "Réponse de modification invalide.")
        return donnees

    async def supprimer(
        self, table: str, filtres: dict[str, str]
    ) -> None:
        reponse = await self._envoyer(
            "DELETE",
            f"/rest/v1/{table}",
            params=filtres,
            headers={"Prefer": "return=minimal"},
        )
        _verifier(reponse)

    async def compter(
        self, table: str, filtres: dict[str, str]
    ) -> int:
        reponse = await self._envoyer(
            "GET",
            f"/rest/v1/{table}",
            params={"select": "id", **filtres, "limit": "1"},
            headers={"Prefer": "count=exact", "Range": "0-0"},
        )
        _verifier(reponse)
        plage = reponse.headers.get("content-range", "")
        total = plage.partition("/")[2]
        if not total.isdigit():
            raise ErreurApi(502, "base_indisponible", "Le total des résultats est invalide.")
        return int(total)

    async def insert(
        self, table: str, ligne: dict[str, Any]
    ) -> list[dict[str, Any]]:
        return await self.insert_plusieurs(table, [ligne])

    async def insert_plusieurs(
        self, table: str, lignes: list[dict[str, Any]]
    ) -> list[dict[str, Any]]:
        if not lignes:
            return []
        reponse = await self._envoyer(
            "POST",
            f"/rest/v1/{table}",
            json=lignes,
            headers={"Prefer": "return=representation"},
        )
        _verifier(reponse)
        donnees = reponse.json()
        if not isinstance(donnees, list):
            raise ErreurApi(502, "base_indisponible", "Réponse d'insertion invalide.")
        return donnees

    async def supprimer_ligne(self, table: str, identifiant: str) -> None:
        reponse = await self._envoyer(
            "DELETE",
            f"/rest/v1/{table}",
            params={"id": f"eq.{identifiant}"},
        )
        _verifier(reponse)

    async def mettre_a_jour_profil(
        self, utilisateur_id: str, valeurs: dict[str, Any]
    ) -> None:
        reponse = await self._envoyer(
            "PATCH",
            "/rest/v1/profil",
            params={"id": f"eq.{utilisateur_id}"},
            json=valeurs,
            headers={"Prefer": "return=minimal"},
        )
        _verifier(reponse)

    async def upsert(
        self,
        table: str,
        lignes: list[dict[str, Any]],
        *,
        cle_unique: str = "id",
    ) -> list[dict[str, Any]]:
        if not lignes:
            return []
        reponse = await self._envoyer(
            "POST",
            f"/rest/v1/{table}",
            json=lignes,
            params={"on_conflict": cle_unique},
            headers={"Prefer": "resolution=merge-duplicates,return=representation"},
        )
        _verifier(reponse)
        donnees = reponse.json()
        if not isinstance(donnees, list):
            raise ErreurApi(502, "base_indisponible", "Réponse d'écriture invalide.")
        return donnees

    async def televerser_fichier_stockage(
        self, bucket: str, chemin: str, contenu: bytes, type_mime: str
    ) -> None:
        reponse = await self._envoyer(
            "POST",
            f"/storage/v1/object/{bucket}/{chemin}",
            content=contenu,
            headers={"Content-Type": type_mime, "x-upsert": "false"},
        )
        _verifier(reponse)

    async def supprimer_fichier_stockage(self, bucket: str, chemin: str) -> None:
        reponse = await self._envoyer(
            "DELETE",
            f"/storage/v1/object/{bucket}/{chemin}",
        )
        if reponse.status_code == 404:
            return
        _verifier(reponse)

    async def creer_url_signee(
        self, bucket: str, chemin: str, expire_dans_s: int = 300
    ) -> str:
        reponse = await self._envoyer(
            "POST",
            f"/storage/v1/object/sign/{bucket}/{chemin}",
            json={"expiresIn": expire_dans_s},
        )
        _verifier(reponse)
        donnees = reponse.json()
        url_signee = donnees.get("signedURL") if isinstance(donnees, dict) else None
        if not isinstance(url_signee, str) or not url_signee:
            raise ErreurApi(502, "base_indisponible", "Supabase n'a pas renvoyé d'URL signée.")
        if url_signee.startswith(("http://", "https://")):
            return url_signee
        if url_signee.startswith("/storage/v1"):
            return f"{self._url}{url_signee}"
        if not url_signee.startswith("/"):
            url_signee = f"/{url_signee}"
        return f"{self._url}/storage/v1{url_signee}"


async def select_tout(
    db: BaseDeDonnees, jeton: str, table: str, params: dict[str, str]
) -> list[dict[str, Any]]:
    """Lit toutes les pages d'une requête. `order` est obligatoire pour une pagination stable."""
    if "order" not in params:
        raise ValueError("select_tout exige un paramètre 'order'")
    lignes: list[dict[str, Any]] = []
    decalage = 0
    while True:
        page = await db.select(jeton, table, {**params, "limit": str(TAILLE_PAGE), "offset": str(decalage)})
        lignes.extend(page)
        if len(page) < TAILLE_PAGE:
            return lignes
        decalage += TAILLE_PAGE
