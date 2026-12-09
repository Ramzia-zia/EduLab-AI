/// Calcul du score de précision d'une tentative.
///
/// Le score est le pourcentage de mesures dans la tolérance (0-100).
/// Renvoie null si aucune mesure n'a de valeur attendue avec tolérance.
int? calculerScorePrecision(List<dynamic>? mesures) {
  if (mesures == null || mesures.isEmpty) {
    return null;
  }

  int nombreMesuresAvecTolerance = 0;
  int nombreMesuresCorrectes = 0;

  for (final mesure in mesures) {
    if (mesure is! Map) continue;

    final saisie = (mesure['saisie'] as num?)?.toDouble();
    final reelle = (mesure['reelle'] as num?)?.toDouble();
    final tolerance = (mesure['tolerance'] as num?)?.toDouble();

    // Ignorer les mesures sans valeur attendue
    if (saisie == null || reelle == null || tolerance == null) {
      continue;
    }

    nombreMesuresAvecTolerance++;

    final ecart = (saisie - reelle).abs();
    if (ecart <= tolerance) {
      nombreMesuresCorrectes++;
    }
  }

  // Si aucune mesure avec tolérance, score = null
  if (nombreMesuresAvecTolerance == 0) {
    return null;
  }

  // Score = pourcentage arrondi à l'entier
  return ((nombreMesuresCorrectes / nombreMesuresAvecTolerance) * 100).round();
}

/// Détermine le score final d'une tentative.
///
/// Le score fourni (dosage) a priorité. Si null, calcule depuis les mesures.
int? scoreFinal(int? scoreFourni, List<dynamic>? mesures) =>
    scoreFourni ?? calculerScorePrecision(mesures);
