import 'package:edulab_backoffice/core/auth/session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('la connexion par identifiant passe par le backend', () async {
    String? identifiantRecu;
    String? motDePasseRecu;
    final authentification = AuthentificationEdulab(
      connexionParIdentifiant: (identifiant, motDePasse) async {
        identifiantRecu = identifiant;
        motDePasseRecu = motDePasse;
        throw const AuthException('Connexion simulée.');
      },
    );

    await expectLater(
      authentification.connecter('EDU-0001', 'mot-de-passe'),
      throwsA(isA<AuthentificationException>()),
    );
    expect(identifiantRecu, 'EDU-0001');
    expect(motDePasseRecu, 'mot-de-passe');
  });

  test('la connexion par téléphone appelle Supabase avec le téléphone', () async {
    String? telephoneRecu;
    String? emailRecu;
    String? motDePasseRecu;
    final authentification = AuthentificationEdulab(
      connexion: ({
        String? email,
        String? phone,
        required String password,
      }) async {
        emailRecu = email;
        telephoneRecu = phone;
        motDePasseRecu = password;
        throw const AuthException('Connexion simulée.');
      },
    );

    await expectLater(
      authentification.connecter('+22890123456', 'mot-de-passe'),
      throwsA(isA<AuthentificationException>()),
    );
    expect(emailRecu, isNull);
    expect(telephoneRecu, '+22890123456');
    expect(motDePasseRecu, 'mot-de-passe');
  });
}
