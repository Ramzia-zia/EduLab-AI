import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/donnees/depot.dart';
import '../../core/donnees/modeles_provisoires.dart';
import '../../core/widgets/cartes.dart';
import '../../core/widgets/etat.dart';

class EcranJournalAccesMinistere extends ConsumerWidget {
  const EcranJournalAccesMinistere({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return EtatAsync<List<LigneJournalAcces>>(
      valeur: ref.watch(journalAccesMinistereProvider),
      sur_reessayer: () => ref.invalidate(journalAccesMinistereProvider),
      est_vide: (liste) => liste.isEmpty,
      message_vide: 'Aucune consultation enregistrée.',
      construire: (liste) => PageDefilante(enfants: [
        const EnTetePage(
          titre: 'Journal d’accès',
          sous_titre:
              'Consultations nominatives de fiches élèves enregistrées par le ministère.',
        ),
        Panneau(
          enfant: Column(
            children: [
              for (var i = 0; i < liste.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(liste[i].nomEleve),
                  subtitle: Text('Consulté par ${liste[i].nomMinistere}'),
                  trailing: Text(liste[i].consulteLe),
                ),
              ],
            ],
          ),
        ),
      ]),
    );
  }
}
