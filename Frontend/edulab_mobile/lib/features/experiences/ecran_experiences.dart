// Écran : lib/features/experiences/ecran_experiences.dart
// Routes appelées : GET /experiences/ouvertes, GET /eleve/enseignants et GET /experiences.
// États : chargement (cercle), vide (« Aucune expérience »), erreur (message + réessayer).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_provisoire/modeles.dart';
import '../../core/format.dart';
import '../../core/routes/routes.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/carte.dart';
import '../../core/widgets/vue_async.dart';
import '../connexion/etat_session.dart';
import 'etat_experiences.dart';

class EcranExperiences extends ConsumerStatefulWidget {
  const EcranExperiences({super.key, this.matiereInitiale});

  final String? matiereInitiale;

  @override
  ConsumerState<EcranExperiences> createState() => _EtatEcranExperiences();
}

class _EtatEcranExperiences extends ConsumerState<EcranExperiences> {
  late String? _matiere = widget.matiereInitiale;

  @override
  void didUpdateWidget(covariant EcranExperiences ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.matiereInitiale != widget.matiereInitiale) {
      _matiere = widget.matiereInitiale;
    }
  }

  void _actualiser() {
    ref.invalidate(experiencesOuvertesProvider);
    ref.invalidate(enseignantsEleveProvider);
    ref.invalidate(resumesProvider);
  }

  @override
  Widget build(BuildContext context) {
    final valeur = ref.watch(resumesProvider);
    final ouvertesAsync = ref.watch(experiencesOuvertesProvider);

    return valeur.when(
      loading: () => const EtatChargement(),
      error: (e, _) => EtatErreur(
        message: messageErreur(e),
        onReessayer: _actualiser,
        actionSecondaire: estErreurSessionExpiree(e)
            ? FilledButton(
                onPressed: () =>
                    ref.read(sessionProvider.notifier).deconnecter(),
                child: const Text('Me reconnecter'),
              )
            : null,
      ),
      data: (toutes) {
        if (toutes.isEmpty) {
          return const EtatVide(
            message: 'Aucune expérience disponible pour le moment.',
            icone: Icons.science_outlined,
          );
        }
        final matieres = {for (final e in toutes) e.matiere}.toList()..sort();
        final etatsParId = {for (final e in toutes) e.id: e};
        final visibles = _matiere == null
            ? toutes
            : toutes.where((e) => e.matiere == _matiere).toList();

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Tailles.largeurContenu),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      Espace.x3, Espace.x3, Espace.x3, Espace.x1),
                  child: Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text('Expériences',
                              style:
                                  Theme.of(context).textTheme.headlineMedium),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Actualiser',
                        onPressed: _actualiser,
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: Espace.x8,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                        horizontal: Espace.x3, vertical: Espace.x1),
                    children: [
                      _Filtre(
                        libelle: 'Toutes',
                        choisi: _matiere == null,
                        onTap: () => setState(() => _matiere = null),
                      ),
                      for (final m in matieres)
                        _Filtre(
                          libelle: libelleMatiere(m),
                          choisi: _matiere == m,
                          onTap: () => setState(() => _matiere = m),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(Espace.x3),
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          'Ouvertes par ton enseignant',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      const SizedBox(height: Espace.x1),
                      _SectionOuvertes(
                        valeur: ouvertesAsync,
                        matiere: _matiere,
                        etatsParId: etatsParId,
                        onReessayer: () =>
                            ref.invalidate(experiencesOuvertesProvider),
                        onReconnexion: () =>
                            ref.read(sessionProvider.notifier).deconnecter(),
                      ),
                      const SizedBox(height: Espace.x3),
                      Semantics(
                        header: true,
                        child: Text(
                          'Catalogue complet',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      const SizedBox(height: Espace.x1),
                      if (visibles.isEmpty)
                        const Carte(
                          child: EtatVide(
                            message: 'Aucune expérience dans cette matière.',
                            icone: Icons.science_outlined,
                          ),
                        )
                      else
                        for (final exp in visibles)
                          Padding(
                            padding: const EdgeInsets.only(bottom: Espace.x2),
                            child: _CarteExperience(experience: exp),
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SectionOuvertes extends StatelessWidget {
  const _SectionOuvertes({
    required this.valeur,
    required this.matiere,
    required this.etatsParId,
    required this.onReessayer,
    required this.onReconnexion,
  });

  final AsyncValue<List<ExperienceOuverteDetaillee>> valeur;
  final String? matiere;
  final Map<String, ExperienceResume> etatsParId;
  final VoidCallback onReessayer;
  final VoidCallback onReconnexion;

  @override
  Widget build(BuildContext context) {
    return valeur.when(
      loading: () => const Carte(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: Espace.x2),
          child: EtatChargement(libelle: 'Chargement des expériences ouvertes'),
        ),
      ),
      error: (e, _) => Carte(
        couleur: Couleurs.fondRouge,
        child: EtatErreur(
          message: messageErreur(e),
          onReessayer: onReessayer,
          actionSecondaire: estErreurSessionExpiree(e)
              ? FilledButton(
                  onPressed: onReconnexion,
                  child: const Text('Me reconnecter'),
                )
              : null,
        ),
      ),
      data: (liste) {
        final filtrees = matiere == null
            ? liste
            : liste.where((e) => e.matiere == matiere).toList();
        if (filtrees.isEmpty) {
          return Carte(
            couleur: Couleurs.fondTeal,
            child: EtatVide(
              message: matiere == null
                  ? 'Aucune expérience ouverte pour le moment.'
                  : 'Aucune expérience ouverte dans cette matière.',
              icone: Icons.school_outlined,
            ),
          );
        }
        return Column(
          children: [
            for (final item in filtrees)
              Padding(
                padding: const EdgeInsets.only(bottom: Espace.x2),
                child: _CarteExperienceOuverte(
                  ouverte: item,
                  resume: etatsParId[item.experienceId],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CarteExperienceOuverte extends StatelessWidget {
  const _CarteExperienceOuverte({
    required this.ouverte,
    this.resume,
  });

  final ExperienceOuverteDetaillee ouverte;
  final ExperienceResume? resume;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final matiere = ouverte.matiere ?? resume?.matiere ?? '';
    final couleur = Couleurs.pourMatiere(matiere);
    final titre = ouverte.titre ?? resume?.titre ?? ouverte.experienceId;
    final classe = (ouverte.classeNom != null && ouverte.classeNom!.isNotEmpty)
        ? ouverte.classeNom!
        : 'Non disponible';
    final enseignant =
        (ouverte.enseignantNom != null && ouverte.enseignantNom!.isNotEmpty)
            ? ouverte.enseignantNom!
            : 'Non disponible';

    return Semantics(
      button: true,
      label:
          '$titre, ouverte pour la classe $classe par $enseignant',
      excludeSemantics: true,
      child: Material(
        color: Couleurs.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Tailles.rayon),
          side: const BorderSide(color: Couleurs.teal, width: Tailles.trait),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.go(Routes.laboratoire(ouverte.experienceId)),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: Espace.x1, color: couleur),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(Espace.x2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: Espace.x1,
                          runSpacing: Espace.x1,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: Espace.x1, vertical: 4),
                              decoration: BoxDecoration(
                                color: Couleurs.fondTeal,
                                borderRadius:
                                    BorderRadius.circular(Tailles.rayonPetit),
                              ),
                              child: Text(
                                'Ouverte en classe',
                                style: theme.textTheme.labelMedium
                                    ?.copyWith(color: Couleurs.teal),
                              ),
                            ),
                            if (matiere.isNotEmpty)
                              Text(libelleMatiere(matiere),
                                  style: theme.textTheme.bodySmall),
                          ],
                        ),
                        const SizedBox(height: Espace.x1),
                        Text(titre, style: theme.textTheme.titleMedium),
                        const SizedBox(height: Espace.x1),
                        Text(
                          'Classe : $classe · Enseignant : $enseignant',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: Espace.x1 / 2),
                        Wrap(
                          spacing: Espace.x2,
                          runSpacing: Espace.x1 / 2,
                          children: [
                            Text(
                              'Ouverte le : ${ouverte.ouvertLe != null ? formaterDateJour(ouverte.ouvertLe!) : 'Non disponible'}',
                              style: theme.textTheme.bodySmall,
                            ),
                            if (resume != null)
                              Text(
                                libelleEtat(resume!.etat),
                                style: theme.textTheme.labelMedium
                                    ?.copyWith(color: Couleurs.teal),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.all(Espace.x2),
                  child: Icon(Icons.play_arrow_outlined, color: Couleurs.teal),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Filtre extends StatelessWidget {
  const _Filtre(
      {required this.libelle, required this.choisi, required this.onTap});

  final String libelle;
  final bool choisi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: Espace.x1),
      child: Semantics(
        button: true,
        selected: choisi,
        label: 'Filtrer : $libelle',
        excludeSemantics: true,
        child: Material(
          color: choisi ? Couleurs.teal : Couleurs.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Tailles.rayon),
            side: const BorderSide(color: Couleurs.bordure),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(Tailles.rayon),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                  minHeight: Tailles.zoneTactile,
                  minWidth: Tailles.zoneTactile),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Espace.x2),
                child: Center(
                  child: Text(
                    libelle,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: choisi ? Couleurs.surface : Couleurs.texte),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CarteExperience extends StatelessWidget {
  const _CarteExperience({required this.experience});

  final ExperienceResume experience;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleur = Couleurs.pourMatiere(experience.matiere);
    return Semantics(
      button: true,
      label: [
        experience.titre,
        libelleMatiere(experience.matiere),
        if (experience.dureeMin != null) '${experience.dureeMin} minutes',
        if (experience.difficulte != null)
          'difficulté ${libelleDifficulte(experience.difficulte)}',
        libelleEtat(experience.etat),
      ].join(', '),
      excludeSemantics: true,
      child: Material(
        color: Couleurs.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Tailles.rayon),
          side: const BorderSide(color: Couleurs.bordure),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.go(Routes.laboratoire(experience.id)),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: Espace.x1, color: couleur),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(Espace.x2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(libelleMatiere(experience.matiere),
                            style: theme.textTheme.bodySmall),
                        const SizedBox(height: Espace.x1),
                        Text(experience.titre,
                            style: theme.textTheme.titleMedium),
                        const SizedBox(height: Espace.x1),
                        Wrap(
                          spacing: Espace.x2,
                          runSpacing: Espace.x1,
                          children: [
                            if (experience.dureeMin != null)
                              Text('${experience.dureeMin} min',
                                  style: theme.textTheme.bodySmall),
                            if (experience.difficulte != null)
                              Text(libelleDifficulte(experience.difficulte),
                                  style: theme.textTheme.bodySmall),
                            Text(libelleEtat(experience.etat),
                                style: theme.textTheme.labelMedium
                                    ?.copyWith(color: Couleurs.teal)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.all(Espace.x2),
                  child: Icon(Icons.chevron_right, color: Couleurs.texteDoux),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
