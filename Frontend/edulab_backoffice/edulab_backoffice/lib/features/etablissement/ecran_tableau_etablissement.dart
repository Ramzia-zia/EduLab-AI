// Routes : [AJOUT] GET /etablissements/{id} (detail) ; comptes : voir ecran_comptes.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/session.dart';
import '../../core/donnees/depot.dart';
import '../../core/donnees/modeles_provisoires.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/cartes.dart';
import '../../core/widgets/etat.dart';

class EcranTableauEtablissement extends ConsumerWidget {
  const EcranTableauEtablissement({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    return EtatAsync<TableauEtablissement>(
      valeur: ref.watch(tableauEtablissementProvider),
      sur_reessayer: () => ref.invalidate(tableauEtablissementProvider),
      construire: (d) => PageDefilante(enfants: [
        EnTetePage(
          titre: 'Bonjour ${session?.nom ?? ''}',
          avec_salut: true,
          sous_titre: 'Consultez les informations de votre établissement.',
        ),
        Rangee2(
          flex_gauche: 3,
          flex_droite: 2,
          gauche: Panneau(
            enfant: LayoutBuilder(
              builder: (context, contraintes) {
                final information = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d.nom, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: Espace.xs),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: Espace.xs, vertical: 4),
                      decoration: BoxDecoration(
                          color: Couleurs.vertClair,
                          borderRadius: BorderRadius.circular(Espace.s)),
                      child: Text(
                        d.actif
                            ? 'Établissement actif'
                            : 'Établissement inactif',
                        style: const TextStyle(
                            fontSize: Taille.texte,
                            color: Couleurs.vertGraphique,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                    LienAction(
                        libelle: 'Voir les détails',
                        sur_appui: () =>
                            context.go('/etablissement/parametres')),
                  ],
                );
                if (contraintes.maxWidth < Largeur.compact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SvgPicture.asset('assets/images/batiment.svg',
                          width: 96,
                          height: 80,
                          semanticsLabel: 'Illustration d\'un établissement'),
                      const SizedBox(height: Espace.s),
                      information,
                    ],
                  );
                }
                return Row(
                  children: [
                    SvgPicture.asset('assets/images/batiment.svg',
                        width: 96,
                        height: 80,
                        semanticsLabel: 'Illustration d\'un établissement'),
                    const SizedBox(width: Espace.m),
                    Expanded(child: information),
                  ],
                );
              },
            ),
          ),
          droite: GrilleStats(max_colonnes: 2, enfants: [
            TuileStat(
                icone: Icons.groups_outlined,
                libelle: 'Enseignants',
                valeur: d.nb_enseignants?.toString() ?? 'Non disponible'),
            TuileStat(
                icone: Icons.school_outlined,
                libelle: 'Élèves',
                valeur: d.nb_eleves?.toString() ?? 'Non disponible'),
          ]),
        ),
        Rangee2(
          flex_gauche: 3,
          flex_droite: 2,
          gauche: Panneau(
            titre: 'Gestion des comptes',
            enfant: Wrap(
              spacing: Espace.xs,
              runSpacing: Espace.xs,
              children: [
                ElevatedButton.icon(
                  onPressed: () => context.go('/etablissement/enseignants'),
                  icon: const Icon(Icons.person_outline),
                  label: const Text('Gérer les enseignants'),
                ),
                ElevatedButton.icon(
                  onPressed: () => context.go('/etablissement/eleves'),
                  icon: const Icon(Icons.school_outlined),
                  label: const Text('Gérer les élèves'),
                ),
              ],
            ),
          ),
          droite: Panneau(
            titre: 'Activité par classe',
            libelle_lien: 'Voir les élèves',
            sur_lien: () => context.go('/etablissement/eleves'),
            enfant: d.activite_par_classe.isEmpty
                ? const Text('Non disponible')
                : Column(
                    children: [
                      for (final classe in d.activite_par_classe)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(classe.nom),
                          trailing:
                              Text('${classe.nombre_tentatives} tentatives'),
                        ),
                    ],
                  ),
          ),
        ),
      ]),
    );
  }
}
