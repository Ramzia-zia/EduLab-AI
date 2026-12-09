import 'package:edulab_mobile/core/calcul_score.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('calculerScorePrecision', () {
    test('retourne null si mesures est null', () {
      expect(calculerScorePrecision(null), null);
    });

    test('retourne null si mesures est vide', () {
      expect(calculerScorePrecision([]), null);
    });

    test('retourne null si aucune mesure avec reelle/tolerance', () {
      final mesures = [
        {'saisie': 10.0, 'unite': 'cm'},
        {'saisie': 20.0, 'unite': 'mL'},
      ];
      expect(calculerScorePrecision(mesures), null);
    });

    test('retourne 100 si toutes les mesures sont correctes', () {
      final mesures = [
        {'saisie': 10.0, 'reelle': 10.0, 'tolerance': 0.5},
        {'saisie': 20.2, 'reelle': 20.0, 'tolerance': 0.5},
        {'saisie': 15.1, 'reelle': 15.0, 'tolerance': 0.2},
      ];
      expect(calculerScorePrecision(mesures), 100);
    });

    test('retourne 0 si aucune mesure correcte', () {
      final mesures = [
        {'saisie': 10.0, 'reelle': 15.0, 'tolerance': 0.5},
        {'saisie': 20.0, 'reelle': 30.0, 'tolerance': 1.0},
      ];
      expect(calculerScorePrecision(mesures), 0);
    });

    test('retourne 50 si la moitié des mesures sont correctes', () {
      final mesures = [
        {'saisie': 10.0, 'reelle': 10.0, 'tolerance': 0.5}, // correct
        {'saisie': 20.0, 'reelle': 25.0, 'tolerance': 1.0}, // incorrect (écart 5)
      ];
      expect(calculerScorePrecision(mesures), 50);
    });

    test('retourne 67 pour 2 correctes sur 3', () {
      final mesures = [
        {'saisie': 10.0, 'reelle': 10.0, 'tolerance': 0.5}, // correct
        {'saisie': 20.2, 'reelle': 20.0, 'tolerance': 0.5}, // correct
        {'saisie': 30.0, 'reelle': 35.0, 'tolerance': 1.0}, // incorrect
      ];
      expect(calculerScorePrecision(mesures), 67);
    });

    test('ignore les mesures sans reelle/tolerance', () {
      final mesures = [
        {'saisie': 10.0, 'reelle': 10.0, 'tolerance': 0.5}, // correct
        {'saisie': 15.0}, // ignorée
        {'saisie': 20.0, 'reelle': 20.0, 'tolerance': 1.0}, // correct
      ];
      expect(calculerScorePrecision(mesures), 100);
    });

    test('gère les valeurs nulles dans les mesures', () {
      final mesures = [
        {'saisie': null, 'reelle': 10.0, 'tolerance': 0.5}, // ignorée
        {'saisie': 20.0, 'reelle': 20.0, 'tolerance': 0.5}, // correct
      ];
      expect(calculerScorePrecision(mesures), 100);
    });

    test('gère les types num (int et double)', () {
      final mesures = [
        {'saisie': 10, 'reelle': 10.0, 'tolerance': 0.5}, // correct
        {'saisie': 20.0, 'reelle': 20, 'tolerance': 1}, // correct
      ];
      expect(calculerScorePrecision(mesures), 100);
    });

    test('arrondit correctement le pourcentage', () {
      final mesures = [
        {'saisie': 10.0, 'reelle': 10.0, 'tolerance': 0.5}, // correct
        {'saisie': 20.0, 'reelle': 25.0, 'tolerance': 1.0}, // incorrect
        {'saisie': 30.0, 'reelle': 35.0, 'tolerance': 1.0}, // incorrect
      ];
      // 1/3 = 33.33% arrondi à 33
      expect(calculerScorePrecision(mesures), 33);
    });

    test('valeur exactement à la limite de tolérance est correcte', () {
      final mesures = [
        {'saisie': 10.5, 'reelle': 10.0, 'tolerance': 0.5}, // écart = 0.5, correct
        {'saisie': 9.5, 'reelle': 10.0, 'tolerance': 0.5}, // écart = 0.5, correct
        {'saisie': 10.51, 'reelle': 10.0, 'tolerance': 0.5}, // écart = 0.51, incorrect
      ];
      // 2 correctes sur 3 = 67%
      expect(calculerScorePrecision(mesures), 67);
    });
  });
}
