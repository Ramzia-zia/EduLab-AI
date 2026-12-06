import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/donnees/depot.dart';
import '../../core/donnees/modeles_provisoires.dart';
import '../../core/donnees/ouvrir_url_stub.dart'
    if (dart.library.js_interop) '../../core/donnees/ouvrir_url_web.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/cartes.dart';
import '../../core/widgets/etat.dart';

const _extensionsAutorisees = [
  'pdf',
  'png',
  'jpg',
  'jpeg',
  'webp',
  'doc',
  'docx',
  'ppt',
  'pptx',
];

/// Widget d'erreur personnalisé avec message simple et code technique en gris.
class _MessageErreurCours extends StatelessWidget {
  const _MessageErreurCours({required this.erreur, required this.surReessayer});
  final Object erreur;
  final VoidCallback surReessayer;

  @override
  Widget build(BuildContext context) {
    final messageSimple = erreur is StateError
        ? (erreur as StateError).message
        : 'Impossible de charger vos cours.';
    final codeTechnique = erreur.toString();
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Espace.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline,
                size: Espace.xl, color: Couleurs.rouge),
            const SizedBox(height: Espace.s),
            Text(messageSimple,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, color: Couleurs.texte)),
            const SizedBox(height: Espace.xs),
            Text(codeTechnique,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 12,
                    color: Couleurs.texteDiscret,
                    fontFamily: 'monospace')),
            const SizedBox(height: Espace.s),
            ElevatedButton(
                onPressed: surReessayer, child: const Text('Reessayer')),
          ],
        ),
      ),
    );
  }
}

class EcranCoursEnseignant extends ConsumerStatefulWidget {
  const EcranCoursEnseignant({super.key});

  @override
  ConsumerState<EcranCoursEnseignant> createState() =>
      _EcranCoursEnseignantState();
}

class _EcranCoursEnseignantState extends ConsumerState<EcranCoursEnseignant> {
  String _filtreType = 'tout'; // tout | cours | exercice
  String? _filtreDossierId; // null = tous, '__racine__' = sans dossier
  String? _filtreClasseId;
  bool _actionEnCours = false;
  String? _statutTeleversement;
  double? _progressionTeleversement;
  String? _erreurAction;

  void _rafraichirTout() {
    ref.invalidate(dossiersProvider);
    ref.invalidate(ressourcesProvider);
    ref.invalidate(quotaStockageProvider);
    ref.invalidate(tableauEnseignantProvider);
  }

  Future<void> _creerOuModifierDossier(
    List<DossierPedagogique> dossiers, {
    DossierPedagogique? existant,
  }) async {
    final nomCtrl = TextEditingController(text: existant?.nom ?? '');
    String? parentId = existant?.parentId;
    String? erreurDlg;
    final valide = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDlg) {
          final parentsDisponibles = [
            for (final d in dossiers)
              if (existant == null || d.id != existant.id) d,
          ];
          final parentInitial =
              parentsDisponibles.any((d) => d.id == parentId) ? parentId : null;
          return AlertDialog(
            title: Text(
                existant == null ? 'Nouveau dossier' : 'Modifier le dossier'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: nomCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nom du dossier (ex. Chapitre 1)',
                  ),
                  autofocus: true,
                ),
                const SizedBox(height: Espace.s),
                DropdownButtonFormField<String?>(
                  initialValue: parentInitial,
                  isExpanded: true,
                  decoration:
                      const InputDecoration(labelText: 'Dossier parent'),
                  items: [
                    const DropdownMenuItem<String?>(
                        value: null, child: Text('Racine')),
                    for (final d in parentsDisponibles)
                      DropdownMenuItem<String?>(
                          value: d.id, child: Text(d.nom)),
                  ],
                  onChanged: (v) => setStateDlg(() => parentId = v),
                ),
                if (erreurDlg != null) ...[
                  const SizedBox(height: Espace.xs),
                  Text(erreurDlg!,
                      style: const TextStyle(color: Couleurs.rouge)),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Annuler'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (nomCtrl.text.trim().isEmpty) {
                    setStateDlg(
                        () => erreurDlg = 'Le nom du dossier est obligatoire.');
                    return;
                  }
                  Navigator.of(ctx).pop(true);
                },
                child: const Text('Enregistrer'),
              ),
            ],
          );
        },
      ),
    );
    if (valide != true || !mounted) return;
    setState(() {
      _actionEnCours = true;
      _erreurAction = null;
    });
    try {
      final depot = ref.read(depotProvider);
      if (existant == null) {
        await depot.creerDossier(nom: nomCtrl.text.trim(), parentId: parentId);
      } else {
        await depot.modifierDossier(
          existant.id,
          nom: nomCtrl.text.trim(),
          parentId: parentId,
          effacerParent: parentId == null,
        );
      }
      _rafraichirTout();
    } on Object catch (e) {
      if (mounted) setState(() => _erreurAction = '$e');
    } finally {
      if (mounted) setState(() => _actionEnCours = false);
    }
  }

  Future<void> _supprimerDossier(DossierPedagogique dossier) async {
    final confirme = await _confirmerSuppression(
      'Supprimer le dossier « ${dossier.nom} » ?',
      'Les cours et exercices contenus dans ce dossier resteront conservés à la racine.',
    );
    if (!confirme || !mounted) return;
    setState(() {
      _actionEnCours = true;
      _erreurAction = null;
    });
    try {
      await ref.read(depotProvider).supprimerDossier(dossier.id);
      if (_filtreDossierId == dossier.id) _filtreDossierId = null;
      _rafraichirTout();
    } on Object catch (e) {
      if (mounted) setState(() => _erreurAction = '$e');
    } finally {
      if (mounted) setState(() => _actionEnCours = false);
    }
  }

  Future<void> _creerOuModifierRessource({
    required List<ClasseResume> classes,
    required List<DossierPedagogique> dossiers,
    required List<ExperienceCatalogue> experiences,
    RessourcePedagogique? existante,
    String typeParDefaut = 'cours',
  }) async {
    String type = existante?.type ?? typeParDefaut;
    final titreCtrl = TextEditingController(text: existante?.titre ?? '');
    final consigneCtrl =
        TextEditingController(text: existante?.consigne ?? '');
    String? dossierId = existante?.dossierId;
    String? experienceId = existante?.experienceId;
    DateTime? dateLimite = existante?.dateLimite;
    final classesChoisies = <String>{
      if (existante != null)
        for (final c in existante.classes) c.id
      else if (classes.length == 1)
        classes.first.id,
    };

    String? erreurDlg;
    final valide = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDlg) {
          final dossierInitial =
              dossiers.any((d) => d.id == dossierId) ? dossierId : null;
          final expInitiale =
              experiences.any((e) => e.id == experienceId) ? experienceId : null;
          return AlertDialog(
            title: Text(existante == null
                ? 'Nouveau cours ou exercice'
                : 'Modifier « ${existante.titre} »'),
            content: SizedBox(
              width: 540,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (existante == null)
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'cours', label: Text('Cours')),
                          ButtonSegment(
                              value: 'exercice', label: Text('Exercice')),
                        ],
                        selected: {type},
                        onSelectionChanged: (sel) =>
                            setStateDlg(() => type = sel.first),
                      ),
                    const SizedBox(height: Espace.s),
                    TextField(
                      controller: titreCtrl,
                      decoration: const InputDecoration(labelText: 'Titre'),
                    ),
                    const SizedBox(height: Espace.s),
                    DropdownButtonFormField<String?>(
                      initialValue: dossierInitial,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Dossier'),
                      items: [
                        const DropdownMenuItem<String?>(
                            value: null, child: Text('Aucun dossier (racine)')),
                        for (final d in dossiers)
                          DropdownMenuItem<String?>(
                              value: d.id, child: Text(d.nom)),
                      ],
                      onChanged: (v) => setStateDlg(() => dossierId = v),
                    ),
                    const SizedBox(height: Espace.s),
                    TextField(
                      controller: consigneCtrl,
                      minLines: 2,
                      maxLines: 5,
                      decoration: InputDecoration(
                        labelText: type == 'exercice'
                            ? 'Consigne de l’exercice'
                            : 'Description (facultative)',
                      ),
                    ),
                    if (type == 'exercice') ...[
                      const SizedBox(height: Espace.s),
                      DropdownButtonFormField<String?>(
                        initialValue: expInitiale,
                        isExpanded: true,
                        decoration: const InputDecoration(
                            labelText: 'Simulation associée (facultative)'),
                        items: [
                          const DropdownMenuItem<String?>(
                              value: null, child: Text('Aucune simulation')),
                          for (final exp in experiences)
                            DropdownMenuItem<String?>(
                                value: exp.id, child: Text(exp.titre)),
                        ],
                        onChanged: (v) => setStateDlg(() => experienceId = v),
                      ),
                      const SizedBox(height: Espace.s),
                      Wrap(
                        spacing: Espace.xs,
                        runSpacing: Espace.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(dateLimite == null
                              ? 'Date limite : aucune'
                              : 'Date limite : ${_formaterDate(dateLimite!)}'),
                          TextButton(
                            onPressed: () async {
                              final choisi = await showDatePicker(
                                context: ctx,
                                initialDate: dateLimite ?? DateTime.now(),
                                firstDate: DateTime(2025),
                                lastDate: DateTime(2032),
                              );
                              if (choisi != null) {
                                setStateDlg(() => dateLimite = DateTime.utc(
                                    choisi.year,
                                    choisi.month,
                                    choisi.day,
                                    23,
                                    59));
                              }
                            },
                            child: const Text('Choisir une date'),
                          ),
                          if (dateLimite != null)
                            IconButton(
                              tooltip: 'Effacer la date',
                              onPressed: () =>
                                  setStateDlg(() => dateLimite = null),
                              icon: const Icon(Icons.clear),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: Espace.s),
                    const Text('Classes destinataires',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: Espace.xs),
                    if (classes.isEmpty)
                      const Text(
                        'Aucune classe ne vous est rattachée.',
                        style: TextStyle(color: Couleurs.texteDiscret),
                      )
                    else
                      Wrap(
                        spacing: Espace.xs,
                        runSpacing: Espace.xs,
                        children: [
                          for (final c in classes)
                            FilterChip(
                              label: Text(c.nom),
                              selected: classesChoisies.contains(c.id),
                              onSelected: (sel) => setStateDlg(() {
                                if (sel) {
                                  classesChoisies.add(c.id);
                                } else {
                                  classesChoisies.remove(c.id);
                                }
                              }),
                            ),
                        ],
                      ),
                    if (erreurDlg != null) ...[
                      const SizedBox(height: Espace.xs),
                      Text(erreurDlg!,
                          style: const TextStyle(color: Couleurs.rouge)),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Annuler'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (titreCtrl.text.trim().isEmpty) {
                    setStateDlg(() => erreurDlg = 'Le titre est obligatoire.');
                    return;
                  }
                  Navigator.of(ctx).pop(true);
                },
                child: const Text('Enregistrer'),
              ),
            ],
          );
        },
      ),
    );

    if (valide != true || !mounted) return;
    setState(() {
      _actionEnCours = true;
      _erreurAction = null;
    });
    try {
      final depot = ref.read(depotProvider);
      if (existante == null) {
        await depot.creerRessource(
          type: type,
          titre: titreCtrl.text.trim(),
          consigne: consigneCtrl.text.trim(),
          dateLimite: type == 'exercice' ? dateLimite : null,
          dossierId: dossierId,
          experienceId: type == 'exercice' ? experienceId : null,
          classeIds: classesChoisies.toList(),
        );
      } else {
        await depot.modifierRessource(
          existante.id,
          titre: titreCtrl.text.trim(),
          consigne: consigneCtrl.text.trim(),
          effacerConsigne: consigneCtrl.text.trim().isEmpty,
          dateLimite: type == 'exercice' ? dateLimite : null,
          effacerDateLimite: type == 'exercice' && dateLimite == null,
          dossierId: dossierId,
          effacerDossier: dossierId == null,
          experienceId: type == 'exercice' ? experienceId : null,
          effacerExperience: type == 'exercice' && experienceId == null,
          classeIds: classesChoisies.toList(),
        );
      }
      _rafraichirTout();
    } on Object catch (e) {
      if (mounted) setState(() => _erreurAction = '$e');
    } finally {
      if (mounted) setState(() => _actionEnCours = false);
    }
  }

  Future<void> _supprimerRessource(RessourcePedagogique r) async {
    final confirme = await _confirmerSuppression(
      'Supprimer « ${r.titre} » ?',
      'Tous les fichiers joints associés seront définitivement supprimés.',
    );
    if (!confirme || !mounted) return;
    setState(() {
      _actionEnCours = true;
      _erreurAction = null;
    });
    try {
      await ref.read(depotProvider).supprimerRessource(r.id);
      _rafraichirTout();
    } on Object catch (e) {
      if (mounted) setState(() => _erreurAction = '$e');
    } finally {
      if (mounted) setState(() => _actionEnCours = false);
    }
  }

  Future<void> _televerserFichiers(RessourcePedagogique ressource) async {
    final selection = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      withData: true,
      type: FileType.custom,
      allowedExtensions: _extensionsAutorisees,
    );
    if (selection == null || selection.files.isEmpty || !mounted) return;

    final fichiers = selection.files;
    setState(() {
      _actionEnCours = true;
      _erreurAction = null;
      _progressionTeleversement = 0;
    });

    final depot = ref.read(depotProvider);
    final erreurs = <String>[];
    for (var i = 0; i < fichiers.length; i++) {
      final fichier = fichiers[i];
      if (mounted) {
        setState(() {
          _statutTeleversement =
              'Envoi ${i + 1}/${fichiers.length} : ${fichier.name}';
          _progressionTeleversement = i / fichiers.length;
        });
      }
      final octets = fichier.bytes;
      if (octets == null || octets.isEmpty) {
        erreurs.add('${fichier.name} : fichier illisible ou vide.');
        continue;
      }
      if (octets.length > 10 * 1024 * 1024) {
        erreurs.add('${fichier.name} : dépasse la limite de 10 Mo.');
        continue;
      }
      try {
        await depot.televerserFichier(
          ressource.id,
          nomFichier: fichier.name,
          octets: octets,
        );
      } on Object catch (e) {
        erreurs.add('${fichier.name} : $e');
      }
    }

    if (!mounted) return;
    setState(() {
      _actionEnCours = false;
      _statutTeleversement = null;
      _progressionTeleversement = null;
      if (erreurs.isNotEmpty) {
        _erreurAction = erreurs.join('\n');
      }
    });
    _rafraichirTout();
  }

  Future<void> _ouvrirFichier(FichierRessource f) async {
    setState(() => _erreurAction = null);
    try {
      final signe = await ref.read(depotProvider).urlSigneeFichier(f.id);
      ouvrirUrlExterne(signe.url);
    } on Object catch (e) {
      if (mounted) setState(() => _erreurAction = '$e');
    }
  }

  Future<void> _supprimerFichier(FichierRessource f) async {
    final confirme = await _confirmerSuppression(
      'Supprimer le fichier « ${f.nomOriginal} » ?',
      'Le fichier sera retiré du stockage.',
    );
    if (!confirme || !mounted) return;
    setState(() {
      _actionEnCours = true;
      _erreurAction = null;
    });
    try {
      await ref.read(depotProvider).supprimerFichier(f.id);
      _rafraichirTout();
    } on Object catch (e) {
      if (mounted) setState(() => _erreurAction = '$e');
    } finally {
      if (mounted) setState(() => _actionEnCours = false);
    }
  }

  Future<bool> _confirmerSuppression(String titre, String message) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titre),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Couleurs.rouge),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    return res == true;
  }

  @override
  Widget build(BuildContext context) {
    final dossiersAsync = ref.watch(dossiersProvider);
    final ressourcesAsync = ref.watch(ressourcesProvider);
    final classesAsync = ref.watch(classesProvider);
    final quotaAsync = ref.watch(quotaStockageProvider);
    final expsAsync = ref.watch(catalogueExperiencesProvider);

    final classes = classesAsync.valueOrNull ?? const <ClasseResume>[];
    final dossiers = dossiersAsync.valueOrNull ?? const <DossierPedagogique>[];
    final experiences =
        expsAsync.valueOrNull ?? const <ExperienceCatalogue>[];

    // Affichage personnalisé pour les erreurs
    return ressourcesAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: Couleurs.menu),
      ),
      error: (erreur, _) =>
          _MessageErreurCours(erreur: erreur, surReessayer: _rafraichirTout),
      data: (page) {
        final filtrees = [
          for (final r in page.elements)
            if ((_filtreType == 'tout' || r.type == _filtreType) &&
                (_filtreDossierId == null ||
                    (_filtreDossierId == '__racine__'
                        ? r.dossierId == null
                        : r.dossierId == _filtreDossierId)) &&
                (_filtreClasseId == null ||
                    r.classes.any((c) => c.id == _filtreClasseId)))
              r,
        ];

        return PageDefilante(enfants: [
          EnTetePage(
            titre: 'Mes cours',
            sous_titre:
                'Organisez vos cours, vos exercices et vos documents pour chaque classe.',
            droite: Flexible(
              child: Wrap(
                spacing: Espace.xs,
                runSpacing: Espace.xs,
                children: [
                  OutlinedButton.icon(
                    onPressed: _actionEnCours
                        ? null
                        : () => _creerOuModifierDossier(dossiers),
                    icon: const Icon(Icons.create_new_folder_outlined),
                    label: const Text('Nouveau dossier'),
                  ),
                  ElevatedButton.icon(
                    onPressed: _actionEnCours
                        ? null
                        : () => _creerOuModifierRessource(
                              classes: classes,
                            dossiers: dossiers,
                            experiences: experiences,
                            typeParDefaut:
                                _filtreType == 'exercice' ? 'exercice' : 'cours',
                          ),
                  icon: const Icon(Icons.add),
                  label: const Text('Ajouter un cours ou exercice'),
                ),
              ],
            ),
            ),
          ),
          if (_actionEnCours) ...[
            LinearProgressIndicator(value: _progressionTeleversement),
            if (_statutTeleversement != null)
              Text(_statutTeleversement!,
                  style: const TextStyle(color: Couleurs.texteDiscret)),
          ],
          if (_erreurAction != null)
            Container(
              padding: const EdgeInsets.all(Espace.s),
              decoration: BoxDecoration(
                color: Couleurs.rouge.withValues(alpha: 0.08),
                border: Border.all(color: Couleurs.rouge),
                borderRadius: BorderRadius.circular(Rayon.carte),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: Couleurs.rouge),
                  const SizedBox(width: Espace.xs),
                  Expanded(
                    child: Text(_erreurAction!,
                        style: const TextStyle(color: Couleurs.rouge)),
                  ),
                  IconButton(
                    tooltip: 'Fermer',
                    onPressed: () => setState(() => _erreurAction = null),
                    icon: const Icon(Icons.close, color: Couleurs.rouge),
                  ),
                ],
              ),
            ),
          quotaAsync.when(
            data: (q) => _BandeauQuota(quota: q),
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
          Panneau(
            titre: 'Dossiers et filtres',
            enfant: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: Espace.xs,
                  runSpacing: Espace.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ChoiceChip(
                      label: const Text('Tout'),
                      selected: _filtreType == 'tout',
                      onSelected: (_) => setState(() => _filtreType = 'tout'),
                    ),
                    ChoiceChip(
                      label: const Text('Cours'),
                      selected: _filtreType == 'cours',
                      onSelected: (_) => setState(() => _filtreType = 'cours'),
                    ),
                    ChoiceChip(
                      label: const Text('Exercices'),
                      selected: _filtreType == 'exercice',
                      onSelected: (_) =>
                          setState(() => _filtreType = 'exercice'),
                    ),
                    if (classes.isNotEmpty)
                      SizedBox(
                        width: 240,
                        child: DropdownButtonFormField<String?>(
                          initialValue: _filtreClasseId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Filtrer par classe',
                            isDense: true,
                          ),
                          items: [
                            const DropdownMenuItem<String?>(
                                value: null, child: Text('Toutes les classes')),
                            for (final c in classes)
                              DropdownMenuItem<String?>(
                                  value: c.id, child: Text(c.nom)),
                          ],
                          onChanged: (v) =>
                              setState(() => _filtreClasseId = v),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: Espace.s),
                Wrap(
                  spacing: Espace.xs,
                  runSpacing: Espace.xs,
                  children: [
                    ChoiceChip(
                      label: const Text('Tous les dossiers'),
                      selected: _filtreDossierId == null,
                      onSelected: (_) =>
                          setState(() => _filtreDossierId = null),
                    ),
                    ChoiceChip(
                      label: const Text('Sans dossier'),
                      selected: _filtreDossierId == '__racine__',
                      onSelected: (_) =>
                          setState(() => _filtreDossierId = '__racine__'),
                    ),
                    for (final d in dossiers)
                      InputChip(
                        avatar: const Icon(Icons.folder_outlined, size: 18),
                        label: Text(d.nom),
                        selected: _filtreDossierId == d.id,
                        onSelected: (_) => setState(() =>
                            _filtreDossierId =
                                _filtreDossierId == d.id ? null : d.id),
                        onDeleted: () => _supprimerDossier(d),
                      ),
                  ],
                ),
                if (dossiers.isNotEmpty) ...[
                  const SizedBox(height: Espace.xs),
                  Wrap(
                    spacing: Espace.xs,
                    children: [
                      for (final d in dossiers)
                        TextButton.icon(
                          onPressed: () =>
                              _creerOuModifierDossier(dossiers, existant: d),
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: Text('Renommer / déplacer « ${d.nom} »'),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (filtrees.isEmpty)
            const Panneau(
              enfant: MessageEtat(
                icone: Icons.menu_book_outlined,
                message:
                    'Aucun cours ni exercice ne correspond aux filtres sélectionnés.',
              ),
            )
          else
            for (final r in filtrees)
              _CarteRessource(
                ressource: r,
                experiences: experiences,
                enCours: _actionEnCours,
                surModifier: () => _creerOuModifierRessource(
                  classes: classes,
                  dossiers: dossiers,
                  experiences: experiences,
                  existante: r,
                ),
                surSupprimer: () => _supprimerRessource(r),
                surTeleverser: () => _televerserFichiers(r),
                surOuvrirFichier: _ouvrirFichier,
                surSupprimerFichier: _supprimerFichier,
              ),
        ]);
      },
    );
  }
}

class _BandeauQuota extends StatelessWidget {
  const _BandeauQuota({required this.quota});
  final QuotaStockage quota;

  String _taille(int octets) {
    final mo = octets / (1024 * 1024);
    if (mo >= 1) return '${mo.toStringAsFixed(1)} Mo';
    final ko = octets / 1024;
    return '${ko.toStringAsFixed(0)} ko';
  }

  @override
  Widget build(BuildContext context) {
    final ratio = quota.quotaEnseignantOctets == 0
        ? 0.0
        : (quota.utiliseEnseignantOctets / quota.quotaEnseignantOctets)
            .clamp(0.0, 1.0);
    return Panneau(
      enfant: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  'Stockage personnel : ${_taille(quota.utiliseEnseignantOctets)} / ${_taille(quota.quotaEnseignantOctets)} '
                  '· Établissement : ${_taille(quota.utiliseEtablissementOctets)} / ${_taille(quota.quotaEtablissementOctets)} '
                  '· Max par fichier : ${_taille(quota.tailleMaxFichierOctets)}',
                  style: const TextStyle(color: Couleurs.texteDiscret, fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 2,
                ),
              ),
            ],
          ),
          const SizedBox(height: Espace.xs),
          LinearProgressIndicator(value: ratio),
        ],
      ),
    );
  }
}

class _CarteRessource extends StatelessWidget {
  const _CarteRessource({
    required this.ressource,
    required this.experiences,
    required this.enCours,
    required this.surModifier,
    required this.surSupprimer,
    required this.surTeleverser,
    required this.surOuvrirFichier,
    required this.surSupprimerFichier,
  });

  final RessourcePedagogique ressource;
  final List<ExperienceCatalogue> experiences;
  final bool enCours;
  final VoidCallback surModifier;
  final VoidCallback surSupprimer;
  final VoidCallback surTeleverser;
  final ValueChanged<FichierRessource> surOuvrirFichier;
  final ValueChanged<FichierRessource> surSupprimerFichier;

  @override
  Widget build(BuildContext context) {
    final estExercice = ressource.type == 'exercice';
    final expTitre = ressource.experienceId == null
        ? null
        : experiences
            .where((e) => e.id == ressource.experienceId)
            .map((e) => e.titre)
            .firstOrNull;
    return Panneau(
      titre: ressource.titre,
      droite: Wrap(
        spacing: Espace.xs,
        children: [
          Chip(
            label: Text(estExercice ? 'Exercice' : 'Cours'),
            backgroundColor: estExercice
                ? Couleurs.orange.withValues(alpha: 0.14)
                : Couleurs.vertClair,
          ),
          IconButton(
            tooltip: 'Modifier',
            onPressed: enCours ? null : surModifier,
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: 'Supprimer',
            onPressed: enCours ? null : surSupprimer,
            icon: const Icon(Icons.delete_outline, color: Couleurs.rouge),
          ),
        ],
      ),
      enfant: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: Espace.s,
            runSpacing: Espace.xs,
            children: [
              if (ressource.dossierNom != null)
                Text('Dossier : ${ressource.dossierNom}',
                    style: const TextStyle(color: Couleurs.texteDiscret)),
              if (ressource.dateLimite != null)
                Text('Date limite : ${_formaterDate(ressource.dateLimite!)}',
                    style: const TextStyle(
                        color: Couleurs.orange, fontWeight: FontWeight.w700)),
              if (ressource.experienceId != null)
                Text('Simulation : ${expTitre ?? ressource.experienceId}',
                    style: const TextStyle(
                        color: Couleurs.bleu, fontWeight: FontWeight.w600)),
            ],
          ),
          if (ressource.consigne != null && ressource.consigne!.isNotEmpty) ...[
            const SizedBox(height: Espace.xs),
            Text(ressource.consigne!),
          ],
          const SizedBox(height: Espace.xs),
          Wrap(
            spacing: Espace.xs,
            runSpacing: Espace.xs,
            children: [
              if (ressource.classes.isEmpty)
                const Text('Aucune classe ciblée (brouillon)',
                    style: TextStyle(color: Couleurs.texteDiscret))
              else
                for (final c in ressource.classes)
                  Chip(label: Text(c.nom)),
            ],
          ),
          const Divider(height: Espace.m),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Espace.xs,
            runSpacing: Espace.xs,
            children: [
              const Text('Fichiers joints (PDF, images, Word, PowerPoint)',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              OutlinedButton.icon(
                onPressed: enCours ? null : surTeleverser,
                icon: const Icon(Icons.upload_file_outlined),
                label: const Text('Joindre des fichiers'),
              ),
            ],
          ),
          if (ressource.fichiers.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: Espace.xs),
              child: Text('Aucun fichier joint.',
                  style: TextStyle(color: Couleurs.texteDiscret)),
            )
          else
            LayoutBuilder(
              builder: (context, contraintes) {
                final compact = contraintes.maxWidth < Largeur.compact;
                return Column(
                  children: [
                    for (final f in ressource.fichiers)
                      if (compact)
                        Padding(
                          padding: const EdgeInsets.only(top: Espace.xs),
                          child: Container(
                            padding: const EdgeInsets.all(Espace.xs),
                            decoration: BoxDecoration(
                              color: Couleurs.carte,
                              borderRadius: BorderRadius.circular(Rayon.carte),
                              border: Border.all(color: Couleurs.bordure),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  f.nomOriginal,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  '${(f.tailleOctets / 1024).toStringAsFixed(0)} ko · ${f.typeMime}',
                                  style: const TextStyle(
                                      color: Couleurs.texteDiscret),
                                ),
                                Wrap(
                                  spacing: Espace.xs,
                                  children: [
                                    TextButton.icon(
                                      onPressed: () => surOuvrirFichier(f),
                                      icon: const Icon(Icons.open_in_new,
                                          size: 18),
                                      label: const Text('Ouvrir'),
                                    ),
                                    IconButton(
                                      tooltip: 'Supprimer le fichier',
                                      onPressed: enCours
                                          ? null
                                          : () => surSupprimerFichier(f),
                                      icon: const Icon(Icons.delete_outline,
                                          color: Couleurs.rouge),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading:
                              const Icon(Icons.insert_drive_file_outlined),
                          title: Text(
                            f.nomOriginal,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                              '${(f.tailleOctets / 1024).toStringAsFixed(0)} ko · ${f.typeMime}'),
                          trailing: Wrap(
                            spacing: Espace.xs,
                            children: [
                              TextButton.icon(
                                onPressed: () => surOuvrirFichier(f),
                                icon: const Icon(Icons.open_in_new, size: 18),
                                label: const Text('Ouvrir'),
                              ),
                              IconButton(
                                tooltip: 'Supprimer le fichier',
                                onPressed: enCours
                                    ? null
                                    : () => surSupprimerFichier(f),
                                icon: const Icon(Icons.delete_outline,
                                    color: Couleurs.rouge),
                              ),
                            ],
                          ),
                        ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

String _formaterDate(DateTime date) {
  final d = date.toLocal();
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}
