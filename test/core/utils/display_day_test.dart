// « 1 févr. » au lieu de « 1er févr. » : une faute que l'élève lisait sur les
// dates limites (recette de la 60, défaut n° 10). Chaque écran avait sa copie
// du format ; tous passent maintenant par `formatDisplayDay`.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:karatou/app/core/translations/app_translations.dart';
import 'package:karatou/app/core/ui/components/kpb_async_view.dart';
import 'package:karatou/app/core/utils/display_day.dart';
import 'package:karatou/app/features/cases/case_appointment.dart';
import 'package:karatou/app/features/scholarship_match/match_format.dart';
import 'package:karatou/app/features/scholarships/scholarship_urgency.dart';
import 'package:karatou/app/features/scholarships/widgets/scholarship_status_line.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr');
    await initializeDateFormatting('en');
  });

  setUp(() {
    Get.reset();
    Get.addTranslations(AppTranslations().keys);
    Get.locale = const Locale('fr');
  });

  tearDown(Get.reset);

  test('le premier du mois se dit « 1er », en français seulement', () {
    final first = DateTime(2027, 2, 1);
    expect(formatDisplayDay(first, 'd MMM y', 'fr'), '1er févr. 2027');
    expect(formatDisplayDay(first, 'd MMM', 'fr'), '1er févr.');
    expect(
        formatDisplayDay(first, 'EEEE d MMM y', 'fr'), 'lundi 1er févr. 2027');
    expect(formatDisplayDay(first, 'd MMM y', 'en'), '1 Feb 2027');
  });

  test('les autres jours qui finissent ou commencent par 1 ne changent pas',
      () {
    for (final day in const [10, 11, 12, 21, 31]) {
      expect(formatDisplayDay(DateTime(2027, 1, day), 'd MMM y', 'fr'),
          '$day janv. 2027');
    }
  });

  test('les écrans qui datent au jour près le disent tous', () {
    final first = DateTime(2027, 2, 1, 12);
    final now = DateTime(2027, 1, 20);

    expect(formatScholarshipDay(first), '1er févr. 2027');
    expect(formatScholarshipShortDay(first, now: now), '1er févr.');
    expect(matchCatalogDay(DateTime.utc(2027, 2, 1, 12)), '1er févr.');
    expect(caseAppointmentLabel(first, 'fr', now: now),
        contains('lundi 1er févr. à 12 h 00'));
    expect(kpbOfflineDataLabel(first), contains('1er févr.'));
  });

  // Une copie de plus du format ramènerait la faute, sans qu'aucun test d'écran
  // ne le voie avant le premier du mois.
  test('aucun écran ne remet « d MMM » dans DateFormat', () {
    final direct = RegExp(r"DateFormat\(\s*'(EEEE )?d MMM");
    final offenders = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .where((file) => direct.hasMatch(file.readAsStringSync()))
        .map((file) => file.path)
        .toList();
    expect(offenders, isEmpty);
  });
}
