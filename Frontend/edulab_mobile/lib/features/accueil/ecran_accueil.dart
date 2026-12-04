// Écran : lib/features/accueil/ecran_accueil.dart
// Routes appelées : GET /moi (via la session) et GET /messages/non-lus. Compteur d'envoi : base locale.
// États : chargement (session en cours), vide (pas de profil), erreur (message + réessayer).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_provisoire/modeles.dart';
import '../../core/routes/routes.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/carte.dart';
import '../../core/widgets/vue_async.dart';
import '../connexion/etat_session.dart';
import '../horsligne/etat_sync.dart';
import '../messages/etat_messages.dart';

class EcranAccueil extends ConsumerWidget {
  const EcranAccueil({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return VueAsync<Profil?>(
      valeur: ref.watch(sessionProvider),
      estVide: (p) => p == null,
      messageVide: 'Aucun profil. Connecte-toi pour continuer.',
      onReessayer: () => ref.invalidate(sessionProvider),
      donnees: (profil) => _Corps(profil: profil!),
    );
  }
}

class _Corps extends ConsumerWidget {
  const _Corps({required this.profil});

  final Profil profil;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final enAttente = ref.watch(enAttenteProvider).valueOrNull ?? 0;
    final nonLus = ref.watch(nonLusMessagesProvider).valueOrNull ?? 0;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Tailles.largeurContenu),
        child: ListView(
          padding: const EdgeInsets.all(Espace.x3),
          children: [
            Semantics(
              header: true,
              child: Text('Bienvenue, ${profil.nom}',
                  style: theme.textTheme.headlineMedium),
            ),
            const SizedBox(height: Espace.x1),
            Text('Ton laboratoire, partout avec toi.',
                style: theme.textTheme.bodySmall),
            const SizedBox(height: Espace.x3),
            Carte(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Comprendre en faisant.',
                      style: theme.textTheme.titleLarge),
                  const SizedBox(height: Espace.x1),
                  const Text(
                      'Retrouve les expériences ouvertes par ton enseignant et le catalogue des simulations.'),
                  const SizedBox(height: Espace.x2),
                  Wrap(
                    spacing: Espace.x2,
                    runSpacing: Espace.x1,
                    children: [
                      FilledButton(
                        onPressed: () => context.go(Routes.experiences),
                        child: const Text('Voir les expériences'),
                      ),
                      OutlinedButton(
                        onPressed: () => context.go(Routes.matieres),
                        child: const Text('Parcourir par matière'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: Espace.x2),
            Carte(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Mes cours et exercices',
                      style: theme.textTheme.titleMedium),
                  const SizedBox(height: Espace.x1),
                  const Text(
                      'Consulte les cours, consignes et documents partagés pour ta classe.'),
                  const SizedBox(height: Espace.x2),
                  OutlinedButton(
                    onPressed: () => context.go(Routes.cours),
                    child: const Text('Ouvrir mes cours'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Espace.x2),
            Carte(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('Messages',
                            style: theme.textTheme.titleMedium),
                      ),
                      if (nonLus > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: Espace.x1, vertical: 2),
                          decoration: BoxDecoration(
                            color: Couleurs.teal,
                            borderRadius:
                                BorderRadius.circular(Tailles.rayonPetit),
                          ),
                          child: Text(
                            '$nonLus non lu${nonLus > 1 ? 's' : ''}',
                            style: theme.textTheme.labelSmall
                                ?.copyWith(color: Couleurs.surface),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: Espace.x1),
                  const Text(
                      'Lis les annonces de ta classe et échange avec tes enseignants.'),
                  const SizedBox(height: Espace.x2),
                  OutlinedButton(
                    onPressed: () => context.go(Routes.messages),
                    child: const Text('Ouvrir la messagerie'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Espace.x2),
            Carte(
              couleur: Couleurs.fondTeal,
              child: Row(
                children: [
                  const Icon(Icons.sync_outlined, color: Couleurs.teal),
                  const SizedBox(width: Espace.x2),
                  Expanded(
                    child: Text(
                      enAttente == 0
                          ? 'Tout est envoyé.'
                          : '$enAttente éléments en attente d\'envoi.',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
