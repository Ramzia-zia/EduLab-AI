import '../../core/api_provisoire/modeles.dart';

class DossierCours {
  const DossierCours({
    required this.cle,
    required this.nom,
    required this.ressources,
    required this.estSansDossier,
  });

  final String cle;
  final String nom;
  final List<RessourceEleve> ressources;
  final bool estSansDossier;
}

List<DossierCours> grouperRessourcesParDossier(List<RessourceEleve> ressources) {
  final groupes = <String, List<RessourceEleve>>{};
  final noms = <String, String>{};
  for (final r in ressources) {
    final cle = r.dossierId ?? '__sans_dossier__';
    groupes.putIfAbsent(cle, () => []).add(r);
    if (r.dossierId != null) {
      final nom = r.dossierNom?.trim();
      noms[cle] = (nom != null && nom.isNotEmpty) ? nom : 'Dossier sans nom';
    }
  }

  final clesNommees = [
    for (final cle in groupes.keys)
      if (cle != '__sans_dossier__') cle,
  ]..sort((a, b) => noms[a]!.toLowerCase().compareTo(noms[b]!.toLowerCase()));

  final resultat = <DossierCours>[
    for (final cle in clesNommees)
      DossierCours(
        cle: cle,
        nom: noms[cle]!,
        ressources: groupes[cle]!,
        estSansDossier: false,
      ),
  ];

  final sansDossier = groupes['__sans_dossier__'];
  if (sansDossier != null && sansDossier.isNotEmpty) {
    resultat.add(
      DossierCours(
        cle: '__sans_dossier__',
        nom: 'Autres ressources',
        ressources: sansDossier,
        estSansDossier: true,
      ),
    );
  }
  return resultat;
}

bool estFichierImage(FichierRessourceEleve fichier) =>
    fichier.typeMime.toLowerCase().startsWith('image/');

bool estFichierPdf(FichierRessourceEleve fichier) =>
    fichier.typeMime.toLowerCase() == 'application/pdf';

String libelleTypeFichier(String typeMime) {
  final mime = typeMime.toLowerCase();
  if (mime == 'application/pdf') return 'PDF';
  if (mime.startsWith('image/')) return 'Image';
  if (mime == 'application/msword' ||
      mime.contains('wordprocessingml')) {
    return 'Word';
  }
  if (mime == 'application/vnd.ms-powerpoint' ||
      mime.contains('presentationml')) {
    return 'PowerPoint';
  }
  return 'Document';
}
