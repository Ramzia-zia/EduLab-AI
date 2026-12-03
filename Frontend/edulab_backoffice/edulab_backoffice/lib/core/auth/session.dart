import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

/// Rôles du contrat v0.4.
enum Role { enseignant, etablissement, ministere }

extension InfoRole on Role {
  String get prefixe => name;

  String get libelle {
    switch (this) {
      case Role.enseignant:
        return 'Enseignant';
      case Role.etablissement:
        return 'Responsable d\'établissement';
      case Role.ministere:
        return 'Ministère';
    }
  }

  String get accueil {
    switch (this) {
      case Role.etablissement:
        return '/etablissement/mon_etablissement';
      default:
        return '/$name/tableau_de_bord';
    }
  }
}

class Session {
  const Session({
    required this.nom,
    required this.email,
    required this.role,
    required this.jeton,
    required this.identifiantSaisi,
    this.etablissementNom,
    this.etablissementActif,
    this.doitChangerMotDePasse = false,
  });
  final String nom;
  final String email;
  final Role role;
  final String jeton;
  final String identifiantSaisi;
  final String? etablissementNom;
  final bool? etablissementActif;
  final bool doitChangerMotDePasse;

  String get initiales {
    final mots = nom.split(' ').where((m) => m.isNotEmpty).toList();
    if (mots.isEmpty) return '?';
    if (mots.length == 1) {
      return mots.first
          .substring(0, mots.first.length < 2 ? 1 : 2)
          .toUpperCase();
    }
    return (mots[0][0] + mots[1][0]).toUpperCase();
  }
}

class SessionNotifier extends Notifier<Session?> {
  @override
  Session? build() => null;

  void connecter(Session session) => state = session;

  /// Remplace le jeton courant après un mot de passe accepté.
  ///
  /// Le nouveau mot de passe peut invalider l'ancien jeton : on ouvre donc
  /// une session neuve avant de quitter l'écran.
  Future<void> changerMotDePasseInitial(
    String nouveauMotDePasse,
    AuthentificationEdulab authentification,
  ) async {
    final session = state;
    if (session == null || session.identifiantSaisi.isEmpty) {
      throw const AuthentificationException(
        'La session a expiré. Reconnectez-vous.',
      );
    }
    state = await authentification.changerMotDePasseInitial(
      session.identifiantSaisi,
      nouveauMotDePasse,
    );
  }

  Future<void> deconnecter() async {
    await Supabase.instance.client.auth.signOut();
    state = null;
  }
}

final sessionProvider =
    NotifierProvider<SessionNotifier, Session?>(SessionNotifier.new);

final authentificationProvider =
    Provider<AuthentificationEdulab>((ref) => AuthentificationEdulab());

class AuthentificationEdulab {
  AuthentificationEdulab({
    http.Client? client,
    ConnexionSupabase? connexion,
    ConnexionParIdentifiant? connexionParIdentifiant,
    String? Function()? lireJeton,
    String? urlApi,
  })  : _client = client ?? http.Client(),
        _connexion = connexion ?? _connexionReelle,
        _lireJeton = lireJeton ?? _jetonSessionCourante,
        _urlApi = urlApi ?? _urlApiEnvironnement {
    _connexionParIdentifiant =
        connexionParIdentifiant ?? _connexionParIdentifiantReelle;
  }

  final http.Client _client;
  final ConnexionSupabase _connexion;
  final String? Function() _lireJeton;
  final String _urlApi;
  late final ConnexionParIdentifiant _connexionParIdentifiant;

  Future<Session> connecter(String identifiant, String motDePasse) async {
    final saisie = identifiant.trim();
    final AuthResponse reponseConnexion;
    try {
      if (saisie.startsWith('+')) {
        if (!_telephoneE164.hasMatch(saisie)) {
          throw const AuthentificationException(
            'Le numéro doit être au format +228 suivi de 8 chiffres.',
          );
        }
        reponseConnexion =
            await _connexion(phone: saisie, password: motDePasse);
      } else {
        if (saisie.contains('@')) {
          reponseConnexion =
              await _connexion(email: saisie, password: motDePasse);
        } else {
          reponseConnexion =
              await _connexionParIdentifiant(saisie, motDePasse);
        }
      }
    } on AuthRetryableFetchException {
      throw const AuthentificationException('Supabase ne répond pas.');
    } on AuthException {
      throw const AuthentificationException(
        'Identifiant, e-mail, téléphone ou mot de passe incorrect.',
      );
    }

    final jeton = reponseConnexion.session?.accessToken;
    if (jeton == null) {
      throw const AuthentificationException('Aucune session Supabase reçue.');
    }

    if (_urlApi.trim().isEmpty) {
      await Supabase.instance.client.auth.signOut();
      throw const AuthentificationException('URL_API n’est pas configurée.');
    }

    try {
      final uri = Uri.parse('${_urlApi.replaceFirst(RegExp(r'/+$'), '')}/moi');
      final response = await _client.get(uri, headers: {
        'Authorization': 'Bearer $jeton'
      }).timeout(const Duration(seconds: 45));
      final body = jsonDecode(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = body is Map<String, dynamic>
            ? body['message'] as String? ?? 'Profil non autorisé.'
            : 'Profil non autorisé.';
        throw AuthentificationException(message);
      }
      if (body is! Map<String, dynamic>) {
        throw const AuthentificationException('Réponse de profil invalide.');
      }
      final role = Role.values.where((r) => r.name == body['role']);
      if (role.isEmpty) {
        throw const AuthentificationException(
          'Ce rôle ne dispose pas encore d’un accès au back-office.',
        );
      }
      final doitChangerMotDePasse =
          reponseConnexion.user?.appMetadata['doit_changer_mot_de_passe'] == true ||
              body['doit_changer_mot_de_passe'] == true;
      return Session(
        nom: body['nom'] as String,
        email: reponseConnexion.user?.email ?? saisie,
        role: role.single,
        jeton: jeton,
        identifiantSaisi: saisie,
        etablissementNom: body['etablissement_nom'] as String?,
        etablissementActif: body['etablissement_actif'] as bool?,
        doitChangerMotDePasse: doitChangerMotDePasse,
      );
    } on AuthentificationException {
      await Supabase.instance.client.auth.signOut();
      rethrow;
    } on http.ClientException {
      await Supabase.instance.client.auth.signOut();
      throw const AuthentificationException(
          'Impossible de joindre le serveur EduLab.');
    } on TimeoutException {
      await Supabase.instance.client.auth.signOut();
      throw const AuthentificationException(
            'Le serveur se réveille, patiente quelques secondes puis réessaie.');
    } on FormatException {
      await Supabase.instance.client.auth.signOut();
      throw const AuthentificationException(
          'Le serveur EduLab a renvoyé une réponse invalide.');
    }
  }

  Future<void> deconnecter() => Supabase.instance.client.auth.signOut();

  Future<Session> changerMotDePasseInitial(
    String identifiant,
    String nouveauMotDePasse,
  ) async {
    if (_urlApi.trim().isEmpty) {
      throw const AuthentificationException('URL_API n’est pas configurée.');
    }
    final jeton = _lireJeton();
    if (jeton == null) {
      throw const AuthentificationException(
          'La session a expiré. Reconnectez-vous.');
    }
    try {
      final response = await _client
          .post(
            Uri.parse(
                '${_urlApi.replaceFirst(RegExp(r'/+$'), '')}/mot-de-passe/initial'),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $jeton',
            },
            body: jsonEncode({'nouveau_mot_de_passe': nouveauMotDePasse}),
          )
          .timeout(const Duration(seconds: 45));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final body = jsonDecode(response.body);
        final message = body is Map<String, dynamic>
            ? body['message'] as String? ??
                'Impossible de changer le mot de passe.'
            : 'Impossible de changer le mot de passe.';
        throw AuthentificationException(message);
      }
    } on AuthentificationException {
      rethrow;
    } on http.ClientException {
      throw const AuthentificationException(
          'Impossible de joindre le serveur EduLab.');
    } on TimeoutException {
      throw const AuthentificationException(
          'Le serveur se réveille, patiente quelques secondes puis réessaie.');
    } on FormatException {
      throw const AuthentificationException(
          'Le serveur EduLab a renvoyé une réponse invalide.');
    }
    return connecter(identifiant, nouveauMotDePasse);
  }

  static const _urlApiEnvironnement = String.fromEnvironment('URL_API');

  static String? _jetonSessionCourante() =>
      Supabase.instance.client.auth.currentSession?.accessToken;

  static final _telephoneE164 = RegExp(r'^\+228[0-9]{8}$');

  static Future<AuthResponse> _connexionReelle({
    String? email,
    String? phone,
    required String password,
  }) =>
      Supabase.instance.client.auth.signInWithPassword(
        email: email,
        phone: phone,
        password: password,
      );

  Future<AuthResponse> _connexionParIdentifiantReelle(
    String identifiant,
    String motDePasse,
  ) async {
    if (_urlApi.trim().isEmpty) {
      throw const AuthentificationException('URL_API n’est pas configurée.');
    }
    try {
      final response = await _client
          .post(
            Uri.parse(
                '${_urlApi.replaceFirst(RegExp(r'/+$'), '')}/connexion/identifiant'),
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'identifiant': identifiant,
              'mot_de_passe': motDePasse,
            }),
          )
          .timeout(const Duration(seconds: 45));
      final body = jsonDecode(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = body is Map<String, dynamic>
            ? body['message'] as String? ??
                'Identifiant ou mot de passe incorrect.'
            : 'Identifiant ou mot de passe incorrect.';
        throw AuthentificationException(message);
      }
      final jetonRenouvellement = body is Map<String, dynamic>
          ? body['jeton_renouvellement'] as String?
          : null;
      if (jetonRenouvellement == null || jetonRenouvellement.isEmpty) {
        throw const AuthentificationException(
            'Réponse de connexion invalide.');
      }
      return await Supabase.instance.client.auth.setSession(jetonRenouvellement);
    } on AuthentificationException {
      rethrow;
    } on AuthRetryableFetchException {
      throw const AuthentificationException('Supabase ne répond pas.');
    } on http.ClientException {
      throw const AuthentificationException(
          'Impossible de joindre le serveur EduLab.');
    } on TimeoutException {
      throw const AuthentificationException(
          'Le serveur se réveille, patiente quelques secondes puis réessaie.');
    } on FormatException {
      throw const AuthentificationException(
          'Le serveur EduLab a renvoyé une réponse invalide.');
    }
  }
}

typedef ConnexionSupabase = Future<AuthResponse> Function({
  String? email,
  String? phone,
  required String password,
});
typedef ConnexionParIdentifiant = Future<AuthResponse> Function(
  String identifiant,
  String motDePasse,
);

class AuthentificationException implements Exception {
  const AuthentificationException(this.message);
  final String message;

  @override
  String toString() => message;
}
