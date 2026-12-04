import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_provisoire/modeles.dart';
import '../../core/fournisseurs.dart';
import '../connexion/etat_session.dart';

const int longueurMaxMessage = 2000;
const int longueurMaxTitreMessage = 200;

final nonLusMessagesProvider = FutureProvider.autoDispose<int>((ref) async {
  final profil = ref.watch(sessionProvider).valueOrNull;
  if (profil == null) return 0;
  return ref.watch(apiProvider).nonLusMessages();
});

class EnseignantDestinataire {
  const EnseignantDestinataire({
    required this.id,
    required this.nomComplet,
    required this.classesNoms,
  });

  final String id;
  final String nomComplet;
  final List<String> classesNoms;

  String get libelle => classesNoms.isEmpty
      ? nomComplet
      : '$nomComplet (${classesNoms.join(', ')})';
}

List<EnseignantDestinataire> regrouperEnseignants(
    List<EnseignantEleve> entree) {
  final parId = <String, _AccumulateurEnseignant>{};
  for (final e in entree) {
    final acc = parId.putIfAbsent(
      e.id,
      () => _AccumulateurEnseignant(e.nomComplet),
    );
    if (e.classeNom.isNotEmpty && !acc.classes.contains(e.classeNom)) {
      acc.classes.add(e.classeNom);
    }
  }
  final resultat = [
    for (final item in parId.entries)
      EnseignantDestinataire(
        id: item.key,
        nomComplet: item.value.nom,
        classesNoms: item.value.classes,
      ),
  ]..sort((a, b) =>
      a.nomComplet.toLowerCase().compareTo(b.nomComplet.toLowerCase()));
  return resultat;
}

class _AccumulateurEnseignant {
  _AccumulateurEnseignant(this.nom);
  final String nom;
  final List<String> classes = [];
}
