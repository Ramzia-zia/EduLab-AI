import 'package:flutter/material.dart';

class IframeDemoLaboratoire extends StatelessWidget {
  const IframeDemoLaboratoire({super.key, required this.experienceId});
  final String experienceId;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'Démonstration 3D disponible dans le navigateur ($experienceId).',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
