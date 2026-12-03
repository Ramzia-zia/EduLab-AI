import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/donnees/depot.dart';
import '../../core/donnees/modeles_provisoires.dart';
import '../../core/widgets/cartes.dart';
import '../../core/widgets/etat.dart';

class EcranSimulationsMinistere extends ConsumerWidget {
  const EcranSimulationsMinistere({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return EtatAsync<List<SimulationPopulaire>>(
      valeur: ref.watch(simulationsMinistereProvider),
      sur_reessayer: () => ref.invalidate(simulationsMinistereProvider),
      est_vide: (liste) => liste.isEmpty,
      message_vide: 'Aucune simulation disponible.',
      construire: (liste) => PageDefilante(enfants: [
        const EnTetePage(
          titre: 'Simulations',
          sous_titre:
              'Catalogue national et statistiques issues des tentatives.',
        ),
        Panneau(
          enfant: Column(
            children: [
              for (var i = 0; i < liste.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(liste[i].titre),
                  subtitle: Text('${liste[i].nombre_tentatives} tentatives'),
                  trailing: Text(liste[i].score_moyen == null
                      ? 'Non disponible'
                      : '${liste[i].score_moyen!.toStringAsFixed(1)}%'),
                ),
              ],
            ],
          ),
        ),
      ]),
    );
  }
}
