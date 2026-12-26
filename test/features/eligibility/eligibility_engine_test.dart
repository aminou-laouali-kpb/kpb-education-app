import 'package:flutter_test/flutter_test.dart';
import 'package:karatou/app/core/models/app_models.dart';
import 'package:karatou/app/core/models/student_visa_restriction.dart';
import 'package:karatou/app/features/eligibility/eligibility_simulator_data.dart';

void main() {
  const engine = EligibilityEngine();

  /// Le score seul : aucune destination ne refuse de visa. Les refus ont leur
  /// groupe plus bas.
  List<EligibilityResult> evaluate(EligibilityInput input) => engine
      .evaluate(input, visaRestrictions: StudentVisaRestrictions(const []));

  test('returns a result for each MVP destination', () {
    final results = evaluate(const EligibilityInput());
    expect(results.length, kEligibilityRules.length);
    expect(kEligibilityRules.length, 10);
  });

  test('results are sorted by score descending', () {
    final results = evaluate(const EligibilityInput(
      monthlyBudgetEur: 1000,
      frenchLevel: LangLevel.bon,
      englishLevel: LangLevel.bon,
      studyLevel: 'M1',
    ));
    for (var i = 1; i < results.length; i++) {
      expect(results[i - 1].score >= results[i].score, isTrue);
    }
  });

  test('strong profile is green for affordable francophone destinations', () {
    final results = evaluate(const EligibilityInput(
      studyLevel: 'M1',
      monthlyBudgetEur: 1200,
      frenchLevel: LangLevel.bon,
      englishLevel: LangLevel.bon,
    ));
    final morocco = results.firstWhere((r) => r.rule.countryId == 'mar');
    final france = results.firstWhere((r) => r.rule.countryId == 'fra');
    expect(morocco.verdict, EligibilityVerdict.eligible);
    expect(france.verdict, EligibilityVerdict.eligible);
  });

  test('budget below the country minimum forces a red verdict', () {
    final results = evaluate(const EligibilityInput(
      studyLevel: 'L3',
      monthlyBudgetEur: 200, // below every country minimum
      frenchLevel: LangLevel.bon,
      englishLevel: LangLevel.bon,
    ));
    final usa = results.firstWhere((r) => r.rule.countryId == 'usa');
    expect(usa.verdict, EligibilityVerdict.notEligible);
  });

  test('la langue se dit avec sa préposition : « Niveau d\'anglais »', () {
    for (final level in LangLevel.values) {
      final said = {
        for (final result in evaluate(EligibilityInput(
          frenchLevel: LangLevel.faible,
          englishLevel: level,
        )))
          result.rule.countryId: result.reasons.join(' '),
      };
      expect(said['gbr'], contains('Niveau d\'anglais'));
      expect(said['can'], contains('Niveau de français ou d\'anglais'));
      expect(said.values, everyElement(isNot(contains('de anglais'))));
    }
  });

  test('zero language ability forces a red verdict on language', () {
    final results = evaluate(const EligibilityInput(
      studyLevel: 'M2',
      monthlyBudgetEur: 2000,
      frenchLevel: LangLevel.faible,
      englishLevel: LangLevel.faible,
    ));
    // Every country requires at least one usable language.
    expect(
      results.every((r) => r.verdict == EligibilityVerdict.notEligible),
      isTrue,
    );
  });

  test('every result carries reasons and an advice string', () {
    final results = evaluate(const EligibilityInput(
      studyLevel: 'M1',
      monthlyBudgetEur: 900,
    ));
    for (final r in results) {
      expect(r.reasons, isNotEmpty);
      expect(r.advice.trim(), isNotEmpty);
      expect(r.score, inInclusiveRange(0, 100));
    }
  });

  group('refus de visa étudiant', () {
    // Un dossier que les points seuls jugent « éligible » partout.
    const strong = EligibilityInput(
      studyLevel: 'M1',
      monthlyBudgetEur: 2000,
      frenchLevel: LangLevel.bon,
      englishLevel: LangLevel.bon,
    );
    Map<String, EligibilityResult> withVisas(EligibilityInput input) => {
          for (final result in engine.evaluate(input,
              visaRestrictions: StudentVisaRestrictions.fallback))
            result.rule.countryId: result,
        };

    test('ce dossier est « éligible » partout quand personne ne refuse', () {
      expect(evaluate(strong).map((r) => r.verdict).toSet(),
          {EligibilityVerdict.eligible});
    });

    test('refusé : aucun verdict, aucun point, aucun encouragement', () {
      final results = withVisas(
          strong.copyWith(nationalityCode: 'CM', residenceCode: 'UG'));
      for (final id in ['gbr', 'can']) {
        final refused = results[id]!;
        expect(refused.verdict, isNull, reason: id);
        expect(refused.visaRefused, isTrue, reason: id);
        expect(refused.missing, isNull, reason: id);
        expect(refused.score, 0, reason: id);
        expect(refused.reasons, isEmpty, reason: id);
        expect(refused.advice, isEmpty, reason: id);
      }
      expect(results['usa']!.verdict, EligibilityVerdict.eligible);
      expect(results['fra']!.verdict, EligibilityVerdict.eligible);
    });

    test('inconnu : aucun verdict, et ce qu\'il faut demander', () {
      final results = withVisas(strong);
      for (final id in ['usa', 'gbr', 'are']) {
        expect(results[id]!.verdict, isNull, reason: id);
        expect(results[id]!.visaRefused, isFalse, reason: id);
        expect(results[id]!.missing, VisaRestrictionBasis.nationality,
            reason: id);
      }
      expect(results['can']!.verdict, isNull);
      expect(results['can']!.missing, VisaRestrictionBasis.residence);
      expect(results['fra']!.missing, isNull);
    });

    test('les verdicts d\'abord, puis à vérifier, les refus en dernier', () {
      final order = engine
          .evaluate(strong.copyWith(residenceCode: 'UG'),
              visaRestrictions: StudentVisaRestrictions.fallback)
          .map((r) => r.verdict != null
              ? 'verdict'
              : r.visaRefused
                  ? 'refusé'
                  : 'à vérifier');
      expect(order, [
        ...List.filled(6, 'verdict'),
        ...List.filled(3, 'à vérifier'),
        'refusé',
      ]);
    });
  });

  test('chaque destination a un nom dans les deux langues', () {
    for (final rule in kEligibilityRules) {
      expect(rule.nameFor('fr'), rule.nameFr);
      expect(rule.nameFor('en'), rule.nameEn);
      expect(rule.nameEn.trim(), isNotEmpty, reason: rule.countryId);
    }
  });

  test('fromProfile prefills what the profile knows, never the nationality',
      () {
    const profile = UserProfile(
      id: 'u1',
      accountType: AccountType.student,
      fullName: 'Awa Diallo',
      email: 'awa@example.com',
      phone: '',
      whatsApp: '',
      countryOfResidence: 'Sénégal',
      preferredLanguage: 'fr',
      currentLevel: 'M1',
      bacSeries: 'C',
      monthlyBudgetEur: 850,
    );
    final input = EligibilityInput.fromProfile(profile);
    expect(input.studyLevel, 'M1');
    expect(input.bacSeries, 'C');
    expect(input.monthlyBudgetEur, 850);
    expect(input.residenceCode, 'SN');
    expect(input.nationalityCode, isNull);
  });
}
