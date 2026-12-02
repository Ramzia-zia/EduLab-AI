import 'package:flutter/material.dart';

import '../../core/donnees/modeles_provisoires.dart';
import '../../core/theme/theme.dart';

Future<EtablissementCreation?> afficherDialogueEtablissement(
    BuildContext context) {
  return showDialog<EtablissementCreation>(
    context: context,
    builder: (_) => const _DialogueEtablissement(),
  );
}

class _DialogueEtablissement extends StatefulWidget {
  const _DialogueEtablissement();

  @override
  State<_DialogueEtablissement> createState() => _EtatDialogueEtablissement();
}

class _EtatDialogueEtablissement extends State<_DialogueEtablissement> {
  final _cle = GlobalKey<FormState>();
  final _nom = TextEditingController();
  final _commune = TextEditingController();
  final _region = TextEditingController();
  final _responsable = TextEditingController();
  final _email = TextEditingController();
  final _telephone = TextEditingController();

  @override
  void dispose() {
    _nom.dispose();
    _commune.dispose();
    _region.dispose();
    _responsable.dispose();
    _email.dispose();
    _telephone.dispose();
    super.dispose();
  }

  void _valider() {
    if (!(_cle.currentState?.validate() ?? false)) return;
    String? facultatif(String valeur) =>
        valeur.trim().isEmpty ? null : valeur.trim();
    Navigator.of(context).pop(EtablissementCreation(
      nom: _nom.text.trim(),
      commune: facultatif(_commune.text),
      region: facultatif(_region.text),
      nom_complet: _responsable.text.trim(),
      email: _email.text.trim().toLowerCase(),
      telephone: _telephone.text.trim().isEmpty
          ? null
          : _telephone.text.trim(),
    ));
  }

  String? _requis(String? valeur, String champ) =>
      valeur == null || valeur.trim().isEmpty ? 'Le champ $champ est obligatoire.' : null;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Créer un établissement'),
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
                  decoration:
                      const InputDecoration(labelText: 'Nom de l’établissement'),
                  validator: (v) => _requis(v, 'nom'),
                ),
                const SizedBox(height: Espace.s),
                TextFormField(
                  controller: _commune,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                      labelText: 'Commune (facultatif)'),
                ),
                const SizedBox(height: Espace.s),
                TextFormField(
                  controller: _region,
                  textCapitalization: TextCapitalization.words,
                  decoration:
                      const InputDecoration(labelText: 'Région (facultatif)'),
                ),
                const SizedBox(height: Espace.s),
                TextFormField(
                  controller: _responsable,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                      labelText: 'Nom complet du responsable'),
                  validator: (v) => _requis(v, 'nom du responsable'),
                ),
                const SizedBox(height: Espace.s),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration:
                      const InputDecoration(labelText: 'Adresse e-mail'),
                  validator: (v) =>
                      v == null ||
                          !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                              .hasMatch(v.trim())
                      ? 'Saisissez une adresse e-mail valide, par exemple nom@domaine.tg.'
                      : null,
                ),
                const SizedBox(height: Espace.s),
                TextFormField(
                  controller: _telephone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Téléphone (facultatif)',
                    hintText: '+228XXXXXXXX',
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return null;
                    return RegExp(r'^\+228[0-9]{8}$').hasMatch(v.trim())
                        ? null
                        : 'Saisissez un numéro au format +228 suivi de 8 chiffres.';
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        ElevatedButton(
          onPressed: _valider,
          child: const Text('Créer l’établissement'),
        ),
      ],
    );
  }
}
