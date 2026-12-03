import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/session.dart';
import '../../core/donnees/depot.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/cartes.dart';
import '../../core/widgets/etat.dart';

class EcranParametresEtablissement extends ConsumerStatefulWidget {
  const EcranParametresEtablissement({super.key});

  @override
  ConsumerState<EcranParametresEtablissement> createState() =>
      _EtatEcranParametresEtablissement();
}

class _EtatEcranParametresEtablissement
    extends ConsumerState<EcranParametresEtablissement> {
  final _form = GlobalKey<FormState>();
  final _motDePasse = TextEditingController();
  final _confirmation = TextEditingController();
  bool _enCours = false;

  @override
  void dispose() {
    _motDePasse.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _changerMotDePasse() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _enCours = true);
    try {
      await ref
          .read(authentificationProvider)
          .changerMotDePasseInitial(_motDePasse.text);
      ref.read(sessionProvider.notifier).terminerChangementMotDePasse();
      _motDePasse.clear();
      _confirmation.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Mot de passe mis à jour.')),
        );
      }
    } on Object catch (erreur) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$erreur')),
        );
      }
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return EtatAsync<Map<String, dynamic>>(
      valeur: ref.watch(monEtablissementProvider),
      sur_reessayer: () => ref.invalidate(monEtablissementProvider),
      construire: (donnees) {
        final responsable =
            donnees['responsable'] as Map<String, dynamic>? ?? const {};
        return PageDefilante(enfants: [
          const EnTetePage(
            titre: 'Paramètres',
            sous_titre:
                'Informations de l’établissement et sécurité du compte.',
          ),
          Panneau(
            titre: 'Établissement',
            enfant: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ligne('Nom', donnees['nom']?.toString()),
                _ligne('Commune', donnees['commune']?.toString()),
                _ligne('Région', donnees['region']?.toString()),
                _ligne(
                  'État',
                  donnees['actif'] == true ? 'Actif' : 'Inactif',
                ),
                _ligne(
                  'Responsable',
                  responsable['nom_complet']?.toString(),
                ),
                _ligne(
                  'Identifiant',
                  responsable['identifiant']?.toString(),
                ),
                _ligne('E-mail', responsable['email']?.toString()),
                _ligne('Téléphone', responsable['telephone']?.toString()),
              ],
            ),
          ),
          Panneau(
            titre: 'Sécurité',
            enfant: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Modifier le mot de passe du compte.'),
                  const SizedBox(height: Espace.s),
                  TextFormField(
                    controller: _motDePasse,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Nouveau mot de passe',
                      helperText: '12 caractères minimum.',
                    ),
                    validator: (valeur) => valeur == null || valeur.length < 12
                        ? 'Le mot de passe doit contenir au moins 12 caractères.'
                        : null,
                  ),
                  const SizedBox(height: Espace.s),
                  TextFormField(
                    controller: _confirmation,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Confirmer le mot de passe',
                    ),
                    validator: (valeur) => valeur != _motDePasse.text
                        ? 'Les mots de passe ne correspondent pas.'
                        : null,
                  ),
                  const SizedBox(height: Espace.m),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton(
                      onPressed: _enCours ? null : _changerMotDePasse,
                      child:
                          Text(_enCours ? 'Enregistrement…' : 'Mettre à jour'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ]);
      },
    );
  }

  Widget _ligne(String libelle, String? valeur) => Padding(
        padding: const EdgeInsets.symmetric(vertical: Espace.xs / 2),
        child: LayoutBuilder(
          builder: (context, contraintes) {
            final texteValeur =
                valeur == null || valeur.isEmpty ? 'Non disponible' : valeur;
            if (contraintes.maxWidth < Largeur.compact) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(libelle,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(texteValeur),
                ],
              );
            }
            return Row(
              children: [
                SizedBox(
                  width: 120,
                  child: Text(libelle,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                Expanded(child: Text(texteValeur)),
              ],
            );
          },
        ),
      );
}
