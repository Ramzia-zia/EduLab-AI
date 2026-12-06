// Theme unique blanc-vert : valeurs de reference des simulations (web/labos/style.css).
// Tous les ecrans (ministere, etablissement, enseignant, connexion) utilisent ce theme.
import 'package:flutter/material.dart';

class Couleurs {
  Couleurs._();

  // Palette de reference (web/labos/style.css, theme vert).
  static const nuit = Color(0xFF10261A); // Texte principal
  static const vertFonce = Color(0xFF14532D); // Titres, accents
  static const vert = Color(0xFF1F9D55); // Boutons, elements actifs
  static const vertPale = Color(0xFFE6F5EC); // Fonds actifs, pastilles
  static const menthe = Color(0xFFE3F1E8); // Fonds de bandeaux
  static const bordure = Color(0xFFD3E4D9); // Bordures
  static const fondGris = Color(0xFFF3F8F5); // Fond de zone grise
  static const texteDoux = Color(0xFF4C6455); // Texte secondaire (gris vert)
  static const blanc = Color(0xFFFFFFFF); // Fond des pages
  static const rouge = Color(0xFFC9332B); // Erreur
  static const fondRouge = Color(0xFFFDECEC); // Fond erreur
  static const orange = Color(0xFFFF8A1F); // Avertissement
  static const fondOrange = Color(0xFFFFF1E0); // Fond avertissement

  // Alias pour compatibilite (a utiliser dans les nouveaux ecrans).
  static const texte = nuit;
  static const fond = blanc;
  static const menu = vertFonce;
  static const menuActif = vert;
  static const vertClair = vertPale;
  static const carte = fondGris;
  static const texteDiscret = texteDoux;

  // Anciennes valeurs conservees pour couleurs par matiere.
  static const bleu = Color(0xFF1A73D1);
  static const violet = Color(0xFF6A4FD0);
  static const jaune = Color(0xFFFFC72C);
  static const vertGraphique = vert;
  /// Couleur par matiere (prompt commun).
  static Color matiere(String matiere) {
    switch (matiere) {
      case 'physique':
        return bleu;
      case 'chimie':
        return orange;
      case 'svt':
        return vert;
      case 'genie_civil':
        return violet;
      default:
        return vertFonce;
    }
  }

  /// Legende de la carte du Togo : >= 90, 70-89, 50-69, < 50.
  static Color niveauPerformance(double valeur) {
    if (valeur >= 90) return vert;
    if (valeur >= 70) return jaune;
    if (valeur >= 50) return orange;
    return texteDoux;
  }
}

/// Grille de 8.
class Espace {
  Espace._();
  static const double xs = 8;
  static const double s = 16;
  static const double m = 24;
  static const double l = 32;
  static const double xl = 48;
}

class Rayon {
  Rayon._();
  static const double carte = 12;
  static const double bouton = 24;
}

class Largeur {
  Largeur._();
  static const double compact = 600; // en dessous : compact
  static const double large = 1024; // au dessus : large
  static const double menu = 248;
  static const double contenuMax = 1360;
}

class Taille {
  Taille._();
  static const double zoneTactile = 48;
  static const double texte = 15; // Reference : 15px
  static const double titrePage = 23; // Reference : 23px (h1)
  static const double titreSection = 16; // Reference : 16px (h2)
  static const double petit = 13; // Reference : 11-13px
  static const double valeurStat = 28;
}

class Duree {
  Duree._();
  static const court = Duration(milliseconds: 200);
}

ThemeData construireTheme() {
  final base = ColorScheme.fromSeed(
    seedColor: Couleurs.vertFonce,
    primary: Couleurs.vertFonce,
    secondary: Couleurs.vert,
    error: Couleurs.rouge,
    surface: Couleurs.blanc,
  );
  
  // Pile de polices de reference (web/labos/style.css).
  const fontFamily = <String>['system-ui', '-apple-system', 'Segoe UI', 'Roboto', 'sans-serif'];
  
  return ThemeData(
    useMaterial3: true,
    colorScheme: base,
    scaffoldBackgroundColor: Couleurs.blanc,
    canvasColor: Couleurs.blanc,
    dividerColor: Couleurs.bordure,
    fontFamily: fontFamily.first,
    textTheme: const TextTheme(
      bodyMedium: TextStyle(fontSize: Taille.texte, color: Couleurs.nuit, height: 1.4),
      bodyLarge: TextStyle(fontSize: 16, color: Couleurs.nuit, height: 1.4),
      titleMedium: TextStyle(
          fontSize: Taille.titreSection,
          fontWeight: FontWeight.w700,
          color: Couleurs.nuit,
          height: 1.4),
      headlineMedium: TextStyle(
          fontSize: Taille.titrePage,
          fontWeight: FontWeight.w700,
          color: Couleurs.nuit,
          height: 1.4),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: Couleurs.vert,
        foregroundColor: Couleurs.blanc,
        elevation: 0,
        minimumSize: const Size(Taille.zoneTactile, Taille.zoneTactile),
        padding: const EdgeInsets.symmetric(horizontal: Espace.m),
        textStyle: const TextStyle(
            fontSize: Taille.texte, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Rayon.carte)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Couleurs.vertFonce,
        minimumSize: const Size(Taille.zoneTactile, Taille.zoneTactile),
        textStyle: const TextStyle(
            fontSize: Taille.texte, fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Couleurs.blanc,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: Espace.s, vertical: Espace.s),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Rayon.carte),
        borderSide: const BorderSide(color: Couleurs.bordure),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Rayon.carte),
        borderSide: const BorderSide(color: Couleurs.bordure),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Rayon.carte),
        borderSide: const BorderSide(color: Couleurs.vertFonce, width: 2),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Couleurs.blanc,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Rayon.carte)),
    ),
  );
}
