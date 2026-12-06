import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/donnees/depot.dart';
import '../../core/donnees/modeles_provisoires.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/cartes.dart';
import '../../core/widgets/etat.dart';

class EcranMessagesEnseignant extends ConsumerStatefulWidget {
  const EcranMessagesEnseignant({super.key});

  @override
  ConsumerState<EcranMessagesEnseignant> createState() =>
      _EcranMessagesEnseignantState();
}

class _EcranMessagesEnseignantState
    extends ConsumerState<EcranMessagesEnseignant> {
  String? _conversationSelectionneeId;
  FilConversation? _fil;
  bool _chargementFil = false;
  String? _erreurFil;
  bool _envoiEnCours = false;
  final _messageCtrl = TextEditingController();

  @override
  void dispose() {
    _messageCtrl.dispose();
    super.dispose();
  }

  void _actualiser() {
    ref.invalidate(conversationsProvider);
    ref.invalidate(nonLusMessagesProvider);
    if (_conversationSelectionneeId != null) {
      _chargerFil(_conversationSelectionneeId!);
    }
  }

  Future<void> _chargerFil(String conversationId) async {
    setState(() {
      _conversationSelectionneeId = conversationId;
      _chargementFil = true;
      _erreurFil = null;
    });
    try {
      final fil = await ref.read(depotProvider).lireConversation(conversationId);
      if (!mounted) return;
      setState(() => _fil = fil);
      ref.invalidate(conversationsProvider);
      ref.invalidate(nonLusMessagesProvider);
    } on Object catch (e) {
      if (mounted) setState(() => _erreurFil = '$e');
    } finally {
      if (mounted) setState(() => _chargementFil = false);
    }
  }

  Future<void> _envoyerReponse() async {
    final convId = _conversationSelectionneeId;
    final texte = _messageCtrl.text.trim();
    if (convId == null || texte.isEmpty) return;
    if (texte.length > 2000) {
      setState(
          () => _erreurFil = 'Un message ne peut pas dépasser 2000 caractères.');
      return;
    }
    setState(() {
      _envoiEnCours = true;
      _erreurFil = null;
    });
    try {
      await ref.read(depotProvider).envoyerMessage(convId, texte);
      _messageCtrl.clear();
      await _chargerFil(convId);
    } on Object catch (e) {
      if (mounted) setState(() => _erreurFil = '$e');
    } finally {
      if (mounted) setState(() => _envoiEnCours = false);
    }
  }

  Future<void> _nouvelleConversation(List<ClasseResume> classes) async {
    if (classes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Aucune classe ne vous est rattachée pour écrire.')),
      );
      return;
    }
    String type = 'classe';
    String? classeId = classes.first.id;
    String? eleveId;
    List<EleveClasse> eleves = const [];
    bool chargementEleves = false;
    String? erreurDlg;
    final titreCtrl = TextEditingController();
    final msgCtrl = TextEditingController();

    Future<void> chargerEleves(
      String cid,
      void Function(void Function()) setStateDlg,
    ) async {
      setStateDlg(() {
        chargementEleves = true;
        eleveId = null;
        eleves = const [];
      });
      try {
        final liste = await ref.read(depotProvider).elevesClasse(cid);
        setStateDlg(() {
          eleves = liste;
          if (liste.isNotEmpty) eleveId = liste.first.id;
          chargementEleves = false;
        });
      } on Object catch (e) {
        setStateDlg(() {
          chargementEleves = false;
          erreurDlg = '$e';
        });
      }
    }

    final cree = await showDialog<Conversation>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDlg) {
          final eleveInitial =
              eleves.any((e) => e.id == eleveId) ? eleveId : null;
          return AlertDialog(
            title: const Text('Nouveau message'),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<String>(
                      segments: [
                        const ButtonSegment(
                            value: 'classe', label: Text('À une classe')),
                        ButtonSegment(
                            value: 'eleve',
                            label: Text('À un élève'),
                            enabled: type == 'eleve' || eleves.isNotEmpty),
                      ],
                      selected: {type},
                      onSelectionChanged: (sel) {
                        final nouveauType = sel.first;
                        setStateDlg(() {
                          type = nouveauType;
                          erreurDlg = null;
                        });
                        if (nouveauType == 'eleve' && classeId != null) {
                          chargerEleves(classeId!, setStateDlg);
                        }
                      },
                    ),
                    const SizedBox(height: Espace.s),
                    DropdownButtonFormField<String>(
                      initialValue: classeId,
                      decoration: const InputDecoration(labelText: 'Classe'),
                      items: [
                        for (final c in classes)
                          DropdownMenuItem(value: c.id, child: Text(c.nom)),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        setStateDlg(() => classeId = v);
                        if (type == 'eleve') chargerEleves(v, setStateDlg);
                      },
                    ),
                    if (type == 'eleve') ...[
                      const SizedBox(height: Espace.s),
                      if (chargementEleves)
                        const LinearProgressIndicator()
                      else if (eleves.isEmpty)
                        const Text(
                            'Cette classe n\'a pas encore d\'élèves.',
                            style: TextStyle(color: Couleurs.texteDiscret))
                      else
                        DropdownButtonFormField<String>(
                          initialValue: eleveInitial,
                          decoration: const InputDecoration(labelText: 'Élève'),
                          items: [
                            for (final e in eleves)
                              DropdownMenuItem(
                                  value: e.id,
                                  child: Text(
                                      '${e.nomComplet} (${e.identifiant})')),
                          ],
                          onChanged: (v) => setStateDlg(() => eleveId = v),
                        ),
                    ],
                    const SizedBox(height: Espace.s),
                    TextField(
                      controller: titreCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Objet (facultatif)'),
                    ),
                    const SizedBox(height: Espace.s),
                    TextField(
                      controller: msgCtrl,
                      minLines: 3,
                      maxLines: 6,
                      maxLength: 2000,
                      decoration: const InputDecoration(
                        labelText: 'Message (texte seul, sans pièce jointe)',
                      ),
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
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Annuler'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final texte = msgCtrl.text.trim();
                  if (texte.isEmpty) {
                    setStateDlg(
                        () => erreurDlg = 'Le message ne peut pas être vide.');
                    return;
                  }
                  if (type == 'eleve' && eleveId == null) {
                    setStateDlg(
                        () => erreurDlg = 'Sélectionnez un élève destinataire.');
                    return;
                  }
                  try {
                    final conv = await ref.read(depotProvider).creerConversation(
                          destinataireType: type,
                          classeId: type == 'classe' ? classeId : null,
                          eleveId: type == 'eleve' ? eleveId : null,
                          titre: titreCtrl.text.trim(),
                          messageInitial: texte,
                        );
                    if (ctx.mounted) Navigator.of(ctx).pop(conv);
                  } on Object catch (e) {
                    setStateDlg(() => erreurDlg = '$e');
                  }
                },
                child: const Text('Envoyer'),
              ),
            ],
          );
        },
      ),
    );

    if (cree != null && mounted) {
      ref.invalidate(conversationsProvider);
      ref.invalidate(nonLusMessagesProvider);
      await _chargerFil(cree.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final convsAsync = ref.watch(conversationsProvider);
    final classes = ref.watch(classesProvider).valueOrNull ?? const <ClasseResume>[];
    final nonLus = ref.watch(nonLusMessagesProvider).valueOrNull ?? 0;

    return EtatAsync<List<Conversation>>(
      valeur: convsAsync,
      sur_reessayer: _actualiser,
      construire: (conversations) {
        final large = MediaQuery.sizeOf(context).width >= 900;

        final listeWidget = Panneau(
          titre: nonLus > 0
              ? 'Conversations ($nonLus non lus)'
              : 'Conversations',
          enfant: conversations.isEmpty
              ? const MessageEtat(
                  icone: Icons.chat_bubble_outline,
                  message:
                      'Aucune conversation pour le moment. Cliquez sur « Nouveau message » pour écrire à une classe ou un élève.',
                )
              : Column(
                  children: [
                    for (var i = 0; i < conversations.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _TuileConversation(
                        conversation: conversations[i],
                        selectionnee:
                            conversations[i].id == _conversationSelectionneeId,
                        surAppui: () => _chargerFil(conversations[i].id),
                      ),
                    ],
                  ],
                ),
        );

        final filWidget = _PanneauFil(
          fil: _fil,
          chargement: _chargementFil,
          erreur: _erreurFil,
          envoiEnCours: _envoiEnCours,
          messageCtrl: _messageCtrl,
          surEnvoyer: _envoyerReponse,
          surRetour: large
              ? null
              : () => setState(() {
                    _conversationSelectionneeId = null;
                    _fil = null;
                  }),
        );

        return PageDefilante(enfants: [
          EnTetePage(
            titre: 'Messages',
            sous_titre:
                'Messagerie texte sécurisée avec vos classes et élèves (consultable par l’établissement).',
            droite: Wrap(
              spacing: Espace.xs,
              runSpacing: Espace.xs,
              children: [
                OutlinedButton.icon(
                  onPressed: _actualiser,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Actualiser'),
                ),
                ElevatedButton.icon(
                  onPressed: () => _nouvelleConversation(classes),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Nouveau message'),
                ),
              ],
            ),
          ),
          if (large)
            Rangee2(
              flex_gauche: 2,
              flex_droite: 3,
              gauche: listeWidget,
              droite: filWidget,
            )
          else if (_conversationSelectionneeId == null)
            listeWidget
          else
            filWidget,
        ]);
      },
    );
  }
}

class _TuileConversation extends StatelessWidget {
  const _TuileConversation({
    required this.conversation,
    required this.selectionnee,
    required this.surAppui,
  });

  final Conversation conversation;
  final bool selectionnee;
  final VoidCallback surAppui;

  @override
  Widget build(BuildContext context) {
    final cible = conversation.destinataireType == 'classe'
        ? 'Classe : ${conversation.classeNom ?? 'Classe'}'
        : 'Élève : ${conversation.eleveNom ?? 'Élève'}';
    final titre = conversation.titre?.isNotEmpty == true
        ? '${conversation.titre} · $cible'
        : cible;
    return Material(
      color: Colors.transparent,
      child: ListTile(
        selected: selectionnee,
        selectedTileColor: Couleurs.vertClair,
        contentPadding: const EdgeInsets.symmetric(horizontal: Espace.xs),
        leading: CircleAvatar(
          backgroundColor: conversation.destinataireType == 'classe'
              ? Couleurs.bleu
              : Couleurs.menu,
          child: Icon(
            conversation.destinataireType == 'classe'
                ? Icons.groups_outlined
                : Icons.person_outline,
            color: Couleurs.blanc,
          ),
        ),
        title: Text(titre, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(
          conversation.dernierMessage ?? 'Aucun message',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: conversation.nonLus > 0
            ? CircleAvatar(
                radius: 12,
                backgroundColor: Couleurs.rouge,
                child: Text(
                  '${conversation.nonLus}',
                  style: const TextStyle(
                      color: Couleurs.blanc,
                      fontSize: 12,
                      fontWeight: FontWeight.w700),
                ),
              )
            : const Icon(Icons.chevron_right),
        onTap: surAppui,
      ),
    );
  }
}

class _PanneauFil extends StatelessWidget {
  const _PanneauFil({
    required this.fil,
    required this.chargement,
    required this.erreur,
    required this.envoiEnCours,
    required this.messageCtrl,
    required this.surEnvoyer,
    this.surRetour,
  });

  final FilConversation? fil;
  final bool chargement;
  final String? erreur;
  final bool envoiEnCours;
  final TextEditingController messageCtrl;
  final VoidCallback surEnvoyer;
  final VoidCallback? surRetour;

  @override
  Widget build(BuildContext context) {
    if (chargement && fil == null) {
      return const Panneau(
        enfant: Padding(
          padding: EdgeInsets.all(Espace.l),
          child: Center(child: CircularProgressIndicator(color: Couleurs.menu)),
        ),
      );
    }
    if (fil == null) {
      return const Panneau(
        enfant: MessageEtat(
          icone: Icons.forum_outlined,
          message: 'Sélectionnez une conversation pour lire les messages.',
        ),
      );
    }
    final conv = fil!.conversation;
    final entete = conv.destinataireType == 'classe'
        ? 'Annonce · ${conv.classeNom ?? 'Classe'}'
        : 'Échange avec ${conv.eleveNom ?? 'Élève'}';
    return Panneau(
      titre: conv.titre?.isNotEmpty == true ? '${conv.titre} ($entete)' : entete,
      droite: surRetour == null
          ? null
          : TextButton.icon(
              onPressed: surRetour,
              icon: const Icon(Icons.arrow_back, size: 16),
              label: const Text('Retour'),
            ),
      enfant: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (chargement) const LinearProgressIndicator(),
          if (erreur != null)
            Padding(
              padding: const EdgeInsets.only(bottom: Espace.xs),
              child: Text(erreur!, style: const TextStyle(color: Couleurs.rouge)),
            ),
          if (conv.destinataireType == 'classe')
            const Padding(
              padding: EdgeInsets.only(bottom: Espace.xs),
              child: Text(
                'Annonce de classe : les élèves peuvent lire ces messages sans échanger entre eux.',
                style: TextStyle(color: Couleurs.texteDiscret),
              ),
            ),
          if (fil!.messages.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: Espace.m),
              child: Text('Aucun message dans cette conversation.',
                  style: TextStyle(color: Couleurs.texteDiscret)),
            )
          else
            for (final m in fil!.messages)
              Container(
                margin: const EdgeInsets.only(bottom: Espace.xs),
                padding: const EdgeInsets.all(Espace.s),
                decoration: BoxDecoration(
                  color: m.auteurRole == 'enseignant'
                      ? Couleurs.vertClair
                      : Couleurs.carte,
                  borderRadius: BorderRadius.circular(Rayon.carte),
                  border: Border.all(color: Couleurs.bordure),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${m.auteurNom ?? m.auteurRole} (${m.auteurRole == 'enseignant' ? 'Enseignant' : 'Élève'})',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        if (m.creeLe != null)
                          Text(
                            _horodatage(m.creeLe!),
                            style: const TextStyle(
                                color: Couleurs.texteDiscret, fontSize: 12),
                          ),
                      ],
                    ),
                    const SizedBox(height: Espace.xs / 2),
                    Text(m.contenu),
                  ],
                ),
              ),
          const Divider(height: Espace.m),
          TextField(
            controller: messageCtrl,
            minLines: 2,
            maxLines: 4,
            maxLength: 2000,
            decoration: const InputDecoration(
              labelText: 'Répondre (texte seul)',
            ),
          ),
          const SizedBox(height: Espace.xs),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: envoiEnCours ? null : surEnvoyer,
              icon: const Icon(Icons.send_outlined),
              label: Text(envoiEnCours ? 'Envoi…' : 'Envoyer'),
            ),
          ),
        ],
      ),
    );
  }

  String _horodatage(DateTime dt) {
    final d = dt.toLocal();
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} '
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }
}
