import 'package:edulab_mobile/core/calcul_score.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('scoreFinal', () {
    test('score fourni 85 avec mesures vides donne 85', () {
      final mesures = <dynamic>[];
      expect(scoreFinal(85, mesures), 85);
    });

    test('score fourni 85 avec mesures donnant 100 donne 85', () {
      final mesures = [
        {'saisie': 10.0, 'reelle': 10.0, 'tolerance': 0.5},
        {'saisie': 20.0, 'reelle': 20.0, 'tolerance': 0.5},
      ];
      expect(scoreFinal(85, mesures), 85);
    });

    test('score null avec mesures donnant 67 donne 67', () {
      final mesures = [
        {'saisie': 10.0, 'reelle': 10.0, 'tolerance': 0.5}, // correct
        {'saisie': 20.3, 'reelle': 20.0, 'tolerance': 0.5}, // correct
        {'saisie': 30.0, 'reelle': 32.0, 'tolerance': 1.0}, // incorrect
      ];
      expect(scoreFinal(null, mesures), 67);
    });

    test('score null sans mesures avec tolérance donne null', () {
      final mesures = [
        {'saisie': 10.0, 'unite': 'cm'},
        {'saisie': 20.0, 'unite': 'mL'},
      ];
      expect(scoreFinal(null, mesures), null);
    });
  });
}

