import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/models/app_models.dart';
import '../../core/ui/kpb_components.dart';
import '../../core/utils/external_link.dart';

// Ce que l'écran de résultat du quiz d'une fiche pays et celui du simulateur
// d'éligibilité ont en commun.

/// La marge des boutons de résultat. Le thème n'en met pas en hauteur : au texte
/// ×1,5 sur 360 pt, un libellé de deux lignes touchait les bords.
const eligibilityButtonPadding =
    EdgeInsets.symmetric(horizontal: KpbSpacing.md, vertical: KpbSpacing.sm);

/// Le ton d'un résultat d'éligibilité.
enum EligibilityTone {
  success,
  warning,
  error;

  factory EligibilityTone.of(EligibilityVerdict verdict) => switch (verdict) {
        EligibilityVerdict.eligible => success,
        EligibilityVerdict.eligibleWithConditions => warning,
        EligibilityVerdict.notEligible => error,
      };

  /// La couleur du texte et des icônes, puis le fond qui va dessous : les fonds
  /// `*Light` de la charte, réglés pour que ce texte reste lisible. L'ancien
  /// voile à 10 % donnait 4,19:1 au titre ambre (minimum : 4,5:1).
  (Color accent, Color background) colors(BuildContext context) {
    final dark = context.isDark;
    return switch (this) {
      success => (
          dark ? KpbColors.successOnDark : KpbColors.success,
          context.kpb.successLight,
        ),
      warning => (
          dark ? KpbColors.gold : KpbColors.warning,
          context.kpb.warningLight,
        ),
      error => (
          dark ? KpbColors.errorOnDark : KpbColors.error,
          context.kpb.errorLight,
        ),
    };
  }
}

/// L'encadré d'un résultat d'éligibilité : le verdict du quiz, ou l'alerte qui le
/// remplace.
class EligibilityResultCard extends StatelessWidget {
  const EligibilityResultCard({
    super.key,
    required this.tone,
    required this.icon,
    required this.title,
    required this.children,
  });

  final EligibilityTone tone;
  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final (accent, background) = tone.colors(context);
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

/// Une source qui ne s'ouvre pas le DIT : un bouton muet ressemble à une app
/// plantée, et donne une raison de douter de l'alerte.
Future<void> openStudentVisaOfficialPage(String url) async {
  if (await kpbOpenExternalUrlString(url)) return;
  KpbToast.error(
    'external_link_failed_body'.tr,
    title: 'student_visa_official_cta'.tr,
  );
}
