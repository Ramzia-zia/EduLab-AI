import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/api_provisoire/api.dart';
import '../../core/api_provisoire/modeles.dart';
import 'depot_session.dart';

class SessionSupabase implements DepotSession {
  SessionSupabase(this._auth, this._api);

  final GoTrueClient _auth;
  final ApiEdulab _api;

  @override
  String? get jeton => _auth.currentSession?.accessToken;

  @override
  bool get doitChangerMotDePasse =>
      _auth.currentUser?.appMetadata['doit_changer_mot_de_passe'] == true;

  @override
  Future<void> connecter(String identifiant, String motDePasse) async {
    try {
      final jetonRenouvellement =
          await _api.connecterParIdentifiant(identifiant, motDePasse);
      await _auth.setSession(jetonRenouvellement);
    } on AuthRetryableFetchException {
      throw const ErreurReseau();
    } on AuthException {
      throw const ErreurApi(
        code: 'non_authentifie',
        message: 'Identifiant ou mot de passe incorrect.',
        statutHttp: 401,
      );
    }
  }

  @override
  Future<void> deconnecter() => _auth.signOut();
}
