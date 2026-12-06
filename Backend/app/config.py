"""Réglages lus dans les variables d'environnement. Aucun secret dans le code."""
import os
from dataclasses import dataclass
from functools import lru_cache

TAILLE_MAX_CORPS_OCTETS = 256 * 1024
TAILLE_MAX_FICHIER_OCTETS = 10 * 1024 * 1024
QUOTA_ENSEIGNANT_OCTETS = 100 * 1024 * 1024
QUOTA_ETABLISSEMENT_OCTETS = 250 * 1024 * 1024
DUREE_URL_SIGNEE_S = 300
BUCKET_RESSOURCES_PAR_DEFAUT = "ressources-pedagogiques"
MODELE_GEMINI_PAR_DEFAUT = "gemini-3.5-flash-lite"


class ConfigurationManquante(RuntimeError):
    """Une variable d'environnement obligatoire est absente."""


@dataclass(frozen=True)
class Reglages:
    supabase_url: str
    supabase_cle_anon: str
    gemini_api_key: str
    gemini_model: str
    url_app_eleve: str


def _lire(nom: str) -> str:
    valeur = os.environ.get(nom, "").strip()
    if not valeur:
        raise ConfigurationManquante(f"Variable d'environnement manquante : {nom}")
    return valeur


def lire_cle_service() -> str:
    """Lit la clé secrète uniquement lorsqu'une route privilégiée en a besoin."""
    return _lire("SUPABASE_CLE_SERVICE")


def lire_bucket_ressources() -> str:
    return (
        os.environ.get("SUPABASE_BUCKET_RESSOURCES", BUCKET_RESSOURCES_PAR_DEFAUT).strip()
        or BUCKET_RESSOURCES_PAR_DEFAUT
    )


@lru_cache
def lire_reglages() -> Reglages:
    modele_gemini = os.environ.get("GEMINI_MODEL", MODELE_GEMINI_PAR_DEFAUT).strip()
    return Reglages(
        supabase_url=_lire("SUPABASE_URL"),
        supabase_cle_anon=_lire("SUPABASE_CLE_ANON"),
        gemini_api_key=_lire("GEMINI_API_KEY"),
        gemini_model=modele_gemini or MODELE_GEMINI_PAR_DEFAUT,
        url_app_eleve=_lire("URL_APP_ELEVE"),
    )
