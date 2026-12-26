import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/data/world_countries.dart';
import '../../core/models/student_visa_restriction.dart';
import '../../core/ui/kpb_components.dart';
import '../../core/utils/whatsapp_utils.dart';
import 'eligibility_result_ui.dart';
import 'eligibility_simulator_data.dart';
import 'student_visa_texts.dart';

// Ce que le simulateur d'éligibilité montre du refus des visas étudiants : les
// deux pays demandés dans le formulaire, l'invitation à les choisir, et les
// destinations qui n'ont pas de verdict.

/// La nationalité ou le pays de résidence de l'élève, dans le formulaire.
class EligibilityCountryField extends StatelessWidget {
  const EligibilityCountryField({
    super.key,
    required this.label,
    required this.help,
    required this.icon,
    required this.countryCode,
    required this.localeCode,
    required this.onTap,
  });

  final String label;

  /// Quel pays donner, et ce qu'on en fait.
  final String help;
  final IconData icon;

  /// Code ISO alpha-2, ou `null` : rien n'est choisi, et le champ reste vide.
  final String? countryCode;
  final String localeCode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final country = worldCountryByIso2(countryCode);
    final name = country?.nameFor(localeCode);
    return Semantics(
      button: true,
      label: name == null ? label : '$label, $name',
      hint: help,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        borderRadius: KpbRadius.mdBr,
        onTap: onTap,
        child: InputDecorator(
          isEmpty: country == null,
          decoration: InputDecoration(
            labelText: label,
            helperText: help,
            helperMaxLines: 6,
            prefixIcon: Icon(icon, size: 20),
            suffixIcon: const Icon(Icons.arrow_drop_down_rounded),
          ),
          child: country == null
              ? null
              : Text(
                  '${country.flag} $name',
                  // Le style des listes déroulantes voisines ; le thème sombre
                  // le laisserait foncé.
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(color: context.kpb.textPrimary),
                ),
        ),
      ),
    );
  }
}

/// Nationalité (ou pays de résidence) inconnue : l'écran le dit, nomme les
/// destinations laissées sans verdict et invite à choisir.
class EligibilityVisaPrompt extends StatelessWidget {
  const EligibilityVisaPrompt({
    super.key,
    required this.basis,
    required this.destinations,
    required this.onPick,
  });

  final VisaRestrictionBasis basis;

  /// Les noms des destinations sans verdict, séparés par des virgules.
  final String destinations;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final (title, body, pick) = switch (basis) {
      VisaRestrictionBasis.nationality => (
          'quiz_visa_unknown_title_nationality',
          'eligibility_visa_prompt_nationality',
          'quiz_visa_pick_nationality',
        ),
      VisaRestrictionBasis.residence => (
          'quiz_visa_unknown_title_residence',
          'eligibility_visa_prompt_residence',
          'quiz_visa_pick_residence',
        ),
    };
    return EligibilityResultCard(
      tone: EligibilityTone.warning,
      icon: Icons.help_outline_rounded,
      title: title.tr,
      children: [
        Text(
          body.trParams({'destinations': destinations}),
          style: context.kpb.tsBody,
        ),
        const SizedBox(height: KpbSpacing.md),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            key: ValueKey('eligibility_visa_pick_${basis.name}'),
            style: FilledButton.styleFrom(padding: eligibilityButtonPadding),
            onPressed: onPick,
            child: Text(pick.tr, textAlign: TextAlign.center),
          ),
        ),
      ],
    );
  }
}

/// Le corps de la carte d'une destination sans verdict : elle refuse le visa
/// étudiant à cet élève, ou on ne connaît pas encore son pays.
///
/// Vie privée : le renvoi WhatsApp est mesuré avec une source et un contexte
/// CONSTANTS, et il est proposé que le pays soit refusé ou inconnu : s'en servir
/// n'apprend rien sur l'élève. Le message prérempli ne contient ni sa nationalité
/// ni son pays de résidence.
class EligibilityVisaDetails extends StatelessWidget {
  const EligibilityVisaDetails({
    super.key,
    required this.result,
    required this.localeCode,
    required this.onPick,
  });

  /// Un résultat sans verdict.
  final EligibilityResult result;
  final String localeCode;

  /// Ouvre le choix de la nationalité (ou du pays de résidence).
  final ValueChanged<VisaRestrictionBasis> onPick;

  static const analyticsSource = 'eligibility_simulator_visa';
  static const analyticsContext = 'student_visa';

  @override
  Widget build(BuildContext context) {
    final id = result.rule.countryId;
    final missing = result.missing;
    final texts = StudentVisaTexts(result.visa, localeCode: localeCode);
    final endLine = missing == null ? texts.endLine(DateTime.now()) : null;
    final listedResidenceLine = texts.listedResidenceLine;
    final verifiedLine = texts.verifiedLine;
    final sourceUrl = texts.sourceUrl;

    final body = context.kpb.tsBody;
    final lines = <(String, TextStyle)>[
      (missing == null ? texts.refusedReason : texts.listedLine, body),
      if (endLine != null) (endLine, body),
      if (listedResidenceLine != null)
        (listedResidenceLine, body.copyWith(fontWeight: FontWeight.w700)),
      if (verifiedLine != null) (verifiedLine, context.kpb.tsBodySm),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (line, style) in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: KpbSpacing.sm),
            child: Text(line, style: style),
          ),
        if (missing == null)
          OutlinedButton.icon(
            key: ValueKey('eligibility_visa_advisor_$id'),
            style: OutlinedButton.styleFrom(padding: eligibilityButtonPadding),
            onPressed: _talkToAdvisor,
            icon: const Icon(Icons.chat_outlined, size: 18),
            label: Text('quiz_visa_advisor_cta'.tr),
          )
        else
          OutlinedButton(
            key: ValueKey('eligibility_visa_pick_$id'),
            style: OutlinedButton.styleFrom(padding: eligibilityButtonPadding),
            onPressed: () => onPick(missing),
            child: Text(
              texts.byBasis(
                nationality: 'quiz_visa_pick_nationality',
                residence: 'quiz_visa_pick_residence',
              ),
              textAlign: TextAlign.center,
            ),
          ),
        if (sourceUrl != null) EligibilityVisaOfficialButton(id, sourceUrl),
        if (missing != null)
          TextButton.icon(
            key: ValueKey('eligibility_visa_advisor_$id'),
            style: TextButton.styleFrom(padding: eligibilityButtonPadding),
            onPressed: _talkToAdvisor,
            icon: const Icon(Icons.chat_outlined, size: 18),
            label: Text('quiz_visa_advisor_cta'.tr),
          ),
      ],
    );
  }

  void _talkToAdvisor() {
    openWhatsAppOrToast(
      prefill: 'eligibility_visa_whatsapp_prefill'
          .trParams({'destination': result.rule.nameFor(localeCode)}),
      source: analyticsSource,
      contextType: analyticsContext,
    );
  }
}

/// « Voir la page officielle » d'une destination.
class EligibilityVisaOfficialButton extends StatelessWidget {
  const EligibilityVisaOfficialButton(this.countryId, this.url, {super.key});

  final String countryId;
  final String url;

  @override
  Widget build(BuildContext context) => TextButton.icon(
        key: ValueKey('eligibility_visa_official_$countryId'),
        style: TextButton.styleFrom(padding: eligibilityButtonPadding),
        onPressed: () => openStudentVisaOfficialPage(url),
        icon: const Icon(Icons.open_in_new_rounded, size: 18),
        label: Text('student_visa_official_cta'.tr),
      );
}
