import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/donnees/depot.dart';
import '../../core/donnees/modeles_provisoires.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/cartes.dart';
import '../../core/widgets/etat.dart';
import '../comptes/telecharger_csv_stub.dart'
    if (dart.library.js_interop) '../comptes/telecharger_csv_web.dart'
    as telechargement_csv;

class EcranRapportsMinistere extends ConsumerWidget {
  const EcranRapportsMinistere({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return EtatAsync<List<StatEtablissement>>(
      valeur: ref.watch(statsEtablissementsProvider),
      sur_reessayer: () => ref.invalidate(statsEtablissementsProvider),
      construire: (stats) {
        final actifs = stats.where((stat) => stat.matiere != null).toList();
        final etablissements = {
          for (final stat in stats)
            if (stat.etablissement_id != null) stat.etablissement_id!,
        };
        final tentatives = actifs.fold<int>(
          0,
          (total, stat) => total + (stat.nombre_tentatives ?? 0),
        );
        return PageDefilante(enfants: [
          EnTetePage(
            titre: 'Rapports & Analyses',
            sous_titre:
                'Indicateurs agrégés par établissement et matière, sans données nominatives.',
            droite: OutlinedButton.icon(
              onPressed: () => _telecharger(stats),
              icon: const Icon(Icons.download_outlined),
              label: const Text('Exporter CSV'),
            ),
          ),
          Wrap(
            spacing: Espace.s,
            runSpacing: Espace.s,
            children: [
              _Indicateur(
                libelle: 'Établissements',
                valeur: '${etablissements.length}',
              ),
              _Indicateur(
                libelle: 'Tentatives enregistrées',
                valeur: '$tentatives',
              ),
              _Indicateur(
                libelle: 'Indicateurs établissement / matière',
                valeur: '${actifs.length}',
              ),
            ],
          ),
          Panneau(
            titre: 'Détail des indicateurs',
            enfant: stats.isEmpty
                ? const Text('Aucun établissement à afficher.')
                : Column(
                    children: [
                      for (var index = 0; index < stats.length; index++) ...[
                        if (index > 0) const Divider(height: 1),
                        _LigneRapport(stat: stats[index]),
                      ],
                    ],
                  ),
          ),
        ]);
      },
    );
  }

  void _telecharger(List<StatEtablissement> stats) {
    String cellule(String valeur) => '"${valeur.replaceAll('"', '""')}"';
    final lignes = [
      'etablissement,commune,matiere,eleves_actifs,tentatives,score_moyen',
      for (final stat in stats)
        [
          cellule(stat.nom),
          cellule(stat.commune),
          cellule(stat.matiere ?? ''),
          cellule(stat.nb_eleves_actifs?.toString() ?? ''),
          cellule(stat.nombre_tentatives?.toString() ?? ''),
          cellule(stat.score_moyen?.toStringAsFixed(2) ?? ''),
        ].join(','),
    ].join('\r\n');
    telechargement_csv.telechargerCsv('\uFEFF$lignes', 'rapports_edulab.csv');
  }
}

class _Indicateur extends StatelessWidget {
  const _Indicateur({required this.libelle, required this.valeur});
  final String libelle;
  final String valeur;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 230,
        child: Panneau(
          enfant: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(libelle,
                  style: const TextStyle(color: Couleurs.texteDiscret)),
              const SizedBox(height: Espace.xs),
              Text(valeur, style: Theme.of(context).textTheme.headlineSmall),
            ],
          ),
        ),
      );
}

class _LigneRapport extends StatelessWidget {
  const _LigneRapport({required this.stat});
  final StatEtablissement stat;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < Largeur.compact;
    final matiere = stat.matiere;
    if (matiere == null) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(stat.nom),
        subtitle: Text(stat.commune.isEmpty
            ? 'Aucune activité enregistrée'
            : stat.commune),
        trailing: const Text('Aucune activité'),
      );
    }

    final informations = [
      '${stat.nb_eleves_actifs ?? 0} élèves actifs',
      '${stat.nombre_tentatives ?? 0} tentatives',
      'score moyen ${stat.score_moyen?.toStringAsFixed(1) ?? '—'}%',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Espace.xs),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(stat.nom,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('$matiere · $informations'),
              ],
            )
          : Row(
              children: [
                Expanded(flex: 2, child: Text(stat.nom)),
                Expanded(child: Text(matiere)),
                Expanded(flex: 3, child: Text(informations)),
              ],
            ),
    );
  }
}
