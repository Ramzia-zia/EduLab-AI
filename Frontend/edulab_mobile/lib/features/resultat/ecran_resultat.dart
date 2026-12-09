// Écran : lib/features/resultat/ecran_resultat.dart
// Route appelée : aucune (la tentative vient de la base locale ; envoi par POST /tentatives/sync).
// États : chargement (cercle), vide (« Tentative introuvable »), erreur (message + réessayer).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_provisoire/modeles.dart';
import '../../core/format.dart';
import '../../core/fournisseurs.dart';
import '../../core/routes/routes.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/carte.dart';
import '../../core/widgets/vue_async.dart';

final tentativeProvider = FutureProvider.autoDispose.family<Tentative?, String>(
  (ref, id) => ref.watch(depotLocalProvider).lireTentative(id),
);

class EcranResultat extends ConsumerWidget {
  const EcranResultat({super.key, required this.tentativeId});

  final String tentativeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Résultat'),
        leading: IconButton(
          tooltip: 'Retour aux expériences',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go(Routes.experiences),
        ),
      ),
      body: VueAsync<Tentative?>(
        valeur: ref.watch(tentativeProvider(tentativeId)),
        estVide: (t) => t == null,
        messageVide: 'Tentative introuvable sur ce téléphone.',
        onReessayer: () => ref.invalidate(tentativeProvider(tentativeId)),
        donnees: (t) => _Corps(tentative: t!),
      ),
    );
  }
}

class _Corps extends StatelessWidget {
  const _Corps({required this.tentative});

  final Tentative tentative;

  String _libelle(String cle) => cle.replaceAll('_', ' ').replaceFirstMapped(
        RegExp(r'^[a-z]'),
        (m) => m[0]!.toUpperCase(),
      );

  Widget _afficherMesures(BuildContext context, List<dynamic>? mesures) {
    if (mesures == null || mesures.isEmpty) {
      return const Text('Aucune mesure enregistrée pour cette expérience.');
    }

    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Mesures', style: theme.textTheme.titleMedium),
        const SizedBox(height: Espace.x2),
        for (final mesure in mesures)
          if (mesure is Map) ...[
            _afficherMesure(context, mesure),
            const SizedBox(height: Espace.x1),
          ],
      ],
    );
  }

  Widget _afficherMesure(BuildContext context, Map mesure) {
    final theme = Theme.of(context);
    final grandeur = mesure['grandeur']?.toString() ?? '';
    final saisie = (mesure['saisie'] as num?)?.toDouble() ?? 0;
    final unite = mesure['unite']?.toString() ?? '';
    final reelle = (mesure['reelle'] as num?)?.toDouble();
    final tolerance = (mesure['tolerance'] as num?)?.toDouble();

    // Calcul du verdict si valeur attendue disponible
    String? verdict;
    Color? couleurVerdict;
    if (reelle != null && tolerance != null) {
      final ecart = (saisie - reelle).abs();
      if (ecart <= tolerance) {
        verdict = 'Correct';
        couleurVerdict = Couleurs.vert;
      } else {
        verdict = 'Écart: ${formaterNombre(ecart, 2)} $unite';
        couleurVerdict = Couleurs.orange;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Ligne(
          libelle: _libelle(grandeur),
          valeur: '${formaterNombre(saisie, 2)} $unite',
        ),
        if (reelle != null) ...[
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: Espace.x2),
            child: Text(
              'Valeur attendue: ${formaterNombre(reelle, 2)} $unite '
              '(tolérance: ±${formaterNombre(tolerance ?? 0, 2)} $unite)',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
        if (verdict != null) ...[
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: Espace.x2),
            child: Row(
              children: [
                Icon(
                  couleurVerdict == Couleurs.vert
                      ? Icons.check_circle
                      : Icons.info,
                  size: 16,
                  color: couleurVerdict,
                ),
                const SizedBox(width: 4),
                Text(
                  verdict,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: couleurVerdict,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _afficherErreurs(BuildContext context, List<dynamic>? erreurs) {
    final theme = Theme.of(context);
    final aDesErreurs = erreurs != null && erreurs.isNotEmpty;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          aDesErreurs ? 'Erreurs détectées' : 'Erreurs',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: Espace.x2),
        if (!aDesErreurs)
          const Text('Aucune erreur détectée.')
        else
          for (final erreur in erreurs)
            if (erreur is String) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: Espace.x1),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.warning_amber, size: 20, color: Couleurs.rouge),
                    const SizedBox(width: Espace.x1),
                    Expanded(child: Text(_libelle(erreur))),
                  ],
                ),
              ),
            ],
      ],
    );
  }

  Widget _afficherResultatCalcule(BuildContext context, Map<String, dynamic>? resultat) {
    if (resultat == null || resultat.isEmpty) {
      return const SizedBox.shrink();
    }

    // Filtrer les métadonnées
    final donnees = Map<String, dynamic>.from(resultat)
      ..remove('experience_titre')
      ..remove('experience_matiere');

    if (donnees.isEmpty) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Résultats calculés', style: theme.textTheme.titleMedium),
        const SizedBox(height: Espace.x2),
        for (final entree in donnees.entries) ...[
          _Ligne(
            libelle: _libelle(entree.key),
            valeur: entree.value is num
                ? formaterNombre((entree.value as num).toDouble(), 2)
                : entree.value?.toString() ?? 'Non disponible',
          ),
          const SizedBox(height: Espace.x1),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mesures = tentative.resultat?['mesures'] as List<dynamic>?;
    final erreurs = tentative.resultat?['erreurs'] as List<dynamic>?;
    final resultatCalculeBrut = tentative.resultat?['resultat'];
    final resultatCalcule = resultatCalculeBrut != null
        ? Map<String, dynamic>.from(resultatCalculeBrut as Map)
        : null;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Tailles.largeurFormulaire),
        child: ListView(
          padding: const EdgeInsets.all(Espace.x3),
          children: [
            Text(
                tentative.resultat?['experience_titre'] as String? ??
                    _libelle(tentative.experienceId),
                style: theme.textTheme.headlineMedium),
            const SizedBox(height: Espace.x1),
            Text(_libelle(tentative.statut),
                style: theme.textTheme.bodySmall),
            if (tentative.score != null) ...[
              const SizedBox(height: Espace.x1),
              Row(
                children: [
                  Icon(
                    tentative.score! >= 70 ? Icons.check_circle : Icons.info,
                    size: 20,
                    color: tentative.score! >= 70 ? Couleurs.vert : Couleurs.orange,
                  ),
                  const SizedBox(width: Espace.x1),
                  Text(
                    'Score de précision : ${tentative.score}%',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: tentative.score! >= 70 ? Couleurs.vert : Couleurs.orange,
                    ),
                  ),
                ],
              ),
                        ] else ...[
              const SizedBox(height: Espace.x1),
              Text('Score de précision : Non disponible',
                  style: theme.textTheme.bodySmall),
            ],
            const SizedBox(height: Espace.x3),
            Carte(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _afficherMesures(context, mesures),
                  if (mesures != null && mesures.isNotEmpty)
                    const SizedBox(height: Espace.x3),
                  _afficherErreurs(context, erreurs),
                  if (resultatCalcule != null && resultatCalcule.isNotEmpty) ...[
                    const SizedBox(height: Espace.x3),
                    _afficherResultatCalcule(context, resultatCalcule),
                  ],
                ],
              ),
            ),
            const SizedBox(height: Espace.x3),
            FilledButton(
              onPressed: () => context.go(Routes.experiences),
              child: const Text('Retour aux expériences'),
            ),
            const SizedBox(height: Espace.x2),
            OutlinedButton(
              onPressed: () => context.go(Routes.accueil),
              child: const Text('Retour à l\'accueil'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Ligne extends StatelessWidget {
  const _Ligne({required this.libelle, required this.valeur});

  final String libelle;
  final String valeur;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$libelle : $valeur',
      excludeSemantics: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(libelle)),
          const SizedBox(width: Espace.x2),
          Flexible(
            child: Text(
              valeur,
              style: Theme.of(context).textTheme.labelLarge,
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}
