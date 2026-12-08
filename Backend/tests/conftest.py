"""Outils de test : une fausse base en mémoire et une fausse IA (aucun réseau).

Important : la fausse base NE simule PAS les règles RLS. Elles sont testées pour de vrai,
sur PostgreSQL, dans tests/rls/.
"""
import uuid
from typing import Any

import pytest
from fastapi.testclient import TestClient

from app.dependances import (
    get_db,
    get_fournisseur_ia,
    get_limiteur,
    get_limiteur_connexion_global,
    get_limiteur_connexion_identifiant,
    get_limiteur_connexion_ip,
    get_limiteur_fichiers,
    get_limiteur_messages,
    get_service_db,
)
from app.erreurs import ErreurApi
from app.main import creer_app
from app.services.limiteur import LimiteurDebit

ETAB = "00000000-0000-4000-8000-0000000000e1"
UTILISATEURS = {
    "eleve": "10000000-0000-4000-8000-000000000001",
    "enseignant": "10000000-0000-4000-8000-000000000002",
    "etablissement": "10000000-0000-4000-8000-000000000003",
    "ministere": "10000000-0000-4000-8000-000000000004",
}
EXPERIENCE_ID = "20000000-0000-4000-8000-000000000001"
CLASSE_ID = "30000000-0000-4000-8000-000000000001"
TENTATIVE_ID = "40000000-0000-4000-8000-000000000001"


def nouvel_uuid() -> str:
    return str(uuid.uuid4())


def entetes(role: str) -> dict[str, str]:
    return {"Authorization": f"Bearer jeton_{role}"}


class FausseBase:
    def __init__(self) -> None:
        self.tables: dict[str, list[dict[str, Any]]] = {}
        self.jetons: dict[str, dict[str, Any]] = {}
        self.appels: list[tuple[str, str, Any]] = []
        self.authentifications: list[tuple[str, str]] = []
        self.sessions_auth: dict[tuple[str, str], str] = {}

    def ajouter(self, table: str, *lignes: dict[str, Any]) -> None:
        self.tables.setdefault(table, []).extend(dict(ligne) for ligne in lignes)

    async def utilisateur(self, jeton: str):
        return self.jetons.get(jeton)

    async def authentifier_par_email(
        self, email: str, mot_de_passe: str
    ) -> str | None:
        self.authentifications.append((email, mot_de_passe))
        return self.sessions_auth.get((email, mot_de_passe))

    async def changer_mot_de_passe(self, jeton: str, mot_de_passe: str) -> None:
        self.appels.append(("changer_mot_de_passe", jeton, mot_de_passe))
        if jeton not in self.jetons:
            raise ErreurApi(401, "non_authentifie", "Jeton invalide ou expiré.")

    @staticmethod
    def _correspond(ligne: dict[str, Any], params: dict[str, str]) -> bool:
        for champ, filtre in params.items():
            if champ in ("select", "order", "limit", "offset"):
                continue
            operateur, _, valeur = filtre.partition(".")
            if operateur == "eq" and str(ligne.get(champ)) != valeur:
                return False
            if operateur == "in" and str(ligne.get(champ)) not in valeur.strip("()").split(","):
                return False
        return True

    async def select(self, jeton: str, table: str, params: dict[str, str]):
        self.appels.append(("select", table, dict(params)))
        lignes = [ligne for ligne in self.tables.get(table, []) if self._correspond(ligne, params)]
        if "order" in params:
            champ, _, sens = params["order"].split(",")[0].partition(".")
            lignes.sort(key=lambda ligne: str(ligne.get(champ)), reverse=(sens == "desc"))
        debut = int(params.get("offset", 0))
        fin = debut + int(params["limit"]) if "limit" in params else None
        lignes = lignes[debut:fin]
        colonnes = params.get("select", "*")
        if colonnes != "*":
            voulues = colonnes.split(",")
            lignes = [{c: ligne.get(c) for c in voulues} for ligne in lignes]
        return [dict(ligne) for ligne in lignes]

    async def insert(self, jeton, table, lignes, *, ignorer_doublons=False, cle_unique="id"):
        self.appels.append(("insert", table, lignes))
        cles = [c.strip() for c in cle_unique.split(",")]
        inseres = []
        for ligne in lignes:
            existe = any(
                all(x.get(c) == ligne.get(c) for c in cles)
                for x in self.tables.get(table, [])
            )
            if existe and not ignorer_doublons:
                raise ErreurApi(409, "conflit", "doublon")
            if existe:
                continue
            self.tables.setdefault(table, []).append(dict(ligne))
            inseres.append(dict(ligne))
        return inseres

    async def patch(self, jeton, table, filtres, valeurs):
        self.appels.append(("patch", table, (dict(filtres), dict(valeurs))))
        resultat = []
        for ligne in self.tables.get(table, []):
            if self._correspond(ligne, filtres):
                ligne.update(valeurs)
                resultat.append(dict(ligne))
        return resultat

    async def delete(self, jeton, table, filtres):
        self.appels.append(("delete", table, dict(filtres)))
        self.tables[table] = [
            ligne for ligne in self.tables.get(table, [])
            if not self._correspond(ligne, filtres)
        ]

    async def upsert(self, jeton, table, lignes, *, cle_unique="id"):
        self.appels.append(("upsert", table, lignes))
        cles = [c.strip() for c in cle_unique.split(",")]
        resultat = []
        for ligne in lignes:
            existante = next(
                (
                    x
                    for x in self.tables.get(table, [])
                    if all(str(x.get(c)) == str(ligne.get(c)) for c in cles)
                ),
                None,
            )
            if existante is not None:
                existante.update(ligne)
                resultat.append(dict(existante))
            else:
                self.tables.setdefault(table, []).append(dict(ligne))
                resultat.append(dict(ligne))
        return resultat

    def tables_lues(self) -> set[str]:
        return {table for (action, table, _) in self.appels if action == "select"}


class FausseSupabaseService:
    def __init__(self) -> None:
        self.utilisateurs: dict[str, dict[str, Any]] = {}
        self.tables: dict[str, list[dict[str, Any]]] = {}
        self.stockage: dict[tuple[str, str], tuple[bytes, str]] = {}
        self.echouer_journal_messages: bool = False
        self.appels: list[tuple[str, str, Any]] = []

    async def creer_utilisateur_auth(
        self,
        email: str,
        mot_de_passe: str,
        nom_complet: str,
        telephone: str | None = None,
    ):
        if any(c["email"] == email for c in self.utilisateurs.values()):
            raise ErreurApi(409, "conflit", "Cette adresse e-mail est déjà utilisée.")
        if telephone is not None and any(
            c.get("phone") == telephone for c in self.utilisateurs.values()
        ):
            raise ErreurApi(
                409,
                "conflit",
                "Ce numéro de téléphone est déjà associé à un compte.",
            )
        utilisateur = {
            "id": nouvel_uuid(),
            "email": email,
            "phone": telephone,
            "user_metadata": {
                "nom_complet": nom_complet,
            },
            "app_metadata": {"doit_changer_mot_de_passe": True},
        }
        self.utilisateurs[utilisateur["id"]] = utilisateur
        return utilisateur

    async def resoudre_identifiant_auth(self, identifiant: str) -> str | None:
        for profil in self.tables.get("profil", []):
            if profil.get("identifiant", "").casefold() == identifiant.casefold():
                utilisateur = self.utilisateurs.get(profil["id"], {})
                return utilisateur.get("email")
        return None

    async def lire_utilisateur_auth(self, utilisateur_id: str):
        self.appels.append(("lire_auth", utilisateur_id, None))
        if utilisateur_id not in self.utilisateurs:
            raise ErreurApi(502, "base_indisponible", "Compte Auth introuvable.")
        return self.utilisateurs[utilisateur_id]

    async def mettre_a_jour_utilisateur_auth(self, utilisateur_id, valeurs):
        self.appels.append(("modifier_auth", utilisateur_id, dict(valeurs)))
        self.utilisateurs[utilisateur_id].update(valeurs)
        return self.utilisateurs[utilisateur_id]

    async def reinitialiser_mot_de_passe_auth(self, utilisateur_id: str, mot_de_passe: str):
        self.utilisateurs[utilisateur_id]["mot_de_passe"] = mot_de_passe
        self.utilisateurs[utilisateur_id]["app_metadata"][
            "doit_changer_mot_de_passe"
        ] = True

    async def lever_obligation_mot_de_passe(self, utilisateur_id: str):
        self.appels.append(("lever_obligation_mot_de_passe", utilisateur_id, None))
        self.utilisateurs.setdefault(utilisateur_id, {}).setdefault(
            "app_metadata", {}
        )["doit_changer_mot_de_passe"] = False

    async def supprimer_utilisateur_auth(self, utilisateur_id: str):
        self.utilisateurs.pop(utilisateur_id, None)

    async def insert(self, table: str, ligne: dict[str, Any]):
        self.appels.append(("insert", table, dict(ligne)))
        valeur = dict(ligne)
        if table in {"journal_acces_eleve", "journal_consultation_message"}:
            if table == "journal_consultation_message" and self.echouer_journal_messages:
                raise ErreurApi(502, "base_indisponible", "Échec simulé du journal.")
            valeur.setdefault("id", len(self.tables.get(table, [])) + 1)
            valeur.setdefault("consulte_le", "2026-12-03T12:00:00Z")
        self.tables.setdefault(table, []).append(valeur)
        return [dict(valeur)]

    async def insert_plusieurs(self, table: str, lignes: list[dict[str, Any]]):
        self.appels.append(("insert_plusieurs", table, list(lignes)))
        resultat = []
        for ligne in lignes:
            resultat.extend(await self.insert(table, ligne))
        return resultat

    async def select(self, table: str, params: dict[str, str]):
        self.appels.append(("select", table, dict(params)))
        lignes = self._filtrer(table, params)
        return lignes

    async def select_tout(self, table: str, params: dict[str, str]):
        self.appels.append(("select_tout", table, dict(params)))
        return self._filtrer(table, params)

    @staticmethod
    def _correspond(ligne, params):
        for champ, filtre in params.items():
            if champ in {"select", "order", "limit", "offset"}:
                continue
            if champ == "and":
                for expression in filtre.strip("()").split(","):
                    nom_champ, _, reste = expression.partition(".")
                    operateur, _, valeur = reste.partition(".")
                    if not FausseSupabaseService._correspond(
                        ligne, {nom_champ: f"{operateur}.{valeur}"}
                    ):
                        return False
                continue
            operateur, _, valeur = filtre.partition(".")
            valeur_ligne = str(ligne.get(champ, "")).casefold()
            attendu = valeur.casefold()
            if operateur == "eq" and valeur_ligne != attendu:
                return False
            if operateur == "in" and valeur_ligne not in {
                item.casefold() for item in valeur.strip("()").split(",")
            }:
                return False
            if operateur == "ilike" and valeur.strip("*").casefold() not in valeur_ligne:
                return False
            if operateur in {"gte", "lt"}:
                if (operateur == "gte" and valeur_ligne < attendu) or (
                    operateur == "lt" and valeur_ligne >= attendu
                ):
                    return False
        return True

    def _filtrer(self, table: str, params: dict[str, str]):
        lignes = [
            dict(ligne) for ligne in self.tables.get(table, [])
            if self._correspond(ligne, params)
        ]
        if "order" in params:
            champ, _, sens = params["order"].split(",")[0].partition(".")
            lignes.sort(
                key=lambda ligne: str(ligne.get(champ, "")),
                reverse=(sens == "desc"),
            )
        debut = int(params.get("offset", 0))
        fin = debut + int(params["limit"]) if "limit" in params else None
        lignes = lignes[debut:fin]
        colonnes = params.get("select", "*")
        if colonnes != "*":
            souhaites = colonnes.split(",")
            lignes = [
                {champ: ligne.get(champ) for champ in souhaites}
                for ligne in lignes
            ]
        return lignes

    async def mettre_a_jour(self, table, filtres, valeurs):
        self.appels.append(("update", table, (dict(filtres), dict(valeurs))))
        resultat = []
        for ligne in self.tables.get(table, []):
            if self._correspond(ligne, filtres):
                ligne.update(valeurs)
                resultat.append(dict(ligne))
        return resultat

    async def supprimer(self, table, filtres):
        self.appels.append(("delete", table, dict(filtres)))
        self.tables[table] = [
            ligne for ligne in self.tables.get(table, [])
            if not self._correspond(ligne, filtres)
        ]

    async def compter(self, table, filtres):
        self.appels.append(("count", table, dict(filtres)))
        criteres = {
            cle: valeur
            for cle, valeur in filtres.items()
            if cle not in {"select", "order", "limit", "offset"}
        }
        return len(self._filtrer(table, criteres))

    async def supprimer_ligne(self, table: str, identifiant: str):
        self.tables[table] = [
            ligne for ligne in self.tables.get(table, []) if ligne.get("id") != identifiant
        ]

    async def mettre_a_jour_profil(self, utilisateur_id: str, valeurs: dict[str, Any]):
        for ligne in self.tables.get("profil", []):
            if ligne.get("id") == utilisateur_id:
                ligne.update(valeurs)

    async def upsert(self, table: str, lignes: list[dict[str, Any]], *, cle_unique: str = "id"):
        self.appels.append(("upsert", table, list(lignes)))
        cles = [c.strip() for c in cle_unique.split(",")]
        resultat = []
        for ligne in lignes:
            existante = next(
                (
                    x
                    for x in self.tables.get(table, [])
                    if all(str(x.get(c)) == str(ligne.get(c)) for c in cles)
                ),
                None,
            )
            if existante is not None:
                existante.update(ligne)
                resultat.append(dict(existante))
            else:
                self.tables.setdefault(table, []).append(dict(ligne))
                resultat.append(dict(ligne))
        return resultat

    async def televerser_fichier_stockage(self, bucket: str, chemin: str, contenu: bytes, type_mime: str):
        self.appels.append(("upload_storage", bucket, chemin))
        self.stockage[(bucket, chemin)] = (contenu, type_mime)

    async def supprimer_fichier_stockage(self, bucket: str, chemin: str):
        self.appels.append(("delete_storage", bucket, chemin))
        self.stockage.pop((bucket, chemin), None)

    async def creer_url_signee(self, bucket: str, chemin: str, expire_dans_s: int = 300) -> str:
        self.appels.append(("sign_storage", bucket, chemin))
        return f"https://exemple.supabase.co/storage/v1/object/sign/{bucket}/{chemin}?token=test&expires={expire_dans_s}"


class FausseIA:
    def __init__(self) -> None:
        self.reponse = "Regarde la couleur de la solution. Que se passe-t-il quand tu ajoutes une goutte ?"
        self.panne = False
        self.appels: list[tuple[str, list[dict[str, str]]]] = []

    async def repondre(self, systeme: str, messages: list[dict[str, str]], max_jetons: int = 400) -> str:
        self.appels.append((systeme, messages))
        if self.panne:
            raise ErreurApi(503, "assistant_indisponible", "panne simulée")
        return self.reponse


@pytest.fixture
def base() -> FausseBase:
    b = FausseBase()
    for role, uid in UTILISATEURS.items():
        b.jetons[f"jeton_{role}"] = {"id": uid}
        b.ajouter(
            "profil",
            {
                "id": uid,
                "role": role,
                "etablissement_id": None if role == "ministere" else ETAB,
                "nom_complet": role,
                "identifiant": f"EDU-{uid[-4:]}",
                "doit_changer_mot_de_passe": False,
                "actif": True,
            },
        )
    b.ajouter("etablissement", {"id": ETAB, "nom": "Lycée de test", "actif": True})
    b.ajouter(
        "experience",
        {
            "id": EXPERIENCE_ID,
            "matiere": "chimie",
            "titre": "Dosage acide-base",
            "niveau": "terminale",
            "version": 1,
            "parametres": {"volume_ml": 20},
        },
    )
    # Le corrigé vit dans une table à part : le serveur ne doit jamais la lire.
    b.ajouter("corrige_experience", {"experience_id": EXPERIENCE_ID, "contenu": {"reponse": "CORRIGE_SECRET_0,10"}})
    return b


@pytest.fixture
def ia() -> FausseIA:
    return FausseIA()


@pytest.fixture
def client(base: FausseBase, ia: FausseIA) -> TestClient:
    app = creer_app()
    app.dependency_overrides[get_db] = lambda: base
    app.dependency_overrides[get_fournisseur_ia] = lambda: ia
    limiteur = LimiteurDebit(maximum=10, fenetre_s=60.0)
    app.dependency_overrides[get_limiteur] = lambda: limiteur
    return TestClient(app)


@pytest.fixture
def service_db() -> FausseSupabaseService:
    return FausseSupabaseService()


@pytest.fixture
def client_comptes(base: FausseBase, ia: FausseIA, service_db: FausseSupabaseService):
    app = creer_app()
    app.dependency_overrides[get_db] = lambda: base
    app.dependency_overrides[get_service_db] = lambda: service_db
    app.dependency_overrides[get_fournisseur_ia] = lambda: ia
    limiteur = LimiteurDebit(10, 60.0)
    limiteur_connexion_global = LimiteurDebit(1000, 60.0)
    limiteur_connexion_ip = LimiteurDebit(30, 60.0)
    limiteur_connexion_identifiant = LimiteurDebit(5, 60.0)
    limiteur_messages = LimiteurDebit(20, 60.0)
    limiteur_fichiers = LimiteurDebit(30, 60.0)
    app.dependency_overrides[get_limiteur] = lambda: limiteur
    app.dependency_overrides[get_limiteur_connexion_global] = (
        lambda: limiteur_connexion_global
    )
    app.dependency_overrides[get_limiteur_connexion_ip] = (
        lambda: limiteur_connexion_ip
    )
    app.dependency_overrides[
        get_limiteur_connexion_identifiant
    ] = lambda: limiteur_connexion_identifiant
    app.dependency_overrides[get_limiteur_messages] = lambda: limiteur_messages
    app.dependency_overrides[get_limiteur_fichiers] = lambda: limiteur_fichiers
    return TestClient(app)


def verifier_erreur(reponse, statut: int, code: str) -> dict:
    assert reponse.status_code == statut, reponse.text
    corps = reponse.json()
    assert set(corps) == {"code", "message", "details"}
    assert corps["code"] == code
    return corps


@pytest.fixture
def anyio_backend():
    return "asyncio"


def pytest_terminal_summary(terminalreporter):
    import os

    if not os.environ.get("RLS_DATABASE_URL"):
        terminalreporter.write_line(
            "ATTENTION : les règles RLS n'ont PAS été testées (variable RLS_DATABASE_URL absente).", yellow=True
        )
