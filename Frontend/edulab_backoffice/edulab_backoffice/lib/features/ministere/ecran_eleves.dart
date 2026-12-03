import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/donnees/depot.dart';
import '../../core/donnees/modeles_provisoires.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/cartes.dart';
import '../../core/widgets/etat.dart';

class EcranElevesMinistere extends ConsumerStatefulWidget {
  const EcranElevesMinistere({super.key});

  @override
  ConsumerState<EcranElevesMinistere> createState() =>
      _EtatEcranElevesMinistere();
}

class _EtatEcranElevesMinistere extends ConsumerState<EcranElevesMinistere> {
  String _recherche = '';

  Future<void> _ouvrir(EleveRechercheMinistere eleve) async {
    Map<String, dynamic>? donnees;
    Object? erreur;
    try {
      donnees = await ref.read(depotProvider).resultatsEleve(eleve.id);
    } on Object catch (e) {
      erreur = e;
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(eleve.nom),
        content: SizedBox(
          width: 600,
          child: erreur != null
              ? Text('$erreur')
              : _ResultatsEleve(donnees: donnees ?? const {}),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final valeur = _recherche.trim().length < 2
        ? null
        : ref.watch(rechercheElevesMinistereProvider(_recherche.trim()));
    return PageDefilante(enfants: [
      const EnTetePage(
        titre: 'Recherche d’élèves',
        sous_titre: 'Chaque consultation nominative est journalisée.',
      ),
      Panneau(
        titre: 'Rechercher',
        enfant: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              decoration: const InputDecoration(
                labelText: 'Nom de l’élève',
                hintText: 'Saisissez au moins deux caractères',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (valeur) => setState(() => _recherche = valeur.trim()),
            ),
            const SizedBox(height: Espace.s),
            if (_recherche.trim().length < 2)
              const MessageEtat(
                icone: Icons.person_search_outlined,
                message: 'Saisissez au moins deux caractères.',
              )
            else if (valeur == null)
              const SizedBox.shrink()
            else
              EtatAsync<List<EleveRechercheMinistere>>(
                valeur: valeur,
                sur_reessayer: () => ref.invalidate(
                  rechercheElevesMinistereProvider(_recherche.trim()),
                ),
                est_vide: (liste) => liste.isEmpty,
                message_vide: 'Aucun élève trouvé.',
                construire: (liste) => Column(
                  children: [
                    for (var i = 0; i < liste.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(liste[i].nom),
                        subtitle: Text(
                          '${liste[i].identifiant} · ${liste[i].etablissementNom}',
                        ),
                        trailing: Text(
                          liste[i].actif ? 'Actif' : 'Inactif',
                        ),
                        onTap: () => _ouvrir(liste[i]),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    ]);
  }
}

class _ResultatsEleve extends StatelessWidget {
  const _ResultatsEleve({required this.donnees});
  final Map<String, dynamic> donnees;

  @override
  Widget build(BuildContext context) {
    final eleve = donnees['eleve'] as Map<String, dynamic>? ?? const {};
    final tentatives = donnees['tentatives'] as List<dynamic>? ?? const [];
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Identifiant : ${eleve['identifiant'] ?? 'Non disponible'}'),
          Text(
            'Établissement : ${eleve['nom_etablissement'] ?? 'Non disponible'}',
          ),
          const SizedBox(height: Espace.s),
          if (tentatives.isEmpty)
            const Text('Aucune tentative disponible.')
          else
            for (final tentative in tentatives)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  (tentative as Map)['titre_experience']?.toString() ??
                      'Simulation',
                ),
                subtitle: Text(
                  'Score : ${(tentative['score'] as num?)?.toStringAsFixed(1) ?? 'Non disponible'}',
                ),
              ),
        ],
      ),
    );
  }
}
