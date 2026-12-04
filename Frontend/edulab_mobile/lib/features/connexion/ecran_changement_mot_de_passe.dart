import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/theme.dart';
import '../../core/widgets/carte.dart';
import '../../core/widgets/vue_async.dart';
import 'etat_session.dart';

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
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      await ref
          .read(sessionProvider.notifier)
          .changerMotDePasseInitial(_motDePasse.text);
    } on Object catch (erreur) {
      if (mounted) setState(() => _erreur = messageErreur(erreur));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Espace.x3),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _cle,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Change ton mot de passe',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: Espace.x1),
                    const Text(
                      'Pour protéger ton compte, choisis un nouveau mot de passe avant de continuer.',
                    ),
                    const SizedBox(height: Espace.x3),
                    Carte(
                      child: Column(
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
                            validator: (valeur) {
                              if (valeur == null || valeur.length < 12) {
                                return 'Le mot de passe doit contenir au moins 12 caractères.';
                              }
                              if (valeur.length > 128) {
                                return 'Le mot de passe ne doit pas dépasser 128 caractères.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: Espace.x2),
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
                            const SizedBox(height: Espace.x2),
                            Text(
                              _erreur!,
                              style: const TextStyle(color: Couleurs.rouge),
                            ),
                          ],
                          const SizedBox(height: Espace.x3),
                          FilledButton(
                            onPressed: _enCours ? null : _envoyer,
                            child: _enCours
                                ? const SizedBox(
                                    width: Tailles.icone,
                                    height: Tailles.icone,
                                    child: CircularProgressIndicator(
                                        strokeWidth: Tailles.trait),
                                  )
                                : const Text('Enregistrer le mot de passe'),
                          ),
                          const SizedBox(height: Espace.x1),
                          TextButton(
                            onPressed: _enCours
                                ? null
                                : () => ref
                                    .read(sessionProvider.notifier)
                                    .deconnecter(),
                            child: const Text('Retour à la connexion'),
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
