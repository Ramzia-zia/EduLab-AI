import 'dart:convert';

import 'package:edulab_backoffice/core/auth/session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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

  test('un mot de passe accepté ouvre une session avec le nouveau secret',
      () async {
    String? autorisation;
    String? emailRecu;
    String? motDePasseRecu;
    final client = MockClient((request) async {
      if (request.url.path == '/mot-de-passe/initial') {
        autorisation = request.headers.entries
            .firstWhere(
                (entree) => entree.key.toLowerCase() == 'authorization')
            .value;
        return http.Response('{"etat":"ok"}', 200);
      }
      if (request.url.path == '/moi') {
        return http.Response(
          jsonEncode({
            'nom': 'Lycée',
            'role': 'etablissement',
            'doit_changer_mot_de_passe': false,
          }),
          200,
        );
      }
      return http.Response('introuvable', 404);
    });
    final authentification = AuthentificationEdulab(
      client: client,
      urlApi: 'https://api.test',
      lireJeton: () => 'ancien-jeton',
      connexion: ({
        String? email,
        String? phone,
        required String password,
      }) async {
        emailRecu = email;
        motDePasseRecu = password;
        return AuthResponse.fromJson({
          'access_token': 'jeton-neuf',
          'token_type': 'bearer',
          'user': {
            'id': 'utilisateur',
            'aud': 'authenticated',
            'email': 'a@b.tg',
            'app_metadata': {'doit_changer_mot_de_passe': false},
            'user_metadata': <String, dynamic>{},
            'created_at': '2026-01-01T00:00:00.000Z',
          },
        });
      },
    );

    final session = await authentification.changerMotDePasseInitial(
      'a@b.tg',
      'mot-de-passe-solide',
    );

    expect(autorisation, 'Bearer ancien-jeton');
    expect(emailRecu, 'a@b.tg');
    expect(motDePasseRecu, 'mot-de-passe-solide');
    expect(session.jeton, 'jeton-neuf');
    expect(session.identifiantSaisi, 'a@b.tg');
    expect(session.doitChangerMotDePasse, isFalse);
  });
}
