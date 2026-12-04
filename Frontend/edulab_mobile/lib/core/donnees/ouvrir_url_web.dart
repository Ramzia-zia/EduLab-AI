import 'package:web/web.dart' as web;

/// Ouvre l'URL signée dans un nouvel onglet sans exposer le contexte appelant.
Future<bool> ouvrirUrlExterne(String url) async {
  web.window.open(url, '_blank', 'noopener,noreferrer');
  return true;
}
