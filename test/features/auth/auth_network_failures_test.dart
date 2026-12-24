// Connexion pendant une coupure réseau : l'écran répond, et rien ne plante
// (relevé Crashlytics du 24/12/2026).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:karatou/app/core/services/auth_service.dart';
import 'package:karatou/app/core/translations/app_translations.dart';
import 'package:karatou/app/features/auth/auth_welcome_screen.dart';
import 'package:karatou/app/features/auth/magic_link_email_screen.dart';

import '../../support/screen_harness.dart';
import '../../widget_test_helpers.dart';

class _MockAuthService extends Mock implements AuthService {}

const _phone = KpbViewport(
  id: 'phone360',
  name: 'phone 360×800',
  size: Size(360, 800),
  padding: EdgeInsets.zero,
);

void main() {
  final fr = AppTranslations().keys['fr']!;

  setUp(() {
    resetGetxSingleton();
    setupPlatformChannelMocks();
  });
  tearDown(resetGetxSingleton);

  testWidgets('retour de Google sans réseau : l\'écran le dit', (tester) async {
    final states = StreamController<AuthState>();
    addTearDown(states.close);
    final auth = _MockAuthService();
    when(() => auth.onAuthStateChange).thenAnswer((_) => states.stream);
    when(() => auth.isLoggedIn).thenReturn(false);
    when(() => auth.signInWithGoogle()).thenAnswer((_) async => true);
    when(() => auth.dismissAuthWebView()).thenAnswer((_) async {});
    Get.put<AuthService>(auth, permanent: true);
    await pumpKpbScreen(
      tester,
      screen: const AuthWelcomeScreen(),
      viewport: _phone,
    );
    final message = find.text(fr['auth_google_error']!);

    // Aucune connexion en cours : l'erreur ne regarde pas l'élève.
    states.addError(AuthRetryableFetchException(message: 'timed out'));
    await tester.pumpAndSettle();
    expect(message, findsNothing);

    await tester.tap(find.text(fr['auth_continue_google']!));
    await tester.pumpAndSettle();
    states.addError(AuthRetryableFetchException(message: 'no route to host'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(message, findsOneWidget);
  });

  testWidgets('quitter l\'écran pendant l\'envoi du code ne plante pas',
      (tester) async {
    final reply = Completer<void>();
    final auth = _MockAuthService();
    when(() => auth.requestMagicLink(email: any(named: 'email')))
        .thenAnswer((_) => reply.future);
    await pumpKpbScreen(
      tester,
      screen: MagicLinkEmailScreen(authService: auth),
      viewport: _phone,
    );
    await tester.enterText(find.byType(TextFormField), 'eleve@example.test');
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    verify(() => auth.requestMagicLink(email: 'eleve@example.test')).called(1);

    await tester.pumpWidget(const SizedBox.shrink());
    reply.completeError(AuthRetryableFetchException(message: 'timed out'));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });
}
