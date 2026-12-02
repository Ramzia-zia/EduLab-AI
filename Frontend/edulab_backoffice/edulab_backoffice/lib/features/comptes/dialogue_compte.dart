import 'package:flutter/material.dart';

import '../../core/donnees/modeles_provisoires.dart';
import '../../core/theme/theme.dart';

Future<Compte?> afficherDialogueCompte(BuildContext context,
    {required String role_initial, Compte? existant}) {
  return showDialog<Compte>(
    context: context,
    builder: (_) => _DialogueCompte(role_initial: role_initial, existant: existant),
  );
}

class _DialogueCompte extends StatefulWidget {
  const _DialogueCompte({required this.role_initial, this.existant});
  final String role_initial;
  final Compte? existant;

  @override
  State<_DialogueCompte> createState() => _EtatDialogue();
}

class _EtatDialogue extends State<_DialogueCompte> {
  final _cle = GlobalKey<FormState>();
  late final TextEditingController _nom;
  late final TextEditingController _email;
  late final TextEditingController _telephone;
  late final String _role;

  @override
  void initState() {
    super.initState();
    final c = widget.existant;
    _nom = TextEditingController(text: c?.nom ?? '');
    _email = TextEditingController(text: c?.email ?? '');
    _telephone = TextEditingController(text: c?.telephone ?? '');
    _role = c?.role ?? widget.role_initial;
  }

  @override
  void dispose() {
    _nom.dispose();
    _email.dispose();
    _telephone.dispose();
    super.dispose();
  }

  void _valider() {
    if (!(_cle.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(Compte(
      id: widget.existant?.id ?? '',
      nom: _nom.text.trim(),
      email: _email.text.trim().toLowerCase(),
      role: _role,
      telephone: _telephone.text.trim().isEmpty
          ? null
          : _telephone.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final modification = widget.existant != null;
    return AlertDialog(
      title: Text(modification ? 'Modifier le compte' : 'Créer un compte'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _cle,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nom,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Nom complet'),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Le nom est obligatoire.'
                      : null,
                ),
                const SizedBox(height: Espace.s),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(
                      labelText: 'Adresse e-mail (facultative)'),
                  validator: (v) {
                    final email = v?.trim() ?? '';
                    if (email.isEmpty) return null;
                    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                            .hasMatch(email)
                        ? null
                        : 'Saisis une adresse e-mail valide, par exemple nom@domaine.tg.';
                  },
                ),
                const SizedBox(height: Espace.s),
                if (_role == 'enseignant') ...[
                  TextFormField(
                    controller: _telephone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Téléphone (facultatif)',
                      hintText: '+228XXXXXXXX',
                    ),
                    validator: (valeur) {
                      if (valeur == null || valeur.trim().isEmpty) return null;
                      return RegExp(r'^\+228[0-9]{8}$')
                              .hasMatch(valeur.trim())
                          ? null
                          : 'Saisis un numéro au format +228 suivi de 8 chiffres.';
                    },
                  ),
                  const SizedBox(height: Espace.s),
                ],
                InputDecorator(
                  decoration: const InputDecoration(labelText: 'Rôle'),
                  child: Text(
                    _role == 'enseignant' ? 'Enseignant' : 'Élève',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Annuler')),
        ElevatedButton(
            onPressed: _valider,
            child: Text(modification ? 'Enregistrer' : 'Créer le compte')),
      ],
    );
  }
}
