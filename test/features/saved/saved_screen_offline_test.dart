// « Mes suivis » sans réseau, jamais ouvert en ligne sur ce téléphone (recette
// de la 60, défaut n° 8).
//
// Le haut de l'écran disait « 8 éléments sauvegardés », la liste en montrait 6,
// sans date, et rien n'expliquait l'écart : les bourses absentes du catalogue du
// téléphone étaient comptées puis laissées de côté en silence.

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:intl/date_symbol_data_local.dart';
import 'package:mocktail/mocktail.dart';

import 'package:karatou/app/core/config/app_config.dart';
import 'package:karatou/app/core/controllers/app_controller.dart';
import 'package:karatou/app/core/models/app_models.dart';
import 'package:karatou/app/core/repositories/app_snapshot.dart';
import 'package:karatou/app/core/services/followed_scholarships_store.dart';
import 'package:karatou/app/core/translations/app_translations.dart';
import 'package:karatou/app/core/ui/skeleton.dart';
import 'package:karatou/app/features/saved/saved_screen.dart';
import 'package:karatou/app/features/scholarships/widgets/scholarship_status_line.dart';

import '../../widget_test_helpers.dart';

final _now = DateTime.now();

ScholarshipModel _catalog(
  String id, {
  int closesInDays = 40,
  String confidence = 'confirmed',
  String status = 'open',
}) =>
    // Par `fromJson`, comme le catalogue que le serveur envoie.
    ScholarshipModel.fromJson(<String, dynamic>{
      'id': id,
      'name': {'fr': 'Bourse $id', 'en': 'Scholarship $id'},
      'countryId': 'fra',
      'levelEligible': {'fr': 'Master', 'en': 'Master'},
      'typeOfFunding': {'fr': 'Complète', 'en': 'Full'},
      'deadlineLabel': {'fr': '', 'en': ''},
      'deadlineAt':
          _now.add(Duration(days: closesInDays)).toUtc().toIso8601String(),
      'dateConfidence': confidence,
      'cycleStatus': status,
      'baseMatch': 40,
    });

DioException _down() => DioException(
      requestOptions: RequestOptions(path: '/me/followed-scholarships'),
      type: DioExceptionType.connectionError,
    );

/// Vrai : le serveur répond ; faux : pas de réseau.
bool _online = false;
FollowedScholarshipsPage _served = FollowedScholarshipsPage.empty;

/// Non nul : le serveur ne répond qu'une fois ce verrou ouvert.
Completer<void>? _silence;

final _fromServer = FollowedScholarshipsPage(
  items: [
    FollowedScholarship(
      id: 'x1',
      title: 'Bourse du serveur',
      countryId: 'gbr',
      countryName: 'Royaume-Uni',
      displayStatus: FollowedDisplayStatus.open,
      dateConfidence: 'confirmed',
      closesAt: _now.add(const Duration(days: 20)),
    ),
  ],
  total: 1,
  globalOptOut: false,
);

Future<(MockApiClient, AppController)> _open(
  WidgetTester tester, {
  bool guest = false,
}) async {
  tester.view.physicalSize = const Size(1080, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final api = MockApiClient();
  when(() => api.fetchFollowedScholarships(any())).thenAnswer((_) async {
    await _silence?.future;
    return _online ? _served : throw _down();
  });
  when(() => api.subscribeScholarshipAlert(any())).thenAnswer((_) async {});
  when(() => api.createSavedItem(any()))
      .thenAnswer((_) async => <String, dynamic>{'id': 'saved-1'});
  await pumpTestApp(
    tester,
    child: const SavedScreen(),
    mockApiClient: api,
    enableRemoteSync: true,
    initialSnapshot: AppSnapshot(
      localeCode: 'fr',
      hasCompletedOnboarding: !guest,
      isGuestMode: guest,
      profile: guest ? null : createTestProfile(),
    ),
  );
  return (api, Get.find<AppController>());
}

/// Ce que dit la puce de la bourse [id].
String _chip(WidgetTester tester, String id) => tester
    .widget<Text>(find.descendant(
      of: find.descendant(
        of: find.byKey(ValueKey<String>('followed-$id')),
        matching: find.byType(ScholarshipStatusChip),
      ),
      matching: find.byType(Text),
    ))
    .data!;

void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr');
  });

  setUp(() {
    resetGetxSingleton();
    FollowedScholarshipsStore.instance.debugReset();
    Get.addTranslations(AppTranslations().keys);
    Get.locale = const Locale('fr');
    _online = false;
    _silence = null;
    _served = FollowedScholarshipsPage.empty;
  });

  tearDown(() {
    AppConfig.enableRemoteSyncOverride = null;
    FollowedScholarshipsStore.instance.debugReset();
    resetGetxSingleton();
  });

  testWidgets('les dates du téléphone, et le nombre qui manque',
      (tester) async {
    final (_, controller) = await _open(tester);
    controller.scholarships.addAll([
      _catalog('ouverte'),
      _catalog('estimee', confidence: 'estimated', status: 'forecast'),
      // Clôture confirmée, candidatures pas encore ouvertes (Suède, Japon–
      // Banque mondiale au 26/12/2026) : jamais « Ouverte ».
      _catalog('pas-encore', status: 'forecast'),
    ]);
    for (final id in ['ouverte', 'estimee', 'pas-encore', 'x1', 'x2']) {
      controller.setScholarshipFollow(id, following: true);
    }
    await tester.pumpAndSettle();

    expect(_chip(tester, 'ouverte'), startsWith('Ouverte · clôture le '));
    expect(_chip(tester, 'estimee'), startsWith('Clôture estimée : '));
    expect(_chip(tester, 'pas-encore'), startsWith('Clôture estimée : '));

    expect(find.text('5 éléments sauvegardés'), findsOneWidget);
    expect(
      find.text('Hors ligne — données gardées sur ton téléphone\n'
          'Sans réseau, 2 bourses suivies ne peuvent pas s\'afficher.'),
      findsOneWidget,
    );
  });

  testWidgets('aucune n\'est connue du téléphone : jamais « aucune bourse »',
      (tester) async {
    final (_, controller) = await _open(tester);
    controller.setScholarshipFollow('x1', following: true);
    await tester.pumpAndSettle();

    expect(find.text('1 élément sauvegardé'), findsOneWidget);
    expect(find.textContaining('Sans réseau, 1 bourse suivie ne peut pas'),
        findsOneWidget);
    expect(find.text('followed_empty_title'.tr), findsNothing);
    expect(find.text('saved_empty_title'.tr), findsNothing);
  });

  testWidgets('le réseau revient : l\'avis part, le total suit la liste',
      (tester) async {
    final (api, controller) = await _open(tester);
    controller.setScholarshipFollow('x1', following: true);
    await tester.pumpAndSettle();
    expect(find.textContaining('Hors ligne'), findsOneWidget);

    _online = true;
    _served = _fromServer;
    await FollowedScholarshipsStore.instance.load(
      client: api,
      userId: controller.profile!.id,
      lang: 'fr',
    );
    await tester.pumpAndSettle();

    expect(find.text('Bourse du serveur'), findsOneWidget);
    expect(find.textContaining('Hors ligne'), findsNothing);
    expect(find.text('1 élément sauvegardé'), findsOneWidget);
  });

  // Réseau lent : le total comptait déjà la bourse, au-dessus d'une page vide.
  for (final online in [true, false]) {
    testWidgets(
        'le serveur se fait attendre, puis '
        '${online ? 'répond' : 'reste injoignable'} : l\'attente se voit',
        (tester) async {
      _silence = Completer<void>();
      _online = online;
      _served = _fromServer;
      final (_, controller) = await _open(tester);
      expect(find.byType(KpbSkeletonList), findsNothing,
          reason: 'rien n\'est suivi, rien n\'est attendu');

      controller.setScholarshipFollow('x1', following: true);
      await tester.pump();
      expect(find.text('1 élément sauvegardé'), findsOneWidget);
      expect(find.byType(KpbSkeletonList), findsOneWidget);
      expect(find.bySemanticsLabel('Chargement…'), findsOneWidget);
      expect(find.text('saved_empty_title'.tr), findsNothing);

      _silence!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(KpbSkeletonList), findsNothing);
      expect(find.text('1 élément sauvegardé'), findsOneWidget);
      expect(find.text('Bourse du serveur'),
          online ? findsOneWidget : findsNothing);
      expect(find.textContaining('Sans réseau, 1 bourse suivie ne peut pas'),
          online ? findsNothing : findsOneWidget);
    });
  }

  testWidgets('invité : un favori que le catalogue ne porte plus ne compte pas',
      (tester) async {
    final (_, controller) = await _open(tester, guest: true);
    controller.scholarships.add(_catalog('connue'));
    controller.setScholarshipFollow('connue', following: true);
    controller.setScholarshipFollow('disparue', following: true);
    controller.toggleSaved(SavedItemType.field, 'filiere-disparue');
    await tester.pumpAndSettle();

    expect(find.text('Bourse connue'), findsOneWidget);
    expect(find.text('1 élément sauvegardé'), findsOneWidget);
    expect(find.text('saved_group_fields'.tr), findsNothing,
        reason: 'un groupe annoncé sans aucune ligne');
  });
}
