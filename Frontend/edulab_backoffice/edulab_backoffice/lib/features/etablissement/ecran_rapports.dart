import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/donnees/depot.dart';
import '../../core/widgets/cartes.dart';
import '../../core/widgets/etat.dart';

class EcranRapportsEtablissement extends ConsumerWidget {
  const EcranRapportsEtablissement({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return EtatAsync<Map<String, dynamic>>(
      valeur: ref.watch(rapportsEtablissementProvider),
      sur_reessayer: () => ref.invalidate(rapportsEtablissementProvider),
      construire: (donnees) {
        final tentatives = donnees['tentatives'] as List<dynamic>? ?? const [];
        final statistiques =
            donnees['statistiques'] as Map<String, dynamic>? ?? const {};
        final parMatiere =
            statistiques['par_matiere'] as List<dynamic>? ?? const [];
        return PageDefilante(enfants: [
          const EnTetePage(
            titre: 'Rapports',
            sous_titre: 'Résultats agrégés et tentatives de l’établissement.',
          ),
          GrilleStats(enfants: [
            TuileStat(
              icone: Icons.school_outlined,
              libelle: 'Élèves',
              valeur:
                  statistiques['nombre_eleves']?.toString() ?? 'Non disponible',
            ),
            TuileStat(
              icone: Icons.groups_outlined,
              libelle: 'Enseignants',
              valeur: statistiques['nombre_enseignants']?.toString() ??
                  'Non disponible',
            ),
            TuileStat(
              icone: Icons.science_outlined,
              libelle: 'Simulations réalisées',
              valeur: statistiques['simulations_realisees']?.toString() ??
                  'Non disponible',
            ),
            TuileStat(
              icone: Icons.bar_chart_outlined,
              libelle: 'Score moyen',
              valeur: statistiques['score_moyen'] == null
                  ? 'Non disponible'
                  : '${(statistiques['score_moyen'] as num).toStringAsFixed(1)}%',
            ),
          ]),
          Panneau(
            titre: 'Résultats par matière',
            enfant: parMatiere.isEmpty
                ? const Text('Non disponible')
                : Column(
                    children: [
                      for (final item in parMatiere)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text((item as Map)['matiere'] as String),
                          subtitle: Text(
                            'Tentatives : ${item['nombre_tentatives']}',
                          ),
                          trailing: Text(
                            item['score_moyen'] == null
                                ? 'Non disponible'
                                : '${(item['score_moyen'] as num).toStringAsFixed(1)}%',
                          ),
                        ),
                    ],
                  ),
          ),
          Panneau(
            titre: 'Dernières tentatives',
            enfant: tentatives.isEmpty
                ? const Text('Aucune tentative disponible.')
                : Column(
                    children: [
                      for (final item in tentatives)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            (item as Map)['nom_eleve']?.toString() ?? 'Élève',
                          ),
                          subtitle: Text(
                            item['titre_experience']?.toString() ??
                                'Simulation',
                          ),
                          trailing: Text(
                            item['score'] == null
                                ? 'Non disponible'
                                : '${(item['score'] as num).toStringAsFixed(1)}%',
                          ),
                        ),
                    ],
                  ),
          ),
        ]);
      },
    );
  }
}
