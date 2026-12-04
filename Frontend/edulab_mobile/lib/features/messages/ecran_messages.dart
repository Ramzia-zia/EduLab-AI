// Écran : lib/features/messages/ecran_messages.dart
// Routes appelées : GET /messages/non-lus, GET /messages/conversations,
// GET /messages/conversations/{id}, POST /messages/conversations,
// POST /messages/conversations/{id}/messages, GET /eleve/enseignants.
// Texte seul (1 à 2000 caractères), aucun message vers un autre élève, aucune pièce jointe.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_provisoire/modeles.dart';
import '../../core/format.dart';
import '../../core/fournisseurs.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/carte.dart';
import '../../core/widgets/vue_async.dart';
import '../connexion/etat_session.dart';
import '../experiences/etat_experiences.dart';
import 'etat_messages.dart';

class EcranMessages extends ConsumerStatefulWidget {
  const EcranMessages({super.key});

  @override
  ConsumerState<EcranMessages> createState() => _EtatEcranMessages();
}

class _EtatEcranMessages extends ConsumerState<EcranMessages> {
  static const _tailleConversations = 20;
  static const _tailleMessages = 50;

  String _filtre = 'tout'; // tout | annonces | conversations
  bool _chargementListe = true;
  bool _chargementSuiteListe = false;
  Object? _erreurListe;
  Object? _erreurSuiteListe;
  int _pageListe = 1;
  int _totalListe = 0;
  List<ConversationEleve> _conversations = const [];

  String? _conversationSelectionneeId;
  ConversationEleve? _conversationActive;
  List<MessageEleve> _messages = const [];
  int _pageMessages = 1;
  int _totalMessages = 0;
  bool _chargementFil = false;
  bool _chargementSuiteFil = false;
  Object? _erreurFil;
  String? _erreurEnvoi;
  bool _envoiEnCours = false;
  final _messageCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _chargerConversations(reinitialiser: true);
  }

  @override
  void dispose() {
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _actualiserTout() async {
    ref.invalidate(nonLusMessagesProvider);
    await _chargerConversations(reinitialiser: true);
    if (_conversationSelectionneeId != null && mounted) {
      await _chargerFil(_conversationSelectionneeId!, reinitialiser: true);
    }
  }

  Future<void> _chargerConversations({required bool reinitialiser}) async {
    final pageCible = reinitialiser ? 1 : _pageListe + 1;
    setState(() {
      if (reinitialiser) {
        _chargementListe = true;
        _erreurListe = null;
        _erreurSuiteListe = null;
      } else {
        _chargementSuiteListe = true;
        _erreurSuiteListe = null;
      }
    });

    try {
      final page = await ref.read(apiProvider).conversations(
            page: pageCible,
            taille: _tailleConversations,
          );
      if (!mounted) return;
      setState(() {
        _pageListe = page.page;
        _totalListe = page.total;
        _conversations = reinitialiser
            ? page.elements
            : [..._conversations, ...page.elements];
        _chargementListe = false;
        _chargementSuiteListe = false;
      });
      ref.invalidate(nonLusMessagesProvider);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        if (reinitialiser) {
          _erreurListe = e;
          _chargementListe = false;
        } else {
          _erreurSuiteListe = e;
          _chargementSuiteListe = false;
        }
      });
    }
  }

  Future<void> _chargerFil(
    String conversationId, {
    required bool reinitialiser,
  }) async {
    final pageCible = reinitialiser ? 1 : _pageMessages + 1;
    setState(() {
      _conversationSelectionneeId = conversationId;
      if (reinitialiser) {
        _chargementFil = true;
        _erreurFil = null;
        _erreurEnvoi = null;
      } else {
        _chargementSuiteFil = true;
        _erreurEnvoi = null;
      }
    });

    try {
      final fil = await ref.read(apiProvider).lireConversation(
            conversationId,
            page: pageCible,
            taille: _tailleMessages,
          );
      if (!mounted) return;
      setState(() {
        _conversationActive = fil.conversation;
        _pageMessages = fil.page;
        _totalMessages = fil.total;
        _messages =
            reinitialiser ? fil.elements : [..._messages, ...fil.elements];
        _conversations = [
          for (final c in _conversations)
            if (c.id == fil.conversation.id) fil.conversation else c,
        ];
        _chargementFil = false;
        _chargementSuiteFil = false;
      });
      ref.invalidate(nonLusMessagesProvider);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        if (reinitialiser) {
          _erreurFil = e;
          _chargementFil = false;
        } else {
          _erreurEnvoi = messageErreur(e);
          _chargementSuiteFil = false;
        }
      });
    }
  }

  Future<void> _envoyerReponse() async {
    final conv = _conversationActive;
    if (conv == null || conv.estAnnonceClasse || _envoiEnCours) return;
    final contenu = _messageCtrl.text.trim();
    if (contenu.isEmpty) {
      setState(() => _erreurEnvoi = 'Écris un message avant d\'envoyer.');
      return;
    }
    if (contenu.length > longueurMaxMessage) {
      setState(() => _erreurEnvoi =
          'Le message ne doit pas dépasser $longueurMaxMessage caractères.');
      return;
    }
    setState(() {
      _envoiEnCours = true;
      _erreurEnvoi = null;
    });
    try {
      await ref.read(apiProvider).envoyerMessage(conv.id, contenu);
      if (!mounted) return;
      _messageCtrl.clear();
      setState(() => _envoiEnCours = false);
      await _chargerFil(conv.id, reinitialiser: true);
      await _chargerConversations(reinitialiser: true);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _envoiEnCours = false;
        _erreurEnvoi = messageErreur(e);
      });
    }
  }

  Future<void> _nouvelleConversation() async {
    List<EnseignantEleve> bruts;
    try {
      bruts = await ref.read(apiProvider).enseignantsEleve();
    } on Object catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(messageErreur(e))),
      );
      return;
    }
    if (!mounted) return;
    final enseignants = regrouperEnseignants(bruts);
    if (enseignants.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Aucun enseignant n\'est rattaché à tes classes pour le moment.'),
        ),
      );
      return;
    }

    final creee = await showDialog<ConversationEleve>(
      context: context,
      builder: (_) => _DialogueNouveauMessage(enseignants: enseignants),
    );

    if (creee != null && mounted) {
      ref.invalidate(enseignantsEleveProvider);
      await _chargerConversations(reinitialiser: true);
      if (mounted) await _chargerFil(creee.id, reinitialiser: true);
    }
  }

  List<ConversationEleve> get _conversationsFiltrees => switch (_filtre) {
        'annonces' =>
          _conversations.where((c) => c.estAnnonceClasse).toList(),
        'conversations' =>
          _conversations.where((c) => !c.estAnnonceClasse).toList(),
        _ => _conversations,
      };

  String get _messageVide => switch (_filtre) {
        'annonces' => 'Aucune annonce de classe pour le moment.',
        'conversations' => 'Aucune conversation pour le moment.',
        _ => 'Aucun message pour le moment.',
      };

  @override
  Widget build(BuildContext context) {
    final largeur = Largeur.depuis(context);
    final split = largeur == Largeur.large;
    final nonLus = ref.watch(nonLusMessagesProvider).valueOrNull ?? 0;

    if (!split && _conversationSelectionneeId != null) {
      return Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Tailles.largeurContenu),
          child: _VueFil(
            afficherRetour: true,
            conversation: _conversationActive,
            messages: _messages,
            chargement: _chargementFil,
            chargementSuite: _chargementSuiteFil,
            total: _totalMessages,
            erreur: _erreurFil,
            erreurEnvoi: _erreurEnvoi,
            envoiEnCours: _envoiEnCours,
            controleur: _messageCtrl,
            onRetour: () => setState(() {
              _conversationSelectionneeId = null;
              _conversationActive = null;
              _messages = const [];
              _erreurFil = null;
              _erreurEnvoi = null;
            }),
            onActualiser: () {
              final id = _conversationSelectionneeId;
              if (id != null) _chargerFil(id, reinitialiser: true);
            },
            onChargerPlus: () {
              final id = _conversationSelectionneeId;
              if (id != null) _chargerFil(id, reinitialiser: false);
            },
            onEnvoyer: _envoyerReponse,
            onReconnexion: () =>
                ref.read(sessionProvider.notifier).deconnecter(),
          ),
        ),
      );
    }

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Tailles.largeurContenu),
        child: Column(
          children: [
            _EnteteMessages(
              nonLus: nonLus,
              chargement: _chargementListe,
              onActualiser: _actualiserTout,
              onNouveau: _nouvelleConversation,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Espace.x3),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: Espace.x1,
                  runSpacing: Espace.x1,
                  children: [
                    for (final entree in const [
                      ('tout', 'Tout'),
                      ('annonces', 'Annonces'),
                      ('conversations', 'Conversations'),
                    ])
                      ChoiceChip(
                        label: Text(entree.$2),
                        selected: _filtre == entree.$1,
                        onSelected: (_) => setState(() => _filtre = entree.$1),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Espace.x1),
            Expanded(
              child: split
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: 360,
                          child: _construireListeConversations(),
                        ),
                        const VerticalDivider(),
                        Expanded(
                          child: _conversationSelectionneeId == null
                              ? const EtatVide(
                                  message:
                                      'Choisis une conversation ou une annonce pour la lire.',
                                  icone: Icons.mail_outline,
                                )
                              : _VueFil(
                                  afficherRetour: false,
                                  conversation: _conversationActive,
                                  messages: _messages,
                                  chargement: _chargementFil,
                                  chargementSuite: _chargementSuiteFil,
                                  total: _totalMessages,
                                  erreur: _erreurFil,
                                  erreurEnvoi: _erreurEnvoi,
                                  envoiEnCours: _envoiEnCours,
                                  controleur: _messageCtrl,
                                  onRetour: () {},
                                  onActualiser: () {
                                    final id = _conversationSelectionneeId;
                                    if (id != null) {
                                      _chargerFil(id, reinitialiser: true);
                                    }
                                  },
                                  onChargerPlus: () {
                                    final id = _conversationSelectionneeId;
                                    if (id != null) {
                                      _chargerFil(id, reinitialiser: false);
                                    }
                                  },
                                  onEnvoyer: _envoyerReponse,
                                  onReconnexion: () => ref
                                      .read(sessionProvider.notifier)
                                      .deconnecter(),
                                ),
                        ),
                      ],
                    )
                  : _construireListeConversations(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _construireListeConversations() {
    if (_chargementListe) {
      return const EtatChargement(libelle: 'Chargement des messages');
    }
    if (_erreurListe != null) {
      return EtatErreur(
        message: messageErreur(_erreurListe!),
        onReessayer: () => _chargerConversations(reinitialiser: true),
        actionSecondaire: estErreurSessionExpiree(_erreurListe!)
            ? FilledButton(
                onPressed: () =>
                    ref.read(sessionProvider.notifier).deconnecter(),
                child: const Text('Me reconnecter'),
              )
            : null,
      );
    }

    final visibles = _conversationsFiltrees;
    if (visibles.isEmpty) {
      return EtatVide(
        message: _messageVide,
        icone: Icons.mail_outline,
      );
    }

    return ListView(
      padding: const EdgeInsets.all(Espace.x3),
      children: [
        for (final conv in visibles)
          Padding(
            padding: const EdgeInsets.only(bottom: Espace.x2),
            child: _CarteConversation(
              conversation: conv,
              selectionnee: conv.id == _conversationSelectionneeId,
              onTap: () => _chargerFil(conv.id, reinitialiser: true),
            ),
          ),
        if (_conversations.length < _totalListe) ...[
          if (_erreurSuiteListe != null) ...[
            Carte(
              couleur: Couleurs.fondRouge,
              child: Text(
                messageErreur(_erreurSuiteListe!),
                style: const TextStyle(color: Couleurs.rouge),
              ),
            ),
            const SizedBox(height: Espace.x1),
          ],
          Center(
            child: OutlinedButton(
              onPressed: _chargementSuiteListe
                  ? null
                  : () => _chargerConversations(reinitialiser: false),
              child: _chargementSuiteListe
                  ? const SizedBox(
                      width: Tailles.icone,
                      height: Tailles.icone,
                      child:
                          CircularProgressIndicator(strokeWidth: Tailles.trait),
                    )
                  : Text(
                      'Charger plus (${_conversations.length} / $_totalListe)',
                    ),
            ),
          ),
        ],
      ],
    );
  }
}

class _EnteteMessages extends StatelessWidget {
  const _EnteteMessages({
    required this.nonLus,
    required this.chargement,
    required this.onActualiser,
    required this.onNouveau,
  });

  final int nonLus;
  final bool chargement;
  final VoidCallback onActualiser;
  final VoidCallback onNouveau;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding:
          const EdgeInsets.fromLTRB(Espace.x3, Espace.x3, Espace.x3, Espace.x1),
      child: Wrap(
        spacing: Espace.x2,
        runSpacing: Espace.x1,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                header: true,
                child:
                    Text('Messages', style: theme.textTheme.headlineMedium),
              ),
              if (nonLus > 0) ...[
                const SizedBox(width: Espace.x1),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: Espace.x1, vertical: 2),
                  decoration: BoxDecoration(
                    color: Couleurs.teal,
                    borderRadius: BorderRadius.circular(Tailles.rayonPetit),
                  ),
                  child: Text(
                    '$nonLus non lu${nonLus > 1 ? 's' : ''}',
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: Couleurs.surface),
                  ),
                ),
              ],
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Actualiser',
                onPressed: chargement ? null : onActualiser,
                icon: const Icon(Icons.refresh),
              ),
              const SizedBox(width: Espace.x1),
              FilledButton.icon(
                onPressed: onNouveau,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Nouveau message'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CarteConversation extends StatelessWidget {
  const _CarteConversation({
    required this.conversation,
    required this.selectionnee,
    required this.onTap,
  });

  final ConversationEleve conversation;
  final bool selectionnee;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final annonce = conversation.estAnnonceClasse;
    final titre = conversation.titre?.trim().isNotEmpty == true
        ? conversation.titre!
        : (annonce ? 'Annonce de classe' : 'Discussion avec ton enseignant');
    final enseignant = conversation.enseignantNom ?? 'Non disponible';
    final classe = conversation.classeNom ?? 'Non disponible';

    return Material(
      color: selectionnee ? Couleurs.fondTeal : Couleurs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Tailles.rayon),
        side: BorderSide(
          color: conversation.nonLus > 0 ? Couleurs.teal : Couleurs.bordure,
          width: conversation.nonLus > 0 ? Tailles.trait : Tailles.traitFin,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(Tailles.rayon),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Espace.x2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: Espace.x1, vertical: 2),
                    decoration: BoxDecoration(
                      color: annonce
                          ? Couleurs.orange.withValues(alpha: 0.16)
                          : Couleurs.fondTeal,
                      borderRadius: BorderRadius.circular(Tailles.rayonPetit),
                    ),
                    child: Text(
                      annonce ? 'Annonce · Lecture seule' : 'Conversation',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: annonce ? Couleurs.texte : Couleurs.teal,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (conversation.nonLus > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: Espace.x1, vertical: 2),
                      decoration: BoxDecoration(
                        color: Couleurs.teal,
                        borderRadius:
                            BorderRadius.circular(Tailles.rayonPetit),
                      ),
                      child: Text(
                        '${conversation.nonLus} non lu${conversation.nonLus > 1 ? 's' : ''}',
                        style: theme.textTheme.labelSmall
                            ?.copyWith(color: Couleurs.surface),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: Espace.x1),
              Text(titre, style: theme.textTheme.titleMedium),
              const SizedBox(height: Espace.x1 / 2),
              Text(
                annonce
                    ? 'Classe : $classe · Enseignant : $enseignant'
                    : 'Enseignant : $enseignant',
                style: theme.textTheme.bodySmall,
              ),
              if (conversation.dernierMessage != null &&
                  conversation.dernierMessage!.isNotEmpty) ...[
                const SizedBox(height: Espace.x1),
                Text(
                  conversation.dernierMessage!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: Espace.x1 / 2),
              Text(
                conversation.dernierMessageLe != null
                    ? formaterDate(conversation.dernierMessageLe!)
                    : (conversation.modifieLe != null
                        ? formaterDate(conversation.modifieLe!)
                        : 'Non disponible'),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VueFil extends StatelessWidget {
  const _VueFil({
    required this.afficherRetour,
    required this.conversation,
    required this.messages,
    required this.chargement,
    required this.chargementSuite,
    required this.total,
    required this.erreur,
    required this.erreurEnvoi,
    required this.envoiEnCours,
    required this.controleur,
    required this.onRetour,
    required this.onActualiser,
    required this.onChargerPlus,
    required this.onEnvoyer,
    required this.onReconnexion,
  });

  final bool afficherRetour;
  final ConversationEleve? conversation;
  final List<MessageEleve> messages;
  final bool chargement;
  final bool chargementSuite;
  final int total;
  final Object? erreur;
  final String? erreurEnvoi;
  final bool envoiEnCours;
  final TextEditingController controleur;
  final VoidCallback onRetour;
  final VoidCallback onActualiser;
  final VoidCallback onChargerPlus;
  final VoidCallback onEnvoyer;
  final VoidCallback onReconnexion;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final conv = conversation;
    final annonce = conv?.estAnnonceClasse ?? false;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
              Espace.x2, Espace.x2, Espace.x2, Espace.x1),
          child: Row(
            children: [
              if (afficherRetour)
                IconButton(
                  tooltip: 'Retour aux messages',
                  onPressed: onRetour,
                  icon: const Icon(Icons.arrow_back),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      conv?.titre?.trim().isNotEmpty == true
                          ? conv!.titre!
                          : (annonce ? 'Annonce de classe' : 'Conversation'),
                      style: theme.textTheme.titleMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (conv != null)
                      Text(
                        annonce
                            ? 'Classe : ${conv.classeNom ?? 'Non disponible'} · ${conv.enseignantNom ?? 'Non disponible'}'
                            : 'Enseignant : ${conv.enseignantNom ?? 'Non disponible'}',
                        style: theme.textTheme.bodySmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Actualiser',
                onPressed: chargement ? null : onActualiser,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
        ),
        const Divider(),
        Expanded(
          child: _contenuFil(context, theme),
        ),
        if (!chargement && erreur == null && conv != null) ...[
          const Divider(),
          if (annonce)
            const Padding(
              padding: EdgeInsets.all(Espace.x2),
              child: Carte(
                couleur: Couleurs.fondTeal,
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: Couleurs.teal),
                    SizedBox(width: Espace.x1),
                    Expanded(
                      child: Text(
                        'Annonce de classe en lecture seule. Tu ne peux pas répondre à une annonce.',
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.all(Espace.x2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (erreurEnvoi != null) ...[
                    Text(
                      erreurEnvoi!,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: Couleurs.rouge),
                    ),
                    const SizedBox(height: Espace.x1),
                  ],
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: controleur,
                          enabled: !envoiEnCours,
                          minLines: 1,
                          maxLines: 4,
                          maxLength: longueurMaxMessage,
                          decoration: const InputDecoration(
                            labelText: 'Répondre à ton enseignant',
                          ),
                        ),
                      ),
                      const SizedBox(width: Espace.x1),
                      FilledButton(
                        onPressed: envoiEnCours ? null : onEnvoyer,
                        child: envoiEnCours
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: Tailles.trait),
                              )
                            : const Text('Envoyer'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Widget _contenuFil(BuildContext context, ThemeData theme) {
    if (chargement) {
      return const EtatChargement(libelle: 'Chargement de la conversation');
    }
    if (erreur != null) {
      return EtatErreur(
        message: messageErreur(erreur!),
        onReessayer: onActualiser,
        actionSecondaire: estErreurSessionExpiree(erreur!)
            ? FilledButton(
                onPressed: onReconnexion,
                child: const Text('Me reconnecter'),
              )
            : null,
      );
    }
    if (messages.isEmpty) {
      return const EtatVide(
        message: 'Aucun message dans cette conversation pour le moment.',
        icone: Icons.chat_bubble_outline,
      );
    }

    return ListView(
      padding: const EdgeInsets.all(Espace.x2),
      children: [
        for (final msg in messages)
          Padding(
            padding: const EdgeInsets.only(bottom: Espace.x2),
            child: Align(
              alignment: msg.auteurRole == 'eleve'
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Carte(
                  couleur: msg.auteurRole == 'eleve'
                      ? Couleurs.fondTeal
                      : Couleurs.surface,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              msg.auteurRole == 'eleve'
                                  ? 'Moi'
                                  : (msg.auteurNom ?? 'Enseignant'),
                              style: theme.textTheme.labelMedium
                                  ?.copyWith(color: Couleurs.teal),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: Espace.x1),
                          Text(
                            msg.creeLe != null
                                ? formaterDate(msg.creeLe!)
                                : 'Non disponible',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: Espace.x1),
                      Text(msg.contenu, style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (messages.length < total)
          Center(
            child: OutlinedButton(
              onPressed: chargementSuite ? null : onChargerPlus,
              child: chargementSuite
                  ? const SizedBox(
                      width: Tailles.icone,
                      height: Tailles.icone,
                      child:
                          CircularProgressIndicator(strokeWidth: Tailles.trait),
                    )
                  : Text('Charger plus (${messages.length} / $total)'),
            ),
          ),
      ],
    );
  }
}

class _DialogueNouveauMessage extends ConsumerStatefulWidget {
  const _DialogueNouveauMessage({required this.enseignants});

  final List<EnseignantDestinataire> enseignants;

  @override
  ConsumerState<_DialogueNouveauMessage> createState() =>
      _EtatDialogueNouveauMessage();
}

class _EtatDialogueNouveauMessage
    extends ConsumerState<_DialogueNouveauMessage> {
  late String _enseignantId = widget.enseignants.first.id;
  final _titreCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();
  String? _erreur;
  bool _envoi = false;

  @override
  void dispose() {
    _titreCtrl.dispose();
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _envoyer() async {
    final msg = _messageCtrl.text.trim();
    final titre = _titreCtrl.text.trim();
    if (msg.isEmpty) {
      setState(() => _erreur = 'Écris un message avant d\'envoyer.');
      return;
    }
    if (msg.length > longueurMaxMessage) {
      setState(() => _erreur =
          'Le message ne doit pas dépasser $longueurMaxMessage caractères.');
      return;
    }
    if (titre.length > longueurMaxTitreMessage) {
      setState(() => _erreur =
          'L\'objet ne doit pas dépasser $longueurMaxTitreMessage caractères.');
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      final conv = await ref.read(apiProvider).creerConversation(
            enseignantId: _enseignantId,
            titre: titre.isEmpty ? null : titre,
            messageInitial: msg,
          );
      if (mounted) Navigator.of(context).pop(conv);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _envoi = false;
          _erreur = messageErreur(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Écrire à un enseignant'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _enseignantId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Enseignant',
                ),
                items: [
                  for (final e in widget.enseignants)
                    DropdownMenuItem<String>(
                      value: e.id,
                      child: Text(
                        e.libelle,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _envoi
                    ? null
                    : (v) {
                        if (v != null) setState(() => _enseignantId = v);
                      },
              ),
              const SizedBox(height: Espace.x2),
              TextField(
                controller: _titreCtrl,
                enabled: !_envoi,
                maxLength: longueurMaxTitreMessage,
                decoration: const InputDecoration(
                  labelText: 'Objet (facultatif)',
                ),
              ),
              const SizedBox(height: Espace.x1),
              TextField(
                controller: _messageCtrl,
                enabled: !_envoi,
                minLines: 3,
                maxLines: 5,
                maxLength: longueurMaxMessage,
                decoration: const InputDecoration(
                  labelText: 'Message (texte uniquement)',
                ),
              ),
              if (_erreur != null) ...[
                const SizedBox(height: Espace.x1),
                Text(
                  _erreur!,
                  style: const TextStyle(color: Couleurs.rouge),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _envoi ? null : () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _envoi ? null : _envoyer,
          child: _envoi
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: Tailles.trait),
                )
              : const Text('Envoyer'),
        ),
      ],
    );
  }
}
