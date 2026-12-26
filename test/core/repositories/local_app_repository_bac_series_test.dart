// Audit du 26/12/2026 : sans série du bac, la moyenne (« 12 - 14/20 ») était
// relue comme série au redémarrage, imprimée dans le CV et renvoyée au serveur.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:karatou/app/core/data/profile_api_codec.dart';
import 'package:karatou/app/core/models/app_models.dart';
import 'package:karatou/app/core/repositories/app_snapshot.dart';
import 'package:karatou/app/core/repositories/local_app_repository.dart';

import '../../widget_test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<UserProfile> reload({String? gradeRange, String? bacSeries}) async {
    SharedPreferences.setMockInitialValues({});
    final repository = await LocalAppRepository.create();
    await repository.saveSnapshot(AppSnapshot(
      localeCode: 'fr',
      hasCompletedOnboarding: true,
      profile: createTestProfile().copyWith(
        gradeRange: gradeRange,
        bacSeries: bacSeries,
        clearBacSeries: bacSeries == null,
      ),
    ));
    return (await repository.loadSnapshot()).profile!;
  }

  test('sans série du bac, la moyenne ne devient pas la série', () async {
    final profile = await reload(gradeRange: '12 - 14/20');
    expect(profile.gradeRange, '12 - 14/20');
    expect(profile.bacSeries, isNull);
  });

  test('une vraie série est gardée', () async {
    final profile = await reload(gradeRange: '15+/20', bacSeries: 'A4');
    expect(profile.gradeRange, '15+/20');
    expect(profile.bacSeries, 'A4');
  });

  test('ancien format : la série rangée dans la moyenne est récupérée',
      () async {
    expect((await reload(gradeRange: 'D')).bacSeries, 'D');
  });

  test('une moyenne déjà enregistrée comme série est effacée', () async {
    final profile = await reload(gradeRange: '15+/20', bacSeries: '12 - 14/20');
    expect(profile.bacSeries, isNull);
  });

  test('même nettoyage pour un profil lu du serveur', () {
    UserProfile fromApi(String series) => ProfileApiCodec.userProfileFromApi(
          {'id': 'u1', 'gradeRange': '12 - 14/20', 'bacSeries': series},
          fallbackLocale: 'fr',
        );
    expect(fromApi('12 - 14/20').bacSeries, isNull);
    expect(fromApi('D').bacSeries, 'D');
  });
}
