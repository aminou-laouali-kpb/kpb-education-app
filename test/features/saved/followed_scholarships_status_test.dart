// « Mes suivis » dit la même chose que la liste et la fiche d'une période
// ESTIMÉE.
//
// Au 25/12/2026, cinq bourses suivies affichaient encore « Ouverture estimée »
// avec un mois écoulé (Ashesi : « sept. 2026 »), alors que la liste et la fiche
// citaient déjà leur clôture estimée. Ces tests lisent ce que l'écran DIT, à
// horloge fixée, avec les dates du catalogue ce jour-là.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:karatou/app/core/controllers/app_controller.dart';
import 'package:karatou/app/core/models/app_models.dart';
import 'package:karatou/app/core/translations/app_translations.dart';
import 'package:karatou/app/features/saved/followed_scholarships_section.dart';
import 'package:karatou/app/features/scholarships/scholarship_urgency.dart';
import 'package:karatou/app/features/scholarships/widgets/scholarship_status_line.dart';

import '../../widget_test_helpers.dart';

final _now = DateTime.utc(2026, 12, 25, 12);

FollowedScholarship _followed(
  String id, {
  FollowedDisplayStatus status = FollowedDisplayStatus.forecast,
  String confidence = 'estimated',
  DateTime? opensAt,
  DateTime? closesAt,
  DateTime? estimatedOpenAt,
  DateTime? estimatedCloseAt,
}) =>
    FollowedScholarship(
      id: id,
      title: 'Bourse $id',
      countryId: 'gha',
      countryName: 'Ghana',
      displayStatus: status,
      dateConfidence: confidence,
      opensAt: opensAt,
      closesAt: closesAt,
      estimatedOpenAt: estimatedOpenAt,
      estimatedCloseAt: estimatedCloseAt,
    );

Future<void> _pump(WidgetTester tester, List<FollowedScholarship> items) async {
  await pumpTestApp(
    tester,
    child: SingleChildScrollView(
      child: FollowedScholarshipsSection(
        page: FollowedScholarshipsPage(
          items: items,
          total: items.length,
          globalOptOut: false,
        ),
        offline: false,
        onUnfollowed: (_) {},
        now: _now,
      ),
    ),
  );
  Get.find<AppController>()
      .rememberServerFollowedScholarships(items.map((item) => item.id));
  await tester.pumpAndSettle();
}

/// Ce que dit la puce de statut de la ligne [id].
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
    await initializeDateFormatting('en');
  });

  setUp(() {
    resetGetxSingleton();
    Get.addTranslations(AppTranslations().keys);
    Get.locale = const Locale('fr');
  });

  tearDown(resetGetxSingleton);

  testWidgets(
      'ouverture estimée passée, clôture estimée à venir : « Clôture '
      'estimée … »', (tester) async {
    await _pump(tester, [
      _followed(
        'ashesi',
        estimatedOpenAt: DateTime.utc(2026, 9, 1),
        estimatedCloseAt: DateTime.utc(2027, 8, 15, 20, 59, 59),
      ),
      _followed(
        'brunei',
        estimatedOpenAt: DateTime.utc(2026, 12, 15),
        estimatedCloseAt: DateTime.utc(2027, 2, 15, 20, 59, 59),
      ),
      _followed(
        'daad',
        estimatedOpenAt: DateTime.utc(2026, 5, 15),
        estimatedCloseAt: DateTime.utc(2027, 1, 31, 20, 59, 59),
      ),
      _followed(
        'erasmus',
        estimatedOpenAt: DateTime.utc(2026, 10, 1),
        estimatedCloseAt: DateTime.utc(2027, 1, 31, 20, 59, 59),
      ),
      _followed(
        'mastercard',
        estimatedOpenAt: DateTime.utc(2026, 8, 10),
        estimatedCloseAt: DateTime.utc(2027, 6, 30, 20, 59, 59),
      ),
    ]);

    expect(_chip(tester, 'ashesi'), 'Clôture estimée : août 2027');
    expect(_chip(tester, 'brunei'), 'Clôture estimée : févr. 2027');
    expect(_chip(tester, 'daad'), 'Clôture estimée : janv. 2027');
    expect(_chip(tester, 'erasmus'), 'Clôture estimée : janv. 2027');
    expect(_chip(tester, 'mastercard'), 'Clôture estimée : juin 2027');
  });

  testWidgets(
      'ouverture estimée passée, sans clôture à venir : « Date à confirmer »',
      (tester) async {
    await _pump(tester, [
      _followed('sans', estimatedOpenAt: DateTime.utc(2026, 9, 1)),
      _followed(
        'passee',
        estimatedOpenAt: DateTime.utc(2026, 9, 1),
        estimatedCloseAt: DateTime.utc(2026, 11, 30),
      ),
    ]);

    expect(_chip(tester, 'sans'), 'Date à confirmer');
    expect(_chip(tester, 'passee'), 'Date à confirmer');
  });

  testWidgets(
      'ouverte, close, ouverture confirmée ou estimée à venir : rien '
      'ne change', (tester) async {
    await _pump(tester, [
      _followed(
        'ouverte',
        status: FollowedDisplayStatus.open,
        confidence: 'confirmed',
        closesAt: DateTime.utc(2027, 1, 15, 12),
      ),
      _followed(
        'sans-cloture',
        status: FollowedDisplayStatus.open,
        estimatedCloseAt: DateTime.utc(2027, 1, 15, 12),
      ),
      _followed(
        'confirmee',
        status: FollowedDisplayStatus.openingConfirmed,
        confidence: 'confirmed',
        opensAt: DateTime.utc(2027, 1, 18, 12),
        closesAt: DateTime.utc(2027, 2, 26, 12),
      ),
      _followed(
        'estimee',
        estimatedOpenAt: DateTime.utc(2027, 1, 5),
        estimatedCloseAt: DateTime.utc(2027, 6, 18),
      ),
      _followed('close', status: FollowedDisplayStatus.closed),
    ]);

    expect(_chip(tester, 'ouverte'), 'Ouverte · clôture le 15 janv. 2027');
    expect(
      _chip(tester, 'sans-cloture'),
      'Ouverte · date de clôture à confirmer',
    );
    expect(_chip(tester, 'confirmee'), 'Ouvre le 18 janv. 2027');
    expect(_chip(tester, 'estimee'), 'Ouverture estimée : janv. 2027');
    expect(_chip(tester, 'close'), 'Clôturée');
  });

  test('une prévision se dit comme dans la liste, quelles que soient ses dates',
      () {
    final dates = <DateTime?>[
      null,
      DateTime.utc(2026, 9, 1),
      DateTime.utc(2027, 2, 1),
    ];
    final rows = [
      for (final confidence in const ['estimated', 'confirmed'])
        for (final opensAt in dates)
          for (final closesAt in dates)
            for (final estimatedOpenAt in dates)
              for (final estimatedCloseAt in dates)
                _followed(
                  'x',
                  confidence: confidence,
                  opensAt: opensAt,
                  closesAt: closesAt,
                  estimatedOpenAt: estimatedOpenAt,
                  estimatedCloseAt: estimatedCloseAt,
                ),
    ];
    for (final locale in const [Locale('fr'), Locale('en')]) {
      Get.locale = locale;
      for (final row in rows) {
        final listed = LiveScholarshipModel.fromJson(<String, dynamic>{
          'id': row.id,
          'currentCycle': <String, dynamic>{
            'id': 'c1',
            ...row.toJson(),
            'status': 'forecast',
          },
        });
        expect(
          scholarshipStatusLabel(row.statusLine(now: _now)),
          scholarshipUrgencyLabel(
            scholarshipUrgencyOf(listed, now: _now),
            now: _now,
          ),
          reason: '$locale ${row.toJson()}',
        );
      }
    }
  });

  test('suivie hors ligne, connue du seul catalogue : même phrase', () {
    final scholarship = ScholarshipModel(
      id: 'daad',
      name: const LocalizedText(fr: 'DAAD EPOS', en: 'DAAD EPOS'),
      countryId: 'deu',
      levelEligible: const LocalizedText(fr: 'Master', en: 'Master'),
      typeOfFunding: const LocalizedText(fr: 'Complète', en: 'Full'),
      deadlineLabel: const LocalizedText(fr: '', en: ''),
      keyRequirements: const [],
      relatedFieldIds: const [],
      baseMatch: 50,
      deadlineAt: DateTime.utc(2027, 1, 31, 20, 59, 59),
      deadlineIsEstimated: true,
    );
    final label = scholarshipStatusLabel(
      followedFromCatalog(scholarship, 'DAAD EPOS').statusLine(now: _now),
    );

    expect(label, 'Clôture estimée : janv. 2027');
    expect(
      label,
      scholarshipUrgencyLabel(
        scholarshipUrgencyOfCatalog(scholarship, now: _now),
        now: _now,
      ),
    );
  });

  test('tri par statut : les prévisions suivent la date AFFICHÉE', () {
    final sorted = sortFollowedScholarships(
      [
        _followed('close', status: FollowedDisplayStatus.closed),
        _followed('inconnue', estimatedOpenAt: DateTime.utc(2026, 5, 1)),
        _followed(
          'ferme-en-aout',
          estimatedOpenAt: DateTime.utc(2026, 9, 1),
          estimatedCloseAt: DateTime.utc(2027, 8, 15),
        ),
        _followed(
          'ferme-en-janvier',
          estimatedOpenAt: DateTime.utc(2026, 10, 1),
          estimatedCloseAt: DateTime.utc(2027, 1, 31),
        ),
        _followed('ouvre-en-janvier',
            estimatedOpenAt: DateTime.utc(2027, 1, 5)),
        _followed('ouverte', status: FollowedDisplayStatus.open),
      ],
      FollowedSort.status,
      now: _now,
    );

    expect(sorted.map((item) => item.id), [
      'ouverte',
      'ouvre-en-janvier',
      'ferme-en-janvier',
      'ferme-en-aout',
      'inconnue',
      'close',
    ]);
  });

  // Recette de la 60, défaut n° 9 : la date la plus ANCIENNE venait en tête,
  // donc les bourses clôturées, sur lesquelles il n'y a plus rien à faire.
  test('tri par date limite : à venir d\'abord, clôturées à la fin', () {
    final sorted = sortFollowedScholarships(
      [
        _followed('close-en-mars',
            confidence: 'confirmed', closesAt: DateTime.utc(2026, 3, 1)),
        _followed('close-en-novembre',
            confidence: 'confirmed', closesAt: DateTime.utc(2026, 11, 1)),
        _followed('close-sans-date', status: FollowedDisplayStatus.closed),
        // Estimée et dépassée : « Date à confirmer », pas « clôturée ».
        _followed('a-confirmer', estimatedCloseAt: DateTime.utc(2026, 10, 1)),
        _followed('estimee-en-mai', estimatedCloseAt: DateTime.utc(2027, 5, 1)),
        _followed('en-janvier',
            status: FollowedDisplayStatus.open,
            confidence: 'confirmed',
            closesAt: DateTime.utc(2027, 1, 6)),
        _followed('sans-date'),
      ],
      FollowedSort.deadline,
      now: _now,
    );

    expect(sorted.map((item) => item.id), [
      'en-janvier',
      'estimee-en-mai',
      'a-confirmer',
      'sans-date',
      'close-en-novembre',
      'close-en-mars',
      'close-sans-date',
    ]);
  });
}
