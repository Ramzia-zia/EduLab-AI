import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

const bool estApercuPdfSupporte = true;

int _prochainPdfViewId = 0;

Widget construireApercuPdf(String url, String titre) =>
    _ApercuPdfWeb(url: url, titre: titre);

class _ApercuPdfWeb extends StatefulWidget {
  const _ApercuPdfWeb({required this.url, required this.titre});

  final String url;
  final String titre;

  @override
  State<_ApercuPdfWeb> createState() => _ApercuPdfWebState();
}

class _ApercuPdfWebState extends State<_ApercuPdfWeb> {
  late final String _viewId;

  @override
  void initState() {
    super.initState();
    _viewId = 'pdf-apercu-${_prochainPdfViewId++}';
    ui_web.platformViewRegistry.registerViewFactory(_viewId, (int viewId) {
      final iframe =
          web.document.createElement('iframe') as web.HTMLIFrameElement;
      iframe.src = widget.url;
      iframe.title = widget.titre;
      iframe.style.display = 'block';
      iframe.style.border = 'none';
      iframe.style.width = '100%';
      iframe.style.height = '100%';
      return iframe;
    });
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewId);
  }
}
