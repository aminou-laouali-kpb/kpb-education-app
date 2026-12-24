// Rafraîchissement du jeton quand plusieurs requêtes sont refusées (401).
//
// Le défaut : une requête refusée pendant que la première rejouait la sienne
// plantait (« Null check operator used on a null value » dans
// `_AuthInterceptor.onError`, 68 plantages chez 64 personnes au relevé
// Crashlytics du 24/12/2026). Elle ne répondait plus jamais, et l'app ne
// rafraîchissait plus aucun jeton avant d'être relancée.

import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:karatou/app/core/repositories/app_api_client.dart';

class _MockAuth extends Mock implements GoTrueClient {}

/// Serveur simulé : rend un statut d'après la route et le jeton reçu.
class _FakeServer implements HttpClientAdapter {
  _FakeServer(this.statusFor);

  final Future<int> Function(String path, String token) statusFor;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final header = options.headers['Authorization'] as String? ?? '';
    final status =
        await statusFor(options.path, header.replaceFirst('Bearer ', ''));
    return ResponseBody.fromString('', status);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  const expired = 'expiré';

  late _MockAuth auth;
  late String token;
  late int refreshes;

  Session session() => Session(
        accessToken: token,
        tokenType: 'bearer',
        user: const User(
          id: 'u1',
          appMetadata: {},
          userMetadata: {},
          aud: 'authenticated',
          createdAt: '2026-01-01T00:00:00Z',
        ),
      );

  /// Chaque rafraîchissement donne un jeton neuf, après [before] s'il est donné.
  void refreshWorks({Future<void> Function(int attempt)? before}) {
    when(() => auth.refreshSession()).thenAnswer((_) async {
      final attempt = ++refreshes;
      await before?.call(attempt);
      token = 'neuf-$attempt';
      return AuthResponse(session: session());
    });
  }

  Dio client(Future<int> Function(String path, String token) statusFor) {
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'))
      ..httpClientAdapter = _FakeServer(statusFor);
    AppApiClient(dio: dio, auth: auth);
    return dio;
  }

  setUp(() {
    auth = _MockAuth();
    token = expired;
    refreshes = 0;
    when(() => auth.currentSession).thenAnswer((_) => session());
    when(() => auth.signOut()).thenAnswer((_) async {});
  });

  test('un 401 reçu pendant le rejeu d\'une autre requête aboutit aussi',
      () async {
    final retryStarted = Completer<void>();
    final retryAnswer = Completer<void>();
    final lateRefusal = Completer<void>();
    final secondRefreshStarted = Completer<void>();
    final secondRefresh = Completer<void>();

    refreshWorks(before: (attempt) async {
      if (attempt != 2) return;
      secondRefreshStarted.complete();
      await secondRefresh.future;
    });
    final dio = client((path, sent) async {
      if (path == '/a' && sent != expired) {
        retryStarted.complete();
        await retryAnswer.future;
      }
      if (path == '/b' && sent == expired) await lateRefusal.future;
      return sent == expired ? 401 : 200;
    });

    final first = dio.get<void>('/a');
    final second = dio.get<void>('/b');
    await retryStarted.future;
    lateRefusal.complete();
    await secondRefreshStarted.future;
    retryAnswer.complete();
    expect((await first).statusCode, 200);
    secondRefresh.complete();
    expect(
      (await second.timeout(const Duration(seconds: 2))).statusCode,
      200,
    );

    // Et la session se rafraîchit toujours ensuite.
    token = expired;
    final later = await dio.get<void>('/c').timeout(const Duration(seconds: 2));
    expect(later.statusCode, 200);
    expect(refreshes, 3);
  });

  test('des 401 simultanés partagent un seul rafraîchissement', () async {
    final refresh = Completer<void>();
    refreshWorks(before: (_) => refresh.future);
    final dio = client((_, sent) async => sent == expired ? 401 : 200);

    final all = Future.wait(
      [
        for (final path in const ['/a', '/b', '/c']) dio.get<void>(path)
      ],
    );
    await pumpEventQueue();
    refresh.complete();

    expect([for (final r in await all) r.statusCode], [200, 200, 200]);
    expect(refreshes, 1);
  });

  test('sans réseau : le 401 remonte, la session reste ouverte', () async {
    when(() => auth.refreshSession()).thenThrow(AuthRetryableFetchException());
    final dio = client((_, sent) async => sent == expired ? 401 : 200);

    await expectLater(
      dio.get<void>('/a'),
      throwsA(isA<DioException>().having(
        (error) => error.response?.statusCode,
        'statut',
        401,
      )),
    );
    verifyNever(() => auth.signOut());

    // Le réseau revient : la requête suivante aboutit.
    refreshWorks();
    expect((await dio.get<void>('/a')).statusCode, 200);
  });
}
