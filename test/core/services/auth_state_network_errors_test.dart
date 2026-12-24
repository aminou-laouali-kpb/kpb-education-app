// Une coupure réseau pendant le rafraîchissement de la session n'est pas un
// plantage.
//
// Supabase publie ces échecs sur `onAuthStateChange`. Écouté sans `onError`,
// le flux les laissait remonter comme erreurs non rattrapées, et Crashlytics
// comptait un plantage à chaque fois : 288 en un mois sur la 2.3.1 (59).

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:karatou/app/core/services/auth_service.dart';

void main() {
  test('l\'erreur est rattrapée et l\'écoute continue', () async {
    final states = StreamController<AuthState>();
    final events = <AuthChangeEvent>[];
    final errors = <Object>[];
    final uncaught = <Object>[];

    await runZonedGuarded(() async {
      final subscription = listenToAuthState(
        states.stream,
        (state) => events.add(state.event),
        onError: errors.add,
      );
      states
        ..addError(AuthRetryableFetchException(message: 'timed out'))
        ..add(const AuthState(AuthChangeEvent.signedOut, null));
      await pumpEventQueue();
      await subscription.cancel();
    }, (error, _) => uncaught.add(error));

    expect(uncaught, isEmpty);
    expect(errors, [isA<AuthRetryableFetchException>()]);
    expect(events, [AuthChangeEvent.signedOut]);
  });

  test('aucun écran n\'écoute onAuthStateChange directement', () {
    final direct = RegExp(r'onAuthStateChange\s*\.listen\(');
    expect(
      [
        for (final file in Directory('lib').listSync(recursive: true))
          if (file is File &&
              file.path.endsWith('.dart') &&
              direct.hasMatch(file.readAsStringSync()))
            file.path,
      ],
      isEmpty,
      reason: 'passer par `listenToAuthState`, qui rattrape les erreurs réseau',
    );
  });
}
