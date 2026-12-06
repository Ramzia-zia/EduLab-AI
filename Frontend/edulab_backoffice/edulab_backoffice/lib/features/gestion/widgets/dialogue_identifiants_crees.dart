import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/theme.dart';

/// Dialogue affichant les identifiants créés avec boutons de copie.
/// Affiche l'identifiant et le mot de passe une seule fois.
class DialogueIdentifiantsCrees extends StatelessWidget {
  const DialogueIdentifiantsCrees({
    super.key,
    required this.nomComplet,
    required this.identifiant,
    required this.motDePasse,
    this.urlConnexion,
  });

  final String nomComplet;
  final String identifiant;
  final String motDePasse;
  final String? urlConnexion;

  String _texteComplet() {
    final buffer = StringBuffer()
      ..writeln('Nom : $nomComplet')
      ..writeln('Identifiant : $identifiant')
      ..write('Mot de passe : $motDePasse');
    if (urlConnexion != null && urlConnexion!.isNotEmpty) {
      buffer.write('\nConnexion : $urlConnexion');
    }
    return buffer.toString();
  }

  Future<void> _copier(BuildContext context, String texte, String label) async {
    await Clipboard.setData(ClipboardData(text: texte));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$label copié dans le presse-papiers')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Compte créé'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Ces informations ne seront affichées qu\'une seule fois.',
              style: TextStyle(fontWeight: FontWeight.bold, color: Couleurs.rouge),
            ),
            const SizedBox(height: 16),
            SelectableText(
              _texteComplet(),
              style: const TextStyle(fontFamily: 'monospace'),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: () => _copier(context, identifiant, 'Identifiant'),
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('Copier l\'identifiant'),
                ),
                ElevatedButton.icon(
                  onPressed: () => _copier(context, motDePasse, 'Mot de passe'),
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('Copier le mot de passe'),
                ),
                ElevatedButton.icon(
                  onPressed: () => _copier(context, _texteComplet(), 'Tout'),
                  icon: const Icon(Icons.copy_all, size: 18),
                  label: const Text('Copier les deux'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Theme.of(context).colorScheme.onPrimary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Fermer'),
        ),
      ],
    );
  }
}

/// Affiche le dialogue des identifiants créés.
void afficherIdentifiantsCrees(
  BuildContext context, {
  required String nomComplet,
  required String identifiant,
  required String motDePasse,
  String? urlConnexion,
}) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (context) => DialogueIdentifiantsCrees(
      nomComplet: nomComplet,
      identifiant: identifiant,
      motDePasse: motDePasse,
      urlConnexion: urlConnexion,
    ),
  );
}
