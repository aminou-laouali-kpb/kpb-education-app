import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/ui/app_tokens.dart';
import '../../core/ui/components/kpb_card.dart';
import 'courses_screen.dart';

/// Carte « Préparez le HSK » sur la fiche d'une bourse en Chine / CSC :
/// le niveau demandé (HSK 3 Licence, HSK 4 Master/Doctorat) et l'accès aux
/// cours. Montrée seulement quand l'interrupteur `courses` est ouvert
/// (voir [CoursesEntry]).
class HskCourseCard extends StatelessWidget {
  const HskCourseCard({super.key});

  @override
  Widget build(BuildContext context) {
    return KpbCard(
      key: const ValueKey<String>('scholarship-hsk-course-card'),
      color: KpbColors.goldLight,
      shadow: const [],
      onTap: () => Get.to<void>(() => const CoursesScreen(
            source: 'scholarship_detail',
            track: 'hsk',
          )),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.translate_rounded, color: KpbColors.warning),
          const SizedBox(width: KpbSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'courses_hsk_card_title'.tr,
                  style: KpbTextStyles.titleSm.copyWith(
                    color: KpbColors.brandNavy,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'courses_hsk_card_body'.tr,
                  style: KpbTextStyles.bodySm.copyWith(
                    color: KpbColors.brandNavy,
                  ),
                ),
                const SizedBox(height: KpbSpacing.sm),
                Text(
                  'courses_hsk_card_cta'.tr,
                  style: KpbTextStyles.label.copyWith(
                    color: KpbColors.actionPrimary,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            color: KpbColors.actionPrimary,
          ),
        ],
      ),
    );
  }
}
