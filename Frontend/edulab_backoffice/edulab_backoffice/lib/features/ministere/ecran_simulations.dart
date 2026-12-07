import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/donnees/depot.dart';
import '../../core/donnees/modeles_provisoires.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/cartes.dart';
import '../../core/widgets/etat.dart';
import '../enseignant/iframe_demo_laboratoire_stub.dart'
    if (dart.library.js_interop) '../enseignant/iframe_demo_laboratoire.dart';

class EcranSimulationsMinistere extends ConsumerStatefulWidget {
  const EcranSimulationsMinistere({super.key});

  @override
  ConsumerState<EcranSimulationsMinistere> createState() =>
      _EcranSimulationsMinistereState();
}

class _EcranSimulationsMinistereState
    extends ConsumerState<EcranSimulationsMinistere> {
  String? _experienceEnEssai;

  @override
  Widget build(BuildContext context) {
    if (_experienceEnEssai != null) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => setState(() => _experienceEnEssai = null),
            tooltip: 'Retour',
          ),
          title: const Text('Mode essai'),
          backgroundColor: Couleurs.orange,
          foregroundColor: Couleurs.blanc,
        ),
        body: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(Espace.s),
              color: Couleurs.orange.withValues(alpha: 0.1),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, color: Couleurs.orange),
                  const SizedBox(width: Espace.xs),
                  const Expanded(
                    child: Text(
                      'Mode essai : rien n\'est enregistr\u00e9.',
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Couleurs.orange),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => setState(() => _experienceEnEssai = null),
                    icon: const Icon(Icons.close, size: 18),
                    label: const Text('Fermer'),
                    style: TextButton.styleFrom(foregroundColor: Couleurs.orange),
                  ),
                ],
              ),
            ),
            Expanded(
              child: IframeDemoLaboratoire(experienceId: _experienceEnEssai!),
            ),
          ],
        ),
      );
    }

    return EtatAsync<List<ExperienceCatalogue>>(
      valeur: ref.watch(catalogueExperiencesProvider),
      sur_reessayer: () => ref.invalidate(catalogueExperiencesProvider),
      est_vide: (liste) => liste.isEmpty,
      message_vide: 'Aucune simulation disponible.',
      construire: (catalogue) {
        final parMatiere = <String, List<ExperienceCatalogue>>{};
        for (final exp in catalogue) {
          (parMatiere[exp.matiere] ??= []).add(exp);
        }
        return PageDefilante(enfants: [
          const EnTetePage(
            titre: 'Simulations',
            sous_titre:
                'Catalogue national des expériences. Essayez chaque simulation pour voir ce que vous proposez aux établissements.',
          ),
          for (final entry in parMatiere.entries) ...[
            Panneau(
              titre: _nomMatiere(entry.key),
              enfant: Column(
                children: [
                  for (var i = 0; i < entry.value.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(entry.value[i].titre),
                      subtitle: Text(entry.value[i].niveau),
                      trailing: OutlinedButton.icon(
                        onPressed: () => setState(
                            () => _experienceEnEssai = entry.value[i].id),
                        icon: const Icon(Icons.science_outlined, size: 18),
                        label: const Text('Essayer'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ]);
      },
    );
  }

  static String _nomMatiere(String matiere) {
    switch (matiere) {
      case 'physique':
        return 'Physique';
      case 'chimie':
        return 'Chimie';
      case 'svt':
        return 'SVT';
      case 'genie_civil':
        return 'Génie civil';
      default:
        return matiere;
    }
  }
}
