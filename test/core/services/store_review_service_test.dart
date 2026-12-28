import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karatou/app/core/repositories/app_api_client.dart';
import 'package:karatou/app/core/services/remote_feature_flags.dart';
import 'package:karatou/app/core/services/store_review_service.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockApi extends Mock implements AppApiClient {}

class _FakePrompt implements StoreReviewPrompt {
  bool available = true;
  int requests = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<void> request() async => requests++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _FakePrompt prompt;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    prompt = _FakePrompt();
    StoreReviewService.debugPrompt = prompt;
  });
  tearDown(() {
    StoreReviewService.debugPrompt = null;
    RemoteFeatureFlags.resetForTest();
  });

  final monday = DateTime(2027, 1, 4, 10);
  final tuesday = DateTime(2027, 1, 5, 10);

  test('le premier jour : rien, même après deux réussites', () async {
    await StoreReviewService.recordUse(now: monday);
    expect(await StoreReviewService.maybeAsk(now: monday), isFalse);
    expect(await StoreReviewService.maybeAsk(now: monday), isFalse);
    expect(prompt.requests, 0);
  });

  test('ouvrir l’app plusieurs jours ne demande jamais rien', () async {
    await StoreReviewService.recordUse(now: monday);
    await StoreReviewService.recordUse(now: tuesday);
    expect(prompt.requests, 0);
  });

  test(
      'un autre jour, une réussite demande une fois, puis plus avant quatre '
      'mois', () async {
    await StoreReviewService.recordUse(now: monday);
    expect(await StoreReviewService.maybeAsk(now: tuesday), isTrue);
    expect(await StoreReviewService.maybeAsk(now: tuesday), isFalse);
    expect(
      await StoreReviewService.maybeAsk(
        now: tuesday.add(const Duration(days: 121)),
      ),
      isFalse,
    );
    expect(prompt.requests, 1);
    expect(
      await StoreReviewService.maybeAsk(
        now: tuesday.add(const Duration(days: 123)),
      ),
      isTrue,
    );
    expect(prompt.requests, 2);
  });

  test('téléphone sans magasin : la demande n’est pas consommée', () async {
    await StoreReviewService.recordUse(now: monday);
    prompt.available = false;
    expect(await StoreReviewService.maybeAsk(now: tuesday), isFalse);
    prompt.available = true;
    expect(await StoreReviewService.maybeAsk(now: tuesday), isTrue);
  });

  test('le serveur peut couper la demande', () async {
    final api = _MockApi();
    when(api.getAppConfig).thenAnswer((_) async => {
          'minVersion': '0.0.0',
          'features': {'storeReviewPrompt': false},
        });
    await RemoteFeatureFlags.instance.refresh(api);
    await StoreReviewService.recordUse(now: monday);
    expect(await StoreReviewService.maybeAsk(now: tuesday), isFalse);
    expect(prompt.requests, 0);
  });

  test('la ligne « Noter l’application » ouvre la bonne page', () {
    expect(
      StoreReviewService.storePage(TargetPlatform.iOS).toString(),
      'https://apps.apple.com/app/id1128659292?action=write-review',
    );
    expect(
      StoreReviewService.storePage(TargetPlatform.android).toString(),
      'https://play.google.com/store/apps/details?id=com.karatou.android',
    );
  });
}
