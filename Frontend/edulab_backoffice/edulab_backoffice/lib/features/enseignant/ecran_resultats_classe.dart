import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/donnees/depot.dart';
import '../../core/donnees/modeles_provisoires.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/cartes.dart';
import '../../core/widgets/etat.dart';

/// Libellés lisibles pour les codes d'erreur du bilan (CONTRAT.md chapitre 5).
const libelles_erreurs = {
  'depassement_equivalence': 'Équivalence dépassée',
  'erreur_volume_acide': 'Volume d\'acide incorrect',
  'lecture_burette': 'Lecture de la burette',
  'debit_trop_rapide': 'Débit trop rapide',
  'angle_trop_grand': 'Angle trop grand',
  'pince_non_serree': 'Pince non serrée',
  'gants_oublies': 'Gants oubliés',
  'lunettes_oubliees': 'Lunettes oubliées',
};

class EcranResultatsClasse extends ConsumerWidget {
  const EcranResultatsClasse({super.key, required this.classe_id});
  final String classe_id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fournisseur = resultatsClasseProvider(classe_id);
    return EtatAsync<ResultatsClasse>(
      valeur: ref.watch(fournisseur),
      sur_reessayer: () => ref.invalidate(fournisseur),
      est_vide: (r) => r.eleves.isEmpty,
      message_vide:
          'Cette classe n\'a pas encore d\'élèves. Allez dans « Classes » pour ajouter des élèves.',
      construire: (r) => PageDefilante(enfants: [
        EnTetePage(
          titre: r.classe_nom,
          sous_titre: 'Résultats des élèves de la classe.',
          droite: TextButton.icon(
            onPressed: () => context.go('/enseignant/classes'),
            icon: const Icon(Icons.arrow_back, size: 16),
            label: const Text('Retour aux classes'),
          ),
        ),
        if (r.synthese)
          Panneau(
            titre: 'Synthèse de la classe',
            enfant: Wrap(
              spacing: Espace.m,
              runSpacing: Espace.s,
              children: [
                _Indicateur(label: 'Élèves inscrits', value: '${r.nb_eleves}'),
                _Indicateur(label: 'Tentatives', value: '${r.nb_tentatives}'),
                _Indicateur(
                    label: 'Terminées', value: '${r.nb_tentatives_terminees}'),
                _Indicateur(
                  label: 'Score moyen',
                  value: r.score_moyen == null
                      ? 'Non disponible'
                      : '${r.score_moyen!.toStringAsFixed(1)}%',
                ),
              ],
            ),
          ),
        Panneau(
          titre: 'Élèves de la classe',
          enfant: r.eleves.isEmpty
              ? const Text('Aucun élève inscrit dans cette classe.')
              : LayoutBuilder(builder: (context, contraintes) {
                  final compact = contraintes.maxWidth < Largeur.compact;
                  return Column(
                    children: [
                      if (!compact)
                        const Padding(
                          padding: EdgeInsets.only(bottom: Espace.xs),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Text('Élève',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: Couleurs.texteDiscret)),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text('Expériences terminées',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: Couleurs.texteDiscret)),
                              ),
                              Expanded(
                                flex: 1,
                                child: Text('Score moyen',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: Couleurs.texteDiscret)),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text('Dernière activité',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: Couleurs.texteDiscret)),
                              ),
                            ],
                          ),
                        ),
                      for (var i = 0; i < r.eleves.length; i++) ...[
                        if (i > 0 || !compact) const Divider(height: 1),
                        _LigneEleve(eleve: r.eleves[i], compact: compact),
                      ],
                    ],
                  );
                }),
        ),
        Panneau(
          titre: 'Résultats par expérience',
          enfant: r.par_experience.isEmpty
              ? const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Aucune tentative enregistrée pour le moment.',
                      style: TextStyle(color: Couleurs.texteDiscret),
                    ),
                    SizedBox(height: Espace.xs),
                    Text(
                      'Les élèves n\'ont pas encore commencé d\'expérience. Envoyez-leur un message avec une simulation depuis « Messages ».',
                      style: TextStyle(color: Couleurs.texteDiscret),
                    ),
                  ],
                )
                : Column(
                    children: [
                      for (final bilan in r.par_experience)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(bilan.titre ?? bilan.experience_id),
                          subtitle: Text([
                            if (bilan.matiere != null) bilan.matiere!,
                            '${bilan.nombre_tentatives} tentatives',
                          ].join(' · ')),
                          trailing: Text(
                            bilan.score_moyen == null
                                ? 'Non disponible'
                                : '${bilan.score_moyen!.toStringAsFixed(1)}%',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                    ],
                  ),
          ),
        Panneau(
          titre: 'Erreurs fréquentes',
          enfant: r.erreurs_frequentes.isEmpty
              ? const Text('Aucune erreur enregistrée pour cette classe.')
              : Column(
                  children: [
                    for (final e in r.erreurs_frequentes)
                      ListTile(
                        minTileHeight: Taille.zoneTactile,
                        contentPadding: EdgeInsets.zero,
                        title: Text(libelles_erreurs[e.code] ?? e.code),
                        trailing: Text('${e.nb}',
                            style:
                                const TextStyle(fontWeight: FontWeight.w800)),
                      ),
                  ],
                ),
        ),
      ]),
    );
  }
}

class _Indicateur extends StatelessWidget {
  const _Indicateur({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 180,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: Couleurs.texteDiscret)),
            Text(value, style: Theme.of(context).textTheme.titleLarge),
          ],
        ),
      );
}

class _LigneEleve extends StatelessWidget {
  const _LigneEleve({required this.eleve, required this.compact});
  final ResultatEleve eleve;
  final bool compact;

  String _dateTexte(DateTime? d) {
    if (d == null) return 'Aucune activité';
    final local = d.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final score = eleve.score_moyen == null
        ? 'Non disponible'
        : '${eleve.score_moyen!.toStringAsFixed(1)}%';
    final date = _dateTexte(eleve.derniere_activite);
    if (compact) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: Espace.xs),
        child: Container(
          padding: const EdgeInsets.all(Espace.s),
          decoration: BoxDecoration(
            color: Couleurs.carte,
            borderRadius: BorderRadius.circular(Rayon.carte),
            border: Border.all(color: Couleurs.bordure),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(eleve.nom,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: Espace.xs / 2),
              Text('${eleve.experiences_faites} expériences terminées'),
              Text('Score moyen : $score'),
              Text('Dernière activité : $date',
                  style: const TextStyle(color: Couleurs.texteDiscret)),
            ],
          ),
        ),
      );
    }
    return ConstrainedBox(
      constraints:
          const BoxConstraints(minHeight: Taille.zoneTactile + Espace.xs),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(eleve.nom,
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          Expanded(flex: 2, child: Text('${eleve.experiences_faites}')),
          Expanded(flex: 1, child: Text(score)),
          Expanded(flex: 2, child: Text(date)),
        ],
      ),
    );
  }
}
