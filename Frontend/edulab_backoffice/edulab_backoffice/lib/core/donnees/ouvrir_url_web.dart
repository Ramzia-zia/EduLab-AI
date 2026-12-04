import 'package:web/web.dart' as web;

void ouvrirUrlExterne(String url) {
  web.window.open(url, '_blank', 'noopener,noreferrer');
}
