import 'package:edulab_backoffice/core/auth/session.dart';
import 'package:edulab_backoffice/core/routes/routeur.dart';
import 'package:flutter_test/flutter_test.dart';

Session _session(Role role, {bool changer = false}) => Session(
      nom: 'Compte',
      email: 'compte@exemple.tg',
      role: role,
      jeton: 'test',
      identifiantSaisi: 'compte',
      doitChangerMotDePasse: changer,
    );

void main() {
  test('le mot de passe obligatoire ne renvoie pas vers une page qui revient', () {
    for (final role in Role.values) {
      final session = _session(role, changer: true);
      expect(
        redirectionSession(session, '/'),
        cheminMotDePasseObligatoire,
      );
      expect(
        redirectionSession(session, cheminMotDePasseObligatoire),
        isNull,
        reason: role.name,
      );
      expect(
        redirectionSession(session, session.role.accueil),
        cheminMotDePasseObligatoire,
        reason: role.name,
      );
    }
  });

  test('ministere et enseignant sans indicateur vont a leur accueil', () {
    final ministere = _session(Role.ministere);
    expect(
      redirectionSession(ministere, '/connexion'),
      '/ministere/tableau_de_bord',
    );
    expect(
      redirectionSession(ministere, '/ministere/tableau_de_bord'),
      isNull,
    );
    expect(
      redirectionSession(ministere, cheminMotDePasseObligatoire),
      '/ministere/tableau_de_bord',
    );

    final enseignant = _session(Role.enseignant);
    expect(
      redirectionSession(enseignant, '/connexion'),
      '/enseignant/tableau_de_bord',
    );
    expect(
      redirectionSession(enseignant, '/enseignant/tableau_de_bord'),
      isNull,
    );

    final etablissement = _session(Role.etablissement);
    expect(
      redirectionSession(etablissement, '/connexion'),
      '/etablissement/mon_etablissement',
    );
    expect(
      redirectionSession(etablissement, '/etablissement/mon_etablissement'),
      isNull,
    );
  });
}
