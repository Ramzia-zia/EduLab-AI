from datetime import datetime, timezone
from typing import Any
from uuid import UUID, uuid4

from fastapi import APIRouter, Depends, Query

from app.auth import Utilisateur, exige
from app.db import BaseDeDonnees, SupabaseServiceClient, select_tout
from app.dependances import get_db, get_limiteur_messages, get_service_db
from app.erreurs import ErreurApi
from app.routers.reponses import erreurs
from app.schemas.classes import EnseignantEleveResume
from app.schemas.messages import (
    ConversationCreation,
    ConversationResume,
    LigneJournalConsultationMessage,
    MessageCreation,
    MessageResume,
    NonLusReponse,
    PageConversations,
    PageJournalConsultationMessage,
    PageMessages,
)
from app.services.limiteur import LimiteurDebit

router = APIRouter(tags=["messages"])

_COLONNES_CONVERSATION = (
    "id,etablissement_id,enseignant_id,destinataire_type,classe_id,eleve_id,titre,cree_le,modifie_le"
)
_COLONNES_MESSAGE = "id,conversation_id,auteur_id,auteur_role,contenu,cree_le"


def _verifier_limite_message(limiteur: LimiteurDebit, utilisateur_id: str) -> None:
    attente = limiteur.verifier(f"message:{utilisateur_id}")
    if attente is not None:
        raise ErreurApi(
            429,
            "limite_depassee",
            "Trop de messages envoyés. Patiente un instant avant de réessayer.",
            {"reessayer_dans_s": attente},
            {"Retry-After": str(attente)},
        )


def _paginer(elements: list[Any], page: int, taille: int) -> tuple[list[Any], int]:
    debut = (page - 1) * taille
    return elements[debut : debut + taille], len(elements)


def _maintenant_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def _instant(valeur: Any) -> datetime:
    instant = datetime.fromisoformat(str(valeur).replace("Z", "+00:00"))
    if instant.tzinfo is None:
        return instant.replace(tzinfo=timezone.utc)
    return instant.astimezone(timezone.utc)


async def _classes_eleve(
    service_db: SupabaseServiceClient,
    eleve_id: str,
    etablissement_id: str,
) -> list[dict[str, Any]]:
    inscriptions = await service_db.select_tout(
        "inscription",
        {
            "eleve_id": f"eq.{eleve_id}",
            "select": "classe_id",
            "order": "classe_id.asc,eleve_id.asc",
        },
    )
    classe_ids = [str(item["classe_id"]) for item in inscriptions]
    if not classe_ids:
        return []
    return await service_db.select_tout(
        "classe",
        {
            "id": f"in.({','.join(classe_ids)})",
            "etablissement_id": f"eq.{etablissement_id}",
            "select": "id,enseignant_id,nom",
            "order": "nom.asc,id.asc",
        },
    )


async def _eleve_suit_enseignant(
    service_db: SupabaseServiceClient,
    eleve_id: str,
    enseignant_id: str,
    etablissement_id: str,
) -> bool:
    classes = await _classes_eleve(service_db, eleve_id, etablissement_id)
    return any(str(c["enseignant_id"]) == enseignant_id for c in classes)


async def _conversations_visibles(
    service_db: SupabaseServiceClient,
    utilisateur: Utilisateur,
) -> list[dict[str, Any]]:
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    if utilisateur.role == "enseignant":
        return await service_db.select_tout(
            "conversation",
            {
                "enseignant_id": f"eq.{utilisateur.id}",
                "etablissement_id": f"eq.{utilisateur.etablissement_id}",
                "select": _COLONNES_CONVERSATION,
                "order": "modifie_le.desc,id.asc",
            },
        )
    if utilisateur.role == "etablissement":
        return await service_db.select_tout(
            "conversation",
            {
                "etablissement_id": f"eq.{utilisateur.etablissement_id}",
                "select": _COLONNES_CONVERSATION,
                "order": "modifie_le.desc,id.asc",
            },
        )
    # eleve
    classes = await _classes_eleve(service_db, utilisateur.id, utilisateur.etablissement_id)
    classe_ids = {str(c["id"]) for c in classes}
    toutes = await service_db.select_tout(
        "conversation",
        {
            "etablissement_id": f"eq.{utilisateur.etablissement_id}",
            "select": _COLONNES_CONVERSATION,
            "order": "modifie_le.desc,id.asc",
        },
    )
    return [
        c
        for c in toutes
        if (c["destinataire_type"] == "eleve" and str(c.get("eleve_id")) == utilisateur.id)
        or (c["destinataire_type"] == "classe" and str(c.get("classe_id")) in classe_ids)
    ]


async def _lire_conversation_autorisee(
    service_db: SupabaseServiceClient,
    utilisateur: Utilisateur,
    conversation_id: UUID,
) -> dict[str, Any]:
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    lignes = await service_db.select(
        "conversation",
        {"id": f"eq.{conversation_id}", "select": _COLONNES_CONVERSATION, "limit": "1"},
    )
    if not lignes:
        raise ErreurApi(404, "introuvable", "Conversation introuvable.")
    conv = lignes[0]
    if str(conv["etablissement_id"]) != utilisateur.etablissement_id:
        raise ErreurApi(403, "acces_refuse", "Cette conversation appartient à un autre établissement.")
    if utilisateur.role == "enseignant":
        if str(conv["enseignant_id"]) != utilisateur.id:
            raise ErreurApi(403, "acces_refuse", "Tu n'es pas l'enseignant de cette conversation.")
    elif utilisateur.role == "eleve":
        if conv["destinataire_type"] == "eleve":
            if str(conv.get("eleve_id")) != utilisateur.id:
                raise ErreurApi(403, "acces_refuse", "Tu ne peux pas consulter les messages d'un autre élève.")
        else:
            classes = await _classes_eleve(service_db, utilisateur.id, utilisateur.etablissement_id)
            if str(conv.get("classe_id")) not in {str(c["id"]) for c in classes}:
                raise ErreurApi(403, "acces_refuse", "Tu n'es pas inscrit dans cette classe.")
    return conv


async def _assembler_conversations(
    service_db: SupabaseServiceClient,
    utilisateur_id: str,
    conversations: list[dict[str, Any]],
    *,
    calculer_non_lus: bool = True,
) -> list[ConversationResume]:
    if not conversations:
        return []
    conv_ids = [str(c["id"]) for c in conversations]
    profil_ids = sorted(
        {
            pid
            for c in conversations
            for pid in (c.get("enseignant_id"), c.get("eleve_id"))
            if pid
        }
    )
    noms_profils: dict[str, str] = {}
    if profil_ids:
        profils = await service_db.select_tout(
            "profil",
            {
                "id": f"in.({','.join(profil_ids)})",
                "select": "id,nom_complet",
                "order": "id.asc",
            },
        )
        noms_profils = {str(p["id"]): str(p["nom_complet"]) for p in profils}

    classe_ids = sorted({str(c["classe_id"]) for c in conversations if c.get("classe_id")})
    noms_classes: dict[str, str] = {}
    if classe_ids:
        classes = await service_db.select_tout(
            "classe",
            {
                "id": f"in.({','.join(classe_ids)})",
                "select": "id,nom",
                "order": "id.asc",
            },
        )
        noms_classes = {str(cl["id"]): str(cl["nom"]) for cl in classes}

    messages = await service_db.select_tout(
        "message",
        {
            "conversation_id": f"in.({','.join(conv_ids)})",
            "select": "id,conversation_id,auteur_id,contenu,cree_le",
            "order": "cree_le.asc,id.asc",
        },
    )
    lectures_par_conv: dict[str, datetime] = {}
    if calculer_non_lus:
        lectures = await service_db.select_tout(
            "lecture_conversation",
            {
                "utilisateur_id": f"eq.{utilisateur_id}",
                "conversation_id": f"in.({','.join(conv_ids)})",
                "select": "conversation_id,dernier_lu_le",
                "order": "conversation_id.asc,utilisateur_id.asc",
            },
        )
        lectures_par_conv = {
            str(l["conversation_id"]): _instant(l["dernier_lu_le"]) for l in lectures
        }

    dernier_par_conv: dict[str, dict[str, Any]] = {}
    non_lus_par_conv: dict[str, int] = {}
    for msg in messages:
        cid = str(msg["conversation_id"])
        dernier_par_conv[cid] = msg
        if calculer_non_lus and str(msg["auteur_id"]) != utilisateur_id:
            lu_le = lectures_par_conv.get(cid)
            if lu_le is None or (msg.get("cree_le") and _instant(msg["cree_le"]) > lu_le):
                non_lus_par_conv[cid] = non_lus_par_conv.get(cid, 0) + 1

    resultat: list[ConversationResume] = []
    for c in conversations:
        cid = str(c["id"])
        dernier = dernier_par_conv.get(cid)
        contenu_dernier = str(dernier["contenu"]) if dernier else None
        if contenu_dernier and len(contenu_dernier) > 120:
            contenu_dernier = contenu_dernier[:117] + "..."
        resultat.append(
            ConversationResume(
                id=c["id"],
                etablissement_id=c["etablissement_id"],
                enseignant_id=c["enseignant_id"],
                enseignant_nom=noms_profils.get(str(c["enseignant_id"])),
                destinataire_type=c["destinataire_type"],
                classe_id=c.get("classe_id"),
                classe_nom=noms_classes.get(str(c["classe_id"])) if c.get("classe_id") else None,
                eleve_id=c.get("eleve_id"),
                eleve_nom=noms_profils.get(str(c["eleve_id"])) if c.get("eleve_id") else None,
                titre=c.get("titre"),
                dernier_message=contenu_dernier,
                dernier_message_le=dernier.get("cree_le") if dernier else None,
                non_lus=non_lus_par_conv.get(cid, 0) if calculer_non_lus else 0,
                cree_le=c.get("cree_le"),
                modifie_le=c.get("modifie_le"),
            )
        )
    return resultat


async def _marquer_lu(
    service_db: SupabaseServiceClient,
    conversation_id: str,
    utilisateur_id: str,
) -> None:
    await service_db.upsert(
        "lecture_conversation",
        [
            {
                "conversation_id": conversation_id,
                "utilisateur_id": utilisateur_id,
                "dernier_lu_le": _maintenant_iso(),
            }
        ],
        cle_unique="conversation_id,utilisateur_id",
    )


@router.get(
    "/eleve/enseignants",
    response_model=list[EnseignantEleveResume],
    summary="Lister les enseignants des classes de l'élève",
    description="Rôle : eleve. Sert à choisir un destinataire autorisé (ses propres enseignants uniquement).",
    responses=erreurs(401, 403, 502, 503),
)
async def lister_enseignants_eleve(
    utilisateur: Utilisateur = Depends(exige("eleve")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    classes = await _classes_eleve(service_db, utilisateur.id, utilisateur.etablissement_id)
    if not classes:
        return []
    enseignant_ids = sorted({str(c["enseignant_id"]) for c in classes})
    profils = await service_db.select_tout(
        "profil",
        {
            "id": f"in.({','.join(enseignant_ids)})",
            "etablissement_id": f"eq.{utilisateur.etablissement_id}",
            "role": "eq.enseignant",
            "actif": "eq.true",
            "select": "id,nom_complet",
            "order": "nom_complet.asc,id.asc",
        },
    )
    noms = {str(p["id"]): str(p["nom_complet"]) for p in profils}
    return [
        EnseignantEleveResume(
            id=c["enseignant_id"],
            nom_complet=noms[str(c["enseignant_id"])],
            classe_id=c["id"],
            classe_nom=c["nom"],
        )
        for c in classes
        if str(c["enseignant_id"]) in noms
    ]


@router.get(
    "/messages/non-lus",
    response_model=NonLusReponse,
    summary="Compter les messages non lus de l'utilisateur",
    description="Rôles : enseignant, eleve. Alimente l'indicateur de messages non lus dans le menu.",
    responses=erreurs(401, 403, 502, 503),
)
async def compter_non_lus(
    utilisateur: Utilisateur = Depends(exige("enseignant", "eleve")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
):
    convs = await _conversations_visibles(service_db, utilisateur)
    if not convs:
        return NonLusReponse(total_non_lus=0)
    resumes = await _assembler_conversations(service_db, utilisateur.id, convs, calculer_non_lus=True)
    return NonLusReponse(total_non_lus=sum(r.non_lus for r in resumes))


@router.get(
    "/messages/conversations",
    response_model=PageConversations,
    summary="Lister les conversations de l'utilisateur",
    description="Rôles : enseignant (ses classes et élèves), eleve (ses enseignants et annonces de ses classes). Refusé au ministère.",
    responses=erreurs(401, 403, 422, 502, 503),
)
async def lister_conversations(
    page: int = Query(default=1, ge=1),
    taille: int = Query(default=50, ge=1, le=100),
    utilisateur: Utilisateur = Depends(exige("enseignant", "eleve")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
):
    convs = await _conversations_visibles(service_db, utilisateur)
    page_convs, total = _paginer(convs, page, taille)
    elements = await _assembler_conversations(service_db, utilisateur.id, page_convs, calculer_non_lus=True)
    return PageConversations(elements=elements, page=page, taille=taille, total=total)


@router.post(
    "/messages/conversations",
    response_model=ConversationResume,
    status_code=201,
    summary="Créer une conversation sécurisée",
    description="Rôles : enseignant (vers une de ses classes ou un élève de ses classes), eleve (vers un de ses enseignants uniquement).",
    responses=erreurs(401, 403, 404, 422, 429, 502, 503),
)
async def creer_conversation(
    corps: ConversationCreation,
    utilisateur: Utilisateur = Depends(exige("enseignant", "eleve")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur_messages),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    _verifier_limite_message(limiteur, utilisateur.id)

    classe_id: str | None = None
    eleve_id: str | None = None
    enseignant_id: str

    if utilisateur.role == "enseignant":
        enseignant_id = utilisateur.id
        if corps.destinataire_type == "classe":
            if corps.classe_id is None or corps.eleve_id is not None:
                raise ErreurApi(422, "donnees_invalides", "Précise uniquement classe_id pour une annonce de classe.")
            classes = await service_db.select(
                "classe",
                {
                    "id": f"eq.{corps.classe_id}",
                    "enseignant_id": f"eq.{utilisateur.id}",
                    "etablissement_id": f"eq.{utilisateur.etablissement_id}",
                    "select": "id",
                    "limit": "1",
                },
            )
            if not classes:
                raise ErreurApi(403, "acces_refuse", "Tu ne peux écrire qu'à tes propres classes.")
            classe_id = str(corps.classe_id)
        else:
            if corps.eleve_id is None or corps.classe_id is not None:
                raise ErreurApi(422, "donnees_invalides", "Précise uniquement eleve_id pour écrire à un élève.")
            eleves = await service_db.select(
                "profil",
                {
                    "id": f"eq.{corps.eleve_id}",
                    "etablissement_id": f"eq.{utilisateur.etablissement_id}",
                    "role": "eq.eleve",
                    "actif": "eq.true",
                    "select": "id",
                    "limit": "1",
                },
            )
            if not eleves:
                raise ErreurApi(403, "acces_refuse", "Élève introuvable dans ton établissement.")
            if not await _eleve_suit_enseignant(
                service_db, str(corps.eleve_id), utilisateur.id, utilisateur.etablissement_id
            ):
                raise ErreurApi(403, "acces_refuse", "Tu ne peux écrire qu'aux élèves inscrits dans tes classes.")
            eleve_id = str(corps.eleve_id)
    else:
        if corps.destinataire_type == "classe":
            raise ErreurApi(403, "acces_refuse", "Un élève ne peut pas envoyer d'annonce à une classe.")
        if corps.enseignant_id is None:
            raise ErreurApi(422, "donnees_invalides", "Précise l'enseignant destinataire.")
        enseignants = await service_db.select(
            "profil",
            {
                "id": f"eq.{corps.enseignant_id}",
                "etablissement_id": f"eq.{utilisateur.etablissement_id}",
                "role": "eq.enseignant",
                "actif": "eq.true",
                "select": "id",
                "limit": "1",
            },
        )
        if not enseignants:
            raise ErreurApi(403, "acces_refuse", "Tu ne peux écrire qu'à tes propres enseignants.")
        if not await _eleve_suit_enseignant(
            service_db, utilisateur.id, str(corps.enseignant_id), utilisateur.etablissement_id
        ):
            raise ErreurApi(403, "acces_refuse", "Tu ne peux écrire qu'aux enseignants de tes classes.")
        enseignant_id = str(corps.enseignant_id)
        eleve_id = utilisateur.id

    maintenant = _maintenant_iso()
    conv_id = str(uuid4())
    creees = await service_db.insert(
        "conversation",
        {
            "id": conv_id,
            "etablissement_id": utilisateur.etablissement_id,
            "enseignant_id": enseignant_id,
            "destinataire_type": corps.destinataire_type,
            "classe_id": classe_id,
            "eleve_id": eleve_id,
            "titre": corps.titre,
            "cree_le": maintenant,
            "modifie_le": maintenant,
        },
    )
    if corps.message_initial is not None:
        await service_db.insert(
            "message",
            {
                "id": str(uuid4()),
                "conversation_id": conv_id,
                "auteur_id": utilisateur.id,
                "auteur_role": utilisateur.role,
                "contenu": corps.message_initial,
                "cree_le": maintenant,
            },
        )
    await _marquer_lu(service_db, conv_id, utilisateur.id)
    resumes = await _assembler_conversations(service_db, utilisateur.id, creees, calculer_non_lus=True)
    return resumes[0]


@router.get(
    "/messages/conversations/{conversation_id}",
    response_model=PageMessages,
    summary="Lire les messages d'une conversation",
    description="Rôles : enseignant ou eleve participant à la conversation. Marque les messages comme lus.",
    responses=erreurs(401, 403, 404, 422, 502, 503),
)
async def lire_messages_conversation(
    conversation_id: UUID,
    page: int = Query(default=1, ge=1),
    taille: int = Query(default=50, ge=1, le=100),
    utilisateur: Utilisateur = Depends(exige("enseignant", "eleve")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
):
    conv = await _lire_conversation_autorisee(service_db, utilisateur, conversation_id)
    lignes = await service_db.select_tout(
        "message",
        {
            "conversation_id": f"eq.{conversation_id}",
            "select": _COLONNES_MESSAGE,
            "order": "cree_le.asc,id.asc",
        },
    )
    await _marquer_lu(service_db, str(conversation_id), utilisateur.id)
    page_msgs, total = _paginer(lignes, page, taille)

    auteur_ids = sorted({str(m["auteur_id"]) for m in page_msgs})
    noms: dict[str, str] = {}
    if auteur_ids:
        profils = await service_db.select_tout(
            "profil",
            {"id": f"in.({','.join(auteur_ids)})", "select": "id,nom_complet", "order": "id.asc"},
        )
        noms = {str(p["id"]): str(p["nom_complet"]) for p in profils}

    conv_resume = (
        await _assembler_conversations(service_db, utilisateur.id, [conv], calculer_non_lus=True)
    )[0]
    return PageMessages(
        conversation=conv_resume,
        elements=[
            MessageResume(
                id=m["id"],
                conversation_id=m["conversation_id"],
                auteur_id=m["auteur_id"],
                auteur_nom=noms.get(str(m["auteur_id"])),
                auteur_role=m["auteur_role"],
                contenu=m["contenu"],
                cree_le=m.get("cree_le"),
            )
            for m in page_msgs
        ],
        page=page,
        taille=taille,
        total=total,
    )


@router.post(
    "/messages/conversations/{conversation_id}/messages",
    response_model=MessageResume,
    status_code=201,
    summary="Envoyer un message texte dans une conversation",
    description="Rôles : enseignant ou eleve (uniquement en réponse à son enseignant dans une conversation individuelle).",
    responses=erreurs(401, 403, 404, 422, 429, 502, 503),
)
async def envoyer_message(
    conversation_id: UUID,
    corps: MessageCreation,
    utilisateur: Utilisateur = Depends(exige("enseignant", "eleve")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
    limiteur: LimiteurDebit = Depends(get_limiteur_messages),
):
    _verifier_limite_message(limiteur, utilisateur.id)
    conv = await _lire_conversation_autorisee(service_db, utilisateur, conversation_id)

    if utilisateur.role == "eleve":
        if conv["destinataire_type"] != "eleve" or str(conv.get("eleve_id")) != utilisateur.id:
            raise ErreurApi(
                403,
                "acces_refuse",
                "Un élève ne peut répondre que dans une conversation individuelle avec son enseignant.",
            )
        if not await _eleve_suit_enseignant(
            service_db, utilisateur.id, str(conv["enseignant_id"]), str(conv["etablissement_id"])
        ):
            raise ErreurApi(403, "acces_refuse", "Tu n'es plus inscrit dans une classe de cet enseignant.")

    maintenant = _maintenant_iso()
    inseres = await service_db.insert(
        "message",
        {
            "id": str(uuid4()),
            "conversation_id": str(conversation_id),
            "auteur_id": utilisateur.id,
            "auteur_role": utilisateur.role,
            "contenu": corps.contenu,
            "cree_le": maintenant,
        },
    )
    await service_db.mettre_a_jour(
        "conversation",
        {"id": f"eq.{conversation_id}"},
        {"modifie_le": maintenant},
    )
    await _marquer_lu(service_db, str(conversation_id), utilisateur.id)

    profils = await service_db.select(
        "profil",
        {"id": f"eq.{utilisateur.id}", "select": "id,nom_complet", "limit": "1"},
    )
    auteur_nom = profils[0]["nom_complet"] if profils else None
    msg = inseres[0]
    return MessageResume(
        id=msg["id"],
        conversation_id=msg["conversation_id"],
        auteur_id=msg["auteur_id"],
        auteur_nom=auteur_nom,
        auteur_role=msg["auteur_role"],
        contenu=msg["contenu"],
        cree_le=msg.get("cree_le"),
    )


@router.get(
    "/etablissement/messages/conversations",
    response_model=PageConversations,
    summary="Lister les conversations de son établissement (supervision mineurs)",
    description="Rôle : etablissement. Liste les conversations de ses enseignants avec les élèves sans afficher les messages.",
    responses=erreurs(401, 403, 422, 502, 503),
)
async def lister_conversations_etablissement(
    enseignant_id: UUID | None = None,
    eleve_id: UUID | None = None,
    page: int = Query(default=1, ge=1),
    taille: int = Query(default=50, ge=1, le=100),
    utilisateur: Utilisateur = Depends(exige("etablissement")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    filtres = {
        "etablissement_id": f"eq.{utilisateur.etablissement_id}",
        "select": _COLONNES_CONVERSATION,
        "order": "modifie_le.desc,id.asc",
    }
    if enseignant_id is not None:
        filtres["enseignant_id"] = f"eq.{enseignant_id}"
    if eleve_id is not None:
        filtres["eleve_id"] = f"eq.{eleve_id}"
    convs = await service_db.select_tout("conversation", filtres)
    page_convs, total = _paginer(convs, page, taille)
    elements = await _assembler_conversations(service_db, utilisateur.id, page_convs, calculer_non_lus=False)
    return PageConversations(elements=elements, page=page, taille=taille, total=total)


@router.get(
    "/etablissement/messages/conversations/{conversation_id}",
    response_model=PageMessages,
    summary="Consulter les échanges d'une conversation (journalisé)",
    description="Rôle : etablissement. Enregistre obligatoirement la consultation dans journal_consultation_message avant de renvoyer les messages.",
    responses=erreurs(401, 403, 404, 422, 502, 503),
)
async def consulter_conversation_etablissement(
    conversation_id: UUID,
    page: int = Query(default=1, ge=1),
    taille: int = Query(default=50, ge=1, le=100),
    utilisateur: Utilisateur = Depends(exige("etablissement")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
):
    conv = await _lire_conversation_autorisee(service_db, utilisateur, conversation_id)
    # Journalisation obligatoire AVANT de renvoyer les échanges (protection des mineurs)
    journal_lignes = await service_db.insert(
        "journal_consultation_message",
        {
            "etablissement_id": utilisateur.etablissement_id,
            "conversation_id": str(conversation_id),
            "consulte_par": utilisateur.id,
        },
    )
    if not journal_lignes:
        raise ErreurApi(
            502,
            "base_indisponible",
            "Impossible de journaliser la consultation ; l'accès aux échanges est bloqué.",
        )

    lignes = await service_db.select_tout(
        "message",
        {
            "conversation_id": f"eq.{conversation_id}",
            "select": _COLONNES_MESSAGE,
            "order": "cree_le.asc,id.asc",
        },
    )
    page_msgs, total = _paginer(lignes, page, taille)
    auteur_ids = sorted({str(m["auteur_id"]) for m in page_msgs})
    noms: dict[str, str] = {}
    if auteur_ids:
        profils = await service_db.select_tout(
            "profil",
            {"id": f"in.({','.join(auteur_ids)})", "select": "id,nom_complet", "order": "id.asc"},
        )
        noms = {str(p["id"]): str(p["nom_complet"]) for p in profils}
    conv_resume = (
        await _assembler_conversations(service_db, utilisateur.id, [conv], calculer_non_lus=False)
    )[0]
    return PageMessages(
        conversation=conv_resume,
        elements=[
            MessageResume(
                id=m["id"],
                conversation_id=m["conversation_id"],
                auteur_id=m["auteur_id"],
                auteur_nom=noms.get(str(m["auteur_id"])),
                auteur_role=m["auteur_role"],
                contenu=m["contenu"],
                cree_le=m.get("cree_le"),
            )
            for m in page_msgs
        ],
        page=page,
        taille=taille,
        total=total,
    )


@router.get(
    "/etablissement/messages/journal",
    response_model=PageJournalConsultationMessage,
    summary="Lire le journal des consultations de messages de l'établissement",
    description="Rôle : etablissement. Liste les consultations enregistrées pour l'établissement courant.",
    responses=erreurs(401, 403, 422, 502, 503),
)
async def lire_journal_consultations_messages(
    page: int = Query(default=1, ge=1),
    taille: int = Query(default=50, ge=1, le=100),
    utilisateur: Utilisateur = Depends(exige("etablissement")),
    service_db: SupabaseServiceClient = Depends(get_service_db),
):
    if utilisateur.etablissement_id is None:
        raise ErreurApi(403, "acces_refuse", "Aucun établissement n'est associé au profil.")
    lignes = await service_db.select_tout(
        "journal_consultation_message",
        {
            "etablissement_id": f"eq.{utilisateur.etablissement_id}",
            "select": "id,etablissement_id,conversation_id,consulte_par,consulte_le",
            "order": "consulte_le.desc,id.desc",
        },
    )
    page_lignes, total = _paginer(lignes, page, taille)
    if not page_lignes:
        return PageJournalConsultationMessage(elements=[], page=page, taille=taille, total=total)

    profil_ids = sorted({str(l["consulte_par"]) for l in page_lignes})
    profils = await service_db.select_tout(
        "profil",
        {"id": f"in.({','.join(profil_ids)})", "select": "id,nom_complet", "order": "id.asc"},
    )
    noms = {str(p["id"]): str(p["nom_complet"]) for p in profils}

    conv_ids = sorted({str(l["conversation_id"]) for l in page_lignes})
    convs = await service_db.select_tout(
        "conversation",
        {"id": f"in.({','.join(conv_ids)})", "select": "id,titre", "order": "id.asc"},
    )
    titres = {str(c["id"]): c.get("titre") for c in convs}

    return PageJournalConsultationMessage(
        elements=[
            LigneJournalConsultationMessage(
                id=int(l["id"]),
                conversation_id=l["conversation_id"],
                conversation_titre=titres.get(str(l["conversation_id"])),
                consulte_par=l["consulte_par"],
                consulte_par_nom=noms.get(str(l["consulte_par"])),
                consulte_le=l["consulte_le"],
            )
            for l in page_lignes
        ],
        page=page,
        taille=taille,
        total=total,
    )
