import 'package:edulab_backoffice/features/comptes/import_csv.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('accepte un CSV valide et refuse les lignes incorrectes', () {
    const csv = 'nom,role,classe,email\n'
        'Koffi Dossou,eleve,Tle D,koffi@csi.tg\n'
        'Sans Email,eleve,Tle D,pas_un_email\n'
        'Sans adresse,eleve,Tle D,\n'
        'Doublon,eleve,Tle D,koffi@csi.tg\n';
    final a = analyserCsv(csv, role_compte: 'eleve');
    expect(a.entete_invalide, isFalse);
    expect(a.valides.length, 2);
    expect(a.valides.last.email, isEmpty);
    expect(a.refusees.map((l) => l.ligne), [3, 5]);
    expect(a.refusees.first.code, 'donnees_invalides');
    expect(a.refusees.last.code, 'conflit');
  });

  test('accepte les élèves sans colonne ni adresse e-mail', () {
    final a = analyserCsv(
      'nom,role,classe\nAfi,eleve,Tle A',
      role_compte: 'eleve',
    );
    expect(a.entete_invalide, isFalse);
    expect(a.valides.single.email, isEmpty);
  });

  test('refuse un en-tete incorrect', () {
    final a = analyserCsv(
      'nom,role,classe,email,telephone\nA,eleve,,a@b.tg,+22890123456',
      role_compte: 'eleve',
    );
    expect(a.entete_invalide, isTrue);
    expect(a.valides, isEmpty);
  });

  test('accepte un enseignant avec un téléphone E.164', () {
    final a = analyserCsv(
      'nom,role,classe,email,telephone\nMensah Komlan,enseignant,,mensah@csi.tg,+22890123456',
      role_compte: 'enseignant',
    );
    expect(a.entete_invalide, isFalse);
    expect(a.valides.single.telephone, '+22890123456');
  });

  test('accepte un import enseignant sans colonne telephone', () {
    final a = analyserCsv(
      'nom,role,classe,email\nMensah Komlan,enseignant,,mensah@csi.tg',
      role_compte: 'enseignant',
    );
    expect(a.entete_invalide, isFalse);
    expect(a.valides.single.telephone, isNull);
  });

  test('accepte un enseignant sans e-mail avec son téléphone', () {
    final a = analyserCsv(
      'nom,role,classe,telephone\nMensah Komlan,enseignant,,+22890123456',
      role_compte: 'enseignant',
    );
    expect(a.entete_invalide, isFalse);
    expect(a.valides.single.email, isEmpty);
    expect(a.valides.single.telephone, '+22890123456');
  });
}
