import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/theme.dart';

/// Widget d'accueil affiché tant que l'enseignant n'a pas encore lancé d'expérience.
/// Affiche 3 étapes pour commencer : créer des classes, ajouter des cours, envoyer un message.
/// Peut être masqué définitivement avec le bouton « Masquer et ne plus afficher ».
class BlocDemarrageEnseignant extends StatefulWidget {
  const BlocDemarrageEnseignant({super.key, required this.aLanceExperience});

  /// True si l'enseignant a déjà lancé au moins une expérience.
  final bool aLanceExperience;

  @override
  State<BlocDemarrageEnseignant> createState() =>
      _BlocDemarrageEnseignantState();
}

class _BlocDemarrageEnseignantState extends State<BlocDemarrageEnseignant> {
  static const _clePreference = 'onboarding_enseignant_masque';
  bool _masque = false;
  bool _chargement = true;

  @override
  void initState() {
    super.initState();
    _chargerPreference();
  }

  Future<void> _chargerPreference() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _masque = prefs.getBool(_clePreference) ?? false;
      _chargement = false;
    });
  }

  Future<void> _masquerDefinitivement() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_clePreference, true);
    if (!mounted) return;
    setState(() => _masque = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_chargement || _masque || widget.aLanceExperience) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(Espace.m),
      margin: const EdgeInsets.only(bottom: Espace.m),
      decoration: BoxDecoration(
        color: Couleurs.vertClair,
        borderRadius: BorderRadius.circular(Rayon.carte),
        border: Border.all(color: Couleurs.vert, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.school_outlined, color: Couleurs.vert, size: 28),
              const SizedBox(width: Espace.s),
              Expanded(
                child: Text(
                  'Bienvenue dans Edulab',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              TextButton.icon(
                onPressed: _masquerDefinitivement,
                icon: const Icon(Icons.close),
                label: const Text('Masquer'),
              ),
            ],
          ),
          const SizedBox(height: Espace.s),
          const Text(
            'Pour commencer, suivez ces 3 étapes :',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: Espace.s),
          _Etape(
            numero: 1,
            titre: 'Créez vos classes',
            description:
                'Allez dans « Classes » pour créer vos premières classes.',
          ),
          const SizedBox(height: Espace.xs),
          _Etape(
            numero: 2,
            titre: 'Ajoutez des cours ou exercices',
            description:
                'Allez dans « Mes cours » pour ajouter du contenu pédagogique et l\'attribuer à vos classes.',
          ),
          const SizedBox(height: Espace.xs),
          _Etape(
            numero: 3,
            titre: 'Envoyez un message avec une expérience',
            description:
                'Allez dans « Messages » pour envoyer une simulation à vos élèves.',
          ),
        ],
      ),
    );
  }
}

class _Etape extends StatelessWidget {
  const _Etape({
    required this.numero,
    required this.titre,
    required this.description,
  });

  final int numero;
  final String titre;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 16,
          backgroundColor: Couleurs.vert,
          child: Text(
            '$numero',
            style: const TextStyle(
              color: Couleurs.blanc,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: Espace.s),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titre,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: Espace.xs / 2),
              Text(
                description,
                style: const TextStyle(color: Couleurs.texteDiscret),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
