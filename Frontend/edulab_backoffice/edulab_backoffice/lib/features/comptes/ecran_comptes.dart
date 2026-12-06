import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'telecharger_csv_stub.dart'
    if (dart.library.js_interop) 'telecharger_csv_web.dart'
    as telechargement_csv;

import '../../core/donnees/depot.dart';
import '../../core/donnees/modeles_provisoires.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/cartes.dart';
import '../../core/widgets/etat.dart';
import '../gestion/widgets/dialogue_identifiants_crees.dart';
import 'dialogue_compte.dart';
import 'dialogue_identifiants.dart';
import 'dialogue_import_csv.dart';
import 'table_comptes.dart';

class EcranComptes extends ConsumerStatefulWidget {
  const EcranComptes({
    super.key,
    required this.role_compte,
    required this.peut_creer,
    required this.titre,
  });
  final String role_compte; // 'enseignant' ou 'eleve'
  final bool peut_creer;
  final String titre;

  @override
  ConsumerState<EcranComptes> createState() => _EtatEcranComptes();
}

class _EtatEcranComptes extends ConsumerState<EcranComptes> {
  String _recherche = '';
  bool _enCours = false;
  String? _erreurAction;

  Future<void> _creer() async {
    final compte =
        await afficherDialogueCompte(context, role_initial: widget.role_compte);
    if (compte == null || !mounted) return;
    await _executer(() async {
      final resultat = await ref.read(comptesProvider.notifier).creer(compte);
      ref.invalidate(comptesProvider);
      if (mounted) {
        afficherIdentifiantsCrees(
          context,
          nomComplet: resultat.identifiants.nom,
          identifiant: resultat.identifiants.identifiant,
          motDePasse: resultat.identifiants.mot_de_passe_provisoire,
          urlConnexion: null,
        );
      }
    });
  }

  Future<void> _reinitialiser(Compte compte) async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Réinitialiser le mot de passe ?'),
        content: Text(
            'Un nouveau mot de passe provisoire sera généré pour ${compte.nom}.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Annuler')),
          ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Réinitialiser')),
        ],
      ),
    );
    if (confirme != true || !mounted) return;
    await _executer(() async {
      final identifiants = await ref
          .read(comptesProvider.notifier)
          .reinitialiserMotDePasse(compte.id);
      if (mounted) {
        afficherIdentifiantsCrees(
          context,
          nomComplet: identifiants.nom,
          identifiant: identifiants.identifiant,
          motDePasse: identifiants.mot_de_passe_provisoire,
          urlConnexion: null,
        );
      }
    });
  }

  Future<void> _changerEtat(Compte compte, bool actif) async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
            actif ? 'Réactiver ${compte.nom} ?' : 'Désactiver ${compte.nom} ?'),
        content: Text(actif
            ? 'Ce compte retrouvera son accès.'
            : 'Ce compte ne pourra plus se connecter. Son historique sera conservé.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(actif ? 'Réactiver' : 'Désactiver'),
          ),
        ],
      ),
    );
    if (confirme != true || !mounted) return;
    await _executer(() async {
      await ref.read(comptesProvider.notifier).changerEtat(compte.id, actif);
      ref.invalidate(comptesProvider);
    });
  }

  Future<void> _supprimer(Compte compte) async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Supprimer ${compte.nom} ?'),
        content: const Text(
          'La suppression est refusée si le compte possède un historique ou des classes associées. Il sera alors recommandé de désactiver le compte.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirme != true || !mounted) return;
    await _executer(() async {
      try {
        await ref.read(comptesProvider.notifier).supprimer(compte.id);
        ref.invalidate(comptesProvider);
      } on Object catch (erreur) {
        if (!mounted) rethrow;
        final proposition = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Suppression impossible'),
            content: Text(
              '$erreur\nLe compte possède peut-être un historique ou des classes associées.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Annuler'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Désactiver à la place'),
              ),
            ],
          ),
        );
        if (proposition == true) {
          await ref
              .read(comptesProvider.notifier)
              .changerEtat(compte.id, false);
          ref.invalidate(comptesProvider);
        }
      }
    });
  }

  Future<void> _importer() async {
    final comptes = await afficherImportCsv(
      context,
      role_compte: widget.role_compte,
    );
    if (comptes == null || !mounted) return;
    await _executer(() async {
      final resultats = <IdentifiantsCompte>[];
      final echecs = <String>[];
      for (var index = 0; index < comptes.length; index++) {
        try {
          final resultat =
              await ref.read(comptesProvider.notifier).creer(comptes[index]);
          resultats.add(resultat.identifiants);
        } on Object catch (erreur) {
          echecs.add('Ligne ${index + 2} : $erreur');
        }
      }
      if (resultats.isNotEmpty) ref.invalidate(comptesProvider);
      if (mounted) {
        await afficherIdentifiants(context, resultats, echecs: echecs);
      }
    });
  }

  Future<void> _executer(Future<void> Function() action) async {
    setState(() {
      _enCours = true;
      _erreurAction = null;
    });
    try {
      await action();
    } on Object catch (erreur) {
      if (mounted) setState(() => _erreurAction = '$erreur');
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  void _telecharger(List<Compte> comptes) {
    String cellule(String valeur) => '"${valeur.replaceAll('"', '""')}"';
    final enseignants = widget.role_compte == 'enseignant';
    final lignes = [
      enseignants
          ? 'nom_complet,identifiant,email,telephone,role'
          : 'nom_complet,identifiant,email,role',
      for (final compte in comptes)
        (enseignants
                ? [
                    cellule(compte.nom),
                    cellule(compte.identifiant),
                    cellule(compte.email),
                    cellule(compte.telephone ?? ''),
                    cellule(compte.role),
                  ]
                : [
                    cellule(compte.nom),
                    cellule(compte.identifiant),
                    cellule(compte.email),
                    cellule(compte.role),
                  ])
            .join(','),
    ].join('\r\n');
    telechargement_csv.telechargerCsv(
      '\uFEFF$lignes',
      'comptes_edulab.csv',
    );
  }

  @override
  Widget build(BuildContext context) {
    final etat = ref.watch(comptesProvider);
    final enseignants = widget.role_compte == 'enseignant';
    return EtatAsync<List<Compte>>(
      valeur: etat,
      sur_reessayer: () => ref.invalidate(comptesProvider),
      construire: (tous) {
        final filtres = tous
            .where((c) => c.role == widget.role_compte)
            .where((c) =>
                _recherche.isEmpty ||
                c.nom.toLowerCase().contains(_recherche) ||
                c.email.toLowerCase().contains(_recherche) ||
                c.identifiant.toLowerCase().contains(_recherche) ||
                (c.telephone?.contains(_recherche) ?? false))
            .toList();
        return PageDefilante(enfants: [
          EnTetePage(
            titre: widget.titre,
            sous_titre: widget.peut_creer
                ? 'Créez et gérez les comptes ${enseignants ? 'des enseignants' : 'des élèves'} de votre établissement.'
                : 'Consultez les comptes ${enseignants ? 'des enseignants' : 'des élèves'}. Seul l\'établissement crée les comptes.',
          ),
          Panneau(
            titre:
                '${filtres.length} ${enseignants ? 'enseignant(s)' : 'élève(s)'}',
            droite: Wrap(
              spacing: Espace.xs,
              runSpacing: Espace.xs,
              children: [
                if (filtres.isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: () => _telecharger(filtres),
                    icon: const Icon(Icons.download_outlined, size: 18),
                    label: const Text('Télécharger la fiche'),
                  ),
                if (widget.peut_creer) ...[
                  OutlinedButton.icon(
                    onPressed: _enCours ? null : _importer,
                    icon: const Icon(Icons.upload_file, size: 18),
                    label: const Text('Importer un CSV'),
                  ),
                  ElevatedButton.icon(
                    onPressed: _enCours ? null : _creer,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Créer un compte'),
                  ),
                ],
              ],
            ),
            enfant: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_enCours) ...[
                  const LinearProgressIndicator(),
                  const SizedBox(height: Espace.xs),
                  const Text(
                      'Le serveur se réveille, patiente quelques secondes.'),
                ],
                if (_erreurAction != null) ...[
                  MessageEtat(
                    icone: Icons.error_outline,
                    couleur: Couleurs.rouge,
                    message: _erreurAction!,
                    libelle_action: 'Réessayer',
                    sur_action: () => ref.invalidate(comptesProvider),
                  ),
                ],
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Rechercher par nom ou e-mail',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (v) =>
                      setState(() => _recherche = v.trim().toLowerCase()),
                ),
                const SizedBox(height: Espace.s),
                if (filtres.isEmpty)
                  MessageEtat(
                    icone: Icons.person_off_outlined,
                    message: tous.any((c) => c.role == widget.role_compte)
                        ? 'Aucun résultat pour cette recherche.'
                        : widget.peut_creer
                            ? 'Aucun compte pour le moment. Crée le premier compte avec le bouton « Créer un compte ».'
                            : 'Aucun compte pour le moment.',
                  )
                else
                  TableComptes(
                    comptes: filtres,
                    sur_reinitialiser:
                        widget.peut_creer ? _reinitialiser : null,
                    sur_supprimer: widget.peut_creer ? _supprimer : null,
                    sur_changer_etat: widget.peut_creer ? _changerEtat : null,
                  ),
              ],
            ),
          ),
        ]);
      },
    );
  }
}
