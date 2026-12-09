// Route : [AJOUT] GET /ministere/tableau_de_bord (absente du contrat v0.1)
// Indicateurs agreges seulement. Jamais de noms d'eleves.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/donnees/depot.dart';
import '../../core/donnees/modeles_provisoires.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/cartes.dart';
import '../../core/widgets/etat.dart';
import '../../core/widgets/graphiques.dart';

class EcranTableauMinistere extends ConsumerWidget {
  const EcranTableauMinistere({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return EtatAsync<TableauMinistere>(
      valeur: ref.watch(tableauMinistereProvider),
      sur_reessayer: () => ref.invalidate(tableauMinistereProvider),
      construire: (d) => PageDefilante(enfants: [
        const EnTetePage(
          titre: 'Tableau de bord',
          sous_titre: 'Indicateurs nationaux issus des routes du ministère.',
        ),
        GrilleStats(enfants: [
          TuileStat(
              icone: Icons.account_balance_outlined,
              libelle: 'Établissements actifs',
              valeur: d.etablissements_actifs?.toString() ?? 'Non disponible'),
          TuileStat(
              icone: Icons.apartment_outlined,
              libelle: 'Établissements désactivés',
              valeur:
                  d.etablissements_desactives?.toString() ?? 'Non disponible'),
          TuileStat(
              icone: Icons.groups_outlined,
              libelle: 'Enseignants',
              valeur: d.nb_enseignants == null
                  ? 'Non disponible'
                  : _milliers(d.nb_enseignants!)),
          TuileStat(
              icone: Icons.school_outlined,
              libelle: 'Élèves',
              valeur: d.nb_eleves == null
                  ? 'Non disponible'
                  : _milliers(d.nb_eleves!)),
          TuileStat(
              icone: Icons.bar_chart_outlined,
              libelle: 'Simulations terminées',
              valeur: d.simulations_realisees?.toString() ?? 'Non disponible'),
          TuileStat(
              icone: Icons.percent_outlined,
              libelle: 'Score moyen national',
              sous_libelle: 'Moyenne des scores de toutes les expériences terminées',
              valeur: d.score_moyen_national == null
                  ? 'Non disponible'
                  : '${d.score_moyen_national!.toStringAsFixed(1)} %'),
        ]),
        Rangee2(
          gauche: Panneau(
            titre: 'Score moyen par matière',
            enfant: () {
              // Filtrer les matières avec un score disponible
              final matieresAvecScore = d.par_matiere
                  .where((item) => item.score_moyen != null)
                  .toList();
              
              if (matieresAvecScore.isEmpty) {
                return const Text(
                  'Pas encore de données. Les graphiques apparaîtront quand des élèves auront terminé des expériences.',
                  style: TextStyle(color: Couleurs.texteDiscret),
                );
              }
              
              return GraphiqueBarres(
                parts: [
                  for (final item in matieresAvecScore)
                    PartRegion(
                      nom: item.matiere,
                      pourcentage: item.score_moyen!,
                    ),
                ],
              );
            }(),
          ),
          droite: Panneau(
            titre: 'Par matière',
            enfant: Column(
              children: [
                _CartePerformance(regions: d.par_matiere),
                const SizedBox(height: Espace.s),
              ],
            ),
          ),
        ),
        Rangee2(
          gauche: Panneau(
            titre: 'Classement des établissements',
            enfant: d.classement_etablissements.isEmpty
                ? const Text('Non disponible')
                : Column(
                    children: [
                      for (final item in d.classement_etablissements)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(item.nom),
                          trailing:
                              Text('${item.nombre_tentatives} tentatives'),
                        ),
                    ],
                  ),
          ),
          droite: Panneau(
            titre: 'Établissements sans activité',
            enfant: d.etablissements_sans_activite.isEmpty
                ? const Text('Aucun établissement sans activité.')
                : Column(
                    children: [
                      for (final item in d.etablissements_sans_activite)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(item.nom),
                        ),
                    ],
                  ),
          ),
        ),
        Panneau(
          titre: 'Simulations populaires',
          enfant: d.simulations_populaires.isEmpty
              ? const Text('Non disponible')
              : Column(
                  children: [
                    for (final item in d.simulations_populaires)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(item.titre),
                        subtitle: Text('${item.nombre_tentatives} tentatives'),
                        trailing: Text(item.score_moyen == null
                            ? 'Non disponible'
                            : '${item.score_moyen!.toStringAsFixed(1)}%'),
                      ),
                  ],
                ),
        ),
      ]),
    );
  }

  static String _milliers(int n) {
    final s = n.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(' ');
      b.write(s[i]);
    }
    return b.toString();
  }
}

class _CartePerformance extends StatelessWidget {
  const _CartePerformance({required this.regions});
  final List<StatMatiere> regions;

  @override
  Widget build(BuildContext context) {
    if (regions.isEmpty) return const Text('Aucun score enregistré.');
    return Column(
      children: [
        for (final region in regions)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(region.matiere),
            trailing: Text(region.score_moyen == null
                ? 'Non disponible'
                : '${region.score_moyen!.toStringAsFixed(1)}%'),
          ),
      ],
    );
  }
}
