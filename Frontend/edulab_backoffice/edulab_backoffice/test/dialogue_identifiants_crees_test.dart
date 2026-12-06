import 'package:edulab_backoffice/features/gestion/widgets/dialogue_identifiants_crees.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Mock du clipboard pour les tests
  final clipboardData = <String>[];

  setUp(() {
    clipboardData.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (MethodCall call) async {
      if (call.method == 'Clipboard.setData') {
        clipboardData.add(call.arguments['text'] as String);
        return null;
      }
      if (call.method == 'Clipboard.getData') {
        return <String, dynamic>{
          'text': clipboardData.isNotEmpty ? clipboardData.last : ''
        };
      }
      if (call.method == 'Clipboard.hasStrings') {
        return <String, dynamic>{'value': clipboardData.isNotEmpty};
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  group('DialogueIdentifiantsCrees', () {
    testWidgets('affiche les informations du compte', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => afficherIdentifiantsCrees(
                  context,
                  nomComplet: 'Mariam Tchacondoh',
                  identifiant: 'mariam.tchacondoh',
                  motDePasse: 'bafeni28',
                  urlConnexion: 'https://edulab.tg',
                ),
                child: const Text('Ouvrir'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();

      expect(find.text('Compte créé'), findsOneWidget);
      expect(find.textContaining('Mariam Tchacondoh'), findsOneWidget);
      expect(find.textContaining('mariam.tchacondoh'), findsOneWidget);
      expect(find.textContaining('bafeni28'), findsOneWidget);
      expect(find.textContaining('https://edulab.tg'), findsOneWidget);
      expect(
        find.text('Ces informations ne seront affichées qu\'une seule fois.'),
        findsOneWidget,
      );
    });

    testWidgets('affiche les trois boutons de copie', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => afficherIdentifiantsCrees(
                  context,
                  nomComplet: 'Test User',
                  identifiant: 'test.user',
                  motDePasse: 'pass1234',
                ),
                child: const Text('Ouvrir'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();

      expect(find.text('Copier l\'identifiant'), findsOneWidget);
      expect(find.text('Copier le mot de passe'), findsOneWidget);
      expect(find.text('Copier les deux'), findsOneWidget);
    });

    testWidgets('copie l\'identifiant dans le presse-papiers', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => afficherIdentifiantsCrees(
                  context,
                  nomComplet: 'Test User',
                  identifiant: 'test.user',
                  motDePasse: 'pass1234',
                ),
                child: const Text('Ouvrir'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Copier l\'identifiant'));
      await tester.pumpAndSettle();

      expect(clipboardData.last, 'test.user');
      expect(find.text('Identifiant copié dans le presse-papiers'), findsOneWidget);
    });

    testWidgets('copie le mot de passe dans le presse-papiers', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => afficherIdentifiantsCrees(
                  context,
                  nomComplet: 'Test User',
                  identifiant: 'test.user',
                  motDePasse: 'pass1234',
                ),
                child: const Text('Ouvrir'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Copier le mot de passe'));
      await tester.pumpAndSettle();

      expect(clipboardData.last, 'pass1234');
      expect(find.text('Mot de passe copié dans le presse-papiers'), findsOneWidget);
    });

    testWidgets('copie les deux dans le presse-papiers avec URL', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => afficherIdentifiantsCrees(
                  context,
                  nomComplet: 'Test User',
                  identifiant: 'test.user',
                  motDePasse: 'pass1234',
                  urlConnexion: 'https://edulab.tg',
                ),
                child: const Text('Ouvrir'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Copier les deux'));
      await tester.pumpAndSettle();

      final texte = clipboardData.last;
      expect(texte, contains('Nom : Test User'));
      expect(texte, contains('Identifiant : test.user'));
      expect(texte, contains('Mot de passe : pass1234'));
      expect(texte, contains('Connexion : https://edulab.tg'));
      expect(find.text('Tout copié dans le presse-papiers'), findsOneWidget);
    });

    testWidgets('copie les deux sans URL de connexion', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => afficherIdentifiantsCrees(
                  context,
                  nomComplet: 'Test User',
                  identifiant: 'test.user',
                  motDePasse: 'pass1234',
                  urlConnexion: null,
                ),
                child: const Text('Ouvrir'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Copier les deux'));
      await tester.pumpAndSettle();

      final texte = clipboardData.last;
      expect(texte, contains('Nom : Test User'));
      expect(texte, contains('Identifiant : test.user'));
      expect(texte, contains('Mot de passe : pass1234'));
      expect(texte, isNot(contains('Connexion :')));
    });

    testWidgets('le dialogue ne peut pas être fermé en cliquant à l\'extérieur',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => afficherIdentifiantsCrees(
                  context,
                  nomComplet: 'Test User',
                  identifiant: 'test.user',
                  motDePasse: 'pass1234',
                ),
                child: const Text('Ouvrir'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();

      expect(find.text('Compte créé'), findsOneWidget);

      // Tenter de cliquer à l'extérieur
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // Le dialogue est toujours ouvert
      expect(find.text('Compte créé'), findsOneWidget);
    });

    testWidgets('le bouton Fermer ferme le dialogue', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => afficherIdentifiantsCrees(
                  context,
                  nomComplet: 'Test User',
                  identifiant: 'test.user',
                  motDePasse: 'pass1234',
                ),
                child: const Text('Ouvrir'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();

      expect(find.text('Compte créé'), findsOneWidget);

      await tester.tap(find.text('Fermer'));
      await tester.pumpAndSettle();

      expect(find.text('Compte créé'), findsNothing);
    });

    testWidgets('affiche URL vide correctement', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => afficherIdentifiantsCrees(
                  context,
                  nomComplet: 'Test User',
                  identifiant: 'test.user',
                  motDePasse: 'pass1234',
                  urlConnexion: '',
                ),
                child: const Text('Ouvrir'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();

      // Pas de ligne Connexion si URL vide
      expect(find.textContaining('Connexion :'), findsNothing);
    });
  });
}
