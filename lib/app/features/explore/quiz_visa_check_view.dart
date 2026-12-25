import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/ui/kpb_components.dart';
import '../../core/utils/whatsapp_utils.dart';
import '../eligibility/eligibility_result_ui.dart';
import '../eligibility/student_visa_check.dart';
import '../eligibility/student_visa_texts.dart';

/// Ce que l'écran de résultat du quiz montre À LA PLACE du verdict, quand la
/// destination refuse le visa étudiant au pays de l'élève — ou quand on ne
/// connaît pas ce pays.
///
/// Vie privée : la comparaison est faite sur le téléphone, et le pays choisi ici
/// n'est ni enregistré ni envoyé. Le renvoi WhatsApp est mesuré avec une source
/// et un contexte CONSTANTS, les mêmes que le pays soit refusé ou inconnu ; le
/// message prérempli ne contient ni la nationalité ni le pays de résidence.
class QuizVisaCheckView extends StatelessWidget {
  const QuizVisaCheckView({
    super.key,
    required this.visa,
    required this.destinationName,
    required this.localeCode,
    required this.onPickCountry,
    this.alternatives,
  });

  final StudentVisaCheck visa;
  final String destinationName;
  final String localeCode;

  /// Ouvre le choix de la nationalité (ou du pays de résidence).
  final VoidCallback onPickCountry;

  /// Les destinations proposées à la place, sous l'alerte d'un refus.
  final Widget? alternatives;

  /// La source mesurée du renvoi WhatsApp. Constante, voir la classe.
  static const analyticsSource = 'country_quiz_visa';
  static const analyticsContext = 'student_visa';

  @override
  Widget build(BuildContext context) {
    final texts = StudentVisaTexts(visa, localeCode: localeCode);
    final refused = visa.status == StudentVisaStatus.refused;
    final alert = refused || visa.listedResidenceCode != null;
    final sourceUrl = texts.sourceUrl;

    final official = sourceUrl == null
        ? null
        : OutlinedButton.icon(
            key: const ValueKey('quiz_visa_official'),
            style: OutlinedButton.styleFrom(padding: eligibilityButtonPadding),
            onPressed: () => openStudentVisaOfficialPage(sourceUrl),
            icon: const Icon(Icons.open_in_new_rounded, size: 18),
            label: Text('student_visa_official_cta'.tr),
          );

    return ListView(
      padding: EdgeInsets.fromLTRB(
        KpbSpacing.pagePad,
        KpbSpacing.pagePad,
        KpbSpacing.pagePad,
        KpbSpacing.pagePad + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        EligibilityResultCard(
          key: ValueKey(refused ? 'quiz_visa_refused' : 'quiz_visa_unknown'),
          tone: alert ? EligibilityTone.error : EligibilityTone.warning,
          icon: alert ? Icons.block_rounded : Icons.help_outline_rounded,
          title: refused
              ? 'quiz_visa_refused_title'
                  .trParams({'destination': destinationName})
              : texts.byBasis(
                  nationality: 'quiz_visa_unknown_title_nationality',
                  residence: 'quiz_visa_unknown_title_residence',
                ),
          children: refused
              ? _refusedBody(context, texts)
              : _unknownBody(context, texts),
        ),
        const SizedBox(height: 16),
        if (refused) ...[
          FilledButton.icon(
            key: const ValueKey('quiz_visa_advisor'),
            style: FilledButton.styleFrom(padding: eligibilityButtonPadding),
            onPressed: _talkToAdvisor,
            icon: const Icon(Icons.chat_outlined, size: 18),
            label: Text('quiz_visa_advisor_cta'.tr),
          ),
          const SizedBox(height: 10),
          if (official != null) ...[official, const SizedBox(height: 4)],
          TextButton(
            key: const ValueKey('quiz_visa_change'),
            onPressed: onPickCountry,
            child: Text(texts.byBasis(
              nationality: 'quiz_visa_change_nationality',
              residence: 'quiz_visa_change_residence',
            )),
          ),
          const SizedBox(height: 12),
          if (alternatives != null) alternatives!,
        ] else ...[
          FilledButton(
            key: const ValueKey('quiz_visa_pick'),
            style: FilledButton.styleFrom(padding: eligibilityButtonPadding),
            onPressed: onPickCountry,
            child: Text(
              texts.byBasis(
                nationality: 'quiz_visa_pick_nationality',
                residence: 'quiz_visa_pick_residence',
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 10),
          if (official != null) ...[official, const SizedBox(height: 4)],
          TextButton.icon(
            key: const ValueKey('quiz_visa_advisor'),
            onPressed: _talkToAdvisor,
            icon: const Icon(Icons.chat_outlined, size: 18),
            label: Text('quiz_visa_advisor_cta'.tr),
          ),
          const SizedBox(height: 12),
        ],
        OutlinedButton(
          style: OutlinedButton.styleFrom(padding: eligibilityButtonPadding),
          onPressed: () => Get.back<void>(),
          child: Text('back_to_country'.tr, textAlign: TextAlign.center),
        ),
      ],
    );
  }

  List<Widget> _refusedBody(BuildContext context, StudentVisaTexts texts) {
    final endLine = texts.endLine(DateTime.now());
    return [
      Text(texts.refusedReason, style: context.kpb.tsBody),
      if (endLine != null) ...[
        const SizedBox(height: 8),
        Text(
          endLine,
          key: const ValueKey('quiz_visa_end'),
          style: context.kpb.tsBody,
        ),
      ],
      _VerifiedLine(texts),
    ];
  }

  List<Widget> _unknownBody(BuildContext context, StudentVisaTexts texts) {
    final listedResidenceLine = texts.listedResidenceLine;
    return [
      Text(
        '${texts.byBasis(
          nationality: 'quiz_visa_unknown_lead_nationality',
          residence: 'quiz_visa_unknown_lead_residence',
        )} ${texts.listedLine}',
        style: context.kpb.tsBody,
      ),
      if (listedResidenceLine != null) ...[
        const SizedBox(height: 8),
        Text(
          listedResidenceLine,
          key: const ValueKey('quiz_visa_residence_listed'),
          style: context.kpb.tsBody.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
      const SizedBox(height: 8),
      Text(
        texts.byBasis(
          nationality: 'quiz_visa_unknown_ask_nationality',
          residence: 'quiz_visa_unknown_ask_residence',
        ),
        style: context.kpb.tsBody,
      ),
      _VerifiedLine(texts),
    ];
  }

  void _talkToAdvisor() {
    openWhatsAppOrToast(
      prefill: 'quiz_visa_whatsapp_prefill'
          .trParams({'destination': destinationName}),
      source: QuizVisaCheckView.analyticsSource,
      contextType: QuizVisaCheckView.analyticsContext,
    );
  }
}

/// Sous un verdict NORMAL : le pays comparé, et le moyen de le corriger. Sans
/// cette ligne, l'élève ne saurait pas que son verdict dépend d'un choix — ni
/// d'un pays de résidence resté faux dans son profil.
class QuizVisaClearNote extends StatelessWidget {
  const QuizVisaClearNote({
    super.key,
    required this.visa,
    required this.localeCode,
    required this.onPickCountry,
  });

  final StudentVisaCheck visa;
  final String localeCode;
  final VoidCallback onPickCountry;

  @override
  Widget build(BuildContext context) {
    final texts = StudentVisaTexts(visa, localeCode: localeCode);
    final sourceUrl = texts.sourceUrl;
    return Container(
      key: const ValueKey('quiz_visa_clear'),
      padding: const EdgeInsets.all(KpbSpacing.md),
      decoration: BoxDecoration(
        color: context.kpb.cardBg,
        borderRadius: KpbRadius.mdBr,
        border: Border.all(color: context.kpb.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(texts.clearLine, style: context.kpb.tsBodySm),
          _VerifiedLine(texts),
          // `Wrap` : sur un petit écran, les deux actions passent l'une sous
          // l'autre au lieu de déborder.
          Wrap(
            spacing: KpbSpacing.md,
            children: [
              TextButton(
                key: const ValueKey('quiz_visa_change'),
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: onPickCountry,
                child: Text(texts.byBasis(
                  nationality: 'quiz_visa_change_nationality',
                  residence: 'quiz_visa_change_residence',
                )),
              ),
              if (sourceUrl != null)
                TextButton(
                  key: const ValueKey('quiz_visa_official'),
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: () => openStudentVisaOfficialPage(sourceUrl),
                  child: Text('student_visa_official_cta'.tr),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VerifiedLine extends StatelessWidget {
  const _VerifiedLine(this.texts);

  final StudentVisaTexts texts;

  @override
  Widget build(BuildContext context) {
    final line = texts.verifiedLine;
    if (line == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(line, style: context.kpb.tsBodySm),
    );
  }
}
