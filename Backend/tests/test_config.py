import pytest

from app.config import MODELE_GEMINI_PAR_DEFAUT, Reglages, lire_reglages
from app.dependances import get_service_db
from app.erreurs import ErreurApi


def definir_variables_requises(monkeypatch):
    monkeypatch.setenv("SUPABASE_URL", "https://projet.supabase.co")
    monkeypatch.setenv("SUPABASE_CLE_ANON", "cle_anon")
    monkeypatch.setenv("GEMINI_API_KEY", "cle_gemini")
    monkeypatch.setenv("URL_APP_ELEVE", "https://edulab.tg")


def test_modele_gemini_gratuit_par_defaut(monkeypatch):
    definir_variables_requises(monkeypatch)
    monkeypatch.delenv("GEMINI_MODEL", raising=False)
    lire_reglages.cache_clear()
    try:
        reglages = lire_reglages()
    finally:
        lire_reglages.cache_clear()

    assert reglages.gemini_api_key == "cle_gemini"
    assert reglages.gemini_model == MODELE_GEMINI_PAR_DEFAUT


def test_modele_gemini_personnalisable(monkeypatch):
    definir_variables_requises(monkeypatch)
    monkeypatch.setenv("GEMINI_MODEL", "gemini-modele-personnalise")
    lire_reglages.cache_clear()
    try:
        reglages = lire_reglages()
    finally:
        lire_reglages.cache_clear()

    assert reglages.gemini_model == "gemini-modele-personnalise"


def test_cle_service_absente_donne_une_erreur_claire_aux_routes_privilegiees(
    monkeypatch,
):
    monkeypatch.delenv("SUPABASE_CLE_SERVICE", raising=False)
    reglages = Reglages(
        supabase_url="https://projet.supabase.co",
        supabase_cle_anon="cle_anon",
        gemini_api_key="cle_gemini",
        gemini_model="gemini-test",
        url_app_eleve="https://edulab.tg",
    )
    with pytest.raises(ErreurApi) as exc_info:
        get_service_db(http=None, reglages=reglages)
    assert exc_info.value.statut == 503
    assert "SUPABASE_CLE_SERVICE" in exc_info.value.message
