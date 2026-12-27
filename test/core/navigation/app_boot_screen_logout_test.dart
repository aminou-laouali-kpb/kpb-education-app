// « Créons ton profil » s'affichait à la déconnexion (recette de la 60, défaut
// n° 7).
//
// `logout` vide l'état tout de suite, puis ferme la session : entre les deux,
// l'écran de démarrage voyait un compte connecté sans profil et ouvrait le
// formulaire d'inscription à l'élève qui part.
//
// Vu au simulateur ensuite : quand l'élève vient de se connecter, la racine est
// l'accueil, pas l'écran de démarrage. La déconnexion le montrait vidé (« Salut
// 👋 », « Devenir partenaire ») le temps de fermer la session.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:karatou/app/core/controllers/app_controller.dart';
import 'package:karatou/app/core/navigation/app_boot_screen.dart';
import 'package:karatou/app/core/repositories/app_snapshot.dart';
import 'package:karatou/app/core/services/auth_service.dart';
import 'package:karatou/app/core/translations/app_translations.dart';
import 'package:karatou/app/features/auth/account_recovery_screen.dart';
import 'package:karatou/app/features/auth/auth_welcome_screen.dart';
import 'package:karatou/app/features/onboarding/onboarding_screen.dart';
import 'package:karatou/app/features/profile/profile_screen.dart';

import '../../support/screen_harness.dart';
import '../../widget_test_helpers.dart';

/// Une session que `clearSession` ne ferme qu'au bout de [closing].
class _SlowSignOut extends Mock implements AuthService {
  final closing = Completer<void>();
  bool _open = true;

  @override
  bool get isLoggedIn => _open;

  @override
  Stream<AuthState> get onAuthStateChange => const Stream.empty();

  @override
  Future<void> clearSession() async {
    await closing.future;
    _open = false;
  }
}

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

class _MockSession extends Mock implements Session {}

/// Le vrai service, devant un serveur qui ne répond jamais. Comme
/// `GoTrueClient.signOut`, la session du téléphone part avant l'appel.
(AuthService, Completer<void>) _silentServer() {
  final client = _MockSupabaseClient();
  final gotrue = _MockGoTrueClient();
  final session = _MockSession();
  final answer = Completer<void>();
  var open = true;
  when(() => client.auth).thenReturn(gotrue);
  when(() => session.accessToken).thenReturn('jeton');
  when(() => gotrue.currentSession).thenAnswer((_) => open ? session : null);
  when(() => gotrue.onAuthStateChange)
      .thenAnswer((_) => const Stream<AuthState>.empty());
  when(() => gotrue.signOut()).thenAnswer((_) {
    open = false;
    return answer.future;
  });
  return (AuthService.withClient(client, MockApiClient()), answer);
}

const _phone = KpbViewport(
  id: 'phone393',
  name: 'phone 393×852',
  size: Size(393, 852),
  padding: EdgeInsets.only(top: 47, bottom: 34),
);

Map<String, String> get _fr => AppTranslations().keys['fr']!;

void main() {
  setUp(resetGetxSingleton);
  tearDown(resetGetxSingleton);

  late _SlowSignOut auth;
  late AppController controller;

  Future<void> openRecovery(WidgetTester tester) async {
    auth = _SlowSignOut();
    Get.put<AuthService>(auth, permanent: true);
    setupPlatformChannelMocks();
    controller = AppController(
      repository: FakeRepository(
        snapshot: AppSnapshot(localeCode: 'fr', hasCompletedOnboarding: false),
      ),
      apiClient: MockApiClient(),
    );
    await controller.hydrate();
    // Le bouton de déconnexion le plus proche de l'écran de démarrage.
    controller.accountLoadFailed = true;
    Get.put<AppController>(controller, permanent: true);
    await pumpKpbScreen(tester,
        screen: const AppBootScreen(), viewport: _phone);
    expect(find.byType(AccountRecoveryScreen), findsOneWidget);
  }

  /// L'élève est connecté, et la racine de l'app n'est pas l'écran de démarrage.
  Future<void> openSignedIn(
    WidgetTester tester,
    Widget screen, {
    AuthService? service,
  }) async {
    auth = _SlowSignOut();
    Get.put<AuthService>(service ?? auth, permanent: true);
    setupPlatformChannelMocks();
    controller = AppController(
      repository: FakeRepository(
        snapshot: AppSnapshot(
          localeCode: 'fr',
          hasCompletedOnboarding: true,
          profile: createTestProfile(),
        ),
      ),
      apiClient: MockApiClient(),
    );
    await controller.hydrate();
    Get.put<AppController>(controller, permanent: true);
    await pumpKpbScreen(tester, screen: screen, viewport: _phone);
  }

  testWidgets('se déconnecter : une attente, jamais le formulaire',
      (tester) async {
    await openRecovery(tester);

    await tester.tap(find.text(_fr['auth_account_unavailable_logout']!));
    await settleBounded(tester);

    expect(find.byType(OnboardingScreen), findsNothing);
    expect(find.byType(AuthWelcomeScreen), findsNothing,
        reason: 'ses boutons seraient sans effet, la session est ouverte');
    expect(find.text(_fr['logout_in_progress']!), findsOneWidget);

    auth.closing.complete();
    await settleBounded(tester);

    expect(find.byType(AuthWelcomeScreen), findsOneWidget);
    expect(find.text(_fr['logout_in_progress']!), findsNothing);
  });

  testWidgets('depuis le profil : l\'attente, jamais un profil vidé',
      (tester) async {
    await openSignedIn(tester, const ProfileScreen());

    final logout = find.text(_fr['logout']!);
    await tester.scrollUntilVisible(logout, 400,
        scrollable: find.byType(Scrollable).first);
    await settleBounded(tester);
    await tester.tap(logout);
    await settleBounded(tester);
    await tester.tap(find.text(_fr['logout']!).last);
    await settleBounded(tester);

    expect(controller.profile, isNull);
    expect(find.text(_fr['logout_in_progress']!), findsOneWidget);
    expect(find.byType(ProfileScreen), findsNothing);

    auth.closing.complete();
    await settleBounded(tester);
    expect(find.byType(AuthWelcomeScreen), findsOneWidget);
  });

  testWidgets('session perdue : l\'attente aussi, puis l\'explication',
      (tester) async {
    await openSignedIn(tester, const Scaffold(body: Text('accueil')));

    unawaited(controller.handleSessionLost());
    await settleBounded(tester);
    expect(find.text('accueil'), findsNothing);
    expect(find.text(_fr['logout_in_progress']!), findsOneWidget);

    auth.closing.complete();
    await settleBounded(tester);
    expect(find.byType(AuthWelcomeScreen), findsOneWidget);
    expect(find.text(_fr['api_client_session_expired_title']!), findsOneWidget);
    // Le message s'en va avant la fin du test : il porte une minuterie.
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  });

  // L'écran d'attente n'a pas de sortie : il ne doit pas dépendre d'un réseau
  // qui ne répond plus.
  testWidgets('serveur muet : l\'attente a une fin', (tester) async {
    final (service, answer) = _silentServer();
    await openSignedIn(tester, const Scaffold(body: Text('accueil')),
        service: service);

    unawaited(controller.logoutToBootScreen());
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(_fr['logout_in_progress']!), findsOneWidget);

    await tester.pump(AuthService.signOutBudget);
    await settleBounded(tester);
    expect(find.byType(AuthWelcomeScreen), findsOneWidget);
    expect(find.text(_fr['logout_in_progress']!), findsNothing);

    // La réponse arrive enfin, en erreur : elle ne dérange plus personne.
    answer.completeError(const AuthException('trop tard'));
    await tester.pump();
    expect(find.byType(AuthWelcomeScreen), findsOneWidget);
  });

  testWidgets('sans navigation de l\'appelant, l\'attente se termine aussi',
      (tester) async {
    await openRecovery(tester);

    unawaited(controller.logout());
    await tester.pump();
    expect(find.text(_fr['logout_in_progress']!), findsOneWidget);

    auth.closing.complete();
    await settleBounded(tester);

    expect(find.byType(AuthWelcomeScreen), findsOneWidget);
    expect(find.byType(OnboardingScreen), findsNothing);
  });
}
