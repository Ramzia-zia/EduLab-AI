/// Connexion Supabase vue de l'application (interface, pour pouvoir la remplacer dans les tests).
abstract interface class DepotSession {
  String? get jeton;
  bool get doitChangerMotDePasse;
  Future<void> connecter(String identifiant, String motDePasse);
  Future<void> deconnecter();
}
