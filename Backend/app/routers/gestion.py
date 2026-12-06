from collections import Counter, defaultdict
from datetime import date, datetime, timedelta, timezone
from statistics import mean
from typing import Any, Literal
from uuid import UUID, uuid4

from fastapi import APIRouter, Depends, Query

from app.auth import Utilisateur, exige
from app.colonnes import TENTATIVE
from app.constants import email_visible
from app.db import BaseDeDonnees, SupabaseServiceClient
from app.dependances import get_db, get_limiteur, get_service_db
from app.erreurs import ErreurApi
from app.routers.reponses import erreurs
from app.schemas.classes import ClasseResume
from app.schemas.gestion import (
    ActiviteClasse,
    ActiviteClasseUsage,
    ActiviteDansTemps,
    ActiviteJourSemaine,
    ActiviteMatiere,
    ActivitePeriode,
    AffectationEleves,
    ClasseCreation,
    ClassementEtablissement,
    ClasseModification,
    ContactCompteEtablissement,
    EleveActif,
    EleveEtablissement,
    EleveRecherche,
    EtablissementDetail,
    EtatEtablissement,
    EtatUtilisateur,
    FicheResultatsEleve,
    LigneJournalAcces,
    ModificationEtablissement,
    ModificationUtilisateur,
    PageElevesRecherche,
    PageElevesEtablissement,
    PageEnseignantsEtablissement,
    EnseignantEtablissement,
    PageJournalAcces,
    PersonnelEtablissement,
    RapportEtablissement,
    RapportNationalLigne,
    RapportTentative,
    SimulationPopulaire,
    StatMatiere,
    StatistiquesEtablissement,
    TableauEtablissementComplet,
    TableauMinistereComplet,
    TentativeEleve,
    UsageEtablissement,
)
from app.services.limiteur import LimiteurDebit
from app.services.identifiants import generer_mot_de_passe_syllabique

router = APIRouter(tags=["gestion"])


def _verifier_limite(limiteur: LimiteurDebit, cle: str) -> None:
    attente = limiteur.verifier(cle)
    if attente is not None:
        raise ErreurApi(
            429,
            "limite_depassee",
            "Trop de requêtes. Réessaie plus tard.",
            {"reessayer_dans_s": attente},
            {"Retry-After": str(attente)},
        )


async def _lire_lignes(
    db: SupabaseServiceClient,
    table: str,
    filtres: dict[str, str] | None = None,
    *,
    colonnes: str = "*",
    ordre: str = "id.asc",
) -> list[dict[str, Any]]:
    return await db.select_tout(
        table,
        {"select": colonnes, **(filtres or {}), "order": ordre},
    )


async def _lire_etablissement(
    service_db: SupabaseServiceClient, etablissement_id: UUID
) -> dict[str, Any]:
    lignes = await service_db.select(
        "etablissement",
        {
            "id": f"eq.{etablissement_id}",
            "select": "id,nom,commune,region,actif,motif_desactivation",
            "limit": "1",
        },
    )
    if not lignes:
        raise ErreurApi(404, "introuvable", "Établissement introuvable.")
    return lignes[0]


async def _lire_responsable(
    service_db: SupabaseServiceClient, etablissement_id: UUID
) -> dict[str, Any]:
    profils = await service_db.select(
        "profil",
        {
            "role": "eq.etablissement",
            "etablissement_id": f"eq.{etablissement_id}",
            "select": "id,nom_complet,identifiant,actif",
            "order": "id.asc",
            "limit": "2",
        },
    )
    if len(profils) != 1:
        raise ErreurApi(
            409,
            "conflit",
            "L'établissement doit avoir exactement un compte responsable associé.",
        )
    return profils[0]


async def _modifier_infos_etablissement(
    service_db: SupabaseServiceClient,
    etablissement_id: UUID,
    corps: ModificationEtablissement,
) -> dict[str, Any]:
    await _lire_etablissement(service_db, etablissement_id)
    champs = corps.model_dump(exclude_unset=True)
    champs_etablissement = {
        cle: valeur
        for cle, valeur in champs.items()
        if cle in {"nom", "commune", "region"} and (valeur is not None or cle != "nom")
    }
    if "nom" in champs and champs["nom"] is None:
        raise ErreurApi(422, "donnees_invalides", "Le nom de l'établissement ne peut pas être vide.")
    if champs_etablissement:
        await service_db.mettre_a_jour(
            "etablissement", {"id": f"eq.{etablissement_id}"}, champs_etablissement
        )
    if any(cle in champs for cle in ("nom_complet", "email", "telephone")):
        responsable = await _lire_responsable(service_db, etablissement_id)
        await _modifier_compte(
            service_db,
            str(responsable["id"]),
            {cle: champs[cle] for cle in ("nom_complet", "email", "telephone") if cle in champs},
        )
    return await _lire_etablissement(service_db, etablissement_id)


def _page(elements: list, page: int, taille: int) -> tuple[list, int]:
    debut = (page - 1) * taille
    return elements[debut : debut + taille], len(elements)


def _instant(valeur: Any) -> datetime:
    """Instant UTC de `debut_le`. Le Togo (Africa/Lome) est à UTC+0 toute l'année."""
    instant = datetime.fromisoformat(str(valeur).replace("Z", "+00:00"))
    if instant.tzinfo is None:
        return instant.replace(tzinfo=timezone.utc)
    return instant.astimezone(timezone.utc)


async def _contact_compte(
    service_db: SupabaseServiceClient, profil: dict[str, Any]
) -> dict[str, Any]:
    compte_auth = await service_db.lire_utilisateur_auth(str(profil["id"]))
    telephones = await service_db.select(
        "profil_telephone",
        {
            "profil_id": f"eq.{profil['id']}",
            "select": "telephone",
            "limit": "1",
        },
    )
    return {
        **profil,
        "email": email_visible(compte_auth.get("email")),
        "telephone": telephones[0]["telephone"] if telephones else None,
    }


def _calculer_stats(
    profils: list[dict[str, Any]],
    classes: list[dict[str, Any]],
    tentatives: list[dict[str, Any]],
    experiences: list[dict[str, Any]],
) -> StatistiquesEtablissement:
    experience_par_id = {str(item["id"]): item for item in experiences}
    par_matiere: dict[str, list[dict[str, Any]]] = defaultdict(list)
    scores: list[float] = []
    debuts: list[datetime] = []
    for tentative in tentatives:
        if tentative.get("debut_le"):
            debuts.append(_instant(tentative["debut_le"]))
        experience = experience_par_id.get(str(tentative["experience_id"]))
        if experience is None:
            continue
        par_matiere[str(experience["matiere"])].append(tentative)
        if tentative.get("score") is not None:
            scores.append(float(tentative["score"]))
    return StatistiquesEtablissement(
        nombre_eleves=sum(
            1 for profil in profils
            if profil["role"] == "eleve" and profil.get("actif", True)
        ),
        nombre_enseignants=sum(
            1 for profil in profils
            if profil["role"] == "enseignant" and profil.get("actif", True)
        ),
        nombre_classes=len(classes),
        simulations_realisees=len(debuts),
        derniere_activite=max(debuts) if debuts else None,
        score_moyen=round(mean(scores), 2) if scores else None,
        par_matiere=[
            StatMatiere(
                matiere=matiere,
                nombre_tentatives=len(lignes),
                score_moyen=(
                    round(
                        mean(
                            float(ligne["score"])
                            for ligne in lignes
                            if ligne.get("score") is not None
                        ),
                        2,
                    )
                    if any(ligne.get("score") is not None for ligne in lignes)
                    else None
                ),
            )
            for matiere, lignes in sorted(par_matiere.items())
        ],
    )


async def _donnees_etablissement(
    service_db: SupabaseServiceClient, etablissement_id: UUID
) -> tuple[
    dict[str, Any],
    list[dict[str, Any]],
    list[dict[str, Any]],
    list[dict[str, Any]],
    list[dict[str, Any]],
    list[dict[str, Any]],
]:
    etablissement = await _lire_etablissement(service_db, etablissement_id)
    profils = await _lire_lignes(
        service_db,
        "profil",
        {"etablissement_id": f"eq.{etablissement_id}", "role": "in.(eleve,enseignant)"},
        colonnes="id,nom_complet,role,identifiant,actif",
    )
    classes = await _lire_lignes(
        service_db,
        "classe",
        {"etablissement_id": f"eq.{etablissement_id}"},
        colonnes="id,enseignant_id,nom,niveau",
    )
    inscriptions = await _lire_lignes(
        service_db,
        "inscription",
        {"classe_id": f"in.({','.join(str(item['id']) for item in classes)})"}
        if classes
        else {"classe_id": "eq.00000000-0000-4000-8000-000000000000"},
        colonnes="classe_id,eleve_id",
        ordre="classe_id.asc,eleve_id.asc",
    )
    eleve_ids = [
        str(profil["id"]) for profil in profils if profil["role"] == "eleve"
    ]
    tentatives = await _lire_lignes(
        service_db,
        "tentative",
        {"eleve_id": f"in.({','.join(eleve_ids)})"}
        if eleve_ids
        else {"eleve_id": "eq.00000000-0000-4000-8000-000000000000"},
        colonnes=TENTATIVE,
        ordre="debut_le.desc,id.asc",
    )
    experiences = await _lire_lignes(
        service_db, "experience", colonnes="id,titre,matiere", ordre="id.asc"
    )
    return etablissement, profils, classes, inscriptions, tentatives, experiences


@router.patch(
    "/etablissements/{etablissement_id}",
    response_model=dict,
    summary="Modifier les informations d'un établissement",
    responses=erreurs(401, 403, 404, 409, 422, 429, 502, 503),
)
async def modifier_etablissement(
    etablissement_id: UUID,
    corps: ModificationEtablissement,
    utilisateur: Utilisateur = Depends(exige("ministere")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    _verifier_limite(limiteur, f"modifier-etablissement:{utilisateur.id}")
    return await _modifier_infos_etablissement(service_db, etablissement_id, corps)


@router.patch(
    "/etablissements/{etablissement_id}/etat",
    response_model=dict,
    summary="Désactiver ou réactiver un établissement",
    responses=erreurs(401, 403, 404, 422, 429, 502, 503),
)
async def changer_etat_etablissement(
    etablissement_id: UUID,
    corps: EtatEtablissement,
    utilisateur: Utilisateur = Depends(exige("ministere")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    _verifier_limite(limiteur, f"etat-etablissement:{utilisateur.id}")
    await _lire_etablissement(service_db, etablissement_id)
    if corps.actif and corps.motif is not None:
        raise ErreurApi(
            422,
            "donnees_invalides",
            "Un motif ne peut être fourni que lors de la désactivation.",
        )
    await service_db.mettre_a_jour(
        "etablissement",
        {"id": f"eq.{etablissement_id}"},
        {
            "actif": corps.actif,
            "motif_desactivation": None if corps.actif else corps.motif,
        },
    )
    return await _lire_etablissement(service_db, etablissement_id)


@router.post(
    "/etablissements/{etablissement_id}/reinitialiser-mot-de-passe",
    response_model=dict,
    summary="Réinitialiser le mot de passe du responsable d'établissement",
    responses=erreurs(401, 403, 404, 409, 429, 502, 503),
)
async def reinitialiser_mot_de_passe_etablissement(
    etablissement_id: UUID,
    utilisateur: Utilisateur = Depends(exige("ministere")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    _verifier_limite(limiteur, f"reinitialiser-etablissement:{utilisateur.id}")
    responsable = await _lire_responsable(service_db, etablissement_id)
    mot_de_passe = generer_mot_de_passe_syllabique()
    await service_db.mettre_a_jour(
        "profil",
        {"id": f"eq.{responsable['id']}"},
        {"doit_changer_mot_de_passe": True},
    )
    await service_db.reinitialiser_mot_de_passe_auth(
        str(responsable["id"]), mot_de_passe
    )
    return {
        "id": responsable["id"],
        "nom_complet": responsable["nom_complet"],
        "identifiant": responsable["identifiant"],
        "mot_de_passe_provisoire": mot_de_passe,
    }


@router.get(
    "/etablissements/{etablissement_id}/fiche",
    response_model=EtablissementDetail,
    summary="Consulter les informations agrégées d'un établissement",
    responses=erreurs(401, 403, 404, 429, 502, 503),
)
async def fiche_etablissement_ministere(
    etablissement_id: UUID,
    utilisateur: Utilisateur = Depends(exige("ministere")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    _verifier_limite(limiteur, f"fiche-etablissement:{utilisateur.id}")
    return await _fiche_etablissement(service_db, etablissement_id)


async def _fiche_etablissement(
    service_db: SupabaseServiceClient, etablissement_id: UUID
) -> EtablissementDetail:
    (
        etablissement,
        profils,
        classes,
        inscriptions,
        tentatives,
        experiences,
    ) = await _donnees_etablissement(service_db, etablissement_id)
    tentatives_par_classe = Counter(
        str(item["classe_id"]) for item in tentatives if item.get("classe_id")
    )
    stats = _calculer_stats(profils, classes, tentatives, experiences)
    responsable = await _lire_responsable(service_db, etablissement_id)
    contact_responsable = await _contact_compte(service_db, responsable)
    return EtablissementDetail(
        **etablissement,
        statistiques=stats,
        responsable=contact_responsable,
        enseignants=[
            {
                **profil,
                "classes": [
                    item["nom"]
                    for item in classes
                    if str(item["enseignant_id"]) == str(profil["id"])
                ],
            }
            for profil in profils
            if profil["role"] == "enseignant"
        ],
        classes=[
            {
                **classe,
                "nombre_eleves": sum(
                    1 for item in inscriptions if str(item["classe_id"]) == str(classe["id"])
                ),
                "nombre_tentatives": tentatives_par_classe[str(classe["id"])],
            }
            for classe in classes
        ],
    )


async def _eleves_etablissement_detail(
    service_db: SupabaseServiceClient,
    etablissement_id: UUID,
    recherche: str,
    classe_id: UUID | None,
    page: int,
    taille: int,
    tri: Literal["nom", "simulations", "activite"],
) -> PageElevesEtablissement:
    _, profils, classes, inscriptions, tentatives, _ = await _donnees_etablissement(
        service_db, etablissement_id
    )
    noms_classes: dict[str, str] = {
        str(classe["id"]): str(classe["nom"]) for classe in classes
    }
    classes_par_eleve: dict[str, set[str]] = defaultdict(set)
    inscription_eleve_classe: dict[str, set[str]] = defaultdict(set)
    for inscription in inscriptions:
        eid = str(inscription["eleve_id"])
        cid = str(inscription["classe_id"])
        inscription_eleve_classe[eid].add(cid)
        if cid in noms_classes:
            classes_par_eleve[eid].add(noms_classes[cid])
    tentatives_par_eleve: dict[str, list[dict[str, Any]]] = defaultdict(list)
    for tentative in tentatives:
        tentatives_par_eleve[str(tentative["eleve_id"])].append(tentative)
    nom_recherche = recherche.strip().casefold()
    lignes: list[EleveEtablissement] = []
    for profil in profils:
        if profil["role"] != "eleve":
            continue
        eid = str(profil["id"])
        if nom_recherche and nom_recherche not in str(profil["nom_complet"]).casefold():
            continue
        if classe_id is not None and str(classe_id) not in inscription_eleve_classe[eid]:
            continue
        essais = tentatives_par_eleve[eid]
        dates = {_instant(tentative["debut_le"]).date() for tentative in essais}
        derniers = [_instant(tentative["debut_le"]) for tentative in essais]
        lignes.append(
            EleveEtablissement(
                id=profil["id"],
                nom_complet=profil["nom_complet"],
                identifiant=profil["identifiant"],
                actif=profil.get("actif", True),
                classes=sorted(classes_par_eleve[eid]),
                classe_ids=[
                    UUID(cid) for cid in sorted(inscription_eleve_classe[eid])
                ],
                simulations_realisees=len(essais),
                jours_activite=len(dates),
                derniere_activite=max(derniers) if derniers else None,
            )
        )
    if tri == "simulations":
        lignes.sort(
            key=lambda item: (
                -item.simulations_realisees,
                item.nom_complet.casefold(),
                str(item.id),
            )
        )
    elif tri == "activite":
        lignes.sort(
            key=lambda item: (
                item.derniere_activite is None,
                -(item.derniere_activite.timestamp()) if item.derniere_activite else 0,
                item.nom_complet.casefold(),
                str(item.id),
            )
        )
    else:
        lignes.sort(key=lambda item: (item.nom_complet.casefold(), str(item.id)))
    selection, total = _page(lignes, page, taille)
    return PageElevesEtablissement(
        elements=selection,
        page=page,
        taille=taille,
        total=total,
    )


@router.get(
    "/etablissements/{etablissement_id}/eleves",
    response_model=PageElevesEtablissement,
    summary="Lister les élèves de l'établissement avec leurs compteurs",
    responses=erreurs(401, 403, 404, 422, 429, 502, 503),
)
async def eleves_etablissement_ministere(
    etablissement_id: UUID,
    recherche: str = Query(default="", max_length=100),
    classe_id: UUID | None = None,
    tri: Literal["nom", "simulations", "activite"] = Query(default="nom"),
    page: int = Query(default=1, ge=1),
    taille: int = Query(default=50, ge=1, le=100),
    utilisateur: Utilisateur = Depends(exige("ministere")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    _verifier_limite(limiteur, f"eleves-etablissement:{utilisateur.id}")
    await _lire_etablissement(service_db, etablissement_id)
    return await _eleves_etablissement_detail(
        service_db, etablissement_id, recherche, classe_id, page, taille, tri
    )


@router.get(
    "/mon-etablissement/eleves",
    response_model=PageElevesEtablissement,
    summary="Lister les élèves de son établissement",
    responses=erreurs(401, 403, 404, 422, 429, 502, 503),
)
async def eleves_mon_etablissement(
    recherche: str = Query(default="", max_length=100),
    classe_id: UUID | None = None,
    tri: Literal["nom", "simulations", "activite"] = Query(default="nom"),
    page: int = Query(default=1, ge=1),
    taille: int = Query(default=50, ge=1, le=100),
    utilisateur: Utilisateur = Depends(exige("etablissement")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    _verifier_limite(limiteur, f"eleves-mon-etablissement:{utilisateur.id}")
    return await _eleves_etablissement_detail(
        service_db,
        UUID(utilisateur.etablissement_id),
        recherche,
        classe_id,
        page,
        taille,
        tri,
    )


async def _enseignants_etablissement_detail(
    service_db: SupabaseServiceClient,
    etablissement_id: UUID,
    recherche: str,
    page: int,
    taille: int,
) -> PageEnseignantsEtablissement:
    _, profils, classes, _, _, _ = await _donnees_etablissement(
        service_db, etablissement_id
    )
    nom_recherche = recherche.strip().casefold()
    lignes: list[EnseignantEtablissement] = []
    for profil in profils:
        if profil["role"] != "enseignant":
            continue
        if nom_recherche and nom_recherche not in str(profil["nom_complet"]).casefold():
            continue
        lignes.append(
            EnseignantEtablissement(
                id=profil["id"],
                nom_complet=profil["nom_complet"],
                identifiant=profil["identifiant"],
                actif=profil.get("actif", True),
                classes=[
                    str(classe["nom"])
                    for classe in classes
                    if str(classe["enseignant_id"]) == str(profil["id"])
                ],
                activite=None,
            )
        )
    lignes.sort(key=lambda item: (item.nom_complet.casefold(), str(item.id)))
    selection, total = _page(lignes, page, taille)
    return PageEnseignantsEtablissement(
        elements=selection,
        page=page,
        taille=taille,
        total=total,
    )


@router.get(
    "/etablissements/{etablissement_id}/enseignants",
    response_model=PageEnseignantsEtablissement,
    summary="Lister les enseignants de l'établissement",
    responses=erreurs(401, 403, 404, 422, 429, 502, 503),
)
async def enseignants_etablissement_ministere(
    etablissement_id: UUID,
    recherche: str = Query(default="", max_length=100),
    page: int = Query(default=1, ge=1),
    taille: int = Query(default=50, ge=1, le=100),
    utilisateur: Utilisateur = Depends(exige("ministere")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    _verifier_limite(limiteur, f"enseignants-etablissement:{utilisateur.id}")
    await _lire_etablissement(service_db, etablissement_id)
    return await _enseignants_etablissement_detail(
        service_db, etablissement_id, recherche, page, taille
    )


@router.get(
    "/mon-etablissement/enseignants",
    response_model=PageEnseignantsEtablissement,
    summary="Lister les enseignants de son établissement",
    responses=erreurs(401, 403, 404, 422, 429, 502, 503),
)
async def enseignants_mon_etablissement(
    recherche: str = Query(default="", max_length=100),
    page: int = Query(default=1, ge=1),
    taille: int = Query(default=50, ge=1, le=100),
    utilisateur: Utilisateur = Depends(exige("etablissement")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    _verifier_limite(limiteur, f"enseignants-mon-etablissement:{utilisateur.id}")
    return await _enseignants_etablissement_detail(
        service_db,
        UUID(utilisateur.etablissement_id),
        recherche,
        page,
        taille,
    )


async def _usage_etablissement_detail(
    service_db: SupabaseServiceClient,
    etablissement_id: UUID,
    granularity: Literal["jour", "semaine", "mois"],
    jours: int,
) -> UsageEtablissement:
    _, profils, classes, _, tentatives, experiences = await _donnees_etablissement(
        service_db, etablissement_id
    )
    eleves = {
        str(profil["id"])
        for profil in profils
        if profil["role"] == "eleve"
    }
    maintenant = datetime.now(timezone.utc)
    debut = maintenant - timedelta(days=int(jours))
    essais = []
    for tentative in tentatives:
        if str(tentative["eleve_id"]) not in eleves:
            continue
        debut_tentative = _instant(tentative["debut_le"])
        if debut_tentative >= debut and debut_tentative <= maintenant:
            essais.append((tentative, debut_tentative))
    noms_jours = [
        "lundi",
        "mardi",
        "mercredi",
        "jeudi",
        "vendredi",
        "samedi",
        "dimanche",
    ]
    compte_jours = {jour: 0 for jour in noms_jours}
    for _, debut_tentative in essais:
        compte_jours[noms_jours[debut_tentative.weekday()]] += 1
    compte_temps: dict[str, int] = {}
    for _, debut_tentative in essais:
        if granularity == "jour":
            cle = debut_tentative.date().isoformat()
        elif granularity == "semaine":
            lundi = debut_tentative.date() - timedelta(
                days=debut_tentative.weekday()
            )
            cle = lundi.isoformat()
        else:
            cle = debut_tentative.strftime("%Y-%m")
        compte_temps[cle] = compte_temps.get(cle, 0) + 1
    experiences_par_id = {str(experience["id"]): experience for experience in experiences}
    compte_matieres: dict[str, list[dict[str, Any]]] = defaultdict(list)
    compte_experiences: dict[str, list[dict[str, Any]]] = defaultdict(list)
    compte_classes: dict[str, list[dict[str, Any]]] = defaultdict(list)
    for tentative, _ in essais:
        experience = experiences_par_id.get(str(tentative["experience_id"]))
        if experience is not None:
            compte_matieres[str(experience["matiere"])].append(tentative)
            compte_experiences[str(experience["id"])].append(tentative)
        if tentative.get("classe_id") is not None:
            compte_classes[str(tentative["classe_id"])].append(tentative)
    derniere = max((debut for _, debut in essais), default=None)
    return UsageEtablissement(
        simulations_realisees=len(essais),
        derniere_activite=derniere,
        par_jour_semaine=[
            ActiviteJourSemaine(jour=jour, nombre_tentatives=compte_jours[jour])
            for jour in noms_jours
        ],
        dans_temps=[
            ActiviteDansTemps(periode=periode, nombre_tentatives=nombre)
            for periode, nombre in sorted(compte_temps.items())
        ],
        par_matiere=[
            ActiviteMatiere(
                matiere=matiere,
                nombre_tentatives=len(lignes),
                simulations_realisees=len(lignes),
            )
            for matiere, lignes in sorted(compte_matieres.items())
        ],
        simulations_plus_utilisees=[
            SimulationPopulaire(
                experience_id=experience_id,
                titre=experiences_par_id[experience_id]["titre"],
                nombre_tentatives=len(lignes),
                score_moyen=(
                    round(
                        mean(
                            float(ligne["score"])
                            for ligne in lignes
                            if ligne.get("score") is not None
                        ),
                        2,
                    )
                    if any(ligne.get("score") is not None for ligne in lignes)
                    else None
                ),
            )
            for experience_id, lignes in sorted(
                compte_experiences.items(),
                key=lambda item: (-len(item[1]), item[0]),
            )[:10]
        ],
        par_classe=[
            ActiviteClasseUsage(
                classe_id=UUID(str(classe["id"])),
                nom=str(classe["nom"]),
                nombre_tentatives=len(compte_classes[str(classe["id"])]),
                simulations_realisees=len(compte_classes[str(classe["id"])]),
            )
            for classe in classes
        ],
    )


@router.get(
    "/etablissements/{etablissement_id}/usage",
    response_model=UsageEtablissement,
    summary="Lire les statistiques d'utilisation de l'établissement",
    responses=erreurs(401, 403, 404, 422, 429, 502, 503),
)
async def usage_etablissement_ministere(
    etablissement_id: UUID,
    granularity: Literal["jour", "semaine", "mois"] = Query(default="jour"),
    jours: int = Query(default=30),
    utilisateur: Utilisateur = Depends(exige("ministere")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    _verifier_limite(limiteur, f"usage-etablissement:{utilisateur.id}")
    if jours not in (7, 30, 90):
        raise ErreurApi(422, "donnees_invalides", "La période doit valoir 7, 30 ou 90 jours.")
    await _lire_etablissement(service_db, etablissement_id)
    return await _usage_etablissement_detail(
        service_db, etablissement_id, granularity, jours
    )


@router.get(
    "/mon-etablissement/usage",
    response_model=UsageEtablissement,
    summary="Lire les statistiques d'utilisation de son établissement",
    responses=erreurs(401, 403, 404, 422, 429, 502, 503),
)
async def usage_mon_etablissement(
    granularity: Literal["jour", "semaine", "mois"] = Query(default="jour"),
    jours: int = Query(default=30),
    utilisateur: Utilisateur = Depends(exige("etablissement")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    if jours not in (7, 30, 90):
        raise ErreurApi(422, "donnees_invalides", "La période doit valoir 7, 30 ou 90 jours.")
    _verifier_limite(limiteur, f"usage-mon-etablissement:{utilisateur.id}")
    return await _usage_etablissement_detail(
        service_db,
        UUID(utilisateur.etablissement_id),
        granularity,
        jours,
    )


async def _modifier_compte(
    service_db: SupabaseServiceClient,
    profil_id: str,
    champs: dict[str, Any],
) -> None:
    if "nom_complet" in champs:
        if champs["nom_complet"] is None:
            raise ErreurApi(422, "donnees_invalides", "Le nom ne peut pas être vide.")
        await service_db.mettre_a_jour(
            "profil", {"id": f"eq.{profil_id}"}, {"nom_complet": champs["nom_complet"]}
        )
    auth_values: dict[str, Any] = {}
    if "email" in champs:
        if champs["email"] is None:
            raise ErreurApi(422, "donnees_invalides", "L'adresse e-mail ne peut pas être vide.")
        auth_values.update(email=champs["email"].lower(), email_confirm=True)
    if "telephone" in champs:
        auth_values["phone"] = champs["telephone"]
        rows = await service_db.select(
            "profil_telephone",
            {"profil_id": f"eq.{profil_id}", "select": "profil_id", "limit": "1"},
        )
        if champs["telephone"] is None:
            if rows:
                await service_db.supprimer(
                    "profil_telephone", {"profil_id": f"eq.{profil_id}"}
                )
        elif rows:
            await service_db.mettre_a_jour(
                "profil_telephone",
                {"profil_id": f"eq.{profil_id}"},
                {"telephone": champs["telephone"]},
            )
        else:
            await service_db.insert(
                "profil_telephone",
                {"profil_id": profil_id, "telephone": champs["telephone"]},
            )
    if auth_values:
        await service_db.mettre_a_jour_utilisateur_auth(profil_id, auth_values)


@router.get(
    "/mon-etablissement",
    response_model=EtablissementDetail,
    summary="Lire la fiche de son établissement",
    responses=erreurs(401, 403, 404, 409, 429, 502, 503),
)
async def lire_mon_etablissement(
    utilisateur: Utilisateur = Depends(exige("etablissement")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    _verifier_limite(limiteur, f"lire-mon-etablissement:{utilisateur.id}")
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    return await _fiche_etablissement(
        service_db, UUID(utilisateur.etablissement_id)
    )


@router.patch(
    "/mon-etablissement",
    response_model=dict,
    summary="Modifier les informations de son établissement",
    responses=erreurs(401, 403, 404, 409, 422, 429, 502, 503),
)
async def modifier_mon_etablissement(
    corps: ModificationEtablissement,
    utilisateur: Utilisateur = Depends(exige("etablissement")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    _verifier_limite(limiteur, f"modifier-mon-etablissement:{utilisateur.id}")
    return await _modifier_infos_etablissement(
        service_db,
        utilisateur.etablissement_id,
        corps,
    )


@router.get(
    "/etablissement/personnel",
    response_model=list[PersonnelEtablissement],
    summary="Lister les enseignants et élèves de son établissement",
    responses=erreurs(401, 403, 429, 502, 503),
)
async def personnel_etablissement(
    utilisateur: Utilisateur = Depends(exige("etablissement")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    _verifier_limite(limiteur, f"personnel-etablissement:{utilisateur.id}")
    (
        _,
        profils,
        classes,
        inscriptions,
        _,
        _,
    ) = await _donnees_etablissement(service_db, UUID(utilisateur.etablissement_id))
    noms_classes = {str(item["id"]): item["nom"] for item in classes}
    classes_eleve: dict[str, list[str]] = defaultdict(list)
    for inscription in inscriptions:
        nom = noms_classes.get(str(inscription["classe_id"]))
        if nom:
            classes_eleve[str(inscription["eleve_id"])].append(nom)
    return [
        PersonnelEtablissement(
            id=profil["id"],
            nom_complet=profil["nom_complet"],
            identifiant=profil["identifiant"],
            role=profil["role"],
            actif=profil.get("actif", True),
            classes=(
                [
                    item["nom"]
                    for item in classes
                    if str(item["enseignant_id"]) == str(profil["id"])
                ]
                if profil["role"] == "enseignant"
                else classes_eleve.get(str(profil["id"]), [])
            ),
        )
        for profil in profils
    ]


async def _profil_etablissement(
    service_db: SupabaseServiceClient, utilisateur_id: UUID, etablissement_id: str
) -> dict[str, Any]:
    profils = await service_db.select(
        "profil",
        {
            "id": f"eq.{utilisateur_id}",
            "etablissement_id": f"eq.{etablissement_id}",
            "role": "in.(eleve,enseignant)",
            "select": "id,nom_complet,role,identifiant,actif",
            "limit": "1",
        },
    )
    if not profils:
        raise ErreurApi(404, "introuvable", "Compte introuvable dans cet établissement.")
    return profils[0]


@router.get(
    "/utilisateurs/{utilisateur_id}",
    response_model=ContactCompteEtablissement,
    summary="Lire les coordonnées d'un compte de son établissement",
    responses=erreurs(401, 403, 404, 429, 502, 503),
)
async def lire_contact_utilisateur(
    utilisateur_id: UUID,
    utilisateur: Utilisateur = Depends(exige("etablissement")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    _verifier_limite(limiteur, f"contact-utilisateur:{utilisateur.id}")
    profil = await _profil_etablissement(
        service_db, utilisateur_id, utilisateur.etablissement_id
    )
    return await _contact_compte(service_db, profil)


@router.patch(
    "/utilisateurs/{utilisateur_id}",
    response_model=dict,
    summary="Modifier un élève ou un enseignant de son établissement",
    responses=erreurs(401, 403, 404, 409, 422, 429, 502, 503),
)
async def modifier_utilisateur(
    utilisateur_id: UUID,
    corps: ModificationUtilisateur,
    utilisateur: Utilisateur = Depends(exige("etablissement")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    _verifier_limite(limiteur, f"modifier-utilisateur:{utilisateur.id}")
    profil = await _profil_etablissement(
        service_db, utilisateur_id, utilisateur.etablissement_id
    )
    champs = corps.model_dump(exclude_unset=True)
    if profil["role"] == "eleve" and champs.get("telephone") is not None:
        raise ErreurApi(422, "donnees_invalides", "Un compte élève ne peut pas avoir de numéro de téléphone.")
    await _modifier_compte(service_db, str(utilisateur_id), champs)
    return {**profil, **{cle: valeur for cle, valeur in champs.items() if cle != "email"}}


@router.patch(
    "/utilisateurs/{utilisateur_id}/etat",
    response_model=dict,
    summary="Désactiver ou réactiver un élève ou un enseignant",
    responses=erreurs(401, 403, 404, 429, 502, 503),
)
async def changer_etat_utilisateur(
    utilisateur_id: UUID,
    corps: EtatUtilisateur,
    utilisateur: Utilisateur = Depends(exige("etablissement")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    _verifier_limite(limiteur, f"etat-utilisateur:{utilisateur.id}")
    profil = await _profil_etablissement(
        service_db, utilisateur_id, utilisateur.etablissement_id
    )
    lignes = await service_db.mettre_a_jour(
        "profil",
        {"id": f"eq.{utilisateur_id}", "etablissement_id": f"eq.{utilisateur.etablissement_id}"},
        {"actif": corps.actif},
    )
    if not lignes:
        raise ErreurApi(404, "introuvable", "Compte introuvable dans cet établissement.")
    return {**profil, "actif": corps.actif}


@router.delete(
    "/utilisateurs/{utilisateur_id}",
    response_model=dict,
    summary="Supprimer un élève ou un enseignant sans historique",
    responses=erreurs(401, 403, 404, 409, 429, 502, 503),
)
async def supprimer_utilisateur(
    utilisateur_id: UUID,
    utilisateur: Utilisateur = Depends(exige("etablissement")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    _verifier_limite(limiteur, f"supprimer-utilisateur:{utilisateur.id}")
    profil = await _profil_etablissement(
        service_db, utilisateur_id, utilisateur.etablissement_id
    )
    filtres_tentatives = {"eleve_id": f"eq.{utilisateur_id}"}
    filtres_classes = {"enseignant_id": f"eq.{utilisateur_id}"}
    tentatives = await service_db.select("tentative", {**filtres_tentatives, "select": "id", "limit": "1"})
    classes = await service_db.select("classe", {**filtres_classes, "select": "id", "limit": "1"})
    journaux = await service_db.select(
        "journal_acces_eleve",
        {"eleve_id": f"eq.{utilisateur_id}", "select": "id", "limit": "1"},
    )
    if tentatives or classes or journaux:
        raise ErreurApi(
            409,
            "conflit",
            "Ce compte possède un historique, des consultations journalisées ou des classes associées. Désactivez-le pour conserver les données.",
        )
    await service_db.supprimer_utilisateur_auth(str(profil["id"]))
    return {"etat": "supprime"}


@router.post(
    "/classes",
    response_model=ClasseResume,
    status_code=201,
    summary="Créer une classe dans son établissement",
    responses=erreurs(401, 403, 404, 409, 422, 429, 502, 503),
)
async def creer_classe(
    corps: ClasseCreation,
    utilisateur: Utilisateur = Depends(exige("etablissement")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    _verifier_limite(limiteur, f"creer-classe:{utilisateur.id}")
    await _valider_enseignant(
        service_db, corps.enseignant_id, utilisateur.etablissement_id
    )
    lignes = await service_db.insert(
        "classe",
        {
            "id": str(uuid4()),
            "etablissement_id": utilisateur.etablissement_id,
            "enseignant_id": str(corps.enseignant_id),
            "nom": corps.nom,
            "niveau": corps.niveau,
        },
    )
    if not lignes:
        raise ErreurApi(502, "base_indisponible", "La classe n'a pas été créée.")
    return lignes[0]


async def _valider_enseignant(
    service_db: SupabaseServiceClient,
    enseignant_id: UUID,
    etablissement_id: str,
) -> None:
    profils = await service_db.select(
        "profil",
        {
            "id": f"eq.{enseignant_id}",
            "etablissement_id": f"eq.{etablissement_id}",
            "role": "eq.enseignant",
            "actif": "eq.true",
            "select": "id",
            "limit": "1",
        },
    )
    if not profils:
        raise ErreurApi(404, "introuvable", "Enseignant actif introuvable dans cet établissement.")


async def _lire_classe_etablissement(
    service_db: SupabaseServiceClient, classe_id: UUID, etablissement_id: str
) -> dict[str, Any]:
    classes = await service_db.select(
        "classe",
        {
            "id": f"eq.{classe_id}",
            "etablissement_id": f"eq.{etablissement_id}",
            "select": "id,etablissement_id,enseignant_id,nom,niveau",
            "limit": "1",
        },
    )
    if not classes:
        raise ErreurApi(404, "introuvable", "Classe introuvable dans cet établissement.")
    return classes[0]


@router.patch(
    "/classes/{classe_id}",
    response_model=ClasseResume,
    summary="Modifier une classe de son établissement",
    responses=erreurs(401, 403, 404, 409, 422, 429, 502, 503),
)
async def modifier_classe(
    classe_id: UUID,
    corps: ClasseModification,
    utilisateur: Utilisateur = Depends(exige("etablissement")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    _verifier_limite(limiteur, f"modifier-classe:{utilisateur.id}")
    classe = await _lire_classe_etablissement(
        service_db, classe_id, utilisateur.etablissement_id
    )
    champs = corps.model_dump(exclude_unset=True)
    if "enseignant_id" in champs:
        if champs["enseignant_id"] is None:
            raise ErreurApi(422, "donnees_invalides", "La classe doit avoir un enseignant.")
        await _valider_enseignant(
            service_db, champs["enseignant_id"], utilisateur.etablissement_id
        )
        champs["enseignant_id"] = str(champs["enseignant_id"])
    valeurs = {cle: valeur for cle, valeur in champs.items() if valeur is not None}
    if valeurs:
        await service_db.mettre_a_jour(
            "classe",
            {"id": f"eq.{classe_id}", "etablissement_id": f"eq.{utilisateur.etablissement_id}"},
            valeurs,
        )
    return {**classe, **valeurs}


@router.put(
    "/classes/{classe_id}/eleves",
    response_model=dict,
    summary="Remplacer les affectations d'élèves d'une classe",
    responses=erreurs(401, 403, 404, 409, 422, 429, 502, 503),
)
async def affecter_eleves_classe(
    classe_id: UUID,
    corps: AffectationEleves,
    utilisateur: Utilisateur = Depends(exige("etablissement")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    _verifier_limite(limiteur, f"affecter-eleves:{utilisateur.id}")
    await _lire_classe_etablissement(
        service_db, classe_id, utilisateur.etablissement_id
    )
    if len(set(corps.eleve_ids)) != len(corps.eleve_ids):
        raise ErreurApi(422, "donnees_invalides", "La liste contient des élèves en double.")
    eleves = await _lire_lignes(
        service_db,
        "profil",
        {
            "id": f"in.({','.join(str(item) for item in corps.eleve_ids)})",
            "etablissement_id": f"eq.{utilisateur.etablissement_id}",
            "role": "eq.eleve",
            "actif": "eq.true",
        },
        colonnes="id",
    ) if corps.eleve_ids else []
    if {str(item["id"]) for item in eleves} != {str(item) for item in corps.eleve_ids}:
        raise ErreurApi(404, "introuvable", "Un ou plusieurs élèves actifs sont introuvables dans cet établissement.")
    anciennes = await _lire_lignes(
        service_db,
        "inscription",
        {"classe_id": f"eq.{classe_id}"},
        colonnes="eleve_id",
        ordre="classe_id.asc,eleve_id.asc",
    )
    ids_voulus = {str(item) for item in corps.eleve_ids}
    for ancienne in anciennes:
        if str(ancienne["eleve_id"]) not in ids_voulus:
            await service_db.supprimer(
                "inscription",
                {
                    "classe_id": f"eq.{classe_id}",
                    "eleve_id": f"eq.{ancienne['eleve_id']}",
                },
            )
    ids_existants = {str(item["eleve_id"]) for item in anciennes}
    for eleve_id in corps.eleve_ids:
        if str(eleve_id) not in ids_existants:
            await service_db.insert(
                "inscription",
                {"classe_id": str(classe_id), "eleve_id": str(eleve_id)},
            )
    return {"classe_id": classe_id, "nombre_eleves": len(corps.eleve_ids)}


async def _charger_tentatives_eleve(
    service_db: SupabaseServiceClient,
    eleve_id: UUID,
    page: int,
    taille: int,
) -> tuple[list[dict[str, Any]], dict[str, dict[str, Any]], int]:
    filtres = {"eleve_id": f"eq.{eleve_id}"}
    total = await service_db.compter("tentative", filtres)
    tentatives = await service_db.select(
        "tentative",
        {
            **filtres,
            "select": TENTATIVE,
            "order": "debut_le.desc,id.asc",
            "limit": str(taille),
            "offset": str((page - 1) * taille),
        },
    )
    experience_ids = sorted({str(item["experience_id"]) for item in tentatives})
    experiences = await _lire_lignes(
        service_db,
        "experience",
        {"id": f"in.({','.join(experience_ids)})"}
        if experience_ids
        else {"id": "eq.__aucune__"},
        colonnes="id,titre,matiere",
    )
    return tentatives, {str(item["id"]): item for item in experiences}, total


def _modeles_tentatives(
    tentatives: list[dict[str, Any]], experiences: dict[str, dict[str, Any]]
) -> list[TentativeEleve]:
    resultat = []
    for tentative in tentatives:
        experience = experiences.get(str(tentative["experience_id"]), {})
        debut = tentative["debut_le"]
        fin = tentative.get("fin_le")
        duree = None
        if fin is not None:
            debut_dt = datetime.fromisoformat(str(debut).replace("Z", "+00:00"))
            fin_dt = datetime.fromisoformat(str(fin).replace("Z", "+00:00"))
            duree = max(0.0, (fin_dt - debut_dt).total_seconds())
        resultat.append(
            TentativeEleve(
                id=tentative["id"],
                experience_id=tentative["experience_id"],
                titre_experience=experience.get("titre"),
                matiere=experience.get("matiere"),
                debut_le=debut,
                fin_le=fin,
                score=tentative.get("score"),
                duree_s=duree,
            )
        )
    return resultat


@router.get(
    "/ministere/eleves",
    response_model=PageElevesRecherche,
    summary="Rechercher un élève par son nom",
    responses=erreurs(401, 403, 422, 429, 502, 503),
)
async def rechercher_eleves_ministere(
    recherche: str = Query(min_length=2, max_length=100),
    etablissement_id: UUID | None = None,
    page: int = Query(default=1, ge=1),
    taille: int = Query(default=50, ge=1, le=100),
    utilisateur: Utilisateur = Depends(exige("ministere")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    _verifier_limite(limiteur, f"recherche-eleves:{utilisateur.id}")
    nom = "".join(
        caractere
        for caractere in recherche.strip()
        if caractere.isalpha() or caractere in " '-"
    )
    if len(nom) < 2:
        raise ErreurApi(422, "donnees_invalides", "Saisis au moins deux lettres du nom.")
    filtres = {
        "role": "eq.eleve",
        "nom_complet": f"ilike.*{nom}*",
        "select": "id,nom_complet,identifiant,etablissement_id,actif",
    }
    if etablissement_id is not None:
        filtres["etablissement_id"] = f"eq.{etablissement_id}"
    total = await service_db.compter("profil", filtres)
    profils = await service_db.select(
        "profil",
        {
            **filtres,
            "order": "nom_complet.asc,id.asc",
            "limit": str(taille),
            "offset": str((page - 1) * taille),
        },
    )
    await service_db.insert_plusieurs(
        "journal_acces_eleve",
        [
            {"ministere_id": utilisateur.id, "eleve_id": str(profil["id"])}
            for profil in profils
        ],
    )
    etab_ids = sorted({str(item["etablissement_id"]) for item in profils})
    etablissements = await _lire_lignes(
        service_db,
        "etablissement",
        {"id": f"in.({','.join(etab_ids)})"} if etab_ids else {"id": "eq.__aucun__"},
        colonnes="id,nom",
    )
    noms_etablissements = {str(item["id"]): item["nom"] for item in etablissements}
    classe_ids = [str(item["id"]) for item in profils]
    inscriptions = await _lire_lignes(
        service_db,
        "inscription",
        {"eleve_id": f"in.({','.join(classe_ids)})"}
        if classe_ids
        else {"eleve_id": "eq.00000000-0000-4000-8000-000000000000"},
        colonnes="eleve_id,classe_id",
        ordre="classe_id.asc,eleve_id.asc",
    )
    classe_ids = sorted({str(item["classe_id"]) for item in inscriptions})
    classes = await _lire_lignes(
        service_db,
        "classe",
        {"id": f"in.({','.join(classe_ids)})"}
        if classe_ids
        else {"id": "eq.00000000-0000-4000-8000-000000000000"},
        colonnes="id,nom",
    )
    classe_par_id = {str(item["id"]): item["nom"] for item in classes}
    classes_par_eleve: dict[str, list[str]] = defaultdict(list)
    for inscription in inscriptions:
        nom_classe = classe_par_id.get(str(inscription["classe_id"]))
        if nom_classe:
            classes_par_eleve[str(inscription["eleve_id"])].append(nom_classe)
    return PageElevesRecherche(
        elements=[
            EleveRecherche(
                **profil,
                nom_etablissement=noms_etablissements.get(
                    str(profil["etablissement_id"]), "Établissement inconnu"
                ),
                classe=", ".join(classes_par_eleve.get(str(profil["id"]), [])) or None,
            )
            for profil in profils
        ],
        page=page,
        taille=taille,
        total=total,
    )


@router.get(
    "/ministere/eleves/{eleve_id}/resultats",
    response_model=FicheResultatsEleve,
    summary="Consulter et journaliser la fiche de résultats d'un élève",
    responses=erreurs(401, 403, 404, 422, 429, 502, 503),
)
async def resultats_eleve_ministere(
    eleve_id: UUID,
    page: int = Query(default=1, ge=1),
    taille: int = Query(default=50, ge=1, le=100),
    utilisateur: Utilisateur = Depends(exige("ministere")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    _verifier_limite(limiteur, f"fiche-eleve:{utilisateur.id}")
    profils = await service_db.select(
        "profil",
        {
            "id": f"eq.{eleve_id}",
            "role": "eq.eleve",
            "select": "id,nom_complet,identifiant,actif,etablissement_id",
            "limit": "1",
        },
    )
    if not profils:
        raise ErreurApi(404, "introuvable", "Élève introuvable.")
    profil = profils[0]
    etablissements = await service_db.select(
        "etablissement",
        {
            "id": f"eq.{profil['etablissement_id']}",
            "select": "id,nom",
            "limit": "1",
        },
    )
    if not etablissements:
        raise ErreurApi(404, "introuvable", "Établissement introuvable.")
    await service_db.insert(
        "journal_acces_eleve",
        {"ministere_id": utilisateur.id, "eleve_id": str(eleve_id)},
    )
    tentatives, experiences, total = await _charger_tentatives_eleve(
        service_db, eleve_id, page, taille
    )
    resultat_page = _modeles_tentatives(tentatives, experiences)
    element = EleveRecherche(
        **profil, nom_etablissement=etablissements[0]["nom"]
    )
    return FicheResultatsEleve(
        eleve=element,
        tentatives=resultat_page,
        page=page,
        taille=taille,
        total=total,
    )


@router.get(
    "/ministere/journal-acces",
    response_model=PageJournalAcces,
    summary="Lire le journal des consultations de fiches élèves",
    responses=erreurs(401, 403, 422, 429, 502, 503),
)
async def journal_acces_ministere(
    page: int = Query(default=1, ge=1),
    taille: int = Query(default=50, ge=1, le=100),
    utilisateur: Utilisateur = Depends(exige("ministere")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    _verifier_limite(limiteur, f"journal-acces:{utilisateur.id}")
    filtres: dict[str, str] = {}
    total = await service_db.compter("journal_acces_eleve", filtres)
    journaux = await service_db.select(
        "journal_acces_eleve",
        {
            "select": "id,ministere_id,eleve_id,consulte_le",
            "order": "consulte_le.desc,id.desc",
            "limit": str(taille),
            "offset": str((page - 1) * taille),
        },
    )
    ids_profils = sorted({
        str(item[key]) for item in journaux for key in ("ministere_id", "eleve_id")
    })
    profils = await _lire_lignes(
        service_db,
        "profil",
        {"id": f"in.({','.join(ids_profils)})"}
        if ids_profils
        else {"id": "eq.00000000-0000-4000-8000-000000000000"},
        colonnes="id,nom_complet",
    )
    noms = {str(item["id"]): item["nom_complet"] for item in profils}
    return PageJournalAcces(
        elements=[
            LigneJournalAcces(
                **item,
                nom_ministere=noms.get(str(item["ministere_id"]), "Compte ministère"),
                nom_eleve=noms.get(str(item["eleve_id"]), "Élève supprimé"),
            )
            for item in journaux
        ],
        page=page,
        taille=taille,
        total=total,
    )


@router.get(
    "/ministere/tableau-de-bord",
    response_model=TableauMinistereComplet,
    summary="Lire les indicateurs nationaux du ministère",
    responses=erreurs(401, 403, 429, 502, 503),
)
async def tableau_de_bord_ministere(
    utilisateur: Utilisateur = Depends(exige("ministere")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    _verifier_limite(limiteur, f"tableau-ministere:{utilisateur.id}")
    etablissements = await _lire_lignes(
        service_db,
        "etablissement",
        colonnes="id,nom,actif",
        ordre="nom.asc,id.asc",
    )
    profils = await _lire_lignes(
        service_db,
        "profil",
        {"role": "in.(eleve,enseignant)", "actif": "eq.true"},
        colonnes="id,role,etablissement_id,actif",
    )
    ids_etablissements_actifs = {
        str(item["id"]) for item in etablissements if item.get("actif")
    }
    profils_actifs = [
        item for item in profils
        if str(item.get("etablissement_id")) in ids_etablissements_actifs
    ]
    eleve_ids = [
        str(item["id"]) for item in profils_actifs if item["role"] == "eleve"
    ]
    tentatives = await _lire_lignes(
        service_db,
        "tentative",
        {"eleve_id": f"in.({','.join(eleve_ids)})"}
        if eleve_ids
        else {"eleve_id": "eq.00000000-0000-4000-8000-000000000000"},
        colonnes=TENTATIVE,
        ordre="debut_le.asc,id.asc",
    )
    experiences = await _lire_lignes(
        service_db, "experience", colonnes="id,titre,matiere", ordre="id.asc"
    )
    experience_par_id = {str(item["id"]): item for item in experiences}
    etablissement_par_id = {str(item["id"]): item for item in etablissements}
    profil_par_id = {str(item["id"]): item for item in profils_actifs}
    comptes_etablissement: Counter[str] = Counter()
    comptes_matiere: dict[str, list[dict[str, Any]]] = defaultdict(list)
    comptes_experience: dict[str, list[dict[str, Any]]] = defaultdict(list)
    comptes_semaine: Counter[date] = Counter()
    scores: list[float] = []
    actifs_30j: set[str] = set()
    derniere_activite: dict[str, datetime] = {}
    date_limite = datetime.now(timezone.utc) - timedelta(days=30)
    aujourd_hui_utc = datetime.now(timezone.utc).date()
    lundi_courant = aujourd_hui_utc - timedelta(days=aujourd_hui_utc.weekday())
    for tentative in tentatives:
        eleve_id = str(tentative["eleve_id"])
        profil = profil_par_id.get(eleve_id)
        if profil is None:
            continue
        etab_id = str(profil["etablissement_id"])
        comptes_etablissement[etab_id] += 1
        experience = experience_par_id.get(str(tentative["experience_id"]))
        if experience is not None:
            matiere = str(experience["matiere"])
            comptes_matiere[matiere].append(tentative)
            comptes_experience[str(experience["id"])].append(tentative)
        debut = datetime.fromisoformat(str(tentative["debut_le"]).replace("Z", "+00:00"))
        if etab_id not in derniere_activite or debut > derniere_activite[etab_id]:
            derniere_activite[etab_id] = debut
        if debut >= date_limite:
            actifs_30j.add(eleve_id)
        lundi = debut.date() - timedelta(days=debut.date().weekday())
        if lundi >= lundi_courant - timedelta(weeks=11):
            comptes_semaine[lundi] += 1
        if tentative.get("score") is not None:
            scores.append(float(tentative["score"]))
    classements = [
        ClassementEtablissement(
            etablissement_id=etab_id,
            nom=etablissement_par_id[etab_id]["nom"],
            nombre_tentatives=nombre,
            derniere_activite=derniere_activite.get(etab_id),
        )
        for etab_id, nombre in comptes_etablissement.items()
        if etab_id in etablissement_par_id and nombre > 0
    ]
    classements.sort(key=lambda item: (-item.nombre_tentatives, item.nom.casefold()))
    sans_activite = [
        ClassementEtablissement(
            etablissement_id=item["id"],
            nom=item["nom"],
            nombre_tentatives=0,
        )
        for item in etablissements
        if item.get("actif") and str(item["id"]) not in comptes_etablissement
    ]
    return TableauMinistereComplet(
        etablissements_actifs=sum(1 for item in etablissements if item.get("actif")),
        etablissements_desactives=sum(1 for item in etablissements if not item.get("actif")),
        enseignants=sum(1 for item in profils_actifs if item["role"] == "enseignant"),
        eleves=sum(1 for item in profils_actifs if item["role"] == "eleve"),
        simulations_realisees=sum(
            1 for item in tentatives if item.get("fin_le") is not None
        ),
        score_moyen_national=round(mean(scores), 2) if scores else None,
        eleves_actifs_30_jours=len(actifs_30j),
        activite=[
            ActivitePeriode(periode=periode, nombre_tentatives=nombre)
            for periode, nombre in sorted(comptes_semaine.items())
        ],
        par_matiere=[
            StatMatiere(
                matiere=matiere,
                nombre_tentatives=len(lignes),
                score_moyen=(
                    round(
                        mean(float(item["score"]) for item in lignes if item.get("score") is not None),
                        2,
                    )
                    if any(item.get("score") is not None for item in lignes)
                    else None
                ),
            )
            for matiere, lignes in sorted(comptes_matiere.items())
        ],
        classement_etablissements=classements,
        etablissements_sans_activite=sans_activite,
        simulations_populaires=[
            SimulationPopulaire(
                experience_id=experience_id,
                titre=experience_par_id[experience_id]["titre"],
                nombre_tentatives=len(lignes),
                score_moyen=(
                    round(
                        mean(float(item["score"]) for item in lignes if item.get("score") is not None),
                        2,
                    )
                    if any(item.get("score") is not None for item in lignes)
                    else None
                ),
            )
            for experience_id, lignes in sorted(
                comptes_experience.items(), key=lambda entry: (-len(entry[1]), entry[0])
            )[:10]
        ],
    )


@router.get(
    "/etablissement/tableau-de-bord",
    response_model=TableauEtablissementComplet,
    summary="Lire les indicateurs et l'activité de son établissement",
    responses=erreurs(401, 403, 429, 502, 503),
)
async def tableau_de_bord_etablissement(
    utilisateur: Utilisateur = Depends(exige("etablissement")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    _verifier_limite(limiteur, f"tableau-etablissement:{utilisateur.id}")
    (
        _,
        profils,
        classes,
        _,
        tentatives,
        experiences,
    ) = await _donnees_etablissement(
        service_db, UUID(utilisateur.etablissement_id)
    )
    stats = _calculer_stats(profils, classes, tentatives, experiences)
    profils_eleve = {
        str(item["id"]): item
        for item in profils if item["role"] == "eleve" and item.get("actif", True)
    }
    par_classe = Counter(
        str(item["classe_id"])
        for item in tentatives if item.get("classe_id") is not None
    )
    tentatives_eleve = Counter(
        str(item["eleve_id"]) for item in tentatives
    )
    return TableauEtablissementComplet(
        statistiques=stats,
        activite_par_classe=[
            ActiviteClasse(
                classe_id=item["id"],
                nom=item["nom"],
                nombre_tentatives=par_classe[str(item["id"])],
            )
            for item in classes
        ],
        eleves_actifs=[
            EleveActif(
                id=profil["id"],
                nom_complet=profil["nom_complet"],
                identifiant=profil["identifiant"],
                nombre_tentatives=tentatives_eleve.get(eleve_id, 0),
            )
            for eleve_id, profil in sorted(
                profils_eleve.items(),
                key=lambda entry: (
                    -tentatives_eleve.get(entry[0], 0),
                    entry[1]["nom_complet"].casefold(),
                    entry[0],
                ),
            )[:10]
        ],
        eleves_moins_actifs=[
            EleveActif(
                id=profil["id"],
                nom_complet=profil["nom_complet"],
                identifiant=profil["identifiant"],
                nombre_tentatives=tentatives_eleve.get(eleve_id, 0),
            )
            for eleve_id, profil in sorted(
                profils_eleve.items(),
                key=lambda entry: (
                    tentatives_eleve.get(entry[0], 0),
                    entry[1]["nom_complet"].casefold(),
                    entry[0],
                ),
            )[:10]
        ],
    )


@router.get(
    "/etablissement/rapports",
    response_model=RapportEtablissement,
    summary="Lire les résultats de son établissement",
    responses=erreurs(401, 403, 422, 429, 502, 503),
)
async def rapports_etablissement(
    page: int = Query(default=1, ge=1),
    taille: int = Query(default=100, ge=1, le=500),
    utilisateur: Utilisateur = Depends(exige("etablissement")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    _verifier_limite(limiteur, f"rapports-etablissement:{utilisateur.id}")
    (
        _,
        profils,
        classes,
        _,
        tentatives,
        experiences,
    ) = await _donnees_etablissement(
        service_db, UUID(utilisateur.etablissement_id)
    )
    stats = _calculer_stats(profils, classes, tentatives, experiences)
    profiles = {str(item["id"]): item for item in profils}
    class_names = {str(item["id"]): item["nom"] for item in classes}
    experience_map = {str(item["id"]): item for item in experiences}
    tentatives.sort(
        key=lambda item: (str(item.get("debut_le", "")), str(item["id"])),
        reverse=True,
    )
    selection, total = _page(tentatives, page, taille)
    rows = []
    for item in selection:
        profil = profiles.get(str(item["eleve_id"]))
        if profil is None:
            continue
        experience = experience_map.get(str(item["experience_id"]), {})
        tentative = _modeles_tentatives([item], {str(item["experience_id"]): experience})[0]
        rows.append(
            RapportTentative(
                **tentative.model_dump(),
                eleve_id=item["eleve_id"],
                nom_eleve=profil["nom_complet"],
                classe_id=item.get("classe_id"),
                nom_classe=class_names.get(str(item.get("classe_id"))),
            )
        )
    return RapportEtablissement(
        statistiques=stats,
        tentatives=rows,
        page=page,
        taille=taille,
        total=total,
    )


@router.get(
    "/etablissement/eleves/{eleve_id}/resultats",
    response_model=FicheResultatsEleve,
    summary="Lire les résultats d'un élève de son établissement",
    responses=erreurs(401, 403, 404, 422, 429, 502, 503),
)
async def resultats_eleve_etablissement(
    eleve_id: UUID,
    page: int = Query(default=1, ge=1),
    taille: int = Query(default=50, ge=1, le=100),
    utilisateur: Utilisateur = Depends(exige("etablissement")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    _verifier_limite(limiteur, f"resultats-etablissement:{utilisateur.id}")
    profil = await _profil_etablissement(
        service_db, eleve_id, utilisateur.etablissement_id
    )
    if profil["role"] != "eleve":
        raise ErreurApi(404, "introuvable", "Élève introuvable dans cet établissement.")
    etablissement = await _lire_etablissement(
        service_db, UUID(utilisateur.etablissement_id)
    )
    tentatives, experiences, total = await _charger_tentatives_eleve(
        service_db, eleve_id, page, taille
    )
    return FicheResultatsEleve(
        eleve=EleveRecherche(
            **profil,
            etablissement_id=etablissement["id"],
            nom_etablissement=etablissement["nom"],
        ),
        tentatives=_modeles_tentatives(tentatives, experiences),
        page=page,
        taille=taille,
        total=total,
    )


@router.get(
    "/ministere/simulations",
    response_model=list[SimulationPopulaire],
    summary="Consulter le catalogue et les statistiques nationales des simulations",
    responses=erreurs(401, 403, 429, 502, 503),
)
async def simulations_ministere(
    utilisateur: Utilisateur = Depends(exige("ministere")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    _verifier_limite(limiteur, f"simulations-ministere:{utilisateur.id}")
    etablissements = await _lire_lignes(
        service_db,
        "etablissement",
        {"actif": "eq.true"},
        colonnes="id",
    )
    etablissement_ids = {str(item["id"]) for item in etablissements}
    profils = await _lire_lignes(
        service_db,
        "profil",
        {"role": "eq.eleve", "actif": "eq.true"},
        colonnes="id,etablissement_id",
    )
    eleve_ids = [
        str(item["id"])
        for item in profils
        if str(item["etablissement_id"]) in etablissement_ids
    ]
    tentatives = await _lire_lignes(
        service_db,
        "tentative",
        {"eleve_id": f"in.({','.join(eleve_ids)})"}
        if eleve_ids
        else {"eleve_id": "eq.00000000-0000-4000-8000-000000000000"},
        colonnes="experience_id,score",
        ordre="id.asc",
    )
    par_experience: dict[str, list[dict[str, Any]]] = defaultdict(list)
    for tentative in tentatives:
        par_experience[str(tentative["experience_id"])].append(tentative)
    experiences = await _lire_lignes(
        service_db,
        "experience",
        colonnes="id,titre",
        ordre="titre.asc,id.asc",
    )
    return sorted(
        [
            SimulationPopulaire(
                experience_id=str(experience["id"]),
                titre=experience["titre"],
                nombre_tentatives=len(par_experience[str(experience["id"])]),
                score_moyen=(
                    round(
                        mean(
                            float(item["score"])
                            for item in par_experience[str(experience["id"])]
                            if item.get("score") is not None
                        ),
                        2,
                    )
                    if any(
                        item.get("score") is not None
                        for item in par_experience[str(experience["id"])]
                    )
                    else None
                ),
            )
            for experience in experiences
        ],
        key=lambda item: (-item.nombre_tentatives, item.titre.casefold()),
    )


@router.get(
    "/ministere/rapports",
    response_model=list[RapportNationalLigne],
    summary="Lire les rapports agrégés nationaux",
    responses=erreurs(401, 403, 422, 429, 502, 503),
)
async def rapports_ministere(
    utilisateur: Utilisateur = Depends(exige("ministere")),
    date_debut: date | None = None,
    date_fin: date | None = None,
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur),
):
    _verifier_limite(limiteur, f"rapports-ministere:{utilisateur.id}")
    if date_debut and date_fin and date_debut > date_fin:
        raise ErreurApi(
            422,
            "donnees_invalides",
            "La date de début doit précéder ou égaler la date de fin.",
        )
    etablissements = await _lire_lignes(
        service_db, "etablissement", colonnes="id,nom", ordre="nom.asc,id.asc"
    )
    profils = await _lire_lignes(
        service_db,
        "profil",
        {"role": "eq.eleve"},
        colonnes="id,etablissement_id",
    )
    filtres_tentatives: dict[str, str] = {
        "eleve_id": f"in.({','.join(str(item['id']) for item in profils)})"
    } if profils else {
        "eleve_id": "eq.00000000-0000-4000-8000-000000000000"
    }
    if date_debut:
        filtres_tentatives["debut_le"] = f"gte.{date_debut.isoformat()}T00:00:00Z"
    if date_fin:
        lendemain = datetime.combine(date_fin + timedelta(days=1), datetime.min.time())
        fin_exclusive = f"debut_le.lt.{lendemain.isoformat()}Z"
        if date_debut:
            filtres_tentatives.pop("debut_le")
            debut_inclusif = f"debut_le.gte.{date_debut.isoformat()}T00:00:00Z"
            filtres_tentatives["and"] = f"({debut_inclusif},{fin_exclusive})"
        else:
            filtres_tentatives["debut_le"] = f"lt.{lendemain.isoformat()}Z"
    tentatives = await _lire_lignes(
        service_db,
        "tentative",
        filtres_tentatives,
        colonnes="eleve_id,experience_id,score",
        ordre="id.asc",
    )
    experiences = await _lire_lignes(
        service_db, "experience", colonnes="id,matiere", ordre="id.asc"
    )
    profil_par_id = {str(item["id"]): item for item in profils}
    etablissement_par_id = {str(item["id"]): item for item in etablissements}
    experience_par_id = {str(item["id"]): item for item in experiences}
    groupes: dict[tuple[str, str], list[dict[str, Any]]] = defaultdict(list)
    for tentative in tentatives:
        profil = profil_par_id.get(str(tentative["eleve_id"]))
        experience = experience_par_id.get(str(tentative["experience_id"]))
        if profil is None or experience is None:
            continue
        etablissement_id = str(profil["etablissement_id"])
        if etablissement_id in etablissement_par_id:
            groupes[(etablissement_id, str(experience["matiere"]))].append(tentative)
    return [
        RapportNationalLigne(
            etablissement_id=etablissement_id,
            nom_etablissement=etablissement_par_id[etablissement_id]["nom"],
            matiere=matiere,
            nombre_tentatives=len(lignes),
            score_moyen=(
                round(
                    mean(float(item["score"]) for item in lignes if item.get("score") is not None),
                    2,
                )
                if any(item.get("score") is not None for item in lignes)
                else None
            ),
        )
        for (etablissement_id, matiere), lignes in sorted(
            groupes.items(),
            key=lambda element: (
                etablissement_par_id[element[0][0]]["nom"].casefold(),
                element[0][1],
            ),
        )
    ]
