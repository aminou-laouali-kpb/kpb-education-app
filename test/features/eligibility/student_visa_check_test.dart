// La porte du quiz d'une fiche pays : quand a-t-il le droit de donner son
// verdict ?

import 'package:flutter_test/flutter_test.dart';

import 'package:karatou/app/core/models/app_models.dart';
import 'package:karatou/app/core/models/student_visa_restriction.dart';
import 'package:karatou/app/features/eligibility/eligibility_simulator_data.dart';
import 'package:karatou/app/features/eligibility/student_visa_check.dart';

StudentVisaCheck _check(
  String destinationId, {
  String? nationality,
  String? residence,
}) =>
    StudentVisaCheck.of(
      restriction:
          StudentVisaRestrictions.fallback.forDestination(destinationId),
      nationalityCode: nationality,
      residenceCode: residence,
    );

/// Le meilleur dossier possible : « éligible » partout s'il n'y avait pas le
/// visa.
const _strongAnswers = {
  'q2_diploma': 'yes_obtained',
  'q3_english_level': 'advanced',
  'q4_budget': 'high',
};

EligibilityVerdict? _verdict(String destinationId, StudentVisaCheck visa) =>
    const EligibilityEngine()
        .countryQuizVerdict(destinationId, _strongAnswers, visa: visa);

void main() {
  test(
      'chaque pays de chaque liste : aucun verdict, même avec le meilleur '
      'dossier', () {
    var compared = 0;
    for (final restriction in StudentVisaRestrictions.fallback.all) {
      final id = restriction.destinationId;
      expect(const EligibilityEngine().scoreCountryQuiz(id, _strongAnswers),
          EligibilityVerdict.eligible,
          reason: '$id : sans la porte, le quiz dirait « éligible »');
      for (final country in restriction.countries) {
        final visa = switch (restriction.basis) {
          VisaRestrictionBasis.nationality =>
            _check(id, nationality: country.code, residence: 'FR'),
          VisaRestrictionBasis.residence =>
            _check(id, nationality: 'FR', residence: country.code),
        };
        expect(visa.status, StudentVisaStatus.refused,
            reason: '$id, ${country.code}');
        expect(_verdict(id, visa), isNull, reason: '$id, ${country.code}');
        compared++;
      }
    }
    expect(compared, 25, reason: '16 + 4 + 3 + 2');
  });

  test('pays inconnu : aucun verdict', () {
    for (final id in ['usa', 'gbr', 'can', 'are']) {
      final visa = _check(id);
      expect(visa.status, StudentVisaStatus.unknown);
      expect(_verdict(id, visa), isNull);
    }
  });

  test('chaque destination regarde SON critère, pas l\'autre', () {
    // Le Canada regarde où l'on vit ; le Royaume-Uni, le passeport.
    expect(_check('can', nationality: 'CD', residence: 'SN').status,
        StudentVisaStatus.clear);
    expect(_check('gbr', nationality: 'NG', residence: 'CM').status,
        StudentVisaStatus.clear);
    expect(_check('can', nationality: 'CD').status, StudentVisaStatus.unknown);
  });

  test('nationalité inconnue, résidence dans la liste : signalé, pas conclu',
      () {
    final visa = _check('gbr', residence: 'CM');
    expect(visa.status, StudentVisaStatus.unknown);
    expect(visa.listedResidenceCode, 'CM');
    expect(_check('gbr', residence: 'SN').listedResidenceCode, isNull);
    expect(
        _check('gbr', nationality: 'NG', residence: 'CM').listedResidenceCode,
        isNull,
        reason: 'la nationalité connue tranche');
  });

  test('destination sans refus, ou pays hors liste : le verdict du quiz', () {
    final france = _check('fra');
    expect(france.status, StudentVisaStatus.unrestricted);
    expect(france.allowsVerdict, isTrue);
    expect(_verdict('gbr', _check('gbr', nationality: 'SN')),
        EligibilityVerdict.eligible);
  });
}
