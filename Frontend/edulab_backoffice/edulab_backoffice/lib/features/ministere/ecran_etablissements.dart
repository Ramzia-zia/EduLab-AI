// Routes de gestion des établissements : GET et POST /etablissements.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/donnees/depot.dart';
import '../../core/donnees/modeles_provisoires.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/cartes.dart';
import '../../core/widgets/etat.dart';
import '../../features/gestion/widgets/dialogue_identifiants_crees.dart';
import 'dialogue_etablissement.dart';

class EcranEtablissements extends ConsumerStatefulWidget {
  const EcranEtablissements({super.key});

  @override
  ConsumerState<EcranEtablissements> createState() =>
      _EtatEcranEtablissements();
}

class _EtatEcranEtablissements extends ConsumerState<EcranEtablissements> {
  bool _enCours = false;
  String? _erreurAction;

  Future<void> _creer() async {
    final demande = await afficherDialogueEtablissement(context);
    if (demande == null || !mounted) return;
    await _envoyer(demande);
  }

  Future<void> _envoyer(EtablissementCreation demande) async {
    setState(() {
      _enCours = true;
      _erreurAction = null;
    });
    try {
      final resultat =
          await ref.read(depotProvider).creerEtablissement(demande);
      ref.invalidate(etablissementsProvider);
      if (mounted) {
        afficherIdentifiantsCrees(
          context,
          nomComplet: resultat.identifiants.nom,
          identifiant: resultat.identifiants.identifiant,
          motDePasse: resultat.identifiants.mot_de_passe_provisoire,
          urlConnexion: null, // URL sera configurée dans l'environnement backend
        );
      }
    } on Object catch (erreur) {
      if (mounted) setState(() => _erreurAction = '$erreur');
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return EtatAsync<List<EtablissementLigne>>(
      valeur: ref.watch(etablissementsProvider),
      sur_reessayer: () => ref.invalidate(etablissementsProvider),
      construire: (liste) => PageDefilante(enfants: [
        EnTetePage(
          titre: 'Gestion des établissements',
          sous_titre: 'Liste des établissements inscrits sur la plateforme.',
          droite: ElevatedButton.icon(
            onPressed: _enCours ? null : _creer,
            icon: const Icon(Icons.add_business_outlined),
            label: const Text('Créer un établissement'),
          ),
        ),
        if (_enCours) const LinearProgressIndicator(),
        if (_enCours)
          const Text('Le serveur se réveille, patiente quelques secondes.'),
        if (_erreurAction != null)
          MessageEtat(
            icone: Icons.error_outline,
            couleur: Couleurs.rouge,
            message: _erreurAction!,
            libelle_action: 'Réessayer',
            sur_action: () => ref.invalidate(etablissementsProvider),
          ),
        Panneau(
          enfant: Column(
            children: [
              if (liste.isEmpty)
                const MessageEtat(
                  icone: Icons.apartment_outlined,
                  message:
                      'Aucun établissement pour le moment. Utilisez « Créer un établissement » pour ajouter le premier compte.',
                )
              else
                for (var i = 0; i < liste.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _Ligne(e: liste[i]),
                ],
            ],
          ),
        ),
      ]),
    );
  }
}

class _Ligne extends ConsumerWidget {
  const _Ligne({required this.e});
  final EtablissementLigne e;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final compact = MediaQuery.sizeOf(context).width < Largeur.compact;
    final etat = Text(e.actif ? 'Actif' : 'Inactif',
        style: TextStyle(
            fontWeight: FontWeight.w700,
            color: e.actif ? Couleurs.vertGraphique : Couleurs.texteDiscret));
    final contenu = ConstrainedBox(
      constraints:
          const BoxConstraints(minHeight: Taille.zoneTactile + Espace.xs),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.nom,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(
                    '${e.commune} · ${e.region} · ${e.nb_eleves?.toString() ?? 'Non disponible'} élèves'),
                etat,
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => _changerEtat(context, ref),
                    child: Text(e.actif ? 'Désactiver' : 'Réactiver'),
                  ),
                ),
              ],
            )
          : Row(
              children: [
                Expanded(
                    flex: 3,
                    child: Text(e.nom,
                        style: const TextStyle(fontWeight: FontWeight.w700))),
                Expanded(flex: 2, child: Text(e.commune)),
                Expanded(flex: 2, child: Text(e.region)),
                Expanded(
                    flex: 2,
                    child: Text(
                        '${e.nb_eleves?.toString() ?? 'Non disponible'} élèves')),
                SizedBox(
                    width: 180,
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: Espace.xs,
                      children: [
                        etat,
                        TextButton(
                          onPressed: () => _changerEtat(context, ref),
                          child: Text(e.actif ? 'Désactiver' : 'Réactiver'),
                        ),
                      ],
                    )),
              ],
            ),
    );
    return InkWell(
      onTap: () => context.go('/ministere/etablissements/${e.id}'),
      borderRadius: BorderRadius.circular(Rayon.carte),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Espace.xs),
        child: contenu,
      ),
    );
  }

  Future<void> _changerEtat(BuildContext context, WidgetRef ref) async {
    final motif = TextEditingController();
    final confirme = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(e.actif ? 'Désactiver ${e.nom} ?' : 'Réactiver ${e.nom} ?'),
        content: e.actif
            ? TextField(
                controller: motif,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Motif de désactivation',
                  hintText: 'Expliquez brièvement la désactivation.',
                ),
              )
            : const Text(
                'Tous les comptes actifs de cet établissement retrouveront leur accès.',
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(e.actif ? 'Désactiver' : 'Réactiver'),
          ),
        ],
      ),
    );
    if (confirme != true) return;
    if (!context.mounted) return;
    try {
      await ref.read(depotProvider).changerEtatEtablissement(
            e.id,
            !e.actif,
            motif: e.actif ? motif.text.trim() : null,
          );
      ref.invalidate(etablissementsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.actif
                ? 'Établissement désactivé.'
                : 'Établissement réactivé.'),
          ),
        );
      }
    } on Object catch (erreur) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$erreur')),
        );
      }
    } finally {
      motif.dispose();
    }
  }
}
