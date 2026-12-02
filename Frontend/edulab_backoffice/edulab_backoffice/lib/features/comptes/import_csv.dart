// L'e-mail est facultatif; seul le CSV des enseignants accepte telephone.
import '../../core/donnees/modeles_provisoires.dart';

class LigneRefusee {
  const LigneRefusee({required this.ligne, required this.code});
  final int ligne;
  final String code;
}

class AnalyseCsv {
  const AnalyseCsv({required this.valides, required this.refusees, this.entete_invalide = false});
  final List<Compte> valides;
  final List<LigneRefusee> refusees;
  final bool entete_invalide;
}

const entete_csv_base = ['nom', 'role', 'classe'];
const entete_csv_eleves = [...entete_csv_base, 'email'];
const entete_csv_enseignants_sans_telephone = [
  ...entete_csv_base,
  'email',
];
const entete_csv_enseignants_sans_email = entete_csv_base;
const entete_csv_enseignants_telephone_sans_email = [
  ...entete_csv_base,
  'telephone',
];
const entete_csv_enseignants = [
  ...entete_csv_base,
  'email',
  'telephone',
];

AnalyseCsv analyserCsv(String contenu, {String role_compte = 'eleve'}) {
  final entetesAcceptees = role_compte == 'enseignant'
      ? [
          entete_csv_enseignants_sans_email,
          entete_csv_enseignants_sans_telephone,
          entete_csv_enseignants_telephone_sans_email,
          entete_csv_enseignants,
        ]
      : [entete_csv_base, entete_csv_eleves];
  final lignes = contenu
      .replaceAll('\r\n', '\n')
      .split('\n')
      .map((l) => l.trim())
      .toList();
  while (lignes.isNotEmpty && lignes.last.isEmpty) {
    lignes.removeLast();
  }
  if (lignes.isEmpty) {
    return const AnalyseCsv(valides: [], refusees: [], entete_invalide: true);
  }
  final entete = lignes.first
      .replaceFirst('﻿', '')
      .split(',')
      .map((c) => c.trim().toLowerCase())
      .toList();
  final enteteValide = entetesAcceptees.any(
    (attendue) =>
        entete.length == attendue.length &&
        List.generate(attendue.length, (i) => entete[i] == attendue[i])
            .every((b) => b),
  );
  if (!enteteValide) {
    return const AnalyseCsv(valides: [], refusees: [], entete_invalide: true);
  }
  final valides = <Compte>[];
  final refusees = <LigneRefusee>[];
  final emails = <String>{};
  for (var i = 1; i < lignes.length; i++) {
    final numero = i + 1;
    final colonnes = lignes[i].split(',').map((c) => c.trim()).toList();
    if (colonnes.length != entete.length) {
      refusees.add(LigneRefusee(ligne: numero, code: 'donnees_invalides'));
      continue;
    }
    final nom = colonnes[0];
    final role = colonnes[1].toLowerCase();
    final classe = colonnes[2];
    final colonneEmail = entete.indexOf('email');
    final email =
        colonneEmail < 0 ? '' : colonnes[colonneEmail].toLowerCase();
    final colonneTelephone = entete.indexOf('telephone');
    final telephone = colonneTelephone < 0 ? '' : colonnes[colonneTelephone];
    final roleValide = role == role_compte;
    if (nom.isEmpty ||
        !roleValide ||
        (email.isNotEmpty &&
            !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email))) {
      refusees.add(LigneRefusee(ligne: numero, code: 'donnees_invalides'));
      continue;
    }
    if (telephone.isNotEmpty &&
        !RegExp(r'^\+228[0-9]{8}$').hasMatch(telephone)) {
      refusees.add(LigneRefusee(ligne: numero, code: 'telephone_invalide'));
      continue;
    }
    if (email.isNotEmpty && !emails.add(email)) {
      refusees.add(LigneRefusee(ligne: numero, code: 'conflit'));
      continue;
    }
    valides.add(Compte(
      id: 'import_$numero',
      nom: nom,
      email: email,
      role: role,
      classe: classe.isEmpty ? null : classe,
      telephone: telephone.isEmpty ? null : telephone,
    ));
  }
  return AnalyseCsv(valides: valides, refusees: refusees);
}
