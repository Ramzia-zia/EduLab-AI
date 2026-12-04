import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

const identifiantsLaboratoiresDemo = {
  'focale_lentille',
  'lois_courant',
  'lois_tensions',
  'mesure_intensite',
  'mesure_tension_masse',
  'migration_ions',
  'oscilloscope_tension',
  'osmose_pomme_de_terre',
  'sol_constituants',
  'titrage_acide_base',
};

/// Affiche la simulation statique en mode demonstration (aucune tentative creee).
class IframeDemoLaboratoire extends StatefulWidget {
  const IframeDemoLaboratoire({super.key, required this.experienceId});
  final String experienceId;

  @override
  State<IframeDemoLaboratoire> createState() => _IframeDemoLaboratoireState();
}

class _IframeDemoLaboratoireState extends State<IframeDemoLaboratoire> {
  static int _prochainId = 0;
  late final String _viewId;
  web.HTMLIFrameElement? _iframe;

  String get _url =>
      'labos/index.html?demo=1#${Uri.encodeComponent(widget.experienceId)}';

  @override
  void initState() {
    super.initState();
    _viewId = 'demo-labo-iframe-${_prochainId++}';
    ui_web.platformViewRegistry.registerViewFactory(_viewId, (int viewId) {
      final iframe =
          web.document.createElement('iframe') as web.HTMLIFrameElement;
      iframe.src = identifiantsLaboratoiresDemo.contains(widget.experienceId)
          ? _url
          : 'about:blank';
      iframe.title = 'Démonstration ${widget.experienceId}';
      iframe.style.display = 'block';
      iframe.style.border = 'none';
      iframe.style.width = '100%';
      iframe.style.height = '100%';
      iframe.setAttribute('allow', 'fullscreen');
      _iframe = iframe;
      return iframe;
    });
  }

  @override
  void didUpdateWidget(covariant IframeDemoLaboratoire oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.experienceId == widget.experienceId) return;
    _iframe?.src = identifiantsLaboratoiresDemo.contains(widget.experienceId)
        ? _url
        : 'about:blank';
  }

  @override
  Widget build(BuildContext context) {
    if (!identifiantsLaboratoiresDemo.contains(widget.experienceId)) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Cette simulation n’est pas disponible en démonstration.'),
        ),
      );
    }
    return HtmlElementView(viewType: _viewId);
  }
}
