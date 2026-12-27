// Menu « Outils KPB » : l'accord donné à KPB Intelligence reste (recette de la
// 60, défaut n° 17).
//
// Le menu se ferme, puis la question s'affiche. Après le « oui », l'app
// vérifiait que la ligne touchée existait encore : elle n'existait plus. Rien
// n'était enregistré, l'outil ne s'ouvrait pas, et la question revenait à
// chaque essai.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:karatou/app/core/config/app_config.dart';
import 'package:karatou/app/core/controllers/app_controller.dart';
import 'package:karatou/app/core/repositories/app_snapshot.dart';
import 'package:karatou/app/features/shell/kpb_tools_drawer.dart';

import '../../support/screen_harness.dart';
import '../../widget_test_helpers.dart';

/// Les outils qui demandent l'accord avant de s'ouvrir.
const _aiTools = <String>{
  'tools_cv',
  'tools_motivation_letter',
  'tools_interview',
  'tools_doc_review',
};

void main() {
  setUp(() {
    resetGetxSingleton();
    AppConfig.aiToolsEnabledOverride = true;
  });

  tearDown(() {
    AppConfig.aiToolsEnabledOverride = null;
    resetGetxSingleton();
  });

  /// L'élève ouvre le menu et touche l'outil [labelKey] ; la question s'affiche.
  /// Rend le contrôleur et l'écran attendu.
  Future<(AppController, Type)> touch(
    WidgetTester tester,
    String labelKey,
  ) async {
    final controller = await seedKpbController(
      snapshot: AppSnapshot(
        localeCode: 'fr',
        hasCompletedOnboarding: true,
        profile: createTestProfile(withAiConsent: false),
      ),
    );
    await pumpKpbScreen(
      tester,
      viewport: iphone14,
      screen: Scaffold(
        drawer: const KpbToolsDrawer(),
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => KpbToolsDrawer.open(context),
            child: const Text('menu'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('menu'));
    await settleBounded(tester);
    await tester.tap(find.text(labelKey.tr));
    await settleBounded(tester);

    expect(find.text('ai_consent_title'.tr), findsOneWidget);
    expect(find.byType(KpbToolsDrawer), findsNothing,
        reason: 'le menu doit être parti : c\'est lui qui perdait l\'accord');
    final tool = KpbToolsDrawer.toolsForTest
        .singleWhere((tool) => tool.labelKey == labelKey);
    return (controller, tool.builder().runtimeType);
  }

  for (final labelKey in _aiTools) {
    testWidgets('$labelKey : le « oui » s\'enregistre et l\'outil s\'ouvre',
        (tester) async {
      final (controller, screen) = await touch(tester, labelKey);
      await tester.tap(find.text('ai_consent_accept'.tr));
      await settleBounded(tester);
      expect(controller.profile!.hasAiConsent, isTrue);
      expect(find.byType(screen), findsOneWidget);
    });
  }

  testWidgets('le « non » n\'enregistre rien et n\'ouvre rien', (tester) async {
    final (controller, screen) = await touch(tester, 'tools_cv');
    await tester.tap(find.text('ai_consent_decline'.tr));
    await settleBounded(tester);
    expect(controller.profile!.hasAiConsent, isFalse);
    expect(find.byType(screen), findsNothing);
    expect(find.text('menu'), findsOneWidget);
  });
}
