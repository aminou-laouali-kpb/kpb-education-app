import 'package:flutter/foundation.dart';

import '../../core/models/student_visa_restriction.dart';

/// Où en est l'élève face au refus de visa étudiant d'une destination.
enum StudentVisaStatus {
  /// Aucun refus connu pour cette destination.
  unrestricted,

  /// Son pays n'est pas dans la liste.
  clear,

  /// On ne connaît pas sa nationalité (ou son pays de résidence).
  unknown,

  /// Son pays est dans la liste : sa demande serait refusée.
  refused,
}

/// Compare l'élève au refus de visa d'une destination, sur le téléphone. Rien de
/// ce résultat n'est enregistré, envoyé ni mesuré.
@immutable
class StudentVisaCheck {
  const StudentVisaCheck._({
    required this.status,
    this.restriction,
    this.countryCode,
    this.listedResidenceCode,
  });

  /// [restriction] `null` : la destination ne refuse aucun pays.
  /// [nationalityCode] et [residenceCode] sont des codes ISO alpha-2, `null`
  /// quand on ne sait pas — et « on ne sait pas » n'est jamais « tout va bien ».
  factory StudentVisaCheck.of({
    required StudentVisaRestriction? restriction,
    required String? nationalityCode,
    required String? residenceCode,
  }) {
    if (restriction == null) {
      return const StudentVisaCheck._(status: StudentVisaStatus.unrestricted);
    }
    final code = switch (restriction.basis) {
      VisaRestrictionBasis.nationality => nationalityCode,
      VisaRestrictionBasis.residence => residenceCode,
    };
    final StudentVisaStatus status;
    if (code == null) {
      status = StudentVisaStatus.unknown;
    } else if (restriction.concernsCode(code)) {
      status = StudentVisaStatus.refused;
    } else {
      status = StudentVisaStatus.clear;
    }
    return StudentVisaCheck._(
      status: status,
      restriction: restriction,
      countryCode: code,
      listedResidenceCode:
          code == null && restriction.concernsCode(residenceCode)
              ? residenceCode
              : null,
    );
  }

  final StudentVisaStatus status;

  /// Le refus comparé ; `null` seulement pour [StudentVisaStatus.unrestricted].
  final StudentVisaRestriction? restriction;

  /// Le pays comparé, ou `null` s'il est inconnu.
  final String? countryCode;

  /// Nationalité inconnue, mais l'élève VIT dans ce pays de la liste : c'est
  /// souvent aussi sa nationalité. L'écran le dit, sans conclure à sa place.
  final String? listedResidenceCode;

  /// Le quiz d'une fiche pays et le simulateur peuvent-ils donner leur verdict ?
  bool get allowsVerdict =>
      status == StudentVisaStatus.unrestricted ||
      status == StudentVisaStatus.clear;
}
