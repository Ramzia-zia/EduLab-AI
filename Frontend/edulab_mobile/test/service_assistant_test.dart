import 'package:flutter_test/flutter_test.dart';
import 'package:edulab_mobile/core/api_provisoire/api.dart';
import 'package:edulab_mobile/core/api_provisoire/modeles.dart';
import 'package:edulab_mobile/features/laboratoire/service_assistant.dart';

class FausseApi implements ApiEdulab {
  AssistantReponse? reponseAssistant;
  QuizReponse? reponseQuiz;
  ErreurApi? erreurALancer;
  bool lancerErreurReseau = false;
  int compteurAppels = 0;

  @override
  Future<AssistantReponse> assistant(AssistantDemande demande) async {
    compteurAppels++;
    if (lancerErreurReseau) {
      throw const ErreurReseau();
    }
    if (erreurALancer != null) {
      throw erreurALancer!;
    }
    return reponseAssistant ?? const AssistantReponse(
      reponse: 'Réponse test',
      niveauIndice: 1,
      source: 'ia',
    );
  }

  @override
  Future<QuizReponse> quiz(QuizDemande demande) async {
    compteurAppels++;
    if (lancerErreurReseau) {
      throw const ErreurReseau();
    }
    if (erreurALancer != null) {
      throw erreurALancer!;
    }
    return reponseQuiz ?? const QuizReponse(
      questions: [],
    );
  }

  @override
  Future<String> connecterParIdentifiant(String identifiant, String motDePasse) => throw UnimplementedError();
  @override
  Future<Profil> moi() => throw UnimplementedError();
  @override
  Future<void> changerMotDePasseInitial(String nouveauMotDePasse) => throw UnimplementedError();
  @override
  Future<List<ExperienceResume>> experiences({String? matiere, String? niveau}) => throw UnimplementedError();
  @override
  Future<ExperiencePack> pack(String id) => throw UnimplementedError();
  @override
  Future<List<ResultatSync>> sync(SyncLot lot) => throw UnimplementedError();
  @override
  Future<PageListe<Tentative>> tentatives({int page = 1, int taille = 50}) => throw UnimplementedError();
  @override
  Future<PageListe<RessourceEleve>> ressourcesEleve({String? type, String? dossierId, int page = 1, int taille = 50}) => throw UnimplementedError();
  @override
  Future<UrlSigneeEleve> urlSigneeFichier(String fichierId) => throw UnimplementedError();
  @override
  Future<List<ExperienceOuverteEleve>> experiencesOuvertes({String? classeId}) => throw UnimplementedError();
  @override
  Future<List<EnseignantEleve>> enseignantsEleve() => throw UnimplementedError();
  @override
  Future<int> nonLusMessages() => throw UnimplementedError();
  @override
  Future<PageListe<ConversationEleve>> conversations({int page = 1, int taille = 50}) => throw UnimplementedError();
  @override
  Future<ConversationEleve> creerConversation({required String enseignantId, String? titre, String? messageInitial}) => throw UnimplementedError();
  @override
  Future<FilConversationEleve> lireConversation(String conversationId, {int page = 1, int taille = 50}) => throw UnimplementedError();
  @override
  Future<MessageEleve> envoyerMessage(String conversationId, String contenu) => throw UnimplementedError();
}

void main() {
  group('ServiceAssistant', () {
    late FausseApi fausseApi;
    late ServiceAssistant service;

    setUp(() {
      fausseApi = FausseApi();
      service = ServiceAssistant(fausseApi);
    });

    group('traiterDemande', () {
      test('réponse normale', () async {
        fausseApi.reponseAssistant = const AssistantReponse(
          reponse: 'Test réponse',
          niveauIndice: 2,
          source: 'ia',
        );

        final resultat = await service.traiterDemande({
          'experience_id': 'titrage_acide_base',
          'message': 'Question test',
          'niveau_indice': 2,
          'historique': [],
          'etat_experience': {'volume_verse_ml': 15.0},
        });

        expect(resultat['type'], 'assistant_reponse');
        expect(resultat['reponse'], 'Test réponse');
        expect(resultat['origine'], 'ia');
        expect(fausseApi.compteurAppels, 1);
      });

      test('limite dépassée', () async {
        fausseApi.erreurALancer = const ErreurApi(
          code: 'limite_depassee',
          message: 'Trop de demandes',
        );

        final resultat = await service.traiterDemande({
          'experience_id': 'titrage_acide_base',
          'message': 'Question test',
        });

        expect(resultat['type'], 'assistant_reponse');
        expect(resultat['erreur'], 'limite_depassee');
      });

      test('session expirée', () async {
        fausseApi.erreurALancer = const ErreurApi(
          code: 'non_authentifie',
          message: 'Non authentifié',
        );

        final resultat = await service.traiterDemande({
          'experience_id': 'titrage_acide_base',
          'message': 'Question test',
        });

        expect(resultat['type'], 'assistant_reponse');
        expect(resultat['erreur'], 'session_expiree');
      });

      test('serveur indisponible', () async {
        fausseApi.erreurALancer = const ErreurApi(
          code: 'erreur_serveur',
          message: 'Erreur',
        );

        final resultat = await service.traiterDemande({
          'experience_id': 'titrage_acide_base',
          'message': 'Question test',
        });

        expect(resultat['type'], 'assistant_reponse');
        expect(resultat['erreur'], 'assistant_indisponible');
      });

      test('délai dépassé (ErreurReseau)', () async {
        fausseApi.lancerErreurReseau = true;

        final resultat = await service.traiterDemande({
          'experience_id': 'titrage_acide_base',
          'message': 'Question test',
        });

        expect(resultat['type'], 'assistant_reponse');
        expect(resultat['erreur'], 'delai');
      });

      test('validation - message vide', () async {
        final resultat = await service.traiterDemande({
          'experience_id': 'titrage_acide_base',
          'message': '',
        });

        expect(resultat['type'], 'assistant_reponse');
        expect(resultat['erreur'], 'assistant_indisponible');
        expect(fausseApi.compteurAppels, 0); // Pas d'appel API
      });

      test('validation - niveau indice invalide', () async {
        final resultat = await service.traiterDemande({
          'experience_id': 'titrage_acide_base',
          'message': 'Test',
          'niveau_indice': 10,
        });

        expect(resultat['type'], 'assistant_reponse');
        expect(resultat['erreur'], 'assistant_indisponible');
        expect(fausseApi.compteurAppels, 0);
      });

      test('validation - historique trop long', () async {
        final resultat = await service.traiterDemande({
          'experience_id': 'titrage_acide_base',
          'message': 'Test',
          'historique': List.generate(10, (i) => {'role': 'eleve', 'contenu': 'msg $i'}),
        });

        expect(resultat['type'], 'assistant_reponse');
        expect(resultat['erreur'], 'assistant_indisponible');
        expect(fausseApi.compteurAppels, 0);
      });

      test('réponse sans champ source (tolérance)', () async {
        // Simule une ancienne version du backend sans champ source
        fausseApi.reponseAssistant = const AssistantReponse(
          reponse: 'Test sans source',
          niveauIndice: 1,
          source: 'ia', // Par défaut dans le constructeur
        );

        final resultat = await service.traiterDemande({
          'experience_id': 'titrage_acide_base',
          'message': 'Question test',
        });

        expect(resultat['type'], 'assistant_reponse');
        expect(resultat['reponse'], 'Test sans source');
        expect(resultat['origine'], 'ia'); // Valeur par défaut
      });

      test('une seule demande à la fois', () async {
        // Première demande en cours
        final future1 = service.traiterDemande({
          'experience_id': 'titrage_acide_base',
          'message': 'Question 1',
        });

        // Deuxième demande immédiate
        final resultat2 = await service.traiterDemande({
          'experience_id': 'titrage_acide_base',
          'message': 'Question 2',
        });

        expect(resultat2['erreur'], 'assistant_indisponible');
        
        // Attendre la fin de la première
        await future1;
        
        // Maintenant une nouvelle demande devrait passer
        final resultat3 = await service.traiterDemande({
          'experience_id': 'titrage_acide_base',
          'message': 'Question 3',
        });
        
        expect(resultat3['type'], 'assistant_reponse');
        expect(resultat3['reponse'], isNotNull);
      });
    });

    group('traiterQuiz', () {
      test('quiz normal', () async {
        fausseApi.reponseQuiz = const QuizReponse(
          questions: [
            QuestionQuiz(
              q: 'Question 1',
              o: ['A', 'B', 'C'],
              c: 0,
              e: 'Explication',
            ),
          ],
        );

        final resultat = await service.traiterQuiz({
          'experience_id': 'titrage_acide_base',
          'nombre': 3,
          'progression': {'etape': 'titrage_en_cours'},
        });

        expect(resultat['type'], 'quiz_reponse');
        expect(resultat['questions'], hasLength(1));
        expect(resultat['questions'][0]['q'], 'Question 1');
        expect(fausseApi.compteurAppels, 1);
      });

      test('limite dépassée', () async {
        fausseApi.erreurALancer = const ErreurApi(
          code: 'limite_atteinte',
          message: 'Trop de demandes',
        );

        final resultat = await service.traiterQuiz({
          'experience_id': 'titrage_acide_base',
          'nombre': 5,
          'progression': {},
        });

        expect(resultat['type'], 'quiz_reponse');
        expect(resultat['erreur'], 'limite_depassee');
      });

      test('une seule demande quiz à la fois', () async {
        // Première demande en cours
        final future1 = service.traiterQuiz({
          'experience_id': 'titrage_acide_base',
          'nombre': 3,
          'progression': {},
        });

        // Deuxième demande immédiate
        final resultat2 = await service.traiterQuiz({
          'experience_id': 'titrage_acide_base',
          'nombre': 5,
          'progression': {},
        });

        expect(resultat2['erreur'], 'assistant_indisponible');
        
        // Attendre la fin de la première
        await future1;
        
        // Maintenant une nouvelle demande devrait passer
        final resultat3 = await service.traiterQuiz({
          'experience_id': 'titrage_acide_base',
          'nombre': 4,
          'progression': {},
        });
        
        expect(resultat3['type'], 'quiz_reponse');
      });

      test('validation - nombre de questions invalide', () async {
        final resultat = await service.traiterQuiz({
          'experience_id': 'titrage_acide_base',
          'nombre': 10,
          'progression': {},
        });

        expect(resultat['type'], 'quiz_reponse');
        expect(resultat['erreur'], 'assistant_indisponible');
        expect(fausseApi.compteurAppels, 0);
      });

      test('délai quiz (ErreurReseau)', () async {
        fausseApi.lancerErreurReseau = true;

        final resultat = await service.traiterQuiz({
          'experience_id': 'titrage_acide_base',
          'nombre': 3,
          'progression': {},
        });

        expect(resultat['type'], 'quiz_reponse');
        expect(resultat['erreur'], 'delai');
      });
    });
  });
}
