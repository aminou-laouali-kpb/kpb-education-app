import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/data/world_countries.dart';
import '../../core/models/student_visa_restriction.dart';
import '../../core/ui/kpb_components.dart';
import '../../core/utils/external_link.dart';
import '../../core/utils/whatsapp_utils.dart';
import '../eligibility/student_visa_check.dart';

/// La marge des boutons pleine largeur de l'écran de résultat. Le thème n'en met
/// pas en hauteur : au texte ×1,5 sur 360 pt, un libellé de deux lignes touchait
/// les bords.
const quizResultButtonPadding =
    EdgeInsets.symmetric(horizontal: KpbSpacing.md, vertical: KpbSpacing.sm);

enum QuizResultTone { success, warning, error }

/// L'encadré de résultat du quiz d'une fiche pays : le verdict, ou l'alerte qui
/// le remplace.
class QuizResultCard extends StatelessWidget {
  const QuizResultCard({
    super.key,
    required this.tone,
    required this.icon,
    required this.title,
    required this.children,
  });

  final QuizResultTone tone;
  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    // Les fonds `*Light` de la charte, réglés pour que leur texte reste lisible :
    // l'ancien voile à 10 % donnait 4,19:1 au titre ambre (minimum : 4,5:1).
    final (accent, background) = switch (tone) {
      QuizResultTone.success => (
          dark ? KpbColors.successOnDark : KpbColors.success,
          context.kpb.successLight,
        ),
      QuizResultTone.warning => (
          dark ? KpbColors.gold : KpbColors.warning,
          context.kpb.warningLight,
        ),
      QuizResultTone.error => (
          dark ? KpbColors.errorOnDark : KpbColors.error,
          context.kpb.errorLight,
        ),
    };
    return Container(
      padding: const EdgeInsets.all(KpbSpacing.lg),
      decoration: BoxDecoration(
        color: background,
        borderRadius: KpbRadius.lgBr,
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // `liveRegion` : choisir sa nationalité remplace l'encadré sans
          // changer d'écran, et TalkBack / VoiceOver doit l'annoncer.
          Semantics(
            header: true,
            liveRegion: true,
            child: Row(
              children: [
                ExcludeSemantics(child: Icon(icon, color: accent, size: 28)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: KpbFontSize.xl,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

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

  /// Au-delà, l'écran donne le NOMBRE de nationalités et non leurs noms : les 38
  /// des États-Unis poussaient « Choisir ma nationalité » hors d'un écran de
  /// 360 pt. Rien n'est perdu : ce bouton répond pour la nationalité de l'élève,
  /// et l'avis des fiches (comme la page officielle) les nomme toutes.
  static const _maxNamesShown = 10;

  @override
  Widget build(BuildContext context) {
    final restriction = visa.restriction!;
    final refused = visa.status == StudentVisaStatus.refused;
    final alert = refused || visa.listedResidenceCode != null;
    final sourceUrl = restriction.sourceUrlFor(localeCode);

    final official = sourceUrl == null
        ? null
        : OutlinedButton.icon(
            key: const ValueKey('quiz_visa_official'),
            style: OutlinedButton.styleFrom(padding: quizResultButtonPadding),
            onPressed: () => _openOfficialPage(sourceUrl),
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
        QuizResultCard(
          key: ValueKey(refused ? 'quiz_visa_refused' : 'quiz_visa_unknown'),
          tone: alert ? QuizResultTone.error : QuizResultTone.warning,
          icon: alert ? Icons.block_rounded : Icons.help_outline_rounded,
          title: refused
              ? 'quiz_visa_refused_title'
                  .trParams({'destination': destinationName})
              : _byBasis(
                  restriction,
                  nationality: 'quiz_visa_unknown_title_nationality',
                  residence: 'quiz_visa_unknown_title_residence',
                ).tr,
          children: refused
              ? _refusedBody(context, restriction)
              : _unknownBody(context, restriction),
        ),
        const SizedBox(height: 16),
        if (refused) ...[
          FilledButton.icon(
            key: const ValueKey('quiz_visa_advisor'),
            style: FilledButton.styleFrom(padding: quizResultButtonPadding),
            onPressed: _talkToAdvisor,
            icon: const Icon(Icons.chat_outlined, size: 18),
            label: Text('quiz_visa_advisor_cta'.tr),
          ),
          const SizedBox(height: 10),
          if (official != null) ...[official, const SizedBox(height: 4)],
          TextButton(
            key: const ValueKey('quiz_visa_change'),
            onPressed: onPickCountry,
            child: Text(_byBasis(
              restriction,
              nationality: 'quiz_visa_change_nationality',
              residence: 'quiz_visa_change_residence',
            ).tr),
          ),
          const SizedBox(height: 12),
          if (alternatives != null) alternatives!,
        ] else ...[
          FilledButton(
            key: const ValueKey('quiz_visa_pick'),
            style: FilledButton.styleFrom(padding: quizResultButtonPadding),
            onPressed: onPickCountry,
            child: Text(
              _byBasis(
                restriction,
                nationality: 'quiz_visa_pick_nationality',
                residence: 'quiz_visa_pick_residence',
              ).tr,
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
          style: OutlinedButton.styleFrom(padding: quizResultButtonPadding),
          onPressed: () => Get.back<void>(),
          child: Text('back_to_country'.tr, textAlign: TextAlign.center),
        ),
      ],
    );
  }

  List<Widget> _refusedBody(
    BuildContext context,
    StudentVisaRestriction restriction,
  ) {
    final end = restriction.endsAt;
    return [
      Text(
        _byBasis(
          restriction,
          nationality: 'quiz_visa_refused_body_nationality',
          residence: 'quiz_visa_refused_body_residence',
        ).trParams({
          'country': _countryName(restriction, visa.countryCode, localeCode)
        }),
        style: context.kpb.tsBody,
      ),
      if (end != null) ...[
        const SizedBox(height: 8),
        Text(
          (restriction.endIsPast(DateTime.now())
                  ? 'quiz_visa_end_passed'
                  : 'quiz_visa_end_announced')
              .trParams({'date': StudentVisaRestriction.formatDay(end)}),
          key: const ValueKey('quiz_visa_end'),
          style: context.kpb.tsBody,
        ),
      ],
      _VerifiedLine(restriction: restriction),
    ];
  }

  List<Widget> _unknownBody(
    BuildContext context,
    StudentVisaRestriction restriction,
  ) {
    final listedResidence = visa.listedResidenceCode;
    final count = restriction.countries.length;
    return [
      Text(
        _byBasis(
          restriction,
          nationality: count > _maxNamesShown
              ? 'quiz_visa_unknown_body_nationality_many'
              : 'quiz_visa_unknown_body_nationality',
          residence: 'quiz_visa_unknown_body_residence',
        ).trParams({
          'countries': restriction.namesFor(localeCode),
          'count': '$count',
        }),
        style: context.kpb.tsBody,
      ),
      if (listedResidence != null) ...[
        const SizedBox(height: 8),
        Text(
          'quiz_visa_residence_listed'.trParams({
            'country': _countryName(restriction, listedResidence, localeCode)
          }),
          key: const ValueKey('quiz_visa_residence_listed'),
          style: context.kpb.tsBody.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
      const SizedBox(height: 8),
      Text(
        _byBasis(
          restriction,
          nationality: 'quiz_visa_unknown_ask_nationality',
          residence: 'quiz_visa_unknown_ask_residence',
        ).tr,
        style: context.kpb.tsBody,
      ),
      _VerifiedLine(restriction: restriction),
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
    final restriction = visa.restriction!;
    final sourceUrl = restriction.sourceUrlFor(localeCode);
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
          Text(
            _byBasis(
              restriction,
              nationality: 'quiz_visa_clear_nationality',
              residence: 'quiz_visa_clear_residence',
            ).trParams({
              'country': _countryName(restriction, visa.countryCode, localeCode)
            }),
            style: context.kpb.tsBodySm,
          ),
          _VerifiedLine(restriction: restriction),
          // `Wrap` : sur un petit écran, les deux actions passent l'une sous
          // l'autre au lieu de déborder.
          Wrap(
            spacing: KpbSpacing.md,
            children: [
              TextButton(
                key: const ValueKey('quiz_visa_change'),
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: onPickCountry,
                child: Text(_byBasis(
                  restriction,
                  nationality: 'quiz_visa_change_nationality',
                  residence: 'quiz_visa_change_residence',
                ).tr),
              ),
              if (sourceUrl != null)
                TextButton(
                  key: const ValueKey('quiz_visa_official'),
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: () => _openOfficialPage(sourceUrl),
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
  const _VerifiedLine({required this.restriction});

  final StudentVisaRestriction restriction;

  @override
  Widget build(BuildContext context) {
    final verified = restriction.lastVerifiedAt;
    if (verified == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        'student_visa_verified'
            .trParams({'date': StudentVisaRestriction.formatDay(verified)}),
        style: context.kpb.tsBodySm,
      ),
    );
  }
}

/// Une source qui ne s'ouvre pas le DIT : un bouton muet ressemble à une app
/// plantée, et donne une raison de douter de l'alerte.
Future<void> _openOfficialPage(String url) async {
  if (await kpbOpenExternalUrlString(url)) return;
  KpbToast.error(
    'external_link_failed_body'.tr,
    title: 'student_visa_official_cta'.tr,
  );
}

/// La clé de texte qui parle de ce que la destination regarde.
String _byBasis(
  StudentVisaRestriction restriction, {
  required String nationality,
  required String residence,
}) =>
    switch (restriction.basis) {
      VisaRestrictionBasis.nationality => nationality,
      VisaRestrictionBasis.residence => residence,
    };

/// Le nom d'un pays, tel que la liste affichée l'écrit quand il y est.
String _countryName(
  StudentVisaRestriction restriction,
  String? code,
  String localeCode,
) {
  for (final country in restriction.countries) {
    if (country.code == code) return country.nameFor(localeCode);
  }
  return worldCountryByIso2(code)?.nameFor(localeCode) ?? code ?? '';
}
