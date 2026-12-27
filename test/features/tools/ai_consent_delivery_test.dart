// Outils d'IA et chat : l'accord donné à KPB Intelligence part avant la demande
// (recette de la 60, défauts n° 18 et 19).
//
// Quand l'accord n'avait pas pu partir, l'outil s'ouvrait quand même. Le serveur
// refusait la demande ; l'app se fiait à l'accord connu du téléphone et la
// renvoyait sans fin, jusqu'à la limite du serveur. « Relecture IA », elle,
// s'arrêtait sans rien dire, et le chat affichait une phrase en anglais.

import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:hive/hive.dart';

import 'package:karatou/app/core/config/app_config.dart';
import 'package:karatou/app/core/data/profile_consent_fields.dart';
import 'package:karatou/app/core/repositories/app_snapshot.dart';
import 'package:karatou/app/core/services/coach_service.dart';
import 'package:karatou/app/core/services/connectivity_service.dart';
import 'package:karatou/app/features/ai_advisor/ai_chat_screen.dart';
import 'package:karatou/app/features/cases/document_review_screen.dart';
import 'package:karatou/app/features/tools/cv_generator_screen.dart';
import 'package:karatou/app/features/tools/interview_simulator_screen.dart';
import 'package:karatou/app/features/tools/motivation_letter_templates.dart';
import 'package:karatou/app/features/tools/motivation_letters_screen.dart';

import '../../support/screen_harness.dart';
import '../../widget_test_helpers.dart';

const _questions = '/tools/interview/questions';
const _feedback = '/tools/interview/feedback';
const _chatMessage = '/coach/messages';

const _answers = <String, Map<String, dynamic>>{
  '/tools/cv-summary': {'fr': 'Mon résumé.', 'en': 'My summary.'},
  '/tools/personalize-letter': {'fr': 'Ma lettre.', 'en': 'My letter.'},
  _questions: {
    'questions': ['Pourquoi cette bourse ?'],
  },
  _feedback: {
    'score': 8,
    'strengths': ['Réponse précise.'],
  },
  '/document-review': {
    'review': {'score': 80, 'summary': 'Texte clair.'},
  },
};

/// Le serveur, réduit à ce que l'accord change : sans lui, il refuse toute
/// demande à l'IA.
class _Server extends MockApiClient {
  bool hasConsent = false;

  /// Réseau trop lent : le profil part, la réponse n'arrive jamais. Le même
  /// délai dépassé, sur une demande à l'IA, se dit « La génération prend plus de
  /// temps que prévu » ; ici, ce serait faux.
  bool profileFails = false;

  /// Le profil arrive, mais le serveur refuse toujours.
  bool forgetsConsent = false;

  /// Retient la réponse au profil tant qu'il n'est pas complété.
  Completer<void>? holdProfile;

  /// Ce qu'il a reçu, dans l'ordre : `profil`, ou le chemin de la demande.
  final calls = <String>[];

  @override
  Future<bool> hasAuthSession() async => true;

  @override
  Future<Map<String, dynamic>> updateProfile(
    Map<String, dynamic> payload,
  ) async {
    calls.add('profil');
    await holdProfile?.future;
    if (profileFails) {
      throw DioException.receiveTimeout(
        timeout: const Duration(seconds: 15),
        requestOptions: RequestOptions(path: '/profiles/me'),
      );
    }
    if (payload['aiConsentedAt'] != null) hasConsent = !forgetsConsent;
    return payload;
  }

  @override
  Future<Map<String, dynamic>> postAi(
    String path,
    Map<String, dynamic> payload,
  ) =>
      _answer(path);

  @override
  Future<Map<String, dynamic>> reviewDocument({
    required String kind,
    required String text,
    String language = 'fr',
  }) =>
      _answer('/document-review');

  // ── Le chat : ouvert et prêt ; seul le message envoyé compte. ──────────────

  @override
  Future<Map<String, dynamic>> getCoachQuota(String userId) async =>
      {'quotaRemaining': 5, 'quotaLimit': 5};

  @override
  Future<List<dynamic>> getCoachSuggestions(String userId) async => const [];

  @override
  Future<Map<String, dynamic>> createCoachConversation({
    required String userId,
    required Map<String, dynamic> profile,
  }) async =>
      {'conversationId': 'c1'};

  @override
  Future<List<dynamic>> getCoachMessages(String conversationId) async =>
      const [];

  @override
  Stream<Map<String, dynamic>> streamCoachReply({
    required String conversationId,
    required String userId,
    required String message,
    required Map<String, dynamic> profile,
  }) async* {
    calls.add(_chatMessage);
    if (!hasConsent) {
      yield {'type': 'error', 'message': 'Une phrase du serveur.'};
      return;
    }
    yield {'type': 'token', 'text': 'Avec plaisir.'};
    yield {'type': 'done', 'quotaRemaining': 4};
  }

  Future<Map<String, dynamic>> _answer(String path) async {
    calls.add(path);
    // Un vrai aller-retour : sans attente, la boucle d'avant ne rendait jamais
    // la main au test.
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (hasConsent) return _answers[path]!;
    final options = RequestOptions(path: path);
    throw DioException(
      requestOptions: options,
      type: DioExceptionType.badResponse,
      response: Response<Map<String, dynamic>>(
        requestOptions: options,
        statusCode: 403,
        data: const {'code': 'ai_consent_required'},
      ),
    );
  }
}

class _Tool {
  const _Tool(
    this.name,
    this.path,
    this.screen,
    this.ask,
    this.answer, {
    this.offlineKey = 'tools_ai_error_check_connection',
  });

  final String name;
  final String path;
  final Widget Function(_Server server) screen;

  /// Les gestes de l'élève, jusqu'à la demande.
  final Future<void> Function(WidgetTester tester) ask;

  /// Ce que l'écran affiche quand l'IA a répondu.
  final String answer;

  /// Ce qu'il affiche quand l'accord ne part pas.
  final String offlineKey;
}

final _cv = _Tool(
  'CV',
  '/tools/cv-summary',
  (_) => const CvGeneratorScreen(),
  (tester) => tester.tap(find.text('cv_enhance_with_ai'.tr)),
  'Mon résumé.',
);

final _interview = _Tool(
  'Simulateur d\'entretien',
  _questions,
  (_) => const InterviewSimulatorScreen(),
  (tester) => tester.tap(find.text('interview_type_scholarship_title'.tr)),
  'Pourquoi cette bourse ?',
);

final _tools = <_Tool>[
  _cv,
  _Tool(
    'Lettre de motivation',
    '/tools/personalize-letter',
    (_) => const MotivationLettersScreen(),
    (tester) async {
      await tester.tap(find.text(kLetterTemplates.first.titleFr));
      await settleBounded(tester);
      await tester.tap(find.text('letters_adapt_to_profile'.tr));
    },
    'Ma lettre.',
  ),
  _interview,
  _Tool(
    'Relecture IA',
    '/document-review',
    (server) => DocumentReviewScreen(apiClient: server),
    (tester) async {
      await tester.enterText(find.byType(TextField), 'Ma lettre.');
      await tester.pump();
      await tester.tap(find.text('doc_review_analyze_cta'.tr));
    },
    'Texte clair.',
  ),
  _Tool(
    'Chat KPB Intelligence',
    _chatMessage,
    (server) => AiChatScreen(coach: CoachService(apiClient: server)),
    (tester) async {
      await settleBounded(tester);
      await tester.enterText(find.byType(TextField), 'Quel budget ?');
      await tester.tap(find.byIcon(Icons.send_rounded));
    },
    'Avec plaisir.',
    offlineKey: 'coach_unreachable',
  ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    AppConfig.enableRemoteSyncOverride = null;
    ConnectivityService.instance.debugReset();
    Get.reset();
    return Hive.close();
  });

  /// Ouvre [tool] pour un élève qui a donné son accord. [pending] : l'accord
  /// attend encore sur le téléphone, le serveur ne l'a pas.
  Future<_Server> open(
    WidgetTester tester,
    _Tool tool, {
    required bool pending,
  }) async {
    final server = _Server();
    await seedKpbController(
      apiClient: server,
      snapshot: AppSnapshot(
        localeCode: 'fr',
        hasCompletedOnboarding: true,
        profile: createTestProfile(),
        profileNeedsPush: pending,
        pendingConsentKeys: {if (pending) ProfileConsentFields.aiConsent},
      ),
    );
    AppConfig.enableRemoteSyncOverride = true;
    // Le chat y garde sa conversation. En mémoire : un vrai fichier ne s'ouvre
    // pas dans le temps simulé d'un test d'écran.
    await Hive.openBox<String>('kpb.coach', bytes: Uint8List(0));
    await pumpKpbScreen(
      tester,
      screen: tool.screen(server),
      // Assez haut pour que tout l'écran soit construit, sans défilement.
      viewport: const KpbViewport(
        id: 'haut',
        name: 'Écran haut 390×2600',
        size: Size(390, 2600),
        padding: EdgeInsets.only(top: 47),
      ),
    );
    return server;
  }

  Future<void> ask(WidgetTester tester, _Tool tool) async {
    await tool.ask(tester);
    await settleBounded(tester);
  }

  for (final tool in _tools) {
    testWidgets('${tool.name} : l\'accord part d\'abord, puis la demande',
        (tester) async {
      final server = await open(tester, tool, pending: true);
      await ask(tester, tool);
      expect(server.calls, ['profil', tool.path]);
      expect(find.text(tool.answer), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing,
          reason: 'l\'élève a déjà dit oui');
    });

    testWidgets(
        '${tool.name} : réseau encore coupé, l\'app le dit et s\'arrête',
        (tester) async {
      final server = await open(tester, tool, pending: true);
      server.profileFails = true;
      await ask(tester, tool);
      expect(server.calls, ['profil']);
      expect(find.text(tool.offlineKey.tr), findsOneWidget);
    });
  }

  testWidgets('l\'app se croit encore hors ligne : l\'accord part quand même',
      (tester) async {
    final server = await open(tester, _cv, pending: true);
    ConnectivityService.instance.debugSetOnline(false);
    await ask(tester, _cv);
    expect(server.calls, ['profil', _cv.path]);
    expect(find.text(_cv.answer), findsOneWidget);
  });

  testWidgets('écran quitté pendant l\'envoi de l\'accord : aucune demande',
      (tester) async {
    final server = await open(tester, _cv, pending: true);
    server.holdProfile = Completer<void>();
    await _cv.ask(tester);
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    server.holdProfile!.complete();
    await tester.pump(const Duration(seconds: 1));
    expect(server.calls, ['profil']);
  });

  group('le serveur n\'a plus l\'accord', () {
    testWidgets('la question revient, puis la demande repart une fois',
        (tester) async {
      final server = await open(tester, _interview, pending: false);
      server.hasConsent = true;
      await ask(tester, _interview);
      server
        ..hasConsent = false
        ..calls.clear();

      await tester.enterText(find.byType(TextField), 'Pour me former.');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await settleBounded(tester);
      expect(server.calls, [_feedback]);
      await tester.tap(find.text('ai_consent_accept'.tr));
      await settleBounded(tester);

      expect(server.calls, [_feedback, 'profil', _feedback]);
      expect(find.textContaining('Réponse précise.'), findsOneWidget);
    });

    testWidgets('refus : rien ne repart, et l\'entretien revient au choix',
        (tester) async {
      final server = await open(tester, _interview, pending: false);
      await ask(tester, _interview);
      await tester.tap(find.text('ai_consent_decline'.tr));
      await settleBounded(tester);
      expect(server.calls, [_questions]);
      expect(
        find.text('interview_type_scholarship_title'.tr),
        findsOneWidget,
      );
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('il refuse encore : deux demandes, pas une de plus',
        (tester) async {
      final server = await open(tester, _cv, pending: false);
      server.forgetsConsent = true;
      await ask(tester, _cv);
      await tester.tap(find.text('ai_consent_accept'.tr));
      await settleBounded(tester);
      expect(server.calls, [_cv.path, 'profil', _cv.path]);
      // Pas « Reconnecte-toi » : l'élève est connecté.
      expect(find.text('tools_ai_error_unavailable'.tr), findsOneWidget);
    });
  });
}
