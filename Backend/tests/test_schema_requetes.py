"""Vérifie que les colonnes lues par le backend existent dans les migrations."""
import ast
import re
from dataclasses import dataclass, field
from pathlib import Path

from app.colonnes import CLASSE, EXPERIENCE_DETAIL, EXPERIENCE_RESUME, TENTATIVE

RACINE = Path(__file__).resolve().parents[2]
MIGRATIONS = RACINE / "supabase" / "migrations"
SOURCES = RACINE / "Backend" / "app"

CONSTANTES = {
    "CLASSE": CLASSE,
    "EXPERIENCE_DETAIL": EXPERIENCE_DETAIL,
    "EXPERIENCE_RESUME": EXPERIENCE_RESUME,
    "TENTATIVE": TENTATIVE,
}
RESERVEES = {"select", "order", "limit", "offset", "and", "or", "not"}
OPERATEURS = r"eq|neq|gt|gte|lt|lte|like|ilike|in|is|not"
_COLONNE_FILTRE = re.compile(rf"\b([a-z_][a-z0-9_]*)\.(?:{OPERATEURS})\b")
_CREATE_TABLE = re.compile(
    r"create\s+table\s+if\s+not\s+exists\s+public\.(\w+)\s*\((.*?)\);",
    re.IGNORECASE | re.DOTALL,
)
_ADD_COLUMN = re.compile(
    r"alter\s+table\s+public\.(\w+)\s+add\s+column\s+if\s+not\s+exists\s+(\w+)",
    re.IGNORECASE,
)
_CREATE_VIEW = re.compile(
    r"create\s+or\s+replace\s+view\s+public\.(\w+)\b.*?as\s+(select\b.*?);",
    re.IGNORECASE | re.DOTALL,
)
_CONTRAINTES = {"check", "primary", "unique", "constraint", "foreign", "exclude"}


@dataclass
class Requete:
    table: str
    select: str | None = None
    order: str | None = None
    filtres: set[str] = field(default_factory=set)
    lieu: str = ""
    paginee: bool = False


def lire_schema(dossier: Path) -> dict[str, set[str]]:
    schema: dict[str, set[str]] = {}
    for chemin in sorted(dossier.glob("*.sql")):
        texte = chemin.read_text(encoding="utf-8")
        for nom, corps in _CREATE_TABLE.findall(texte):
            schema.setdefault(nom, set()).update(_colonnes_table(corps))
        for nom, colonne in _ADD_COLUMN.findall(texte):
            schema.setdefault(nom, set()).add(colonne)
        for nom, selection in _CREATE_VIEW.findall(texte):
            schema[nom] = _colonnes_vue(selection)
    return schema


def _colonnes_table(corps: str) -> set[str]:
    colonnes = set()
    for ligne in corps.splitlines():
        ligne = ligne.split("--", 1)[0].strip().rstrip(",")
        if not ligne:
            continue
        premier = ligne.split()[0].lower()
        if premier in _CONTRAINTES or not re.fullmatch(r"[a-z_][a-z0-9_]*", premier):
            continue
        colonnes.add(premier)
    return colonnes


def _decouper_selection(selection: str) -> list[str]:
    morceaux: list[str] = []
    courant: list[str] = []
    profondeur = 0
    for caractere in selection:
        if caractere == "(":
            profondeur += 1
        elif caractere == ")":
            profondeur -= 1
        if caractere == "," and profondeur == 0:
            morceaux.append("".join(courant))
            courant = []
        else:
            courant.append(caractere)
    if courant:
        morceaux.append("".join(courant))
    return morceaux


def _colonnes_vue(selection: str) -> set[str]:
    colonnes = set()
    for morceau in _decouper_selection(selection):
        alias = re.search(r"\bas\s+([a-z_][a-z0-9_]*)\s*$", morceau.strip(), re.IGNORECASE)
        if alias:
            colonnes.add(alias.group(1))
            continue
        token = morceau.strip().split()[-1].split(".")[-1]
        if re.fullmatch(r"[a-z_][a-z0-9_]*", token):
            colonnes.add(token)
    return colonnes


def _chaine(noeud: ast.AST | None, constantes: dict[str, str]) -> str | None:
    if isinstance(noeud, ast.Constant) and isinstance(noeud.value, str):
        return noeud.value
    if isinstance(noeud, ast.Name):
        return constantes.get(noeud.id)
    return None


def _valeur(noeud: ast.AST | None, constantes: dict[str, str]) -> str | None:
    directe = _chaine(noeud, constantes)
    if directe is not None:
        return directe
    texte = _texte(noeud)
    return texte or None


def _texte(noeud: ast.AST | None) -> str:
    if isinstance(noeud, ast.Constant) and isinstance(noeud.value, str):
        return noeud.value
    if isinstance(noeud, ast.JoinedStr):
        return "".join(_texte(valeur) for valeur in noeud.values)
    return ""


def _mapping(
    noeud: ast.AST | None,
    constantes: dict[str, str],
    variables: dict[str, dict[str, str | None]],
) -> dict[str, str | None] | None:
    if noeud is None:
        return {}
    if isinstance(noeud, ast.Name):
        return dict(variables.get(noeud.id, {}))
    if isinstance(noeud, ast.IfExp):
        gauche = _mapping(noeud.body, constantes, variables) or {}
        droite = _mapping(noeud.orelse, constantes, variables) or {}
        return {**gauche, **droite}
    if not isinstance(noeud, ast.Dict):
        return None
    resultat: dict[str, str | None] = {}
    for cle, valeur in zip(noeud.keys, noeud.values):
        if cle is None:
            etale = _mapping(valeur, constantes, variables)
            if etale is None:
                return None
            resultat.update(etale)
            continue
        nom = _chaine(cle, constantes)
        if nom is None:
            return None
        resultat[nom] = _valeur(valeur, constantes)
    return resultat


def _enfants(noeud: ast.AST):
    for enfant in ast.iter_child_nodes(noeud):
        if isinstance(enfant, (ast.FunctionDef, ast.AsyncFunctionDef, ast.ClassDef)):
            continue
        yield enfant
        yield from _enfants(enfant)


def _nom_appel(noeud: ast.AST) -> str | None:
    if isinstance(noeud, ast.Name):
        return noeud.id
    if isinstance(noeud, ast.Attribute):
        return noeud.attr
    return None


def _defaut_ordre(arbre: ast.AST) -> str:
    for noeud in ast.walk(arbre):
        if isinstance(noeud, ast.AsyncFunctionDef) and noeud.name == "_lire_lignes":
            for argument, defaut in zip(noeud.args.kwonlyargs, noeud.args.kw_defaults):
                if argument.arg == "ordre" and isinstance(defaut, ast.Constant):
                    return str(defaut.value)
    return "id.asc"


def extraire_requetes(chemin: Path) -> list[Requete]:
    arbre = ast.parse(chemin.read_text(encoding="utf-8"))
    constantes = dict(CONSTANTES)
    for noeud in arbre.body:
        if isinstance(noeud, ast.Assign):
            for cible in noeud.targets:
                valeur = _chaine(noeud.value, constantes)
                if isinstance(cible, ast.Name) and valeur is not None:
                    constantes[cible.id] = valeur
    defaut = _defaut_ordre(arbre)
    requetes: list[Requete] = []
    for noeud in ast.walk(arbre):
        if isinstance(noeud, (ast.FunctionDef, ast.AsyncFunctionDef)):
            if noeud.name in {"_lire_lignes", "select_tout"}:
                continue
            requetes.extend(_requetes_fonction(noeud, chemin, constantes, defaut))
    return requetes


def _requetes_fonction(
    fonction: ast.AST, chemin: Path, constantes: dict[str, str], defaut_ordre: str
) -> list[Requete]:
    variables: dict[str, dict[str, str | None]] = {}
    for enfant in _enfants(fonction):
        valeur = None
        cibles: list[ast.AST] = []
        if isinstance(enfant, ast.Assign) and len(enfant.targets) == 1:
            cibles = list(enfant.targets)
            valeur = enfant.value
        elif isinstance(enfant, ast.AnnAssign) and enfant.value is not None:
            cibles = [enfant.target]
            valeur = enfant.value
        for cible in cibles:
            if isinstance(cible, ast.Name) and valeur is not None:
                mapping = _mapping(valeur, constantes, variables)
                if mapping is not None:
                    if isinstance(valeur, (ast.Dict, ast.IfExp)):
                        variables[cible.id] = mapping
                    else:
                        variables[cible.id] = {**variables.get(cible.id, {}), **mapping}
            elif (
                isinstance(cible, ast.Subscript)
                and isinstance(cible.value, ast.Name)
                and isinstance(cible.slice, ast.Constant)
                and isinstance(cible.slice.value, str)
            ):
                variables.setdefault(cible.value.id, {})[cible.slice.value] = _valeur(
                    valeur, constantes
                )
    requetes = []
    for enfant in _enfants(fonction):
        if not isinstance(enfant, ast.Call):
            continue
        nom = _nom_appel(enfant.func)
        if nom not in {"select", "select_tout", "compter", "_lire_lignes"}:
            continue
        requete = _requete_appel(enfant, nom, chemin, constantes, variables, defaut_ordre)
        if requete is not None:
            requetes.append(requete)
    return requetes


def _requete_appel(
    appel: ast.Call,
    nom: str,
    chemin: Path,
    constantes: dict[str, str],
    variables: dict[str, dict[str, str | None]],
    defaut_ordre: str,
) -> Requete | None:
    arguments = list(appel.args)
    if nom == "_lire_lignes":
        if len(arguments) < 2:
            return None
        table = _chaine(arguments[1], constantes)
        params = _mapping(arguments[2], constantes, variables) if len(arguments) > 2 else {}
        if params is None:
            params = {}
        colonnes = "*"
        ordre = defaut_ordre
        for mot_cle in appel.keywords:
            if mot_cle.arg == "colonnes":
                colonnes = _chaine(mot_cle.value, constantes) or colonnes
            elif mot_cle.arg == "ordre":
                ordre = _chaine(mot_cle.value, constantes) or ordre
        params = {**params, "select": colonnes, "order": ordre}
        paginee = True
    else:
        index_table = next(
            (
                index
                for index, argument in enumerate(arguments)
                if _chaine(argument, constantes) is not None
            ),
            None,
        )
        if index_table is None:
            return None
        table = _chaine(arguments[index_table], constantes)
        params = (
            _mapping(arguments[index_table + 1], constantes, variables)
            if len(arguments) > index_table + 1
            else {}
        )
        if params is None:
            params = {}
        paginee = nom == "select_tout" or "order" in params
        if nom == "compter" and "select" not in params:
            params = {**params, "select": "id"}
    if table is None:
        return None
    lieu = f"{chemin.name}:{appel.lineno}"
    return Requete(
        table=table,
        select=params.get("select"),
        order=params.get("order"),
        filtres=_filtres(params, appel),
        lieu=lieu,
        paginee=paginee,
    )


def _filtres(params: dict[str, str | None], appel: ast.Call) -> set[str]:
    filtres = {cle for cle in params if cle not in RESERVEES}
    for mot_cle in ("and", "or"):
        if mot_cle not in params:
            continue
        texte = _texte_param(appel, mot_cle) or params.get(mot_cle) or ""
        filtres.update(_COLONNE_FILTRE.findall(texte))
    return filtres


def _texte_param(appel: ast.Call, nom: str) -> str:
    for argument in appel.args:
        texte = _texte_dans_dict(argument, nom)
        if texte:
            return texte
    return ""


def _texte_dans_dict(noeud: ast.AST, nom: str) -> str:
    if isinstance(noeud, ast.Dict):
        for cle, valeur in zip(noeud.keys, noeud.values):
            if isinstance(cle, ast.Constant) and cle.value == nom:
                return _texte(valeur)
            if cle is None:
                trouve = _texte_dans_dict(valeur, nom)
                if trouve:
                    return trouve
    if isinstance(noeud, ast.IfExp):
        return _texte_dans_dict(noeud.body, nom) or _texte_dans_dict(noeud.orelse, nom)
    if isinstance(noeud, ast.Name):
        return ""
    return ""


def ecarts_schema(schema: dict[str, set[str]], requetes: list[Requete]) -> list[str]:
    ecarts = []
    for requete in requetes:
        colonnes = schema.get(requete.table)
        if colonnes is None:
            ecarts.append(f"{requete.lieu} : table ou vue {requete.table} absente des migrations")
            continue
        if requete.select and requete.select != "*":
            for colonne in (morceau.strip() for morceau in requete.select.split(",")):
                if colonne and colonne != "*" and colonne not in colonnes:
                    ecarts.append(
                        f"{requete.lieu} : sélection {colonne} absente de {requete.table}"
                    )
        if requete.order:
            for colonne in (morceau.split(".")[0].strip() for morceau in requete.order.split(",")):
                if colonne and colonne not in colonnes:
                    ecarts.append(f"{requete.lieu} : tri {colonne} absent de {requete.table}")
        for colonne in sorted(requete.filtres):
            if colonne not in colonnes:
                ecarts.append(f"{requete.lieu} : filtre {colonne} absent de {requete.table}")
    return ecarts


def test_les_colonnes_demandees_existent_dans_les_migrations():
    schema = lire_schema(MIGRATIONS)
    requetes = []
    for chemin in sorted(SOURCES.rglob("*.py")):
        if chemin.name == "db.py":
            continue
        requetes.extend(extraire_requetes(chemin))
    assert requetes, "aucune requête extraite"
    assert any(requete.table == "inscription" and requete.paginee for requete in requetes)
    for table_attendue in (
        "dossier_pedagogique",
        "ressource_pedagogique",
        "ressource_classe",
        "fichier_ressource",
        "experience_ouverte_classe",
        "conversation",
        "message",
        "lecture_conversation",
        "journal_consultation_message",
    ):
        assert any(requete.table == table_attendue for requete in requetes), table_attendue
    ecarts = ecarts_schema(schema, requetes)
    assert ecarts == []
    for requete in requetes:
        if requete.table == "inscription" and requete.order:
            assert requete.order == "classe_id.asc,eleve_id.asc", requete.lieu


def test_un_tri_par_id_sur_inscription_est_refuse():
    schema = lire_schema(MIGRATIONS)
    assert "id" not in schema["inscription"]
    assert {"classe_id", "eleve_id", "cree_le"} <= schema["inscription"]
    ecarts = ecarts_schema(
        schema,
        [
            Requete(
                table="inscription",
                select="classe_id,eleve_id",
                order="id.asc",
                filtres={"classe_id"},
                lieu="ancien",
                paginee=True,
            )
        ],
    )
    assert ecarts == ["ancien : tri id absent de inscription"]
