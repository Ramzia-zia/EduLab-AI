import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/donnees/depot.dart';
import '../../core/donnees/modeles_provisoires.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/cartes.dart';
import '../../core/widgets/etat.dart';
import '../../core/widgets/graphiques.dart';

class EcranDetailEtablissement extends ConsumerStatefulWidget {
  const EcranDetailEtablissement({
    super.key,
    this.etablissementId,
    this.pourSoi = false,
  });
  final String? etablissementId;
  final bool pourSoi;

  @override
  ConsumerState<EcranDetailEtablissement> createState() =>
      _EtatDetailEtablissement();
}

class _EtatDetailEtablissement extends ConsumerState<EcranDetailEtablissement> {
  String section = 'eleves';
  String rechercheEleves = '';
  String rechercheEnseignants = '';
  String? classeId;
  String tri = 'nom';
  String granularity = 'jour';
  int jours = 30;
  int pageEleves = 1;
  bool chargement = false;
  Map<String, dynamic> eleves = const {};
  Map<String, dynamic> enseignants = const {};
  Map<String, dynamic> usage = const {};
  Timer? _recherche;

  @override
  void dispose() {
    _recherche?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => chargerListes());
  }

  void _rechercherEleves(String valeur) {
    rechercheEleves = valeur.trim();
    pageEleves = 1;
    _recherche?.cancel();
    _recherche = Timer(const Duration(milliseconds: 350), chargerListes);
  }

  Future<void> chargerListes() async {
    setState(() => chargement = true);
    try {
      final depot = ref.read(depotProvider);
      if (widget.pourSoi) {
        eleves = await depot.elevesMonEtablissement(
          recherche: rechercheEleves,
          classeId: classeId,
          tri: tri,
          page: pageEleves,
        );
        enseignants = await depot.enseignantsMonEtablissement(
          recherche: rechercheEnseignants,
        );
        usage = await depot.usageMonEtablissement(
          granularity: granularity,
          jours: jours,
        );
      } else {
        final id = widget.etablissementId!;
        eleves = await depot.elevesEtablissement(
          id,
          recherche: rechercheEleves,
          classeId: classeId,
          tri: tri,
          page: pageEleves,
        );
        enseignants = await depot.enseignantsEtablissement(
          id,
          recherche: rechercheEnseignants,
        );
        usage = await depot.usageEtablissement(
          id,
          granularity: granularity,
          jours: jours,
        );
      }
      if (mounted) setState(() {});
    } on Object catch (erreur) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$erreur')),
        );
      }
    } finally {
      if (mounted) setState(() => chargement = false);
    }
  }

  Future<void> modifier(Map<String, dynamic> fiche) async {
    final nom = TextEditingController(text: fiche['nom']?.toString() ?? '');
    final commune =
        TextEditingController(text: fiche['commune']?.toString() ?? '');
    final region =
        TextEditingController(text: fiche['region']?.toString() ?? '');
    final responsable =
        (fiche['responsable'] as Map<String, dynamic>? ?? const {});
    final responsableNom = TextEditingController(
      text: responsable['nom_complet']?.toString() ?? '',
    );
    final email =
        TextEditingController(text: responsable['email']?.toString() ?? '');
    final telephone =
        TextEditingController(text: responsable['telephone']?.toString() ?? '');
    final cle = GlobalKey<FormState>();
    final confirme = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Modifier l’établissement'),
        content: SizedBox(
          width: 520,
          child: Form(
            key: cle,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nom,
                    decoration: const InputDecoration(
                        labelText: 'Nom de l’établissement'),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Nom obligatoire.'
                        : null,
                  ),
                  const SizedBox(height: Espace.s),
                  TextFormField(
                    controller: commune,
                    decoration: const InputDecoration(labelText: 'Commune'),
                  ),
                  const SizedBox(height: Espace.s),
                  TextFormField(
                    controller: region,
                    decoration: const InputDecoration(labelText: 'Région'),
                  ),
                  const SizedBox(height: Espace.s),
                  TextFormField(
                    controller: responsableNom,
                    decoration:
                        const InputDecoration(labelText: 'Nom du responsable'),
                  ),
                  const SizedBox(height: Espace.s),
                  TextFormField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                        labelText: 'E-mail du responsable'),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim())
                          ? null
                          : 'Saisissez une adresse e-mail valide, par exemple nom@domaine.tg.';
                    },
                  ),
                  const SizedBox(height: Espace.s),
                  TextFormField(
                    controller: telephone,
                    decoration: const InputDecoration(
                      labelText: 'Téléphone du responsable',
                      hintText: '+228XXXXXXXX',
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      return RegExp(r'^\+228[0-9]{8}$').hasMatch(v.trim())
                          ? null
                          : 'Saisissez un numéro au format +228 suivi de 8 chiffres.';
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () {
              if (cle.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
    if (confirme != true || !mounted) return;
    try {
      final champs = {
        'nom': nom.text.trim(),
        'commune': commune.text.trim().isEmpty ? null : commune.text.trim(),
        'region': region.text.trim().isEmpty ? null : region.text.trim(),
        if (responsableNom.text.trim().isNotEmpty)
          'nom_complet': responsableNom.text.trim(),
        if (email.text.trim().isNotEmpty) 'email': email.text.trim(),
        if (telephone.text.trim().isNotEmpty) 'telephone': telephone.text.trim(),
      };
      final depot = ref.read(depotProvider);
      if (widget.pourSoi) {
        await depot.modifierMonEtablissement(champs);
        ref.invalidate(ficheMonEtablissementProvider);
      } else {
        await depot.modifierEtablissement(widget.etablissementId!, champs);
        ref.invalidate(ficheEtablissementProvider(widget.etablissementId!));
      }
      await chargerListes();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Établissement modifié.')),
        );
      }
    } on Object catch (erreur) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$erreur')),
        );
      }
    } finally {
      nom.dispose();
      commune.dispose();
      region.dispose();
      responsableNom.dispose();
      email.dispose();
      telephone.dispose();
    }
  }

  Future<void> changerEtat(Map<String, dynamic> fiche) async {
    final actif = fiche['actif'] == true;
    final motif = TextEditingController();
    final confirme = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(actif
            ? 'Désactiver l’établissement ?'
            : 'Réactiver l’établissement ?'),
        content: actif
            ? TextField(
                controller: motif,
                maxLines: 3,
                decoration:
                    const InputDecoration(labelText: 'Motif de désactivation'),
              )
            : const Text(
                'Les comptes actifs de cet établissement retrouveront leur accès.',
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(actif ? 'Désactiver' : 'Réactiver'),
          ),
        ],
      ),
    );
    if (confirme != true || !mounted) return;
    try {
      await ref.read(depotProvider).changerEtatEtablissement(
            widget.etablissementId!,
            !actif,
            motif: actif ? motif.text.trim() : null,
          );
      ref.invalidate(ficheEtablissementProvider(widget.etablissementId!));
      await chargerListes();
    } on Object catch (erreur) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$erreur')),
        );
      }
    } finally {
      motif.dispose();
    }
  }

  Future<void> reinitialiser() async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Réinitialiser le mot de passe ?'),
        content: const Text(
          'Un nouveau mot de passe provisoire sera généré pour le responsable.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Réinitialiser'),
          ),
        ],
      ),
    );
    if (confirme != true || !mounted) return;
    try {
      final resultat = await ref
          .read(depotProvider)
          .reinitialiserEtablissement(widget.etablissementId!);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Nouveaux identifiants'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Identifiant : ${resultat['identifiant'] ?? 'Non disponible'}',
              ),
              const SizedBox(height: Espace.xs),
              Text(
                'Mot de passe provisoire : '
                '${resultat['mot_de_passe_provisoire'] ?? 'Non disponible'}',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Fermer'),
            ),
          ],
        ),
      );
    } on Object catch (erreur) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$erreur')),
        );
      }
    }
  }

  Future<void> ouvrirEleve(Map<String, dynamic> eleve) async {
    try {
      final id = eleve['id'] as String;
      final donnees = widget.pourSoi
          ? await ref.read(depotProvider).resultatsEleveEtablissement(id)
          : await ref.read(depotProvider).resultatsEleve(id);
      if (!mounted) return;
      final tentatives = donnees['tentatives'] as List<dynamic>? ?? const [];
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(eleve['nom_complet']?.toString() ?? 'Élève'),
          content: SizedBox(
            width: 600,
            child: tentatives.isEmpty
                ? const Text('Aucune tentative disponible.')
                : SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final tentative in tentatives)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              (tentative as Map)['titre_experience']
                                      ?.toString() ??
                                  'Simulation',
                            ),
                            trailing: Text(
                              tentative['score'] == null
                                  ? 'Non disponible'
                                  : '${(tentative['score'] as num).toStringAsFixed(1)}%',
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Fermer'),
            ),
          ],
        ),
      );
    } on Object catch (erreur) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$erreur')),
        );
      }
    }
  }

  Future<void> creerClasse(Map<String, dynamic> fiche) async {
    final enseignants =
        (fiche['enseignants'] as List<dynamic>? ?? const []).cast<Map>();
    if (enseignants.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Aucun enseignant actif. Créez d’abord un enseignant.',
          ),
        ),
      );
      return;
    }
    final nom = TextEditingController();
    final niveau = TextEditingController();
    String? enseignantId = enseignants.first['id']?.toString();
    final cle = GlobalKey<FormState>();
    final confirme = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Créer une classe'),
        content: Form(
          key: cle,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nom,
                decoration: const InputDecoration(labelText: 'Nom'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Nom obligatoire.' : null,
              ),
              const SizedBox(height: Espace.s),
              TextFormField(
                controller: niveau,
                decoration: const InputDecoration(labelText: 'Niveau'),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Niveau obligatoire.'
                    : null,
              ),
              const SizedBox(height: Espace.s),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: enseignantId,
                decoration: const InputDecoration(labelText: 'Enseignant'),
                items: [
                  for (final enseignant in enseignants)
                    DropdownMenuItem(
                      value: enseignant['id']?.toString(),
                      child: Text(
                        enseignant['nom_complet']?.toString() ?? 'Enseignant',
                      ),
                    ),
                ],
                onChanged: (v) => enseignantId = v,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () {
              if (cle.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: const Text('Créer'),
          ),
        ],
      ),
    );
    if (confirme != true || !mounted || enseignantId == null) {
      nom.dispose();
      niveau.dispose();
      return;
    }
    try {
      await ref.read(depotProvider).creerClasse(
            nom: nom.text.trim(),
            niveau: niveau.text.trim(),
            enseignantId: enseignantId!,
          );
      _rafraichirFiche();
      await chargerListes();
    } on Object catch (erreur) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$erreur')),
        );
      }
    } finally {
      nom.dispose();
      niveau.dispose();
    }
  }

  Future<void> affecterClasse(Map<String, dynamic> classe) async {
    final depot = ref.read(depotProvider);
    final tous = <Map<String, dynamic>>[];
    var page = 1;
    var total = 0;
    try {
      while (page <= 20) {
        final lot = await depot.elevesMonEtablissement(
          page: page,
          taille: 100,
        );
        final elements =
            (lot['elements'] as List<dynamic>? ?? const []).cast<Map>();
        total = lot['total'] as int? ?? elements.length;
        tous.addAll(elements.map((item) => item.cast<String, dynamic>()));
        if (tous.length >= total || elements.isEmpty) break;
        page++;
      }
    } on Object catch (erreur) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$erreur')),
        );
      }
      return;
    }
    if (tous.length < total) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Trop d’élèves pour les affecter en une fois. Affinez depuis la gestion des élèves.',
            ),
          ),
        );
      }
      return;
    }
    final classeId = classe['id']?.toString();
    final choisis = <String>{
      for (final eleve in tous)
        if ((eleve['classe_ids'] as List<dynamic>? ?? const [])
            .map((id) => id.toString())
            .contains(classeId))
          eleve['id'].toString(),
    };
    if (!mounted || classeId == null) return;
    final confirme = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: Text('Élèves de ${classe['nom'] ?? 'la classe'}'),
          content: SizedBox(
            width: 420,
            child: tous.isEmpty
                ? const Text('Aucun élève dans l’établissement.')
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final eleve in tous)
                        CheckboxListTile(
                          value: choisis.contains(eleve['id'].toString()),
                          title: Text(
                            eleve['nom_complet']?.toString() ?? 'Élève',
                          ),
                          controlAffinity: ListTileControlAffinity.leading,
                          onChanged: (coche) {
                            setDialog(() {
                              final id = eleve['id'].toString();
                              if (coche == true) {
                                choisis.add(id);
                              } else {
                                choisis.remove(id);
                              }
                            });
                          },
                        ),
                    ],
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    if (confirme != true || !mounted) return;
    try {
      await depot.affecterElevesClasse(classeId, choisis.toList());
      _rafraichirFiche();
      await chargerListes();
    } on Object catch (erreur) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$erreur')),
        );
      }
    }
  }

  void _rafraichirFiche() {
    if (widget.pourSoi) {
      ref.invalidate(ficheMonEtablissementProvider);
    } else {
      ref.invalidate(ficheEtablissementProvider(widget.etablissementId!));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ficheAsync = widget.pourSoi
        ? ref.watch(ficheMonEtablissementProvider)
        : ref.watch(ficheEtablissementProvider(widget.etablissementId!));
    return EtatAsync<Map<String, dynamic>>(
      valeur: ficheAsync,
      sur_reessayer: _rafraichirFiche,
      construire: (fiche) {
        final stats =
            fiche['statistiques'] as Map<String, dynamic>? ?? const {};
        final responsable =
            fiche['responsable'] as Map<String, dynamic>? ?? const {};
        final classes = fiche['classes'] as List<dynamic>? ?? const [];
        final elementEleves = eleves['elements'] as List<dynamic>? ?? const [];
        final elementEnseignants =
            enseignants['elements'] as List<dynamic>? ?? const [];
        final score = stats['score_moyen'];
        final derniere = stats['derniere_activite'];
        final compact = MediaQuery.sizeOf(context).width < Largeur.compact;
        return PageDefilante(enfants: [
          EnTetePage(
            titre: fiche['nom']?.toString() ?? 'Établissement',
            sous_titre:
                '${fiche['commune']?.toString() ?? 'Commune non disponible'} · '
                '${fiche['region']?.toString() ?? 'Région non disponible'}',
            droite: Wrap(
              spacing: Espace.xs,
              runSpacing: Espace.xs,
              children: [
                OutlinedButton(
                  onPressed: () => modifier(fiche),
                  child: const Text('Modifier'),
                ),
                if (widget.pourSoi) ...[
                  OutlinedButton(
                    onPressed: () =>
                        context.go('/etablissement/enseignants'),
                    child: const Text('Gérer les enseignants'),
                  ),
                  OutlinedButton(
                    onPressed: () => context.go('/etablissement/eleves'),
                    child: const Text('Gérer les élèves'),
                  ),
                ],
                if (!widget.pourSoi) ...[
                  ElevatedButton(
                    onPressed: () => changerEtat(fiche),
                    child: Text(
                      fiche['actif'] == true ? 'Désactiver' : 'Réactiver',
                    ),
                  ),
                  OutlinedButton(
                    onPressed: reinitialiser,
                    child: const Text('Réinitialiser le mot de passe'),
                  ),
                ],
              ],
            ),
          ),
          Panneau(
            titre: 'Informations',
            enfant: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Contact : ${responsable['nom_complet']?.toString() ?? 'Non disponible'}',
                ),
                Text(
                  'E-mail : ${responsable['email']?.toString() ?? 'Non disponible'}',
                ),
                Text(
                  'Téléphone : ${responsable['telephone']?.toString() ?? 'Non disponible'}',
                ),
                Text(
                  'État : ${fiche['actif'] == true ? 'Actif' : 'Désactivé'}',
                ),
                if (fiche['actif'] != true)
                  Text(
                    'Motif : ${fiche['motif_desactivation']?.toString() ?? 'Non disponible'}',
                  ),
              ],
            ),
          ),
          GrilleStats(enfants: [
            CarteCliquable(
              icone: Icons.school_outlined,
              libelle: 'Élèves',
              valeur: stats['nombre_eleves']?.toString() ?? 'Non disponible',
              surAppui: () => setState(() => section = 'eleves'),
            ),
            CarteCliquable(
              icone: Icons.person_outline,
              libelle: 'Enseignants',
              valeur:
                  stats['nombre_enseignants']?.toString() ?? 'Non disponible',
              surAppui: () => setState(() => section = 'enseignants'),
            ),
            CarteCliquable(
              icone: Icons.class_outlined,
              libelle: 'Classes',
              valeur: stats['nombre_classes']?.toString() ?? 'Non disponible',
              surAppui: () => setState(() => section = 'classes'),
            ),
            CarteCliquable(
              icone: Icons.science_outlined,
              libelle: 'Simulations réalisées',
              valeur: stats['simulations_realisees']?.toString() ??
                  'Non disponible',
              surAppui: () => setState(() => section = 'usage'),
            ),
            CarteCliquable(
              icone: Icons.bar_chart_outlined,
              libelle: 'Score moyen',
              valeur: score == null
                  ? 'Non disponible'
                  : '${(score as num).toStringAsFixed(1)}%',
              surAppui: () => setState(() => section = 'usage'),
            ),
            CarteCliquable(
              icone: Icons.schedule_outlined,
              libelle: 'Dernière activité',
              valeur: formaterInstant(derniere),
              surAppui: () => setState(() => section = 'usage'),
            ),
          ]),
          if (chargement) const LinearProgressIndicator(),
          if (section == 'eleves')
            Panneau(
              titre: 'Élèves',
              enfant: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, contraintes) => Wrap(
                      spacing: Espace.s,
                      runSpacing: Espace.s,
                      children: [
                        SizedBox(
                          width: contraintes.maxWidth < Largeur.compact
                              ? contraintes.maxWidth
                              : 360,
                          child: TextField(
                            onChanged: _rechercherEleves,
                            decoration: const InputDecoration(
                              labelText: 'Rechercher un élève par nom',
                              prefixIcon: Icon(Icons.search),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: contraintes.maxWidth < Largeur.compact
                              ? contraintes.maxWidth
                              : 320,
                          child: DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: tri,
                            decoration:
                                const InputDecoration(labelText: 'Trier'),
                            items: const [
                              DropdownMenuItem(
                                  value: 'nom', child: Text('Nom')),
                              DropdownMenuItem(
                                value: 'simulations',
                                child: Text('Simulations'),
                              ),
                              DropdownMenuItem(
                                value: 'activite',
                                child: Text('Dernière activité'),
                              ),
                            ],
                            onChanged: (v) {
                              if (v == null) return;
                              tri = v;
                              pageEleves = 1;
                              chargerListes();
                            },
                          ),
                        ),
                        SizedBox(
                          width: contraintes.maxWidth < Largeur.compact
                              ? contraintes.maxWidth
                              : 320,
                          child: DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: classeId,
                            decoration:
                                const InputDecoration(labelText: 'Classe'),
                            items: [
                              const DropdownMenuItem<String>(
                                value: null,
                                child: Text('Toutes les classes'),
                              ),
                              for (final classe in classes)
                                DropdownMenuItem<String>(
                                  value: (classe as Map)['id']?.toString(),
                                  child: Text(
                                    classe['nom']?.toString() ?? 'Classe',
                                  ),
                                ),
                            ],
                            onChanged: (v) {
                              classeId = v;
                              pageEleves = 1;
                              chargerListes();
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Espace.s),
                  if (elementEleves.isEmpty)
                    const MessageEtat(
                      icone: Icons.person_off_outlined,
                      message: 'Aucun élève trouvé.',
                    )
                  else
                    for (final item in elementEleves)
                      _CartePersonne(
                        compact: compact,
                        titre: (item as Map)['nom_complet']?.toString() ??
                            'Élève',
                        lignes: [
                          'Identifiant : ${item['identifiant'] ?? 'Non disponible'}',
                          'Classe : ${_noms(item['classes'])}',
                          'Simulations réalisées : ${item['simulations_realisees'] ?? 'Non disponible'}',
                          'Jours d’activité : ${item['jours_activite'] ?? 'Non disponible'}',
                          'Dernière activité : ${formaterInstant(item['derniere_activite'])}',
                          'État : ${item['actif'] == true ? 'Actif' : 'Inactif'}',
                        ],
                        surAppui: () =>
                            ouvrirEleve(item.cast<String, dynamic>()),
                      ),
                  _Pagination(
                    page: eleves['page'] as int? ?? pageEleves,
                    taille: eleves['taille'] as int? ?? 50,
                    total: eleves['total'] as int? ?? elementEleves.length,
                    surPage: (page) {
                      pageEleves = page;
                      chargerListes();
                    },
                  ),
                ],
              ),
            ),
          if (section == 'enseignants')
            Panneau(
              titre: 'Enseignants',
              enfant: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    onChanged: (v) {
                      rechercheEnseignants = v.trim();
                      chargerListes();
                    },
                    decoration: const InputDecoration(
                      labelText: 'Rechercher un enseignant',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(height: Espace.s),
                  if (elementEnseignants.isEmpty)
                    const MessageEtat(
                      icone: Icons.person_off_outlined,
                      message: 'Aucun enseignant trouvé.',
                    )
                  else
                    for (final item in elementEnseignants)
                      _CartePersonne(
                        compact: compact,
                        titre: (item as Map)['nom_complet']?.toString() ??
                            'Enseignant',
                        lignes: [
                          'Identifiant : ${item['identifiant'] ?? 'Non disponible'}',
                          'Classes : ${_noms(item['classes'])}',
                          'Activité : ${item['activite'] ?? 'Non disponible'}',
                          'État : ${item['actif'] == true ? 'Actif' : 'Inactif'}',
                        ],
                      ),
                ],
              ),
            ),
          if (section == 'classes')
            Panneau(
              titre: 'Classes',
              enfant: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.pourSoi)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: ElevatedButton.icon(
                        onPressed: () => creerClasse(fiche),
                        icon: const Icon(Icons.add),
                        label: const Text('Créer une classe'),
                      ),
                    ),
                  if (widget.pourSoi) const SizedBox(height: Espace.s),
                  if (classes.isEmpty)
                    const Text('Aucune classe pour le moment.')
                  else
                    for (final classe in classes)
                      _CartePersonne(
                        compact: compact,
                        titre: (classe as Map)['nom']?.toString() ?? 'Classe',
                        lignes: [
                          'Élèves : ${classe['nombre_eleves'] ?? 'Non disponible'}',
                          'Simulations réalisées : ${classe['nombre_tentatives'] ?? 'Non disponible'}',
                        ],
                        action: widget.pourSoi
                            ? TextButton(
                                onPressed: () => affecterClasse(
                                  classe.cast<String, dynamic>(),
                                ),
                                child: const Text('Affecter des élèves'),
                              )
                            : null,
                      ),
                ],
              ),
            ),
          if (section == 'usage')
            _UsageEtablissement(
              usage: usage,
              granularity: granularity,
              jours: jours,
              surGranularity: (v) {
                granularity = v;
                chargerListes();
              },
              surJours: (v) {
                jours = v;
                chargerListes();
              },
            ),
        ]);
      },
    );
  }
}

String formaterInstant(Object? valeur) {
  if (valeur == null) return 'Non disponible';
  final date = DateTime.tryParse(valeur.toString());
  if (date == null) return 'Non disponible';
  final local = date.toLocal();
  String deux(int n) => n.toString().padLeft(2, '0');
  return '${deux(local.day)}/${deux(local.month)}/${local.year} '
      '${deux(local.hour)}:${deux(local.minute)}';
}

String _noms(Object? valeur) {
  final noms = (valeur as List<dynamic>? ?? const [])
      .map((item) => item.toString())
      .where((item) => item.isNotEmpty)
      .toList();
  return noms.isEmpty ? 'Non disponible' : noms.join(', ');
}

const _joursCourts = {
  'lundi': 'lun',
  'mardi': 'mar',
  'mercredi': 'mer',
  'jeudi': 'jeu',
  'vendredi': 'ven',
  'samedi': 'sam',
  'dimanche': 'dim',
};

Widget _graphiqueTentatives(
  List<dynamic> lignes,
  String cleNom, {
  bool abregerJour = false,
  required String legende,
}) {
  if (lignes.isEmpty) return const Text('Non disponible');
  final valeurs = [
    for (final item in lignes)
      ((item as Map)['nombre_tentatives'] as num?)?.toDouble() ?? 0,
  ];
  final maxi = valeurs.fold<double>(0, (a, b) => a > b ? a : b);
  if (maxi == 0) {
    return const Text('Aucune tentative sur cette période.');
  }
  final parts = [
    for (var i = 0; i < lignes.length; i++)
      PartRegion(
        nom: () {
          final brut = (lignes[i] as Map)[cleNom]?.toString() ?? '';
          final court = abregerJour ? (_joursCourts[brut] ?? brut) : brut;
          return '$court ${valeurs[i].round()}';
        }(),
        pourcentage: valeurs[i] / maxi * 100,
      ),
  ];
  final graphique = lignes.length > 14
      ? GraphiqueCourbe(
          libelles: [
            for (var i = 0; i < parts.length; i++)
              i == 0 || i == parts.length - 1 ? parts[i].nom : '',
          ],
          valeurs: [for (final part in parts) part.pourcentage],
        )
      : GraphiqueBarres(parts: parts);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      graphique,
      const SizedBox(height: Espace.xs),
      Text(legende, style: const TextStyle(color: Couleurs.texteDiscret)),
    ],
  );
}

class _CartePersonne extends StatelessWidget {
  const _CartePersonne({
    required this.compact,
    required this.titre,
    required this.lignes,
    this.surAppui,
    this.action,
  });
  final bool compact;
  final String titre;
  final List<String> lignes;
  final VoidCallback? surAppui;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final contenu = Padding(
      padding: const EdgeInsets.symmetric(vertical: Espace.xs),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titre, style: const TextStyle(fontWeight: FontWeight.w700)),
                for (final ligne in lignes) Text(ligne),
                if (action != null) action!,
              ],
            )
          : Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text(titre,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                Expanded(
                  flex: 5,
                  child: Text(lignes.join(' · ')),
                ),
                if (action != null) action!,
              ],
            ),
    );
    if (surAppui == null) return contenu;
    return InkWell(onTap: surAppui, child: contenu);
  }
}

class _Pagination extends StatelessWidget {
  const _Pagination({
    required this.page,
    required this.taille,
    required this.total,
    required this.surPage,
  });
  final int page;
  final int taille;
  final int total;
  final ValueChanged<int> surPage;

  @override
  Widget build(BuildContext context) {
    if (total <= taille) return const SizedBox.shrink();
    final pages = (total / taille).ceil();
    return Padding(
      padding: const EdgeInsets.only(top: Espace.s),
      child: Wrap(
        spacing: Espace.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          TextButton(
            onPressed: page > 1 ? () => surPage(page - 1) : null,
            child: const Text('Précédent'),
          ),
          Text('Page $page sur $pages'),
          TextButton(
            onPressed: page < pages ? () => surPage(page + 1) : null,
            child: const Text('Suivant'),
          ),
        ],
      ),
    );
  }
}

class CarteCliquable extends StatelessWidget {
  const CarteCliquable({
    super.key,
    required this.icone,
    required this.libelle,
    required this.valeur,
    required this.surAppui,
  });
  final IconData icone;
  final String libelle;
  final String valeur;
  final VoidCallback surAppui;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: surAppui,
        borderRadius: BorderRadius.circular(Rayon.carte),
        child: TuileStat(
          icone: icone,
          libelle: libelle,
          valeur: valeur,
        ),
      );
}

class _UsageEtablissement extends StatelessWidget {
  const _UsageEtablissement({
    required this.usage,
    required this.granularity,
    required this.jours,
    required this.surGranularity,
    required this.surJours,
  });
  final Map<String, dynamic> usage;
  final String granularity;
  final int jours;
  final ValueChanged<String> surGranularity;
  final ValueChanged<int> surJours;

  @override
  Widget build(BuildContext context) {
    final parJour = usage['par_jour_semaine'] as List<dynamic>? ?? const [];
    final dansTemps = usage['dans_temps'] as List<dynamic>? ?? const [];
    final parMatiere = usage['par_matiere'] as List<dynamic>? ?? const [];
    final parClasse = usage['par_classe'] as List<dynamic>? ?? const [];
    final plusUtilisees =
        usage['simulations_plus_utilisees'] as List<dynamic>? ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panneau(
          titre: 'Période',
          enfant: Wrap(
            spacing: Espace.s,
            runSpacing: Espace.s,
            children: [
              SizedBox(
                width: 280,
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: granularity,
                  decoration: const InputDecoration(
                      labelText: 'Activité dans le temps'),
                  items: const [
                    DropdownMenuItem(value: 'jour', child: Text('Par jour')),
                    DropdownMenuItem(
                        value: 'semaine', child: Text('Par semaine')),
                    DropdownMenuItem(value: 'mois', child: Text('Par mois')),
                  ],
                  onChanged: (v) {
                    if (v != null) surGranularity(v);
                  },
                ),
              ),
              SizedBox(
                width: 220,
                child: DropdownButtonFormField<int>(
                  isExpanded: true,
                  initialValue: jours,
                  decoration: const InputDecoration(labelText: 'Période'),
                  items: const [
                    DropdownMenuItem(value: 7, child: Text('7 jours')),
                    DropdownMenuItem(value: 30, child: Text('30 jours')),
                    DropdownMenuItem(value: 90, child: Text('90 jours')),
                  ],
                  onChanged: (v) {
                    if (v != null) surJours(v);
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Espace.m),
        Rangee2(
          gauche: Panneau(
            titre: 'Activité par jour de la semaine',
            enfant: _graphiqueTentatives(
              parJour,
              'jour',
              abregerJour: true,
              legende:
                  'Tentatives commencées (heure UTC, identique à l’heure du Togo). '
                  'La hauteur compare chaque jour au plus actif. Ce ne sont pas des visites.',
            ),
          ),
          droite: Panneau(
            titre: 'Activité dans le temps',
            enfant: _graphiqueTentatives(
              dansTemps,
              'periode',
              legende:
                  'Tentatives commencées sur la période choisie. '
                  'La hauteur est relative au pic, pas un pourcentage de visites.',
            ),
          ),
        ),
        const SizedBox(height: Espace.m),
        Panneau(
          titre: 'Répartition par matière',
          enfant: parMatiere.isEmpty
              ? const Text('Non disponible')
              : Column(
                  children: [
                    for (final item in parMatiere)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          (item as Map)['matiere']?.toString() ??
                              'Non disponible',
                        ),
                        trailing: Text(
                          '${item['nombre_tentatives'] ?? 'Non disponible'} tentatives',
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: Espace.m),
        Panneau(
          titre: 'Activité par classe',
          enfant: parClasse.isEmpty
              ? const Text('Non disponible')
              : Column(
                  children: [
                    for (final item in parClasse)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          (item as Map)['nom']?.toString() ?? 'Classe',
                        ),
                        trailing: Text(
                          '${item['nombre_tentatives'] ?? 'Non disponible'} tentatives',
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: Espace.m),
        Panneau(
          titre: 'Simulations les plus utilisées',
          enfant: plusUtilisees.isEmpty
              ? const Text('Non disponible')
              : Column(
                  children: [
                    for (final item in plusUtilisees)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          (item as Map)['titre']?.toString() ?? 'Simulation',
                        ),
                        trailing: Text(
                          '${item['nombre_tentatives'] ?? 'Non disponible'} tentatives',
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
