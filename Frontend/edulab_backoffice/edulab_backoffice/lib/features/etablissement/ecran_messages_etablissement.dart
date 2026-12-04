import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/donnees/depot.dart';
import '../../core/donnees/modeles_provisoires.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/cartes.dart';
import '../../core/widgets/etat.dart';

class EcranMessagesEtablissement extends ConsumerStatefulWidget {
  const EcranMessagesEtablissement({super.key});

  @override
  ConsumerState<EcranMessagesEtablissement> createState() =>
      _EcranMessagesEtablissementState();
}

class _EcranMessagesEtablissementState
    extends ConsumerState<EcranMessagesEtablissement> {
  int _onglet = 0; // 0 = conversations, 1 = journal
  String _recherche = '';
  bool _chargementFil = false;
  String? _erreur;

  void _actualiser() {
    ref.invalidate(conversationsEtablissementProvider);
    ref.invalidate(journalMessagesEtablissementProvider);
  }

  Future<void> _consulter(Conversation conv) async {
    setState(() {
      _chargementFil = true;
      _erreur = null;
    });
    try {
      final fil = await ref
          .read(depotProvider)
          .consulterConversationEtablissement(conv.id);
      ref.invalidate(journalMessagesEtablissementProvider);
      if (!mounted) return;
      setState(() => _chargementFil = false);
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(conv.titre?.isNotEmpty == true
              ? conv.titre!
              : 'Échanges de la conversation'),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Enseignant : ${conv.enseignantNom ?? conv.enseignantId} · '
                    '${conv.destinataireType == 'classe' ? 'Classe : ${conv.classeNom ?? conv.classeId}' : 'Élève : ${conv.eleveNom ?? conv.eleveId}'}',
                    style: const TextStyle(color: Couleurs.texteDiscret),
                  ),
                  const Divider(height: Espace.m),
                  if (fil.messages.isEmpty)
                    const Text('Aucun message dans cette conversation.')
                  else
                    for (final m in fil.messages)
                      Container(
                        margin: const EdgeInsets.only(bottom: Espace.xs),
                        padding: const EdgeInsets.all(Espace.s),
                        decoration: BoxDecoration(
                          color: Couleurs.carte,
                          borderRadius: BorderRadius.circular(Rayon.carte),
                          border: Border.all(color: Couleurs.bordure),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${m.auteurNom ?? m.auteurRole} (${m.auteurRole}) · ${m.creeLe != null ? _formaterHorodatage(m.creeLe!) : ''}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: Espace.xs / 2),
                            Text(m.contenu),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Fermer'),
            ),
          ],
        ),
      );
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _chargementFil = false;
          _erreur = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageDefilante(enfants: [
      EnTetePage(
        titre: 'Messagerie de l’établissement',
        sous_titre:
            'Consultation encadrée des échanges enseignants-élèves (chaque lecture est journalisée).',
        droite: OutlinedButton.icon(
          onPressed: _actualiser,
          icon: const Icon(Icons.refresh),
          label: const Text('Actualiser'),
        ),
      ),
      if (_chargementFil) const LinearProgressIndicator(),
      if (_erreur != null)
        MessageEtat(
          icone: Icons.error_outline,
          couleur: Couleurs.rouge,
          message: _erreur!,
          libelle_action: 'Fermer',
          sur_action: () => setState(() => _erreur = null),
        ),
      SegmentedButton<int>(
        segments: const [
          ButtonSegment(value: 0, label: Text('Conversations')),
          ButtonSegment(value: 1, label: Text('Journal des consultations')),
        ],
        selected: {_onglet},
        onSelectionChanged: (s) => setState(() => _onglet = s.first),
      ),
      if (_onglet == 0)
        EtatAsync<List<Conversation>>(
          valeur: ref.watch(conversationsEtablissementProvider),
          sur_reessayer: () =>
              ref.invalidate(conversationsEtablissementProvider),
          est_vide: (l) => l.isEmpty,
          message_vide: 'Aucune conversation enregistrée dans votre établissement.',
          construire: (convs) {
            final q = _recherche.trim().toLowerCase();
            final filtrees = [
              for (final c in convs)
                if (q.isEmpty ||
                    (c.enseignantNom ?? '').toLowerCase().contains(q) ||
                    (c.eleveNom ?? '').toLowerCase().contains(q) ||
                    (c.classeNom ?? '').toLowerCase().contains(q) ||
                    (c.titre ?? '').toLowerCase().contains(q))
                  c,
            ];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Panneau(
                  enfant: TextField(
                    decoration: const InputDecoration(
                      labelText: 'Filtrer par enseignant, élève ou classe',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (v) => setState(() => _recherche = v),
                  ),
                ),
                const SizedBox(height: Espace.m),
                Panneau(
                  enfant: filtrees.isEmpty
                      ? const Text('Aucune conversation correspondante.')
                      : LayoutBuilder(
                          builder: (context, contraintes) {
                            final compact =
                                contraintes.maxWidth < Largeur.compact;
                            return Column(
                              children: [
                                for (var i = 0; i < filtrees.length; i++) ...[
                                  if (i > 0) const Divider(height: 1),
                                  if (compact)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: Espace.xs),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${filtrees[i].enseignantNom ?? 'Enseignant'} -> '
                                            '${filtrees[i].destinataireType == 'classe' ? 'Classe ${filtrees[i].classeNom ?? ''}' : filtrees[i].eleveNom ?? 'Élève'}',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w700),
                                          ),
                                          Text(
                                            filtrees[i].titre?.isNotEmpty ==
                                                    true
                                                ? filtrees[i].titre!
                                                : 'Conversation',
                                            style: const TextStyle(
                                                color: Couleurs.texteDiscret),
                                          ),
                                          const SizedBox(height: Espace.xs),
                                          OutlinedButton(
                                            onPressed: () =>
                                                _consulter(filtrees[i]),
                                            child: const Text('Consulter'),
                                          ),
                                        ],
                                      ),
                                    )
                                  else
                                    ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(
                                        '${filtrees[i].enseignantNom ?? 'Enseignant'} -> '
                                        '${filtrees[i].destinataireType == 'classe' ? 'Classe ${filtrees[i].classeNom ?? ''}' : filtrees[i].eleveNom ?? 'Élève'}',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700),
                                      ),
                                      subtitle: Text(
                                          filtrees[i].titre?.isNotEmpty == true
                                              ? filtrees[i].titre!
                                              : 'Conversation'),
                                      trailing: OutlinedButton(
                                        onPressed: () =>
                                            _consulter(filtrees[i]),
                                        child: const Text('Consulter'),
                                      ),
                                    ),
                                ],
                              ],
                            );
                          },
                        ),
                ),
              ],
            );
          },
        )
      else
        EtatAsync<List<JournalConsultationMessage>>(
          valeur: ref.watch(journalMessagesEtablissementProvider),
          sur_reessayer: () =>
              ref.invalidate(journalMessagesEtablissementProvider),
          est_vide: (l) => l.isEmpty,
          message_vide: 'Aucune consultation enregistrée pour le moment.',
          construire: (lignes) => Panneau(
            enfant: Column(
              children: [
                for (var i = 0; i < lignes.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(lignes[i].conversationTitre ??
                        'Conversation ${lignes[i].conversationId}'),
                    subtitle: Text(
                        'Consultée par ${lignes[i].consulteParNom ?? lignes[i].consultePar}'),
                    trailing: Text(_formaterHorodatage(lignes[i].consulteLe)),
                  ),
                ],
              ],
            ),
          ),
        ),
    ]);
  }

  String _formaterHorodatage(DateTime dt) {
    final d = dt.toLocal();
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} '
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }
}
