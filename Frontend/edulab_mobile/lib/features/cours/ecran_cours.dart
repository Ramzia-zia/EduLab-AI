// Écran : lib/features/cours/ecran_cours.dart
// Routes appelées : GET /eleve/ressources, GET /ressources/fichiers/{fichier_id}/url.
// Aucun téléchargement automatique et aucune mise en cache durable des cours ou fichiers.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_provisoire/modeles.dart';
import '../../core/donnees/ouvrir_url.dart';
import '../../core/donnees/pdf_apercu.dart';
import '../../core/format.dart';
import '../../core/fournisseurs.dart';
import '../../core/routes/routes.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/carte.dart';
import '../../core/widgets/vue_async.dart';
import '../connexion/etat_session.dart';
import 'etat_cours.dart';

class EcranCours extends ConsumerStatefulWidget {
  const EcranCours({super.key});

  @override
  ConsumerState<EcranCours> createState() => _EtatEcranCours();
}

class _EtatEcranCours extends ConsumerState<EcranCours> {
  static const _taillePage = 20;

  String _filtre = 'tout'; // tout | cours | exercice
  bool _chargement = true;
  bool _chargementSuite = false;
  Object? _erreur;
  Object? _erreurSuite;
  int _page = 1;
  int _total = 0;
  List<RessourceEleve> _ressources = const [];
  String? _fichierEnCoursId;

  @override
  void initState() {
    super.initState();
    _charger(reinitialiser: true);
  }

  Future<void> _charger({required bool reinitialiser}) async {
    final pageCible = reinitialiser ? 1 : _page + 1;
    setState(() {
      if (reinitialiser) {
        _chargement = true;
        _erreur = null;
        _erreurSuite = null;
      } else {
        _chargementSuite = true;
        _erreurSuite = null;
      }
    });

    try {
      final page = await ref.read(apiProvider).ressourcesEleve(
            type: _filtre == 'tout' ? null : _filtre,
            page: pageCible,
            taille: _taillePage,
          );
      if (!mounted) return;
      setState(() {
        _page = page.page;
        _total = page.total;
        _ressources = reinitialiser
            ? page.elements
            : [..._ressources, ...page.elements];
        _chargement = false;
        _chargementSuite = false;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        if (reinitialiser) {
          _erreur = e;
          _chargement = false;
        } else {
          _erreurSuite = e;
          _chargementSuite = false;
        }
      });
    }
  }

  void _changerFiltre(String nouveau) {
    if (_filtre == nouveau) return;
    setState(() => _filtre = nouveau);
    _charger(reinitialiser: true);
  }

  Future<void> _ouvrirFichier(
    FichierRessourceEleve fichier, {
    required bool apercu,
  }) async {
    if (_fichierEnCoursId != null) return;
    setState(() => _fichierEnCoursId = fichier.id);
    try {
      final signee = await ref.read(apiProvider).urlSigneeFichier(fichier.id);
      if (!mounted) return;

      if (apercu && estFichierImage(fichier)) {
        await _afficherApercuImage(signee, fichier);
      } else if (apercu && estFichierPdf(fichier) && estApercuPdfSupporte) {
        await _afficherApercuPdf(signee, fichier);
      } else {
        await _telechargerOuProposerLien(signee, fichier);
      }
    } on Object catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(messageErreur(e))),
      );
    } finally {
      if (mounted) setState(() => _fichierEnCoursId = null);
    }
  }

  Future<void> _telechargerOuProposerLien(
    UrlSigneeEleve signee,
    FichierRessourceEleve fichier,
  ) async {
    final ouvert = await ouvrirUrlExterne(signee.url);
    if (!mounted) return;
    if (ouvert) return;

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(signee.nomOriginal),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Taille : ${formaterTailleFichier(fichier.tailleOctets)}',
            ),
            const SizedBox(height: Espace.x1),
            Text(
              'Sur cet appareil, copie le lien temporaire (valable ${signee.expireDansS ~/ 60} min) pour ouvrir ou télécharger le fichier dans ton navigateur.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Fermer'),
          ),
          FilledButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: signee.url));
              if (!ctx.mounted) return;
              Navigator.of(ctx).pop();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Lien temporaire copié.'),
                ),
              );
            },
            child: const Text('Copier le lien'),
          ),
        ],
      ),
    );
  }

  Future<void> _afficherApercuImage(
    UrlSigneeEleve signee,
    FichierRessourceEleve fichier,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(Espace.x2),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820, maxHeight: 680),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    Espace.x2, Espace.x1, Espace.x1, Espace.x1),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            signee.nomOriginal,
                            style: Theme.of(ctx).textTheme.titleMedium,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${formaterTailleFichier(fichier.tailleOctets)} · Lien temporaire',
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Ouvrir ou télécharger',
                      onPressed: () =>
                          _telechargerOuProposerLien(signee, fichier),
                      icon: const Icon(Icons.download_outlined),
                    ),
                    IconButton(
                      tooltip: 'Fermer',
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 4,
                  child: Center(
                    child: Image.network(
                      signee.url,
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;
                        return const EtatChargement(
                          libelle: 'Chargement de l\'image',
                        );
                      },
                      errorBuilder: (_, __, ___) => Padding(
                        padding: const EdgeInsets.all(Espace.x3),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Impossible d\'afficher l\'aperçu de cette image.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: Espace.x2),
                            OutlinedButton(
                              onPressed: () =>
                                  _telechargerOuProposerLien(signee, fichier),
                              child: const Text('Télécharger'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _afficherApercuPdf(
    UrlSigneeEleve signee,
    FichierRessourceEleve fichier,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(Espace.x2),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920, maxHeight: 720),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    Espace.x2, Espace.x1, Espace.x1, Espace.x1),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            signee.nomOriginal,
                            style: Theme.of(ctx).textTheme.titleMedium,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${formaterTailleFichier(fichier.tailleOctets)} · PDF',
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () =>
                          _telechargerOuProposerLien(signee, fichier),
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Télécharger'),
                    ),
                    IconButton(
                      tooltip: 'Fermer',
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: construireApercuPdf(signee.url, signee.nomOriginal),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String get _messageVide => switch (_filtre) {
        'exercice' => 'Ton enseignant n\'a pas encore publié d\'exercice.',
        _ => 'Ton enseignant n\'a pas encore publié de cours.',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dossiers = grouperRessourcesParDossier(_ressources);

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
                      child: Text('Mes cours',
                          style: theme.textTheme.headlineMedium),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Actualiser',
                    onPressed:
                        _chargement ? null : () => _charger(reinitialiser: true),
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Espace.x3),
              child: Wrap(
                spacing: Espace.x1,
                runSpacing: Espace.x1,
                children: [
                  for (final entree in const [
                    ('tout', 'Tout'),
                    ('cours', 'Cours'),
                    ('exercice', 'Exercices'),
                  ])
                    ChoiceChip(
                      label: Text(entree.$2),
                      selected: _filtre == entree.$1,
                      onSelected: (_) => _changerFiltre(entree.$1),
                    ),
                ],
              ),
            ),
            const SizedBox(height: Espace.x1),
            Expanded(
              child: _construireContenu(dossiers),
            ),
          ],
        ),
      ),
    );
  }

  Widget _construireContenu(List<DossierCours> dossiers) {
    if (_chargement) {
      return const EtatChargement(libelle: 'Chargement des cours');
    }
    if (_erreur != null) {
      return EtatErreur(
        message: messageErreur(_erreur!),
        onReessayer: () => _charger(reinitialiser: true),
        actionSecondaire: estErreurSessionExpiree(_erreur!)
            ? FilledButton(
                onPressed: () =>
                    ref.read(sessionProvider.notifier).deconnecter(),
                child: const Text('Me reconnecter'),
              )
            : null,
      );
    }
    if (_ressources.isEmpty) {
      return EtatVide(
        message: _messageVide,
        icone: Icons.folder_outlined,
      );
    }

    return ListView(
      padding: const EdgeInsets.all(Espace.x3),
      children: [
        for (final dossier in dossiers)
          Padding(
            padding: const EdgeInsets.only(bottom: Espace.x2),
            child: _SectionDossier(
              dossier: dossier,
              fichierEnCoursId: _fichierEnCoursId,
              onOuvrirFichier: _ouvrirFichier,
            ),
          ),
        if (_ressources.length < _total) ...[
          if (_erreurSuite != null) ...[
            Carte(
              couleur: Couleurs.fondRouge,
              child: Text(
                messageErreur(_erreurSuite!),
                style: const TextStyle(color: Couleurs.rouge),
              ),
            ),
            const SizedBox(height: Espace.x1),
          ],
          Center(
            child: OutlinedButton(
              onPressed: _chargementSuite
                  ? null
                  : () => _charger(reinitialiser: false),
              child: _chargementSuite
                  ? const SizedBox(
                      width: Tailles.icone,
                      height: Tailles.icone,
                      child: CircularProgressIndicator(
                          strokeWidth: Tailles.trait),
                    )
                  : Text(
                      'Charger plus (${_ressources.length} / $_total)',
                    ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SectionDossier extends StatelessWidget {
  const _SectionDossier({
    required this.dossier,
    required this.fichierEnCoursId,
    required this.onOuvrirFichier,
  });

  final DossierCours dossier;
  final String? fichierEnCoursId;
  final Future<void> Function(FichierRessourceEleve, {required bool apercu})
      onOuvrirFichier;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Couleurs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Tailles.rayon),
        side: const BorderSide(color: Couleurs.bordure),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: true,
          tilePadding: const EdgeInsets.symmetric(
              horizontal: Espace.x2, vertical: Espace.x1 / 2),
          childrenPadding: const EdgeInsets.fromLTRB(
              Espace.x2, 0, Espace.x2, Espace.x2),
          leading: Icon(
            dossier.estSansDossier
                ? Icons.description_outlined
                : Icons.folder_outlined,
            color: Couleurs.teal,
          ),
          title: Text(dossier.nom, style: theme.textTheme.titleMedium),
          subtitle: Text(
            '${dossier.ressources.length} élément${dossier.ressources.length > 1 ? 's' : ''}',
            style: theme.textTheme.bodySmall,
          ),
          children: [
            for (var i = 0; i < dossier.ressources.length; i++) ...[
              if (i > 0) const SizedBox(height: Espace.x2),
              _CarteRessource(
                ressource: dossier.ressources[i],
                fichierEnCoursId: fichierEnCoursId,
                onOuvrirFichier: onOuvrirFichier,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CarteRessource extends StatelessWidget {
  const _CarteRessource({
    required this.ressource,
    required this.fichierEnCoursId,
    required this.onOuvrirFichier,
  });

  final RessourceEleve ressource;
  final String? fichierEnCoursId;
  final Future<void> Function(FichierRessourceEleve, {required bool apercu})
      onOuvrirFichier;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final estExercice = ressource.type == 'exercice';
    final consigne = ressource.consigne?.trim();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Espace.x2),
      decoration: BoxDecoration(
        color: Couleurs.fond,
        borderRadius: BorderRadius.circular(Tailles.rayonPetit),
        border: Border.all(color: Couleurs.bordure),
      ),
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
                  color: estExercice
                      ? Couleurs.orange.withValues(alpha: 0.16)
                      : Couleurs.fondTeal,
                  borderRadius: BorderRadius.circular(Tailles.rayonPetit),
                ),
                child: Text(
                  estExercice ? 'Exercice' : 'Cours',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: estExercice ? Couleurs.texte : Couleurs.teal,
                  ),
                ),
              ),
              for (final classe in ressource.classes)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: Espace.x1, vertical: 4),
                  decoration: BoxDecoration(
                    color: Couleurs.surface,
                    borderRadius: BorderRadius.circular(Tailles.rayonPetit),
                    border: Border.all(color: Couleurs.bordure),
                  ),
                  child: Text(classe.nom, style: theme.textTheme.labelSmall),
                ),
            ],
          ),
          const SizedBox(height: Espace.x1),
          Text(ressource.titre, style: theme.textTheme.titleMedium),
          const SizedBox(height: Espace.x1),
          Wrap(
            spacing: Espace.x2,
            runSpacing: Espace.x1 / 2,
            children: [
              Text(
                'Enseignant : ${ressource.enseignantNom ?? 'Non disponible'}',
                style: theme.textTheme.bodySmall,
              ),
              Text(
                'Publié le : ${ressource.creeLe != null ? formaterDate(ressource.creeLe!) : 'Non disponible'}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          if (estExercice) ...[
            const SizedBox(height: Espace.x1 / 2),
            Text(
              'Date limite : ${ressource.dateLimite != null ? formaterDate(ressource.dateLimite!) : 'Non disponible'}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: ressource.dateLimite != null
                    ? Couleurs.orange
                    : Couleurs.texteDoux,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: Espace.x1),
          Text(
            'Consigne : ${consigne != null && consigne.isNotEmpty ? consigne : 'Non disponible'}',
            style: theme.textTheme.bodyMedium,
          ),
          if (ressource.experienceId != null) ...[
            const SizedBox(height: Espace.x2),
            OutlinedButton.icon(
              onPressed: () =>
                  context.go(Routes.laboratoire(ressource.experienceId!)),
              icon: const Icon(Icons.science_outlined),
              label: const Text('Ouvrir l\'expérience'),
            ),
          ],
          const SizedBox(height: Espace.x2),
          Text('Fichiers', style: theme.textTheme.labelMedium),
          const SizedBox(height: Espace.x1),
          if (ressource.fichiers.isEmpty)
            Text('Aucun fichier joint.', style: theme.textTheme.bodySmall)
          else
            for (final fichier in ressource.fichiers)
              Padding(
                padding: const EdgeInsets.only(bottom: Espace.x1),
                child: _LigneFichier(
                  fichier: fichier,
                  enCours: fichierEnCoursId == fichier.id,
                  desactive: fichierEnCoursId != null,
                  onOuvrir: onOuvrirFichier,
                ),
              ),
        ],
      ),
    );
  }
}

class _LigneFichier extends StatelessWidget {
  const _LigneFichier({
    required this.fichier,
    required this.enCours,
    required this.desactive,
    required this.onOuvrir,
  });

  final FichierRessourceEleve fichier;
  final bool enCours;
  final bool desactive;
  final Future<void> Function(FichierRessourceEleve, {required bool apercu})
      onOuvrir;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final peutApercu = estFichierImage(fichier) ||
        (estFichierPdf(fichier) && estApercuPdfSupporte);

    return Container(
      padding: const EdgeInsets.all(Espace.x1),
      decoration: BoxDecoration(
        color: Couleurs.surface,
        borderRadius: BorderRadius.circular(Tailles.rayonPetit),
        border: Border.all(color: Couleurs.bordure),
      ),
      child: LayoutBuilder(
        builder: (context, contraintes) {
          final etroit = contraintes.maxWidth < 420;
          final infos = Row(
            children: [
              Icon(
                estFichierImage(fichier)
                    ? Icons.image_outlined
                    : estFichierPdf(fichier)
                        ? Icons.picture_as_pdf_outlined
                        : Icons.insert_drive_file_outlined,
                color: Couleurs.teal,
              ),
              const SizedBox(width: Espace.x1),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fichier.nomOriginal,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${libelleTypeFichier(fichier.typeMime)} · ${formaterTailleFichier(fichier.tailleOctets)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          );

          final actions = Wrap(
            spacing: Espace.x1,
            runSpacing: Espace.x1,
            children: [
              if (peutApercu)
                OutlinedButton(
                  onPressed:
                      desactive ? null : () => onOuvrir(fichier, apercu: true),
                  child: enCours
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: Tailles.trait),
                        )
                      : const Text('Aperçu'),
                ),
              TextButton.icon(
                onPressed:
                    desactive ? null : () => onOuvrir(fichier, apercu: false),
                icon: const Icon(Icons.download_outlined, size: 18),
                label: const Text('Télécharger'),
              ),
            ],
          );

          if (etroit) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                infos,
                const SizedBox(height: Espace.x1),
                actions,
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: infos),
              const SizedBox(width: Espace.x1),
              actions,
            ],
          );
        },
      ),
    );
  }
}
