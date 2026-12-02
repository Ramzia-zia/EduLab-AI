import 'dart:js_interop';

import 'package:web/web.dart' as web;

void telechargerCsv(String contenu, String nomFichier) {
  final blob = web.Blob(
    [contenu.toJS].toJS,
    web.BlobPropertyBag(type: 'text/csv;charset=utf-8'),
  );
  final url = web.URL.createObjectURL(blob);
  final lien = web.document.createElement('a') as web.HTMLAnchorElement
    ..href = url
    ..download = nomFichier;
  lien.click();
  web.URL.revokeObjectURL(url);
}
