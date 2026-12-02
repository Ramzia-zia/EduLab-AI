import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/session.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/cartes.dart';

class EcranParametresMinistere extends ConsumerStatefulWidget {
  const EcranParametresMinistere({super.key});

  @override
  ConsumerState<EcranParametresMinistere> createState() =>
      _EcranParametresMinistereState();
}

class _EcranParametresMinistereState
    extends ConsumerState<EcranParametresMinistere> {
  final _form = GlobalKey<FormState>();
  final _motDePasse = TextEditingController();
  final _confirmation = TextEditingController();
  bool _enCours = false;
  bool _masquer = true;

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
      if (!mounted) return;
      ref.read(sessionProvider.notifier).terminerChangementMotDePasse();
      _motDePasse.clear();
      _confirmation.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mot de passe mis à jour.')),
      );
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
    final session = ref.watch(sessionProvider);
    if (session == null) return const SizedBox.shrink();
    return PageDefilante(enfants: [
      const EnTetePage(
        titre: 'Paramètres',
        sous_titre: 'Informations du compte et sécurité.',
      ),
      Panneau(
        titre: 'Compte',
        enfant: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Information(libelle: 'Nom', valeur: session.nom),
            const SizedBox(height: Espace.xs),
            _Information(libelle: 'Rôle', valeur: session.role.libelle),
            const SizedBox(height: Espace.xs),
            const Text(
              'Les préférences de notification et de plateforme ne sont pas encore disponibles.',
            ),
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
                obscureText: _masquer,
                decoration: InputDecoration(
                  labelText: 'Nouveau mot de passe',
                  helperText: '12 caractères minimum.',
                  suffixIcon: IconButton(
                    tooltip: _masquer ? 'Afficher' : 'Masquer',
                    onPressed: () => setState(() => _masquer = !_masquer),
                    icon: Icon(_masquer
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined),
                  ),
                ),
                validator: (valeur) => valeur == null || valeur.length < 12
                    ? 'Le mot de passe doit contenir au moins 12 caractères.'
                    : null,
              ),
              const SizedBox(height: Espace.s),
              TextFormField(
                controller: _confirmation,
                obscureText: _masquer,
                decoration: const InputDecoration(
                    labelText: 'Confirmer le mot de passe'),
                validator: (valeur) => valeur != _motDePasse.text
                    ? 'Les mots de passe ne correspondent pas.'
                    : null,
              ),
              const SizedBox(height: Espace.m),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton(
                  onPressed: _enCours ? null : _changerMotDePasse,
                  child: Text(_enCours ? 'Enregistrement…' : 'Mettre à jour'),
                ),
              ),
            ],
          ),
        ),
      ),
    ]);
  }
}

class _Information extends StatelessWidget {
  const _Information({required this.libelle, required this.valeur});
  final String libelle;
  final String valeur;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(libelle,
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          Expanded(child: Text(valeur)),
        ],
      );
}
