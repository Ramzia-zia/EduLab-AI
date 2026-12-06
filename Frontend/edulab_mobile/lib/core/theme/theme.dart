// Theme unique blanc-vert : valeurs de reference des simulations (web/labos/style.css).
// Tous les ecrans eleve utilisent ce theme.
import 'package:flutter/material.dart';

abstract final class Couleurs {
  // Palette de reference (web/labos/style.css, theme vert).
  static const nuit = Color(0xFF10261A); // Texte principal
  static const vertFonce = Color(0xFF14532D); // Titres, accents
  static const vert = Color(0xFF1F9D55); // Boutons, elements actifs
  static const vertPale = Color(0xFFE6F5EC); // Fonds actifs, pastilles
  static const menthe = Color(0xFFE3F1E8); // Fonds de bandeaux
  static const bordure = Color(0xFFD3E4D9); // Bordures
  static const fondGris = Color(0xFFF3F8F5); // Fond de zone grise
  static const texteDoux = Color(0xFF4C6455); // Texte secondaire (gris vert)
  static const surface = Color(0xFFFFFFFF); // Fond des pages
  static const rouge = Color(0xFFC9332B); // Erreur
  static const fondRouge = Color(0xFFFDECEC); // Fond erreur
  static const orange = Color(0xFFFF8A1F); // Avertissement
  static const fondOrange = Color(0xFFFFF1E0); // Fond avertissement

  // Alias pour compatibilite.
  static const texte = nuit;
  static const fond = fondGris;
  static const teal = vertFonce; // Alias vers vert fonce pour compatibilite
  static const fondTeal = vertPale;

  // Anciennes valeurs conservees pour couleurs par matiere.
  static const bleu = Color(0xFF1A73D1);
  static const violet = Color(0xFF6A4FD0);
  static const liquide = Color(0x331A73D1);

  static Color pourMatiere(String matiere) => switch (matiere) {
        'physique' => bleu,
        'chimie' => orange,
        'svt' => vert,
        'genie_civil' => violet,
        _ => vertFonce,
      };
}

/// Grille de 8.
abstract final class Espace {
  static const double x1 = 8;
  static const double x2 = 16;
  static const double x3 = 24;
  static const double x4 = 32;
  static const double x5 = 40;
  static const double x6 = 48;
  static const double x8 = 64;
}

abstract final class Tailles {
  static const double zoneTactile = 48;
  static const double rayon = 12;
  static const double rayonPetit = 8;
  static const double icone = 24;
  static const double iconeGrande = 48;
  static const double trait = 2;
  static const double traitFin = 1;
  static const double largeurFormulaire = 480;
  static const double largeurContenu = 960;
  static const double hauteurBarreBas = 72;
  static const double hauteurCourbe = 160;
}

abstract final class Durees {
  static const court = Duration(milliseconds: 150);
  static const normal = Duration(milliseconds: 250);
}

enum Largeur {
  compact,
  moyen,
  large;

  static Largeur de(double largeur) {
    if (largeur < 600) return Largeur.compact;
    if (largeur <= 1024) return Largeur.moyen;
    return Largeur.large;
  }

  static Largeur depuis(BuildContext context) =>
      de(MediaQuery.sizeOf(context).width);
}

ThemeData construireTheme() {
  const schema = ColorScheme(
    brightness: Brightness.light,
    primary: Couleurs.vertFonce,
    onPrimary: Couleurs.surface,
    secondary: Couleurs.vert,
    onSecondary: Couleurs.nuit,
    error: Couleurs.rouge,
    onError: Couleurs.surface,
    surface: Couleurs.surface,
    onSurface: Couleurs.nuit,
  );

  // Typographie de reference : system-ui, -apple-system, "Segoe UI", Roboto, sans-serif
  // Material Typography utilise deja la pile systeme appropriee.
  final base = Typography.material2021(platform: TargetPlatform.android)
      .black
      .apply(bodyColor: Couleurs.nuit, displayColor: Couleurs.nuit);
  final texte = base.copyWith(
    headlineMedium: base.headlineMedium
        ?.copyWith(fontSize: 23, fontWeight: FontWeight.w700, height: 1.4),
    titleLarge:
        base.titleLarge?.copyWith(fontSize: 18, fontWeight: FontWeight.w700, height: 1.4),
    titleMedium:
        base.titleMedium?.copyWith(fontSize: 16, fontWeight: FontWeight.w600, height: 1.4),
    bodyLarge: base.bodyLarge?.copyWith(fontSize: 15, height: 1.4),
    bodyMedium: base.bodyMedium?.copyWith(fontSize: 15, height: 1.4),
    bodySmall: base.bodySmall
        ?.copyWith(fontSize: 13, color: Couleurs.texteDoux, height: 1.4),
    labelLarge:
        base.labelLarge?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
    labelMedium:
        base.labelMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
    labelSmall: base.labelSmall?.copyWith(fontSize: 13),
  );

  final forme = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Tailles.rayon),
  );
  const tailleMin = Size(Tailles.zoneTactile, Tailles.zoneTactile);
  const marge = EdgeInsets.symmetric(horizontal: Espace.x3);

  return ThemeData(
    useMaterial3: true,
    colorScheme: schema,
    scaffoldBackgroundColor: Couleurs.fond,
    textTheme: texte,
    appBarTheme: AppBarTheme(
      backgroundColor: Couleurs.fond,
      foregroundColor: Couleurs.nuit,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: texte.titleMedium,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Couleurs.vert,
        foregroundColor: Couleurs.surface,
        disabledBackgroundColor: Couleurs.bordure,
        disabledForegroundColor: Couleurs.texteDoux,
        minimumSize: tailleMin,
        padding: marge,
        shape: forme,
        textStyle: texte.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Couleurs.vertFonce,
        side: const BorderSide(color: Couleurs.vertFonce),
        minimumSize: tailleMin,
        padding: marge,
        shape: forme,
        textStyle: texte.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Couleurs.vertFonce,
        minimumSize: tailleMin,
        textStyle: texte.labelLarge,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Couleurs.surface,
      contentPadding: const EdgeInsets.all(Espace.x2),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Tailles.rayon),
        borderSide: const BorderSide(color: Couleurs.bordure),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Tailles.rayon),
        borderSide: const BorderSide(color: Couleurs.bordure),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Tailles.rayon),
        borderSide:
            const BorderSide(color: Couleurs.vertFonce, width: Tailles.trait),
      ),
      labelStyle: texte.bodyMedium?.copyWith(color: Couleurs.texteDoux),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: Tailles.hauteurBarreBas,
      backgroundColor: Couleurs.surface,
      indicatorColor: Couleurs.vertPale,
      labelTextStyle: WidgetStatePropertyAll(texte.labelMedium),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: Couleurs.surface,
      indicatorColor: Couleurs.vertPale,
      selectedLabelTextStyle: texte.labelMedium,
      unselectedLabelTextStyle:
          texte.labelMedium?.copyWith(color: Couleurs.texteDoux),
    ),
    dividerTheme: const DividerThemeData(
      color: Couleurs.bordure,
      thickness: Tailles.traitFin,
      space: Tailles.traitFin,
    ),
  );
}
