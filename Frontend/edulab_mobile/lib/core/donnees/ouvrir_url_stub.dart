/// Sur mobile sans dépendance externe, l'ouverture directe dans le navigateur
/// n'est pas déclenchée automatiquement ; l'écran propose l'aperçu intégré ou la copie du lien.
Future<bool> ouvrirUrlExterne(String url) async => false;
