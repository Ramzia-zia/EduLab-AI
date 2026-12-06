"""Génération d'identifiants lisibles et de mots de passe courts."""
import re
import secrets
import unicodedata


def normaliser_nom(nom: str) -> str:
    """
    Retire les accents et convertit en minuscules.
    Exemple : "Marïam Çédric" -> "mariam cedric"
    """
    nfd = unicodedata.normalize("NFD", nom)
    sans_accent = "".join(c for c in nfd if unicodedata.category(c) != "Mn")
    return sans_accent.lower()


def generer_identifiant_base(nom_complet: str) -> str:
    """
    Génère un identifiant de base sous la forme prenom.nom
    Si le résultat dépasse 20 caractères, réduit le prénom à son initiale.
    
    Exemples :
    - "Mariam Tchacondoh" -> "mariam.tchacondoh"
    - "Jean-Baptiste Kokou Mensah" -> "j.mensah" (> 20 caractères)
    - "Alice" -> "alice" (un seul mot)
    """
    normalise = normaliser_nom(nom_complet)
    mots = [m for m in re.split(r"[^\w]+", normalise) if m]
    
    if not mots:
        return "utilisateur"
    
    if len(mots) == 1:
        return mots[0][:20]
    
    prenom = mots[0]
    nom = mots[-1]
    
    # Vérifier si la forme prenom.nom dépasse 20 caractères
    if len(f"{prenom}.{nom}") > 20:
        identifiant = f"{prenom[0]}.{nom}"
    else:
        identifiant = f"{prenom}.{nom}"
    
    return identifiant[:20]


def generer_mot_de_passe_syllabique() -> str:
    """
    Génère un mot de passe de 8 caractères : 3 syllabes consonne-voyelle + 2 chiffres.
    Consonnes : bcdfghjkmnprstvwz (sans ambiguïté)
    Voyelles : aeiu (pas o)
    Chiffres : 2-9 (pas 0 ni 1)
    
    Exemple : "bafe7i28" -> ba-fe-7i-28 (erreur de comptage), réel : "bafeni28"
    """
    consonnes = "bcdfghjkmnprstvwz"
    voyelles = "aeiu"
    chiffres = "23456789"
    
    syllabes = []
    for _ in range(3):
        consonne = secrets.choice(consonnes)
        voyelle = secrets.choice(voyelles)
        syllabes.append(consonne + voyelle)
    
    chiffre1 = secrets.choice(chiffres)
    chiffre2 = secrets.choice(chiffres)
    
    return "".join(syllabes) + chiffre1 + chiffre2
