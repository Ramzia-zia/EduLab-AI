import 'package:edulab_backoffice/core/donnees/depot.dart';
import 'package:edulab_backoffice/core/donnees/modeles_provisoires.dart';
import 'package:edulab_backoffice/features/enseignant/ecran_messages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
      'Nouveau message : bouton A un eleve desactive si classe sans eleves',
      (tester) async {
    final conteneur = ProviderContainer(
      overrides: [
        conversationsProvider.overrideWith((ref) async => const []),
        classesProvider.overrideWith((ref) async => [
              ClasseResume(
                id: 'classe1',
                nom: 'Classe Test',
                abreviation: 'CT',
                niveau: 'Terminale',
                nb_eleves: 0,
              ),
            ]),
        nonLusMessagesProvider.overrideWith((ref) async => 0),
        depotProvider.overrideWith((ref) => _DepotFactice()),
      ],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: conteneur,
        child: const MaterialApp(home: EcranMessagesEnseignant()),
      ),
    );

    await tester.pumpAndSettle();

    await tester.tap(find.text('Nouveau message'));
    await tester.pumpAndSettle();

    // Le type initial est 'classe', donc eleves est vide
    // et le bouton "À un élève" doit être désactivé
    final boutonEleve = find.descendant(
      of: find.byType(SegmentedButton<String>),
      matching: find.text('À un élève'),
    );
    expect(boutonEleve, findsOneWidget);

    // Verifier que le bouton est desactive (enabled=false dans ButtonSegment)
    final segmentedButton = tester.widget<SegmentedButton<String>>(
      find.byType(SegmentedButton<String>),
    );
    final segmentEleve = segmentedButton.segments
        .firstWhere((s) => s.value == 'eleve', orElse: () => throw 'Non trouve');
    
    // Initialement type='classe', donc eleves=[], donc enabled doit être false
    // (enabled: type == 'eleve' || eleves.isNotEmpty)
    expect(segmentEleve.enabled, false);
  });
}

class _DepotFactice extends DepotDonnees {
  @override
  Future<List<EleveClasse>> elevesClasse(String classeId) async {
    return [];
  }

  @override
  Future<Conversation> creerConversation({
    required String destinataireType,
    String? classeId,
    String? eleveId,
    String? titre,
    String? messageInitial,
  }) async {
    throw UnimplementedError();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
