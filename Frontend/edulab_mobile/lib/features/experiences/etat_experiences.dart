import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_provisoire/modeles.dart';
import '../../core/fournisseurs.dart';

class ExperienceOuverteDetaillee {
  const ExperienceOuverteDetaillee({
    required this.ouverture,
    this.enseignantNom,
  });

  final ExperienceOuverteEleve ouverture;
  final String? enseignantNom;

  String get id => ouverture.id;
  String get experienceId => ouverture.experienceId;
  String get classeId => ouverture.classeId;
  String? get classeNom => ouverture.classeNom;
  String get enseignantId => ouverture.enseignantId;
  String? get titre => ouverture.titre;
  String? get matiere => ouverture.matiere;
  String? get niveau => ouverture.niveau;
  int? get version => ouverture.version;
  DateTime? get ouvertLe => ouverture.ouvertLe;
}

final enseignantsEleveProvider =
    FutureProvider.autoDispose<List<EnseignantEleve>>((ref) {
  return ref.watch(apiProvider).enseignantsEleve();
});

final experiencesOuvertesProvider =
    FutureProvider.autoDispose<List<ExperienceOuverteDetaillee>>((ref) async {
  final api = ref.watch(apiProvider);
  final ouvertes = await api.experiencesOuvertes();
  if (ouvertes.isEmpty) return const [];

  final nomsParEnseignant = <String, String>{};
  try {
    final enseignants = await api.enseignantsEleve();
    for (final e in enseignants) {
      nomsParEnseignant[e.id] = e.nomComplet;
    }
  } on Object {
    // Le nom de l'enseignant affichera « Non disponible » si la liste n'est pas joignable.
  }

  return [
    for (final o in ouvertes)
      ExperienceOuverteDetaillee(
        ouverture: o,
        enseignantNom: nomsParEnseignant[o.enseignantId],
      ),
  ];
});

/// GET /experiences, avec repli sur les résumés déjà téléchargés hors-ligne.
final resumesProvider =
    FutureProvider.autoDispose<List<ExperienceResume>>((ref) async {
  final api = ref.watch(apiProvider);
  final depot = ref.watch(depotLocalProvider);
  try {
    final resumes = await api.experiences();
    final tentatives = await depot.historique();
    try {
      var page = 1;
      while (true) {
        final resultats = await api.tentatives(page: page, taille: 100);
        tentatives.addAll(resultats.elements);
        if (resultats.elements.length < 100) break;
        page++;
      }
    } on ErreurReseau {
      // Le catalogue reste utilisable avec la progression locale en cache.
    }
    final avecProgression = appliquerProgression(resumes, tentatives);
    await depot.sauverResumes(avecProgression);
    return avecProgression;
  } on ErreurReseau {
    final copie = await depot.lireResumes();
    if (copie.isEmpty) rethrow;
    return copie;
  }
});

List<ExperienceResume> appliquerProgression(
  List<ExperienceResume> resumes,
  List<Tentative> tentatives,
) {
  final parExperience = <String, List<Tentative>>{};
  for (final tentative in tentatives) {
    parExperience.putIfAbsent(tentative.experienceId, () => []).add(tentative);
  }
  return [
    for (final resume in resumes)
      ExperienceResume(
        id: resume.id,
        matiere: resume.matiere,
        niveau: resume.niveau,
        titre: resume.titre,
        dureeMin: resume.dureeMin,
        difficulte: resume.difficulte,
        version: resume.version,
        etat: (parExperience[resume.id] ?? const [])
                .any((tentative) => tentative.statut == 'terminee')
            ? 'termine'
            : (parExperience[resume.id] ?? const [])
                    .any((tentative) => tentative.statut == 'en_cours')
                ? 'en_cours'
                : 'a_commencer',
      ),
  ];
}
