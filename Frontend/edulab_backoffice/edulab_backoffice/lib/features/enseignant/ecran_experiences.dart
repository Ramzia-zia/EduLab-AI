import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/donnees/depot.dart';
import '../../core/donnees/modeles_provisoires.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/cartes.dart';
import '../../core/widgets/etat.dart';
import 'iframe_demo_laboratoire_stub.dart'
    if (dart.library.js_interop) 'iframe_demo_laboratoire.dart';

class EcranExperiencesEnseignant extends ConsumerStatefulWidget {
  const EcranExperiencesEnseignant({super.key});

  @override
  ConsumerState<EcranExperiencesEnseignant> createState() =>
      _EcranExperiencesEnseignantState();
}

class _EcranExperiencesEnseignantState
    extends ConsumerState<EcranExperiencesEnseignant> {
  String _filtreMatiere = 'toutes';
  String _recherche = '';
  bool _actionEnCours = false;
  String? _erreurAction;
  ExperienceCatalogue? _demoActive;

  Future<void> _basculerOuverture(
    ExperienceCatalogue exp,
    ClasseResume classe,
    bool etaitOuverte,
  ) async {
    setState(() {
      _actionEnCours = true;
      _erreurAction = null;
    });
    try {
      final depot = ref.read(depotProvider);
      if (etaitOuverte) {
        await depot.fermerExperience(
          classeId: classe.id,
          experienceId: exp.id,
        );
      } else {
        await depot.ouvrirExperience(
          experienceId: exp.id,
          classeId: classe.id,
        );
      }
      ref.invalidate(experiencesOuvertesProvider);
      ref.invalidate(tableauEnseignantProvider);
    } on Object catch (e) {
      if (mounted) setState(() => _erreurAction = '$e');
    } finally {
      if (mounted) setState(() => _actionEnCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_demoActive != null) {
      final exp = _demoActive!;
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
                horizontal: Espace.s, vertical: Espace.xs),
            decoration: const BoxDecoration(
              color: Couleurs.carte,
              border: Border(bottom: BorderSide(color: Couleurs.bordure)),
            ),
            child: Row(
              children: [
                TextButton.icon(
                  onPressed: () => setState(() => _demoActive = null),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Retour aux expériences'),
                ),
                const SizedBox(width: Espace.s),
                Expanded(
                  child: Text(
                    'Démonstration en classe : ${exp.titre} (aucune tentative élève enregistrée)',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: IframeDemoLaboratoire(experienceId: exp.id),
          ),
        ],
      );
    }

    final catalogueAsync = ref.watch(catalogueExperiencesProvider);
    final ouvertesAsync = ref.watch(experiencesOuvertesProvider);
    final classesAsync = ref.watch(classesProvider);

    final classes = classesAsync.valueOrNull ?? const <ClasseResume>[];
    final ouvertes = ouvertesAsync.valueOrNull ?? const <ExperienceOuverte>[];

    return EtatAsync<List<ExperienceCatalogue>>(
      valeur: catalogueAsync,
      sur_reessayer: () {
        ref.invalidate(catalogueExperiencesProvider);
        ref.invalidate(experiencesOuvertesProvider);
      },
      est_vide: (liste) => liste.isEmpty,
      message_vide: 'Aucune simulation disponible dans le catalogue.',
      construire: (catalogue) {
        final filtrees = [
          for (final exp in catalogue)
            if ((_filtreMatiere == 'toutes' || exp.matiere == _filtreMatiere) &&
                (_recherche.trim().isEmpty ||
                    exp.titre
                        .toLowerCase()
                        .contains(_recherche.trim().toLowerCase())))
              exp,
        ];

        return PageDefilante(enfants: [
          const EnTetePage(
            titre: 'Mes expériences',
            sous_titre:
                'Lancez une simulation en démonstration devant la classe et choisissez celles qui sont ouvertes aux élèves.',
          ),
          if (_actionEnCours) const LinearProgressIndicator(),
          if (_erreurAction != null)
            MessageEtat(
              icone: Icons.error_outline,
              couleur: Couleurs.rouge,
              message: _erreurAction!,
              libelle_action: 'Fermer',
              sur_action: () => setState(() => _erreurAction = null),
            ),
          Panneau(
            enfant: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  decoration: const InputDecoration(
                    labelText: 'Rechercher une simulation',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (v) => setState(() => _recherche = v),
                ),
                const SizedBox(height: Espace.s),
                Wrap(
                  spacing: Espace.xs,
                  runSpacing: Espace.xs,
                  children: [
                    for (final entree in const [
                      ('toutes', 'Toutes'),
                      ('physique', 'Physique'),
                      ('chimie', 'Chimie'),
                      ('svt', 'SVT'),
                      ('genie_civil', 'Génie civil'),
                    ])
                      ChoiceChip(
                        label: Text(entree.$2),
                        selected: _filtreMatiere == entree.$1,
                        onSelected: (_) =>
                            setState(() => _filtreMatiere = entree.$1),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (filtrees.isEmpty)
            const Panneau(
              enfant: MessageEtat(
                icone: Icons.science_outlined,
                message: 'Aucune simulation ne correspond à votre recherche.',
              ),
            )
          else
            for (final exp in filtrees)
              Panneau(
                titre: exp.titre,
                droite: ElevatedButton.icon(
                  onPressed: () => setState(() => _demoActive = exp),
                  icon: const Icon(Icons.play_arrow_outlined),
                  label: const Text('Démonstration en classe'),
                ),
                enfant: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: Espace.xs,
                      children: [
                        Chip(
                          label: Text(_libelleMatiere(exp.matiere)),
                          backgroundColor: Couleurs.matiere(exp.matiere)
                              .withValues(alpha: 0.14),
                        ),
                        if (exp.niveau.isNotEmpty)
                          Chip(label: Text('Niveau ${exp.niveau}')),
                      ],
                    ),
                    const SizedBox(height: Espace.s),
                    const Text('Ouverte pour les classes :',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: Espace.xs),
                    if (classes.isEmpty)
                      const Text(
                        'Aucune classe ne vous est encore rattachée.',
                        style: TextStyle(color: Couleurs.texteDiscret),
                      )
                    else
                      Wrap(
                        spacing: Espace.xs,
                        runSpacing: Espace.xs,
                        children: [
                          for (final c in classes)
                            Builder(builder: (context) {
                              final ouverte = ouvertes.any((o) =>
                                  o.experienceId == exp.id &&
                                  o.classeId == c.id);
                              return FilterChip(
                                label: Text(c.nom),
                                selected: ouverte,
                                onSelected: _actionEnCours
                                    ? null
                                    : (_) =>
                                        _basculerOuverture(exp, c, ouverte),
                              );
                            }),
                        ],
                      ),
                  ],
                ),
              ),
        ]);
      },
    );
  }

  String _libelleMatiere(String matiere) {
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
