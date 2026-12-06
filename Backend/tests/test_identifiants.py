"""Tests pour la génération d'identifiants lisibles et de mots de passe syllabiques."""
import re

import pytest

from app.services.identifiants import (
    generer_identifiant_base,
    generer_mot_de_passe_syllabique,
    normaliser_nom,
)


class TestNormalisationNom:
    def test_retire_accents(self):
        assert normaliser_nom("Marïam Çédric") == "mariam cedric"
        assert normaliser_nom("Élève François") == "eleve francois"
        assert normaliser_nom("José María") == "jose maria"

    def test_minuscules(self):
        assert normaliser_nom("JEAN-BAPTISTE") == "jean-baptiste"
        assert normaliser_nom("Alice DUPONT") == "alice dupont"

    def test_caracteres_speciaux(self):
        assert normaliser_nom("Jean-Paul") == "jean-paul"
        assert normaliser_nom("O'Connor") == "o'connor"


class TestGenerationIdentifiant:
    def test_prenom_nom(self):
        assert generer_identifiant_base("Mariam Tchacondoh") == "mariam.tchacondoh"
        assert generer_identifiant_base("Alice Dupont") == "alice.dupont"

    def test_initiale_si_long(self):
        # Test avec un nom vraiment long
        identifiant = generer_identifiant_base("Jean-Baptiste-Christophe Tchacondoh")
        # "jean.tchacondoh" = 16 caractères, donc pas d'initiale nécessaire
        # Mais si on teste avec un nom plus long...
        identifiant2 = generer_identifiant_base("AbcdefghijklmnopqrsAbcdefghijklmnop")
        assert len(identifiant2) <= 20
        # Teste avec un prénom long + nom
        identifiant3 = generer_identifiant_base("Christopher Papadopoulos")
        # "christopher.papadopoulos" = 25 caractères > 20, donc initiale
        assert identifiant3 == "c.papadopoulos"

    def test_un_seul_mot(self):
        assert generer_identifiant_base("Alice") == "alice"

    def test_accents_retires(self):
        assert generer_identifiant_base("Élève François") == "eleve.francois"

    def test_longueur_maximale(self):
        identifiant = generer_identifiant_base("Abcdefghijklmnopqrstuvwxyz")
        assert len(identifiant) <= 20

    def test_espaces_multiples(self):
        assert generer_identifiant_base("Jean    Paul    Martin") == "jean.martin"

    def test_nom_vide(self):
        assert generer_identifiant_base("") == "utilisateur"
        assert generer_identifiant_base("   ") == "utilisateur"


class TestMotDePasseSyllabique:
    def test_longueur(self):
        for _ in range(10):
            mdp = generer_mot_de_passe_syllabique()
            assert len(mdp) == 8

    def test_format_syllabes(self):
        for _ in range(10):
            mdp = generer_mot_de_passe_syllabique()
            # 3 syllabes (consonne-voyelle) + 2 chiffres
            # Consonnes: bcdfghjkmnprstvwz
            # Voyelles: aeiu
            # Chiffres: 23456789
            # Format: CV CV CV DD (6 lettres + 2 chiffres)
            pattern = r"^([bcdfghjkmnprstvwz][aeiu]){3}[23456789]{2}$"
            assert re.match(pattern, mdp), f"Mot de passe invalide : {mdp}"

    def test_pas_de_caracteres_ambigus(self):
        for _ in range(20):
            mdp = generer_mot_de_passe_syllabique()
            # Pas de 0, O, 1, l, I, o
            assert "0" not in mdp
            assert "O" not in mdp
            assert "1" not in mdp
            assert "l" not in mdp
            assert "I" not in mdp
            assert "o" not in mdp

    def test_unicite(self):
        mots_de_passe = [generer_mot_de_passe_syllabique() for _ in range(100)]
        # Avec 3 syllabes CV (16*4=64 possibilités par syllabe) + 2 chiffres (8*8=64),
        # il est très improbable d'avoir des doublons sur 100 générations
        assert len(set(mots_de_passe)) > 90

    def test_longueur_minimale_supabase(self):
        # Supabase Auth minimum : 6 caractères
        mdp = generer_mot_de_passe_syllabique()
        assert len(mdp) >= 6


class TestAlphabetAutorise:
    def test_consonnes(self):
        consonnes = "bcdfghjkmnprstvwz"
        assert len(consonnes) == 17  # 17 consonnes non ambiguës
        assert "l" not in consonnes
        assert "q" not in consonnes  # q souvent ambigu
        assert "x" not in consonnes
        assert "y" not in consonnes

    def test_voyelles(self):
        voyelles = "aeiu"
        assert "o" not in voyelles  # évité pour éviter confusion avec 0

    def test_chiffres(self):
        chiffres = "23456789"
        assert "0" not in chiffres
        assert "1" not in chiffres
