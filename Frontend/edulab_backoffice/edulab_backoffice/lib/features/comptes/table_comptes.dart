import 'package:flutter/material.dart';

import '../../core/donnees/modeles_provisoires.dart';
import '../../core/theme/theme.dart';

/// Liste des comptes de l'établissement avec leurs identifiants de connexion.
class TableComptes extends StatelessWidget {
  const TableComptes({
    super.key,
    required this.comptes,
    this.sur_reinitialiser,
    this.sur_supprimer,
    this.sur_changer_etat,
  });
  final List<Compte> comptes;
  final ValueChanged<Compte>? sur_reinitialiser;
  final ValueChanged<Compte>? sur_supprimer;
  final void Function(Compte, bool)? sur_changer_etat;

  static String libelleRole(String role) =>
      role == 'enseignant' ? 'Enseignant' : 'Élève';

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < Largeur.compact;
    final actions = sur_reinitialiser != null ||
        sur_supprimer != null ||
        sur_changer_etat != null;
    final avecTelephone = comptes.any((c) => c.role == 'enseignant');
    const entete = TextStyle(
        fontSize: Taille.texte,
        fontWeight: FontWeight.w700,
        color: Couleurs.texte);
    return Column(
      children: [
        if (!compact)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Espace.xs),
            child: Row(
              children: [
                const Expanded(
                    flex: 3, child: Text('Nom complet', style: entete)),
                const Expanded(
                    flex: 2, child: Text('Identifiant', style: entete)),
                const Expanded(flex: 3, child: Text('E-mail', style: entete)),
                if (avecTelephone)
                  const Expanded(
                      flex: 2, child: Text('Téléphone', style: entete)),
                const Expanded(flex: 2, child: Text('Rôle', style: entete)),
                if (actions)
                  const SizedBox(
                      width: 144, child: Text('Actions', style: entete)),
              ],
            ),
          ),
        const Divider(height: 1),
        for (final c in comptes) ...[
          ConstrainedBox(
            constraints:
                const BoxConstraints(minHeight: Taille.zoneTactile + Espace.xs),
            child: compact
                ? _ligneCompacte(c, avecTelephone)
                : _ligneLarge(c, actions, avecTelephone),
          ),
          const Divider(height: 1),
        ],
      ],
    );
  }

  Widget _boutons(Compte c) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (sur_reinitialiser != null)
            IconButton(
              tooltip: 'Réinitialiser le mot de passe de ${c.nom}',
              onPressed: () => sur_reinitialiser!(c),
              icon: const Icon(Icons.lock_reset_outlined, size: 20),
            ),
          if (sur_changer_etat != null)
            IconButton(
              tooltip: c.actif ? 'Désactiver ${c.nom}' : 'Réactiver ${c.nom}',
              onPressed: () => sur_changer_etat!(c, !c.actif),
              icon: Icon(
                c.actif ? Icons.block_outlined : Icons.check_circle_outline,
                size: 20,
              ),
            ),
          if (sur_supprimer != null)
            IconButton(
              tooltip: 'Supprimer ${c.nom}',
              onPressed: () => sur_supprimer!(c),
              icon: const Icon(Icons.delete_outline, size: 20),
            ),
        ],
      );

  Widget _ligneLarge(Compte c, bool actions, bool avecTelephone) => Row(
        children: [
          Expanded(flex: 3, child: Text(c.nom)),
          Expanded(flex: 2, child: Text(c.identifiant)),
          Expanded(flex: 3, child: Text(c.email.isEmpty ? '—' : c.email)),
          if (avecTelephone) Expanded(flex: 2, child: Text(c.telephone ?? '—')),
          Expanded(
              flex: 2,
              child: Text(c.classe == null
                  ? '${libelleRole(c.role)} · ${c.actif ? 'Actif' : 'Inactif'}'
                  : '${libelleRole(c.role)} · ${c.classe} · ${c.actif ? 'Actif' : 'Inactif'}')),
          if (actions) SizedBox(width: 144, child: _boutons(c)),
        ],
      );

  Widget _ligneCompacte(Compte c, bool avecTelephone) => Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.nom,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('Identifiant : ${c.identifiant}',
                    style: const TextStyle(color: Couleurs.texteDiscret)),
                Text(c.email.isEmpty ? '—' : c.email,
                    style: const TextStyle(color: Couleurs.texteDiscret)),
                if (avecTelephone)
                  Text('Téléphone : ${c.telephone ?? '—'}',
                      style: const TextStyle(color: Couleurs.texteDiscret)),
                Text(
                    '${libelleRole(c.role)} · ${c.actif ? 'Actif' : 'Inactif'}'),
              ],
            ),
          ),
          _boutons(c),
        ],
      );
}
