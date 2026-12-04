import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/session.dart';
import '../../core/donnees/depot.dart';
import '../../core/donnees/modeles_provisoires.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/cartes.dart';
import '../../core/widgets/etat.dart';

class EcranProfilEnseignant extends ConsumerStatefulWidget {
  const EcranProfilEnseignant({super.key});

  @override
  ConsumerState<EcranProfilEnseignant> createState() =>
      _EcranProfilEnseignantState();
}

class _EcranProfilEnseignantState extends ConsumerState<EcranProfilEnseignant> {
  final _form = GlobalKey<FormState>();
  final _motDePasse = TextEditingController();
  final _confirmation = TextEditingController();
  bool _enCours = false;
  bool _masquer = true;

  @override
  void dispose() {
    _motDePasse.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _changerMotDePasse() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _enCours = true);
    try {
      await ref.read(sessionProvider.notifier).changerMotDePasseInitial(
            _motDePasse.text,
            ref.read(authentificationProvider),
          );
      if (!mounted) return;
      _motDePasse.clear();
      _confirmation.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mot de passe mis à jour.')),
      );
    } on Object catch (erreur) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$erreur')),
        );
      }
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return EtatAsync<ProfilDetail>(
      valeur: ref.watch(profilCourantProvider),
      sur_reessayer: () => ref.invalidate(profilCourantProvider),
      construire: (profil) => PageDefilante(enfants: [
        const EnTetePage(
          titre: 'Mon profil',
          sous_titre: 'Informations de votre compte et sécurité.',
        ),
        Panneau(
          titre: 'Informations personnelles',
          enfant: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _LigneProfil(libelle: 'Nom complet', valeur: profil.nom),
              _LigneProfil(
                libelle: 'Identifiant',
                valeur: profil.identifiant.isEmpty
                    ? 'Non disponible'
                    : profil.identifiant,
              ),
              _LigneProfil(
                libelle: 'Rôle',
                valeur: profil.role == 'enseignant' ? 'Enseignant' : profil.role,
              ),
              _LigneProfil(
                libelle: 'Établissement',
                valeur: profil.etablissementNom ?? 'Non disponible',
              ),
            ],
          ),
        ),
        Panneau(
          titre: 'Sécurité',
          enfant: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Modifier votre mot de passe de connexion.'),
                const SizedBox(height: Espace.s),
                TextFormField(
                  controller: _motDePasse,
                  obscureText: _masquer,
                  decoration: InputDecoration(
                    labelText: 'Nouveau mot de passe',
                    helperText: '12 caractères minimum.',
                    suffixIcon: IconButton(
                      tooltip: _masquer ? 'Afficher' : 'Masquer',
                      onPressed: () => setState(() => _masquer = !_masquer),
                      icon: Icon(_masquer
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined),
                    ),
                  ),
                  validator: (valeur) => valeur == null || valeur.length < 12
                      ? 'Le mot de passe doit contenir au moins 12 caractères.'
                      : null,
                ),
                const SizedBox(height: Espace.s),
                TextFormField(
                  controller: _confirmation,
                  obscureText: _masquer,
                  decoration: const InputDecoration(
                    labelText: 'Confirmer le mot de passe',
                  ),
                  validator: (valeur) => valeur != _motDePasse.text
                      ? 'Les mots de passe ne correspondent pas.'
                      : null,
                ),
                const SizedBox(height: Espace.m),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton(
                    onPressed: _enCours ? null : _changerMotDePasse,
                    child: Text(_enCours ? 'Enregistrement…' : 'Mettre à jour'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}

class _LigneProfil extends StatelessWidget {
  const _LigneProfil({required this.libelle, required this.valeur});
  final String libelle;
  final String valeur;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Espace.xs / 2),
      child: LayoutBuilder(
        builder: (context, contraintes) {
          if (contraintes.maxWidth < Largeur.compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(libelle,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(valeur),
              ],
            );
          }
          return Row(
            children: [
              SizedBox(
                width: 140,
                child: Text(libelle,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              Expanded(child: Text(valeur)),
            ],
          );
        },
      ),
    );
  }
}
