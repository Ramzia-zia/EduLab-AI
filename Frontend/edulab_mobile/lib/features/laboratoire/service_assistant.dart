import 'dart:convert';

import '../../core/api_provisoire/api.dart';
import '../../core/api_provisoire/modeles.dart';

/// Codes d'erreur utilisables par la page de simulation
const codesErreurAssistant = {
  'limite_depassee',
  'session_expiree',
  'assistant_indisponible',
  'delai',
};

/// Exceptions spécifiques pour le service assistant
class ExceptionReponseIllisible implements Exception {
  const ExceptionReponseIllisible(this.message);
  final String message;
  @override
  String toString() => 'ExceptionReponseIllisible: $message';
}

class ExceptionValidation implements Exception {
  const ExceptionValidation(this.message);
  final String message;
  @override
  String toString() => 'ExceptionValidation: $message';
}

/// Service pour gérer les appels à l'assistant IA depuis les simulations
class ServiceAssistant {
  ServiceAssistant(this._api);

  final ApiEdulab _api;
  bool _demandeEnCours = false;
  bool _quizEnCours = false;

  /// Vérifie si l'assistant est disponible (élève connecté et serveur configuré)
  bool estDisponible() {
    // L'API est toujours disponible si elle est configurée
    return true;
  }

  /// Traite une demande à l'assistant
  Future<Map<String, dynamic>> traiterDemande(
      Map<String, dynamic> demande) async {
    if (_demandeEnCours) {
      return {'type': 'assistant_reponse', 'erreur': 'assistant_indisponible'};
    }

    _demandeEnCours = true;
    try {
      final message = demande['message'] as String?;
      final niveauIndice = demande['niveau_indice'] as int? ?? 1;
      final historique = demande['historique'] as List<dynamic>? ?? [];
      final etatExperienceDynamic = demande['etat_experience'];
      final etatExperience = etatExperienceDynamic is Map
          ? Map<String, dynamic>.from(etatExperienceDynamic)
          : <String, dynamic>{};
      final experienceId = demande['experience_id'] as String;

      if (message == null || message.isEmpty || message.length > 1000) {
        throw const ExceptionValidation('Message invalide');
      }

      if (niveauIndice < 1 || niveauIndice > 3) {
        throw const ExceptionValidation('Niveau d\'indice invalide');
      }

      if (historique.length > 6) {
        throw const ExceptionValidation('Historique trop long');
      }

      final historiqueMessages = historique
          .map((m) {
            if (m is! Map<String, dynamic>) return null;
            final role = m['role'] as String?;
            final contenu = m['contenu'] as String?;
            if (role == null || contenu == null) return null;
            if (role != 'eleve' && role != 'assistant') return null;
            return MessageAssistant(role: role, contenu: contenu);
          })
          .whereType<MessageAssistant>()
          .toList();

      final derniereErreur = etatExperience['erreurs_signalees'] is List
          ? (etatExperience['erreurs_signalees'] as List).lastOrNull?.toString()
          : null;

      final apiDemande = AssistantDemande(
        experienceId: experienceId,
        tentativeId: '', // Non requis pour l'assistant
        niveauIndice: niveauIndice,
        message: message,
        historique: historiqueMessages,
        etatExperience: etatExperience,
        derniereErreur: derniereErreur,
      );

      final reponse = await _api.assistant(apiDemande);

      return {
        'type': 'assistant_reponse',
        'reponse': reponse.reponse,
        'origine': reponse.source == 'ia' ? 'ia' : 'regles',
      };
    } on ErreurApi catch (e) {
      final code = _mapperCodeErreur(e.code);
      return {'type': 'assistant_reponse', 'erreur': code};
    } on ErreurReseau {
      return {'type': 'assistant_reponse', 'erreur': 'delai'};
    } on ExceptionValidation {
      return {'type': 'assistant_reponse', 'erreur': 'assistant_indisponible'};
    } on FormatException {
      throw const ExceptionReponseIllisible('Réponse JSON invalide');
    } catch (e) {
      throw ExceptionReponseIllisible('Erreur inattendue: $e');
    } finally {
      _demandeEnCours = false;
    }
  }

  /// Traite une demande de quiz
  Future<Map<String, dynamic>> traiterQuiz(Map<String, dynamic> demande) async {
    if (_quizEnCours) {
      return {'type': 'quiz_reponse', 'erreur': 'assistant_indisponible'};
    }

    _quizEnCours = true;
    try {
      final nombre = demande['nombre'] as int? ?? 5;
      final progressionDynamic = demande['progression'];
      final progression = progressionDynamic is Map
          ? Map<String, dynamic>.from(progressionDynamic)
          : <String, dynamic>{};
      final experienceId = demande['experience_id'] as String;

      if (nombre < 3 || nombre > 5) {
        throw const ExceptionValidation('Nombre de questions invalide');
      }

      // Vérifier la taille de progression
      final progressionJson = jsonEncode(progression);
      if (progressionJson.length > 2000) {
        throw const ExceptionValidation('Progression trop grande');
      }

      final apiDemande = QuizDemande(
        experienceId: experienceId,
        nombre: nombre,
        progression: progression,
      );

      final reponse = await _api.quiz(apiDemande);

      return {
        'type': 'quiz_reponse',
        'questions': reponse.questions
            .map((q) => {
                  'q': q.q,
                  'o': q.o,
                  'c': q.c,
                  'e': q.e,
                })
            .toList(),
      };
    } on ErreurApi catch (e) {
      final code = _mapperCodeErreur(e.code);
      return {'type': 'quiz_reponse', 'erreur': code};
    } on ErreurReseau {
      return {'type': 'quiz_reponse', 'erreur': 'delai'};
    } on ExceptionValidation {
      return {'type': 'quiz_reponse', 'erreur': 'assistant_indisponible'};
    } on FormatException {
      throw const ExceptionReponseIllisible('Réponse JSON invalide');
    } catch (e) {
      throw ExceptionReponseIllisible('Erreur inattendue: $e');
    } finally {
      _quizEnCours = false;
    }
  }

  String _mapperCodeErreur(String codeApi) {
    if (codeApi == 'limite_depassee' || codeApi == 'limite_atteinte') {
      return 'limite_depassee';
    }
    if (codeApi == 'non_authentifie') {
      return 'session_expiree';
    }
    return 'assistant_indisponible';
  }
}
