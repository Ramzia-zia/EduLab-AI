// Routes de gestion des établissements : GET et POST /etablissements.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/donnees/depot.dart';
import '../../core/donnees/modeles_provisoires.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/cartes.dart';
import '../../core/widgets/etat.dart';
import 'dialogue_etablissement.dart';
import '../comptes/dialogue_identifiants.dart';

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
        await afficherIdentifiants(context, [resultat.identifiants]);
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

class _Ligne extends StatelessWidget {
  const _Ligne({required this.e});
  final EtablissementLigne e;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < Largeur.compact;
    final etat = Text(e.actif ? 'Actif' : 'Inactif',
        style: TextStyle(
            fontWeight: FontWeight.w700,
            color: e.actif ? Couleurs.vertGraphique : Couleurs.texteDiscret));
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: Taille.zoneTactile + Espace.xs),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.nom, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(
                    '${e.commune} · ${e.region} · ${e.nb_eleves?.toString() ?? '—'} élèves'),
                etat,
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
                    child: Text('${e.nb_eleves?.toString() ?? '—'} élèves')),
                SizedBox(width: Espace.xl + Espace.m, child: etat),
              ],
            ),
    );
  }
}
