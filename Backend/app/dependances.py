"""Objets partagés injectés dans les routes (et remplaçables dans les tests)."""
from functools import lru_cache

import httpx
from fastapi import Depends, Request

from app.config import ConfigurationManquante, Reglages, lire_cle_service, lire_reglages
from app.db import SupabaseClient, SupabaseServiceClient
from app.erreurs import ErreurApi
from app.services.assistant_ia import FournisseurGemini
from app.services.limiteur import LimiteurDebit


def get_reglages() -> Reglages:
    return lire_reglages()


def get_http(request: Request) -> httpx.AsyncClient:
    return request.app.state.http


def get_db(http: httpx.AsyncClient = Depends(get_http), reglages: Reglages = Depends(get_reglages)) -> SupabaseClient:
    return SupabaseClient(http, reglages.supabase_url, reglages.supabase_cle_anon)


def get_service_db(
    http: httpx.AsyncClient = Depends(get_http),
    reglages: Reglages = Depends(get_reglages),
) -> SupabaseServiceClient:
    try:
        cle_service = lire_cle_service()
    except ConfigurationManquante as exc:
        raise ErreurApi(
            503,
            "base_indisponible",
            "La variable SUPABASE_CLE_SERVICE est absente; cette opération privilégiée est indisponible.",
        ) from exc
    return SupabaseServiceClient(http, reglages.supabase_url, cle_service)


def get_fournisseur_ia(
    http: httpx.AsyncClient = Depends(get_http), reglages: Reglages = Depends(get_reglages)
) -> FournisseurGemini:
    return FournisseurGemini(http, reglages.gemini_api_key, reglages.gemini_model)


@lru_cache
def get_limiteur() -> LimiteurDebit:
    return LimiteurDebit(maximum=10, fenetre_s=60.0)


@lru_cache
def get_limiteur_connexion_ip() -> LimiteurDebit:
    return LimiteurDebit(maximum=30, fenetre_s=60.0)


@lru_cache
def get_limiteur_connexion_identifiant() -> LimiteurDebit:
    return LimiteurDebit(maximum=5, fenetre_s=60.0)


@lru_cache
def get_limiteur_connexion_global() -> LimiteurDebit:
    return LimiteurDebit(maximum=1000, fenetre_s=60.0)


@lru_cache
def get_limiteur_messages() -> LimiteurDebit:
    return LimiteurDebit(maximum=20, fenetre_s=60.0)


@lru_cache
def get_limiteur_fichiers() -> LimiteurDebit:
    return LimiteurDebit(maximum=30, fenetre_s=60.0)
