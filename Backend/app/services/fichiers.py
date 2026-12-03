"""Validation réelle des fichiers téléversés, assainissement des noms et quotas."""
import io
from pathlib import PurePosixPath, PureWindowsPath
import re
from uuid import uuid4
import zipfile

from app.config import TAILLE_MAX_FICHIER_OCTETS
from app.erreurs import ErreurApi

_OLE2_ENTETE = b"\xd0\xcf\x11\xe0\xa1\xb1\x1a\xe1"

_TYPES_AUTORISES: dict[str, tuple[str, str]] = {
    ".pdf": (".pdf", "application/pdf"),
    ".png": (".png", "image/png"),
    ".jpg": (".jpg", "image/jpeg"),
    ".jpeg": (".jpg", "image/jpeg"),
    ".webp": (".webp", "image/webp"),
    ".doc": (".doc", "application/msword"),
    ".docx": (
        ".docx",
        "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
    ),
    ".ppt": (".ppt", "application/vnd.ms-powerpoint"),
    ".pptx": (
        ".pptx",
        "application/vnd.openxmlformats-officedocument.presentationml.presentation",
    ),
}

_CARACTERES_CONTROLE = re.compile(r"[\x00-\x1f\x7f]")


def assainir_nom_fichier(nom_brut: str) -> str:
    """Conserve uniquement le nom de base sans chemin ni caractères de contrôle."""
    sans_windows = PureWindowsPath(nom_brut).name
    nom_base = PurePosixPath(sans_windows).name
    nettoye = _CARACTERES_CONTROLE.sub("", nom_base).strip()
    if not nettoye or nettoye in {".", ".."}:
        raise ErreurApi(422, "donnees_invalides", "Le nom du fichier est invalide.")
    return nettoye[:200]


def _est_zip_ooxml(contenu: bytes, prefixe_dossier: str) -> bool:
    if not contenu.startswith(b"PK\x03\x04"):
        return False
    try:
        with zipfile.ZipFile(io.BytesIO(contenu)) as archive:
            noms = archive.namelist()
    except (zipfile.BadZipFile, OSError):
        return False
    return "[Content_Types].xml" in noms and any(
        nom.startswith(prefixe_dossier) for nom in noms
    )


def _contenu_correspond_extension(extension: str, contenu: bytes) -> bool:
    if extension == ".pdf":
        return contenu.startswith(b"%PDF-")
    if extension == ".png":
        return contenu.startswith(b"\x89PNG\r\n\x1a\n")
    if extension in {".jpg", ".jpeg"}:
        return contenu.startswith(b"\xff\xd8\xff")
    if extension == ".webp":
        return len(contenu) >= 12 and contenu[:4] == b"RIFF" and contenu[8:12] == b"WEBP"
    if extension == ".docx":
        return _est_zip_ooxml(contenu, "word/")
    if extension == ".pptx":
        return _est_zip_ooxml(contenu, "ppt/")
    if extension in {".doc", ".ppt"}:
        return contenu.startswith(_OLE2_ENTETE)
    return False


def valider_et_detecter_fichier(
    nom_fichier: str, contenu: bytes
) -> tuple[str, str, str]:
    """Valide taille, extension et signature binaire réelle du fichier."""
    if not contenu:
        raise ErreurApi(422, "donnees_invalides", "Le fichier envoyé est vide.")
    if len(contenu) > TAILLE_MAX_FICHIER_OCTETS:
        raise ErreurApi(
            413,
            "corps_trop_gros",
            "Le fichier dépasse la taille maximale autorisée de 10 Mo.",
            {"taille_max_octets": TAILLE_MAX_FICHIER_OCTETS},
        )
    nom_assaini = assainir_nom_fichier(nom_fichier)
    extension = PurePosixPath(nom_assaini).suffix.lower()
    cible = _TYPES_AUTORISES.get(extension)
    if cible is None:
        raise ErreurApi(
            422,
            "donnees_invalides",
            "Type de fichier non autorisé. Formats acceptés : PDF, PNG, JPEG, WebP, Word et PowerPoint.",
            {"extension": extension},
        )
    if not _contenu_correspond_extension(extension, contenu):
        raise ErreurApi(
            422,
            "donnees_invalides",
            "Le contenu réel du fichier ne correspond pas à son extension.",
            {"extension": extension},
        )
    extension_normalisee, type_mime = cible
    return nom_assaini, extension_normalisee, type_mime


def generer_chemin_stockage(
    etablissement_id: str,
    enseignant_id: str,
    ressource_id: str,
    extension_normalisee: str,
) -> str:
    return f"{etablissement_id}/{enseignant_id}/{ressource_id}/{uuid4()}{extension_normalisee}"
