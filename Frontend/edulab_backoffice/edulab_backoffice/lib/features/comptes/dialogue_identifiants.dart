import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/donnees/modeles_provisoires.dart';
import '../../core/theme/theme.dart';

Future<void> afficherIdentifiants(
  BuildContext context,
  List<IdentifiantsCompte> comptes, {
  List<String> echecs = const [],
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _DialogueIdentifiants(comptes: comptes, echecs: echecs),
  );
}

class _DialogueIdentifiants extends StatelessWidget {
  const _DialogueIdentifiants({required this.comptes, required this.echecs});

  final List<IdentifiantsCompte> comptes;
  final List<String> echecs;

  @override
  Widget build(BuildContext context) {
    final hauteur = MediaQuery.sizeOf(context).height * 0.65;
    return AlertDialog(
      title: const Text('Identifiants provisoires'),
      content: SizedBox(
        width: 480,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: hauteur),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Communiquez ces mots de passe une seule fois. Chaque personne devra le changer à sa première connexion.',
                ),
                for (final compte in comptes) ...[
                  const SizedBox(height: Espace.s),
                  Container(
                    padding: const EdgeInsets.all(Espace.s),
                    decoration: BoxDecoration(
                      color: Couleurs.carte,
                      borderRadius: BorderRadius.circular(Rayon.carte),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(compte.nom,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        SelectableText('Identifiant : ${compte.identifiant}'),
                        if (compte.email.isNotEmpty)
                          SelectableText(compte.email),
                        if (compte.telephone != null)
                          SelectableText('Téléphone : ${compte.telephone}'),
                        const SizedBox(height: Espace.xs),
                        Row(
                          children: [
                            Expanded(
                              child: SelectableText(
                                compte.mot_de_passe_provisoire,
                                style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontWeight: FontWeight.w700),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Copier le mot de passe provisoire',
                              onPressed: () async {
                                await Clipboard.setData(ClipboardData(
                                    text: compte.mot_de_passe_provisoire));
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Mot de passe copié.'),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(Icons.copy_outlined),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                if (echecs.isNotEmpty) ...[
                  const SizedBox(height: Espace.s),
                  const Text(
                    'Certaines lignes n’ont pas été créées :',
                    style: TextStyle(
                        color: Couleurs.rouge, fontWeight: FontWeight.w700),
                  ),
                  for (final echec in echecs)
                    Padding(
                      padding: const EdgeInsets.only(top: Espace.xs / 2),
                      child: Text(echec),
                    ),
                ],
              ],
            ),
          ),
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
