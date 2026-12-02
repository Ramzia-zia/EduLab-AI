import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/session.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/cartes.dart';

class EcranChangementMotDePasse extends ConsumerStatefulWidget {
  const EcranChangementMotDePasse({super.key});

  @override
  ConsumerState<EcranChangementMotDePasse> createState() =>
      _EtatChangementMotDePasse();
}

class _EtatChangementMotDePasse
    extends ConsumerState<EcranChangementMotDePasse> {
  final _cle = GlobalKey<FormState>();
  final _motDePasse = TextEditingController();
  final _confirmation = TextEditingController();
  bool _masque = true;
  bool _enCours = false;
  String? _erreur;

  @override
  void dispose() {
    _motDePasse.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _envoyer() async {
    if (!(_cle.currentState?.validate() ?? false)) return;
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      await ref
          .read(authentificationProvider)
          .changerMotDePasseInitial(_motDePasse.text);
      if (mounted) {
        ref.read(sessionProvider.notifier).terminerChangementMotDePasse();
      }
    } on AuthentificationException catch (erreur) {
      if (mounted) {
        setState(() {
          _enCours = false;
          _erreur = erreur.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Espace.m),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _cle,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Changez votre mot de passe',
                        style: theme.textTheme.headlineMedium),
                    const SizedBox(height: Espace.xs),
                    const Text(
                      'Pour sécuriser votre compte, choisissez un nouveau mot de passe avant de continuer.',
                    ),
                    const SizedBox(height: Espace.m),
                    Panneau(
                      enfant: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _motDePasse,
                            obscureText: _masque,
                            autofillHints: const [AutofillHints.newPassword],
                            decoration: InputDecoration(
                              labelText: 'Nouveau mot de passe',
                              helperText: '12 caractères minimum.',
                              suffixIcon: IconButton(
                                tooltip: _masque
                                    ? 'Afficher le mot de passe'
                                    : 'Masquer le mot de passe',
                                onPressed: () =>
                                    setState(() => _masque = !_masque),
                                icon: Icon(_masque
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined),
                              ),
                            ),
                            validator: (valeur) =>
                                valeur == null || valeur.length < 12
                                    ? 'Le mot de passe doit contenir au moins 12 caractères.'
                                    : null,
                          ),
                          const SizedBox(height: Espace.s),
                          TextFormField(
                            controller: _confirmation,
                            obscureText: _masque,
                            decoration: const InputDecoration(
                                labelText: 'Confirmer le mot de passe'),
                            validator: (valeur) =>
                                valeur != _motDePasse.text
                                    ? 'Les deux mots de passe ne correspondent pas.'
                                    : null,
                          ),
                          if (_erreur != null) ...[
                            const SizedBox(height: Espace.s),
                            Text(
                              _erreur!,
                              style: const TextStyle(color: Couleurs.rouge),
                            ),
                          ],
                          const SizedBox(height: Espace.m),
                          ElevatedButton(
                            onPressed: _enCours ? null : _envoyer,
                            child: _enCours
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : const Text('Enregistrer le nouveau mot de passe'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
