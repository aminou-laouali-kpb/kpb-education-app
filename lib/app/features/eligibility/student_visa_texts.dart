import 'package:get/get.dart';

import '../../core/data/world_countries.dart';
import '../../core/models/student_visa_restriction.dart';
import 'student_visa_check.dart';

/// Les phrases sur le refus de visa étudiant d'UNE destination, communes au quiz
/// d'une fiche pays, au simulateur d'éligibilité et à son PDF : ce que l'un dit,
/// les autres le disent pareil.
class StudentVisaTexts {
  StudentVisaTexts(this.visa, {required this.localeCode})
      : restriction = visa.restriction!;

  /// Jamais [StudentVisaStatus.unrestricted] : il n'y aurait rien à dire.
  final StudentVisaCheck visa;
  final StudentVisaRestriction restriction;
  final String localeCode;

  /// Le texte qui parle de ce que la destination regarde : on donne les deux
  /// clés, elle choisit.
  String byBasis({
    required String nationality,
    required String residence,
    Map<String, String> params = const {},
  }) =>
      switch (restriction.basis) {
        VisaRestrictionBasis.nationality => nationality,
        VisaRestrictionBasis.residence => residence,
      }
          .trParams(params);

  /// Refusé : pourquoi, avec le pays comparé.
  String get refusedReason => byBasis(
        nationality: 'quiz_visa_refused_body_nationality',
        residence: 'quiz_visa_refused_body_residence',
        params: {'country': _countryName(visa.countryCode)},
      );

  /// La fin annoncée de la mesure — ou, passée, l'invitation à vérifier qu'elle
  /// est bien levée. `null` sans date annoncée.
  String? endLine(DateTime now) {
    final end = restriction.endsAt;
    if (end == null) return null;
    return (restriction.endIsPast(now)
            ? 'quiz_visa_end_passed'
            : 'quiz_visa_end_announced')
        .trParams({'date': StudentVisaRestriction.formatDay(end)});
  }

  /// « Liste vérifiée le … », ou `null` si la date n'est pas servie.
  String? get verifiedLine {
    final verified = restriction.lastVerifiedAt;
    if (verified == null) return null;
    return 'student_visa_verified'
        .trParams({'date': StudentVisaRestriction.formatDay(verified)});
  }

  /// Au-delà, on donne le NOMBRE de nationalités et non leurs noms : les 38 des
  /// États-Unis poussaient « Choisir ma nationalité » hors d'un écran de 360 pt.
  /// Rien n'est perdu : ce bouton répond pour la nationalité de l'élève, et l'avis
  /// des fiches (comme la page officielle) les nomme toutes.
  static const _maxNamesShown = 10;

  /// Inconnu : les pays que cette destination refuse, nommés ou comptés.
  String get listedLine {
    final count = restriction.countries.length;
    return byBasis(
      nationality: count > _maxNamesShown
          ? 'student_visa_listed_nationality_many'
          : 'student_visa_listed_nationality',
      residence: 'student_visa_listed_residence',
      // « @countries » avant « @count », qui en est le début.
      params: {
        'countries': restriction.namesFor(localeCode),
        'count': '$count',
      },
    );
  }

  /// Nationalité inconnue, mais l'élève vit dans un pays de la liste.
  String? get listedResidenceLine {
    final code = visa.listedResidenceCode;
    if (code == null) return null;
    return 'quiz_visa_residence_listed'
        .trParams({'country': _countryName(code)});
  }

  /// Pas dans la liste : le pays comparé, et les limites de cette liste.
  String get clearLine => byBasis(
        nationality: 'quiz_visa_clear_nationality',
        residence: 'quiz_visa_clear_residence',
        params: {'country': _countryName(visa.countryCode)},
      );

  /// La même chose en une ligne de liste, SANS nommer le pays de l'élève : le PDF
  /// du simulateur l'écrit aussi.
  String get clearReason => [
        byBasis(
          nationality: 'eligibility_visa_clear_nationality',
          residence: 'eligibility_visa_clear_residence',
        ),
        if (verifiedLine != null) verifiedLine!,
      ].join(' ');

  /// La page officielle dans la langue de l'élève, ou `null`.
  String? get sourceUrl => restriction.sourceUrlFor(localeCode);

  /// Le nom d'un pays, tel que la liste affichée l'écrit quand il y est.
  String _countryName(String? code) {
    for (final country in restriction.countries) {
      if (country.code == code) return country.nameFor(localeCode);
    }
    return worldCountryByIso2(code)?.nameFor(localeCode) ?? code ?? '';
  }
}
