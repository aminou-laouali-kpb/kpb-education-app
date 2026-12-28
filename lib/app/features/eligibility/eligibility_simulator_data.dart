// M11 — Simulateur d'éligibilité.
//
// Deterministic, fully client-side engine: the student provides a few inputs and
// receives a 🟢 / 🟡 / 🔴 verdict for each MVP destination, with human-readable
// reasons — or no verdict at all when the destination refuses them the student
// visa, or when we do not know yet. No backend round-trip — works offline and is
// cheap to unit-test.

import 'package:get/get.dart';
import '../../core/models/app_models.dart';
import '../../core/models/student_visa_restriction.dart';
import 'student_visa_check.dart';

/// Self-rated proficiency for a given language.
enum LangLevel { faible, moyen, bon }

extension LangLevelLabel on LangLevel {
  String get labelFr {
    switch (this) {
      case LangLevel.faible:
        return 'lang_level_beginner'.tr;
      case LangLevel.moyen:
        return 'lang_level_intermediate'.tr;
      case LangLevel.bon:
        return 'lang_level_fluent'.tr;
    }
  }

  /// Points contributed to the eligibility score (0–2).
  int get points {
    switch (this) {
      case LangLevel.faible:
        return 0;
      case LangLevel.moyen:
        return 1;
      case LangLevel.bon:
        return 2;
    }
  }
}

/// The inputs that drive the simulation. All are optional so the form can run
/// with partial data (missing budget is treated as "à confirmer", an unknown
/// nationality as "à vérifier" — never as "fine").
class EligibilityInput {
  const EligibilityInput({
    this.studyLevel,
    this.bacSeries,
    this.monthlyBudgetEur,
    this.frenchLevel = LangLevel.bon,
    this.englishLevel = LangLevel.moyen,
    this.nationalityCode,
    this.residenceCode,
  });

  final String? studyLevel;
  final String? bacSeries;
  final int? monthlyBudgetEur;
  final LangLevel frenchLevel;
  final LangLevel englishLevel;

  /// La nationalité et le pays où l'élève vit (codes ISO alpha-2), ou `null`
  /// quand on ne sait pas. Ils servent au seul [StudentVisaCheck] et ne vivent
  /// que dans l'écran : jamais enregistrés, envoyés ni mesurés.
  final String? nationalityCode;
  final String? residenceCode;

  /// Build sensible defaults from the user's saved profile.
  ///
  /// La nationalité n'en vient PAS : l'élève ne l'a donnée que pour le test « Mes
  /// 10 bourses », et on ne la reprend pas ici.
  factory EligibilityInput.fromProfile(UserProfile profile) {
    return EligibilityInput(
      studyLevel: profile.currentLevel,
      bacSeries: profile.bacSeries,
      monthlyBudgetEur: profile.monthlyBudgetEur,
      residenceCode:
          StudentVisaRestriction.countryCodeOf(profile.countryOfResidence),
    );
  }

  EligibilityInput copyWith({
    String? studyLevel,
    String? bacSeries,
    int? monthlyBudgetEur,
    LangLevel? frenchLevel,
    LangLevel? englishLevel,
    String? nationalityCode,
    String? residenceCode,
    bool clearBudget = false,
    bool clearStudyLevel = false,
    bool clearBacSeries = false,
  }) {
    return EligibilityInput(
      studyLevel: clearStudyLevel ? null : (studyLevel ?? this.studyLevel),
      bacSeries: clearBacSeries ? null : (bacSeries ?? this.bacSeries),
      monthlyBudgetEur:
          clearBudget ? null : (monthlyBudgetEur ?? this.monthlyBudgetEur),
      frenchLevel: frenchLevel ?? this.frenchLevel,
      englishLevel: englishLevel ?? this.englishLevel,
      nationalityCode: nationalityCode ?? this.nationalityCode,
      residenceCode: residenceCode ?? this.residenceCode,
    );
  }
}

/// The language that primarily matters for studying in a country.
enum PrimaryLang { fr, en }

/// Per-country eligibility ruleset. Budgets are expressed in EUR/month so they
/// can be compared against a single budget input regardless of local currency.
class EligibilityRule {
  const EligibilityRule({
    required this.countryId,
    required this.nameFr,
    required this.nameEn,
    required this.flag,
    required this.budgetComfortEur,
    required this.budgetMinimumEur,
    required this.primaryLanguage,
    required this.noteFr,
    this.acceptsEnglishPrograms = false,
    this.bilingualFrEn = false,
  });

  final String countryId;
  final String nameFr;
  final String nameEn;
  final String flag;

  /// Monthly budget (EUR) for a comfortable 🟢 verdict.
  final int budgetComfortEur;

  /// Monthly budget (EUR) below which the country is 🔴 on budget alone.
  final int budgetMinimumEur;

  final PrimaryLang primaryLanguage;
  final String noteFr;

  /// Whether English-taught programs let a non-English-primary country qualify
  /// through the student's English level.
  final bool acceptsEnglishPrograms;

  /// Canada: French OR English both fully count.
  final bool bilingualFrEn;

  String nameFor(String localeCode) => localeCode == 'en' ? nameEn : nameFr;
}

/// The MVP destinations, in canonical order (Belgique ajoutée le 12/11/2026).
const kEligibilityRules = <EligibilityRule>[
  EligibilityRule(
    countryId: 'fra',
    nameFr: 'France',
    nameEn: 'France',
    flag: '🇫🇷',
    budgetComfortEur: 900,
    budgetMinimumEur: 650,
    primaryLanguage: PrimaryLang.fr,
    acceptsEnglishPrograms: true,
    noteFr:
        'Majorité de programmes en français ; quelques masters enseignés en anglais.',
  ),
  // Allemagne : compte bloqué de 992 €/mois exigé pour le visa.
  EligibilityRule(
    countryId: 'deu',
    nameFr: 'Allemagne',
    nameEn: 'Germany',
    flag: '🇩🇪',
    budgetComfortEur: 1000,
    budgetMinimumEur: 700,
    primaryLanguage: PrimaryLang.en,
    acceptsEnglishPrograms: true,
    noteFr:
        'Nombreux masters en anglais ; l\'allemand aide pour le quotidien et les jobs étudiants.',
  ),
  EligibilityRule(
    countryId: 'usa',
    nameFr: 'États-Unis',
    nameEn: 'United States',
    flag: '🇺🇸',
    budgetComfortEur: 1500,
    budgetMinimumEur: 1100,
    primaryLanguage: PrimaryLang.en,
    noteFr:
        'TOEFL/IELTS exigé. Budget élevé : prévois le logement et l\'assurance santé.',
  ),
  // Canada : 23 448 $ CA/an exigés (24 617 $ au Québec), soit 1 272 et
  // 1 335 €/mois au cours BCE du 24/12/2026 (1 € = 1,5362 $ CA).
  EligibilityRule(
    countryId: 'can',
    nameFr: 'Canada',
    nameEn: 'Canada',
    flag: '🇨🇦',
    budgetComfortEur: 1350,
    budgetMinimumEur: 850,
    primaryLanguage: PrimaryLang.en,
    acceptsEnglishPrograms: true,
    bilingualFrEn: true,
    noteFr:
        'Anglais ou français accepté selon la province. Preuve de fonds requise pour le permis d\'études.',
  ),
  EligibilityRule(
    countryId: 'mar',
    nameFr: 'Maroc',
    nameEn: 'Morocco',
    flag: '🇲🇦',
    budgetComfortEur: 450,
    budgetMinimumEur: 300,
    primaryLanguage: PrimaryLang.fr,
    noteFr:
        'Enseignement majoritairement francophone ; coût de la vie le plus accessible.',
  ),
  EligibilityRule(
    countryId: 'tur',
    nameFr: 'Turquie',
    nameEn: 'Turkey',
    flag: '🇹🇷',
    budgetComfortEur: 600,
    budgetMinimumEur: 450,
    primaryLanguage: PrimaryLang.en,
    acceptsEnglishPrograms: true,
    noteFr:
        'Programmes en anglais disponibles ; bourses Türkiye Burslari intéressantes.',
  ),
  EligibilityRule(
    countryId: 'are',
    nameFr: 'EAU (Dubaï)',
    nameEn: 'UAE (Dubai)',
    flag: '🇦🇪',
    budgetComfortEur: 1300,
    budgetMinimumEur: 1000,
    primaryLanguage: PrimaryLang.en,
    noteFr:
        'Campus internationaux anglophones ; coût de la vie élevé, surtout à Dubaï.',
  ),
  // Royaume-Uni : 1 203 £/mois exigées hors Londres, 1 570 £ à Londres, soit
  // 1 437 et 1 875 €/mois au cours BCE du 24/12/2026 (1 € = 0,83718 £).
  EligibilityRule(
    countryId: 'gbr',
    nameFr: 'Royaume-Uni',
    nameEn: 'United Kingdom',
    flag: '🇬🇧',
    budgetComfortEur: 1450,
    budgetMinimumEur: 1050,
    primaryLanguage: PrimaryLang.en,
    noteFr:
        'IELTS exigé et preuve de fonds pour le visa étudiant (Student route). Londres demande plus : environ 1 900 €/mois.',
  ),
  EligibilityRule(
    countryId: 'esp',
    nameFr: 'Espagne',
    nameEn: 'Spain',
    flag: '🇪🇸',
    budgetComfortEur: 850,
    budgetMinimumEur: 650,
    primaryLanguage: PrimaryLang.en,
    acceptsEnglishPrograms: true,
    noteFr:
        'Espagnol recommandé ; offre de programmes en anglais en forte hausse.',
  ),
  // Belgique francophone (12/11/2026) : preuve de moyens de 1 062 €/mois
  // exigée pour le visa D ; coût de la vie 1 000 – 1 300 €/mois (Study in
  // Belgium, WBI).
  EligibilityRule(
    countryId: 'bel',
    nameFr: 'Belgique',
    nameEn: 'Belgium',
    flag: '🇧🇪',
    budgetComfortEur: 1300,
    budgetMinimumEur: 1062,
    primaryLanguage: PrimaryLang.fr,
    noteFr:
        'Cours en français (B2 en général). Droits réduits à 1 194 €/an pour de nombreux pays d\'Afrique francophone.',
  ),
];

/// Outcome for a single country.
class EligibilityResult {
  const EligibilityResult({
    required this.rule,
    required this.visa,
    required EligibilityVerdict this.verdict,
    required this.score,
    required this.reasons,
    required this.advice,
  });

  /// Aucun verdict : la destination refuse le visa étudiant à cet élève, ou on
  /// ne sait pas encore ([visa] dit lequel des deux). Ni score, ni raisons, ni
  /// conseil : « Budget suffisant » ou « Tu peux démarrer un dossier » se
  /// liraient comme un feu vert.
  const EligibilityResult.withoutVerdict({
    required this.rule,
    required this.visa,
  })  : verdict = null,
        score = 0,
        reasons = const [],
        advice = '';

  final EligibilityRule rule;

  /// Où en est l'élève face au refus de visa de cette destination.
  final StudentVisaCheck visa;

  /// `null` tant que [visa] interdit de conclure : à ne compter ni afficher
  /// nulle part comme un verdict.
  final EligibilityVerdict? verdict;

  /// 0–100, for the progress bar / sorting.
  final int score;
  final List<String> reasons;
  final String advice;

  bool get visaRefused => visa.status == StudentVisaStatus.refused;

  /// Ce que la destination regarde et qu'on ne connaît pas encore, ou `null`.
  VisaRestrictionBasis? get missing =>
      visa.status == StudentVisaStatus.unknown ? visa.restriction?.basis : null;

  /// Le statut affiché dans la liste et le PDF : le verdict, ou ce qui le
  /// remplace.
  String get statusLabel => switch (verdict) {
        EligibilityVerdict.eligible => 'eligibility_summary_eligible',
        EligibilityVerdict.eligibleWithConditions =>
          'eligibility_verdict_conditions',
        EligibilityVerdict.notEligible => 'eligibility_verdict_not_eligible',
        null => switch (missing) {
            VisaRestrictionBasis.nationality =>
              'eligibility_visa_check_nationality',
            VisaRestrictionBasis.residence =>
              'eligibility_visa_check_residence',
            null => 'eligibility_visa_refused',
          },
      }
          .tr;

  String get statusEmoji => switch (verdict) {
        EligibilityVerdict.eligible => '🟢',
        EligibilityVerdict.eligibleWithConditions => '🟡',
        EligibilityVerdict.notEligible => '🔴',
        null => visaRefused ? '⛔' : '❔',
      };
}

/// Pure scoring engine. No I/O, no Flutter — trivially unit-testable.
class EligibilityEngine {
  const EligibilityEngine();

  /// Un résultat par destination.
  ///
  /// [visaRestrictions] est obligatoire : sans lui, le moteur ne pèserait que le
  /// niveau, le budget et les langues, et dirait « éligible » à un élève dont la
  /// demande est refusée d'avance.
  List<EligibilityResult> evaluate(
    EligibilityInput input, {
    required StudentVisaRestrictions visaRestrictions,
  }) =>
      [
        for (final rule in kEligibilityRules)
          _evaluateCountry(
            rule,
            input,
            StudentVisaCheck.of(
              restriction: visaRestrictions.forDestination(rule.countryId),
              nationalityCode: input.nationalityCode,
              residenceCode: input.residenceCode,
            ),
          ),
      ]..sort(_byInterest);

  /// Best matches first, then the destinations to check, the refused ones last.
  static int _byInterest(EligibilityResult a, EligibilityResult b) {
    int rank(EligibilityResult r) => r.verdict != null
        ? 0
        : r.visaRefused
            ? 2
            : 1;
    final byRank = rank(a).compareTo(rank(b));
    return byRank != 0 ? byRank : b.score.compareTo(a.score);
  }

  EligibilityResult _evaluateCountry(
    EligibilityRule rule,
    EligibilityInput input,
    StudentVisaCheck visa,
  ) {
    if (!visa.allowsVerdict) {
      return EligibilityResult.withoutVerdict(rule: rule, visa: visa);
    }
    final reasons = <String>[];

    // ── Budget (weight 2, points 0–2) ──────────────────────────────
    final budget = input.monthlyBudgetEur;
    final int budgetPoints;
    if (budget == null) {
      budgetPoints = 1;
      reasons.add(
          'Budget à confirmer (environ ${rule.budgetComfortEur} €/mois recommandés).');
    } else if (budget >= rule.budgetComfortEur) {
      budgetPoints = 2;
      reasons.add(
          'Budget suffisant ($budget € pour ${rule.budgetComfortEur} €/mois recommandés).');
    } else if (budget >= rule.budgetMinimumEur) {
      budgetPoints = 1;
      reasons.add(
          'Budget serré ($budget €) : vise ${rule.budgetComfortEur} €/mois ou une bourse.');
    } else {
      budgetPoints = 0;
      reasons.add(
          'Budget insuffisant ($budget € < ${rule.budgetMinimumEur} €/mois minimum).');
    }

    // ── Language (weight 2, points 0–2) ────────────────────────────
    final langPoints = _languagePoints(rule, input, reasons);

    // ── Study level (weight 1, points 0–2) ─────────────────────────
    final int levelPoints;
    if ((input.studyLevel ?? '').trim().isEmpty) {
      levelPoints = 1;
      reasons.add('Renseigne ton niveau d\'études pour affiner.');
    } else {
      levelPoints = 2;
    }

    final raw = budgetPoints * 2 + langPoints * 2 + levelPoints; // 0–10
    final score = (raw * 10).clamp(0, 100);

    final EligibilityVerdict verdict;
    if (budgetPoints == 0 || langPoints == 0) {
      verdict = EligibilityVerdict.notEligible;
    } else if (raw >= 8) {
      verdict = EligibilityVerdict.eligible;
    } else {
      verdict = EligibilityVerdict.eligibleWithConditions;
    }

    return EligibilityResult(
      rule: rule,
      visa: visa,
      verdict: verdict,
      score: score,
      reasons: reasons,
      advice: _advice(verdict, rule),
    );
  }

  int _languagePoints(
    EligibilityRule rule,
    EligibilityInput input,
    List<String> reasons,
  ) {
    // Determine the best relevant language level for this country.
    LangLevel relevant;
    // Avec sa préposition : « de français », mais « d'anglais ».
    String ofLanguage;
    if (rule.bilingualFrEn) {
      relevant = input.frenchLevel.points >= input.englishLevel.points
          ? input.frenchLevel
          : input.englishLevel;
      ofLanguage = 'de français ou d\'anglais';
    } else if (rule.primaryLanguage == PrimaryLang.fr) {
      relevant = input.frenchLevel;
      ofLanguage = 'de français';
      if (rule.acceptsEnglishPrograms &&
          input.englishLevel.points > relevant.points) {
        relevant = input.englishLevel;
        ofLanguage = 'd\'anglais (programmes internationaux)';
      }
    } else {
      relevant = input.englishLevel;
      ofLanguage = 'd\'anglais';
      if (rule.acceptsEnglishPrograms &&
          input.frenchLevel.points > relevant.points &&
          (rule.countryId == 'can')) {
        relevant = input.frenchLevel;
        ofLanguage = 'de français';
      }
    }

    switch (relevant) {
      case LangLevel.bon:
        reasons.add('Niveau $ofLanguage courant : atout fort.');
      case LangLevel.moyen:
        reasons.add(
            'Niveau $ofLanguage intermédiaire : une remise à niveau aidera.');
      case LangLevel.faible:
        reasons
            .add('Niveau $ofLanguage trop faible : test de langue à préparer.');
    }
    return relevant.points;
  }

  String _advice(EligibilityVerdict verdict, EligibilityRule rule) {
    switch (verdict) {
      case EligibilityVerdict.eligible:
        return 'Tu peux démarrer un dossier dès maintenant. ${rule.noteFr}';
      case EligibilityVerdict.eligibleWithConditions:
        return 'Destination accessible en renforçant budget et/ou langue. ${rule.noteFr}';
      case EligibilityVerdict.notEligible:
        return 'Concentre-toi d\'abord sur le blocage principal. ${rule.noteFr}';
    }
  }

  // ── Per-country quiz scoring (KPB-62) ──────────────────────────────────────

  /// Le verdict à MONTRER, ou `null` quand il faut se taire : la destination
  /// refuse le visa étudiant au pays de l'élève, ou on ne connaît pas ce pays.
  ///
  /// C'est la seule porte de l'écran du quiz. [scoreCountryQuiz] ne pèse que les
  /// réponses (diplôme, langue, budget) : seul, il dirait « éligible » à un élève
  /// dont la demande est refusée d'avance.
  EligibilityVerdict? countryQuizVerdict(
    String countryId,
    Map<String, String> answers, {
    required StudentVisaCheck visa,
  }) =>
      visa.allowsVerdict ? scoreCountryQuiz(countryId, answers) : null;

  // Single source of truth for the explore per-country eligibility quiz, ported
  // verbatim from the former backend `country-quiz.scorer.ts` so the quiz and
  // the simulator share ONE deterministic engine (no divergent backend scorer).
  EligibilityVerdict scoreCountryQuiz(
    String countryId,
    Map<String, String> answers,
  ) =>
      eligibilityVerdictFromKey(_scoreQuizKey(countryId, answers));

  String _scoreQuizKey(String countryId, Map<String, String> a) {
    switch (countryId) {
      case 'fra':
        return _scoreFrance(a);
      case 'deu':
        return _scoreGermany(a);
      case 'usa':
        return _scoreUsa(a);
      case 'can':
        return _scoreCanada(a);
      case 'mar':
        return _scoreMorocco(a);
      case 'tur':
        return _scoreTurkey(a);
      case 'are':
        return _scoreUae(a);
      case 'gbr':
        return _scoreUk(a);
      case 'esp':
        return _scoreSpain(a);
      case 'bel':
        return _scoreBelgium(a);
      default:
        return 'eligible_with_conditions';
    }
  }

  String _scoreFrance(Map<String, String> a) {
    final diploma = _qp(a, 'q2_diploma');
    final french = _qp(a, 'q5_french_level');
    final funds = _qp(a, 'q7_financial_proof');
    final visa = _qp(a, 'q6_visa_history');
    if (diploma == 'no') return 'not_eligible';
    if (french == 'basic' && funds == 'no') return 'not_eligible';
    if (_qin(diploma, const ['yes_obtained', 'yes_this_year']) &&
        _qin(french, const ['native', 'fluent', 'intermediate']) &&
        funds != 'no' &&
        visa != 'yes_recent') {
      return 'eligible';
    }
    if (_qin(diploma, const ['yes_obtained', 'yes_this_year']) &&
        (french == 'basic' || funds == 'no' || visa == 'yes_recent')) {
      return 'eligible_with_conditions';
    }
    return 'eligible_with_conditions';
  }

  /// Belgique francophone (quiz `bel` de m5-countries.seed.ts) : diplôme,
  /// français (cours en français, B2 en général) et preuve de moyens de
  /// 1 062 €/mois exigée pour le visa D.
  String _scoreBelgium(Map<String, String> a) {
    final diploma = _qp(a, 'q2_diploma');
    final french = _qp(a, 'q3_french_level');
    final means = _qp(a, 'q4_means');
    if (diploma == 'no') return 'not_eligible';
    if (french == 'basic' && means == 'no') return 'not_eligible';
    if (_qin(diploma, const ['yes_obtained', 'yes_this_year']) &&
        _qin(french, const ['native', 'b2']) &&
        means == 'yes_easily') {
      return 'eligible';
    }
    return 'eligible_with_conditions';
  }

  String _scoreGermany(Map<String, String> a) {
    final german = _qp(a, 'q2_german_level');
    final track = _qp(a, 'q4_language_track');
    final blocked = _qp(a, 'q5_blocked_account');
    if (blocked == 'no' && track == 'no_only_english') return 'not_eligible';
    if (blocked == 'no') return 'not_eligible';
    if (track == 'yes_partial' && blocked == 'yes_difficult') {
      return 'eligible_with_conditions';
    }
    if (german == 'advanced' || (track != null && track != 'no_only_english')) {
      return 'eligible';
    }
    return 'eligible_with_conditions';
  }

  String _scoreUsa(Map<String, String> a) {
    final english = _qp(a, 'q3_english_level');
    final budget = _qp(a, 'q4_budget');
    final diploma = _qp(a, 'q2_diploma');
    if (diploma == 'no') return 'not_eligible';
    if (budget == 'low') return 'not_eligible';
    if (english == 'advanced' && budget != 'low') return 'eligible';
    if (english == 'intermediate' || budget == 'medium') {
      return 'eligible_with_conditions';
    }
    return 'eligible_with_conditions';
  }

  String _scoreCanada(Map<String, String> a) {
    final diploma = _qp(a, 'q2_diploma');
    final english = _qp(a, 'q3_english_level');
    final budget = _qp(a, 'q4_budget');
    if (diploma == 'no') return 'not_eligible';
    if (budget == 'low') return 'not_eligible';
    if (_qin(diploma, const ['yes_obtained', 'yes_this_year']) &&
        _qin(english, const ['advanced', 'intermediate']) &&
        budget != 'low') {
      return 'eligible';
    }
    return 'eligible_with_conditions';
  }

  String _scoreMorocco(Map<String, String> a) {
    final diploma = _qp(a, 'q2_diploma');
    final french = _qp(a, 'q3_french_level');
    final budget = _qp(a, 'q4_budget');
    if (diploma == 'no' && budget == 'low') return 'not_eligible';
    if (_qin(diploma, const ['yes_obtained', 'yes_this_year']) &&
        _qin(french, const ['native', 'fluent', 'intermediate'])) {
      return 'eligible';
    }
    if (french == 'basic' || budget == 'low') {
      return 'eligible_with_conditions';
    }
    return 'eligible_with_conditions';
  }

  String _scoreTurkey(Map<String, String> a) {
    final english = _qp(a, 'q3_english_level');
    final budget = _qp(a, 'q4_budget');
    final diploma = _qp(a, 'q2_diploma');
    if (diploma == 'no') return 'not_eligible';
    if (budget == 'low') return 'eligible_with_conditions';
    if (_qin(english, const ['advanced', 'intermediate']) && budget != 'low') {
      return 'eligible';
    }
    return 'eligible_with_conditions';
  }

  String _scoreUae(Map<String, String> a) {
    final english = _qp(a, 'q3_english_level');
    final budget = _qp(a, 'q4_budget');
    if (budget == 'low') return 'not_eligible';
    if (english == 'advanced' && budget != 'low') return 'eligible';
    return 'eligible_with_conditions';
  }

  String _scoreUk(Map<String, String> a) {
    final english = _qp(a, 'q3_english_level');
    final budget = _qp(a, 'q4_budget');
    final diploma = _qp(a, 'q2_diploma');
    if (diploma == 'no') return 'not_eligible';
    if (budget == 'low') return 'not_eligible';
    if (english == 'advanced') return 'eligible';
    return 'eligible_with_conditions';
  }

  String _scoreSpain(Map<String, String> a) {
    final english = _qp(a, 'q3_english_level');
    final budget = _qp(a, 'q4_budget');
    final diploma = _qp(a, 'q2_diploma');
    if (diploma == 'no') return 'not_eligible';
    if (_qin(english, const ['advanced', 'intermediate']) && budget != 'low') {
      return 'eligible';
    }
    if (budget == 'low' || english == 'basic') {
      return 'eligible_with_conditions';
    }
    return 'eligible_with_conditions';
  }
}

// Quiz answer helpers (mirror the former backend scorer's pick/inValues).
String? _qp(Map<String, String> a, String key) {
  final v = a[key]?.trim();
  return (v == null || v.isEmpty) ? null : v;
}

bool _qin(String? value, List<String> allowed) =>
    value != null && allowed.contains(value);
