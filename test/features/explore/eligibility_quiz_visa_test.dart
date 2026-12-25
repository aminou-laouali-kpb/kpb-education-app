// Le quiz d'une fiche pays ne dit plus « éligible » à un élève dont la demande
// de visa étudiant est refusée d'avance.
//
// ## Ce qui n'allait pas, jusqu'à la 2.3.1 (59)
//
// Le quiz ne pèse que le diplôme, la langue et le budget. Un élève camerounais
// avec un bon dossier lisait « 🎉 Tu es éligible ! » pour le Royaume-Uni, alors
// que les visas étudiants y sont refusés à sa nationalité depuis le 26/03/2026.
//
// ## Ce que ce fichier garantit, pour l'élève
//
//  * son pays est refusé : une alerte claire, jamais « éligible », un bouton vers
//    un conseiller ;
//  * sa nationalité (ou son pays de résidence) est inconnue : l'écran le dit,
//    cite les pays concernés (ou leur nombre, si la liste est longue) et invite
//    à choisir — aucun verdict avant ;
//  * son pays n'est pas dans la liste : son verdict, et le pays comparé ;
//  * la liste vient du serveur, avec un repli embarqué ;
//  * sa nationalité ne quitte pas le téléphone.
//
// ## Rejouable sur l'ancien code
//
// Ce fichier n'utilise QUE ce qui existait avant la correction (l'écran, le
// contrôleur, une réponse `/config/app` simulée). Il se compile donc sur
// l'ancien code, et y échoue pour la bonne raison : le verdict affiché.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mocktail/mocktail.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'package:karatou/app/core/controllers/app_controller.dart';
import 'package:karatou/app/core/models/app_models.dart';
import 'package:karatou/app/core/repositories/app_snapshot.dart';
import 'package:karatou/app/core/services/remote_config_cache.dart';
import 'package:karatou/app/core/services/remote_feature_flags.dart';
import 'package:karatou/app/features/explore/eligibility_quiz_screen.dart';

import '../../support/pixel_contrast.dart';
import '../../support/screen_harness.dart';
import '../../widget_test_helpers.dart';

class _RecordingLauncher extends Fake
    with MockPlatformInterfaceMixin
    implements UrlLauncherPlatform {
  final List<String> launched = <String>[];
  bool opens = true;

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launched.add(url);
    return opens;
  }
}

class _NoCache implements RemoteConfigCache {
  @override
  Future<RemoteConfigSnapshot?> read() async => null;

  @override
  Future<void> write(RemoteConfigSnapshot snapshot) async {}
}

// ── Le catalogue du test : les textes de verdict que sert le backend ─────────

const _names = <String, (String, String)>{
  'gbr': ('Royaume-Uni', 'United Kingdom'),
  'usa': ('États-Unis', 'United States'),
  'can': ('Canada', 'Canada'),
  'are': ('Émirats arabes unis', 'United Arab Emirates'),
  'mar': ('Maroc', 'Morocco'),
  'esp': ('Espagne', 'Spain'),
  'tur': ('Turquie', 'Türkiye'),
};

const _alternatives = <String, List<String>>{
  'gbr': ['can', 'esp'],
  'usa': ['can', 'mar'],
  'can': ['mar', 'tur'],
  'are': ['tur', 'mar'],
};

const _empty = LocalizedText(fr: '', en: '');

/// La première réponse de chaque question est la meilleure : les prendre toutes
/// donne « éligible » au moteur. La dernière du budget donne « non éligible ».
CountryModel _country(String id) {
  final (nameFr, nameEn) = _names[id]!;
  QuizQuestionModel question(String key, String strong, String weak) =>
      QuizQuestionModel(
        id: key,
        textFr: 'Question $key',
        textEn: 'Question $key',
        options: [
          QuizOptionModel(
              value: strong, labelFr: 'Fort $key', labelEn: 'Fort $key'),
          QuizOptionModel(
              value: weak, labelFr: 'Faible $key', labelEn: 'Faible $key'),
        ],
      );
  return CountryModel(
    id: id,
    name: LocalizedText(fr: nameFr, en: nameEn),
    whyStudy: _empty,
    tuitionRange: _empty,
    livingCostRange: _empty,
    visaOverview: _empty,
    admissionDifficulty: _empty,
    popularFieldIds: const [],
    eligibilityQuiz: CountryEligibilityQuizModel(
      questions: [
        question('q2_diploma', 'yes_obtained', 'no'),
        if (id == 'mar')
          question('q3_french_level', 'fluent', 'basic')
        else
          question('q3_english_level', 'advanced', 'basic'),
        question('q4_budget', 'high', 'low'),
      ],
      verdicts: {
        'eligible': QuizVerdictModel(
          titleFr: '🎉 Tu es éligible !',
          titleEn: '🎉 You are eligible!',
          messageFr: 'Excellent profil pour étudier en $nameFr. Lance ta '
              'demande d\'accompagnement avec KPB.',
          messageEn: 'Strong profile to study in $nameEn. Start your support '
              'request with KPB.',
          ctaFr: 'Demander un accompagnement $nameFr',
          ctaEn: 'Request $nameEn support',
        ),
        'eligible_with_conditions': const QuizVerdictModel(
          titleFr: '🟡 Éligible sous conditions',
          titleEn: '🟡 Eligible with conditions',
          messageFr: 'Tu peux avancer vers ce pays.',
          messageEn: 'You can pursue this destination.',
          ctaFr: 'Discuter avec un conseiller',
          ctaEn: 'Talk to an advisor',
        ),
        'not_eligible': QuizVerdictModel(
          titleFr: '💡 Pas le bon moment, mais on a des alternatives',
          titleEn: '💡 Not the right fit yet — alternatives available',
          messageFr: 'Le profil exigé n\'est pas encore là.',
          messageEn: 'The required profile is not there yet.',
          ctaFr: 'Voir d\'autres destinations',
          ctaEn: 'See other destinations',
          alternativeCountryIds: _alternatives[id] ?? const [],
        ),
      },
    ),
  );
}

Future<AppController> _seed({
  String? countryOfResidence = 'Sénégal',
  String localeCode = 'fr',
}) async {
  final controller = await seedKpbController(
    snapshot: AppSnapshot(
      localeCode: localeCode,
      hasCompletedOnboarding: true,
      profile: countryOfResidence == null
          ? null
          : createTestProfile(countryOfResidence: countryOfResidence),
    ),
  );
  // L'app ne livre que le français : `hydrate` ramène « en » à « fr ». On pose
  // donc la langue APRÈS, comme `switchLanguage`, pour éprouver l'anglais.
  controller.localeCode = localeCode;
  controller.countries
    ..clear()
    ..addAll(_names.keys.map(_country));
  controller.update();
  return controller;
}

/// Une réponse de `/config/app`, lue comme en production.
Future<void> _serve(Map<String, dynamic> config) async {
  final api = MockApiClient();
  when(api.getAppConfig).thenAnswer((_) async => config);
  await RemoteFeatureFlags.instance.refresh(api);
}

Map<String, dynamic> _restriction(
  String destinationId, {
  String basis = 'nationality',
  List<(String, String)> countries = const [],
  String? endsAt,
}) =>
    <String, dynamic>{
      'studentVisaRestrictions': [
        {
          'destinationId': destinationId,
          'basis': basis,
          'countries': [
            for (final (code, name) in countries)
              {'code': code, 'nameFr': name, 'nameEn': name},
          ],
          'lastVerifiedAt': '2027-01-15',
          'endsAt': endsAt,
          'sourceUrl': 'https://example.org/visa',
        },
      ],
    };

/// Ouvre le quiz et répond. [weakAt] : la question à laquelle répondre faible.
Future<void> _takeQuiz(
  WidgetTester tester,
  String countryId, {
  String? weakAt,
  KpbViewport viewport = iphone14,
  double textScale = 1.0,
  Locale locale = const Locale('fr'),
  ThemeMode themeMode = ThemeMode.light,
}) async {
  final report = await pumpKpbScreen(
    tester,
    screen: EligibilityQuizScreen(countryId: countryId),
    viewport: viewport,
    textScale: textScale,
    locale: locale,
    themeMode: themeMode,
    routesShareMediaQuery: true,
  );
  expect(report.errors, isEmpty);
  for (final key in [
    'q2_diploma',
    countryId == 'mar' ? 'q3_french_level' : 'q3_english_level',
    'q4_budget',
  ]) {
    await tester.tap(find.text('${key == weakAt ? 'Faible' : 'Fort'} $key'));
    await tester.pump();
    await tester.tap(find.byType(FilledButton));
    await settleBounded(tester);
  }
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  // Sur un petit écran, un bouton sous le pli n'est pas encore construit.
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(target, 200,
        scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(target);
  await settleBounded(tester);
  await tester.tap(target);
  await settleBounded(tester);
}

/// Choisit un pays dans la feuille, comme l'élève : bouton, recherche, ligne.
Future<void> _choose(
  WidgetTester tester,
  String iso2, {
  String button = 'quiz_visa_pick',
}) async {
  // Avant le premier choix, l'écran ne conclut rien.
  if (button == 'quiz_visa_pick') expect(_anyEligible, findsNothing);
  await _tapKey(tester, button);
  await tester.enterText(
      find.byKey(const ValueKey('country-picker-search')), iso2);
  await settleBounded(tester);
  await _tapKey(tester, 'country-picker-$iso2');
}

/// Les libellés collés au bord haut ou bas de leur bouton. Rien ne déborde dans
/// ce cas, et aucun autre contrôle ne le voit.
List<String> _labelsTouchingTheirButton(WidgetTester tester) {
  Rect rect(Element element) {
    final box = element.renderObject! as RenderBox;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  final touching = <String>[];
  for (final button in find.bySubtype<ButtonStyleButton>().evaluate()) {
    final outer = rect(button);
    final labels = find.descendant(
        of: find.byElementPredicate((e) => e == button),
        matching: find.byType(Text));
    for (final label in labels.evaluate()) {
      final inner = rect(label);
      if (inner.top - outer.top < 6 || outer.bottom - inner.bottom < 6) {
        touching.add((label.widget as Text).data!);
      }
    }
  }
  return touching;
}

/// « éligible », sous toutes ses formes, dans les deux langues.
final _anyEligible =
    find.textContaining(RegExp('[ée]ligible', caseSensitive: false));
final _eligibleTitle = find.text('🎉 Tu es éligible !');
final _refused = find.byKey(const ValueKey('quiz_visa_refused'));
final _unknown = find.byKey(const ValueKey('quiz_visa_unknown'));
final _clear = find.byKey(const ValueKey('quiz_visa_clear'));
final _advisor = find.byKey(const ValueKey('quiz_visa_advisor'));

void main() {
  late _RecordingLauncher launcher;
  late UrlLauncherPlatform previousLauncher;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('fr');
  });

  setUp(() {
    RemoteFeatureFlags.resetForTest();
    RemoteFeatureFlags.cache = _NoCache();
    previousLauncher = UrlLauncherPlatform.instance;
    launcher = _RecordingLauncher();
    UrlLauncherPlatform.instance = launcher;
  });

  tearDown(() {
    UrlLauncherPlatform.instance = previousLauncher;
    RemoteFeatureFlags.resetForTest();
    Get.reset();
  });

  group('un pays refusé : une alerte, jamais « éligible »', () {
    for (final (destination, nationality) in const [
      ('gbr', 'CM'),
      ('gbr', 'SD'),
      ('gbr', 'AF'),
      ('gbr', 'MM'),
      ('usa', 'BF'),
      ('usa', 'SN'),
      ('usa', 'GQ'),
      ('usa', 'SL'),
      ('usa', 'GM'),
      ('usa', 'AO'),
      ('usa', 'HT'),
      ('usa', 'ZW'),
      ('are', 'CD'),
      ('are', 'SS'),
    ]) {
      testWidgets('$destination, nationalité $nationality', (tester) async {
        await _seed(countryOfResidence: 'France');
        await _takeQuiz(tester, destination);
        await _choose(tester, nationality);

        expect(_anyEligible, findsNothing);
        expect(_refused, findsOneWidget);
        expect(_advisor, findsOneWidget);
        expect(find.text('Parler à un conseiller'), findsOneWidget);
      });
    }

    for (final residence in const [
      'RD Congo',
      'RDC',
      'République démocratique du Congo',
      'Soudan du Sud',
      'Ouganda',
    ]) {
      testWidgets('Canada, qui regarde où l\'on vit : $residence',
          (tester) async {
        await _seed(countryOfResidence: residence);
        await _takeQuiz(tester, 'can');

        expect(_anyEligible, findsNothing);
        expect(_refused, findsOneWidget,
            reason: 'le profil porte déjà le pays de résidence');
        expect(_advisor, findsOneWidget);
      });
    }

    testWidgets('l\'alerte dit quoi, pour qui, et ce qui est vérifié',
        (tester) async {
      await _seed();
      await _takeQuiz(tester, 'gbr');
      await _choose(tester, 'CM');

      expect(find.text('Royaume-Uni : visa étudiant refusé'), findsOneWidget);
      expect(
        find.text('En ce moment, cette destination ne délivre pas de visa '
            'étudiant aux personnes de ta nationalité (Cameroun), même si ton '
            'dossier est bon.'),
        findsOneWidget,
      );
      expect(find.text('Liste vérifiée le 25/12/2026.'), findsOneWidget);
      await _tapKey(tester, 'quiz_visa_official');
      expect(launcher.launched.single, startsWith('https://www.gov.uk/'));
    });

    testWidgets('une page officielle qui ne s\'ouvre pas le dit',
        (tester) async {
      launcher.opens = false;
      await _seed();
      await _takeQuiz(tester, 'gbr');
      await _tapKey(tester, 'quiz_visa_official');
      expect(launcher.launched, hasLength(1));
      expect(find.text('external_link_failed_body'.tr), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      await settleBounded(tester);
    });

    testWidgets('« éligible sous conditions » disparaît aussi', (tester) async {
      await _seed();
      await _takeQuiz(tester, 'gbr', weakAt: 'q3_english_level');
      await _choose(tester, 'CM');
      expect(_anyEligible, findsNothing);
      expect(_refused, findsOneWidget);
    });

    testWidgets('budget trop faible ET visa refusé : le refus de visa d\'abord',
        (tester) async {
      await _seed();
      await _takeQuiz(tester, 'gbr', weakAt: 'q4_budget');
      await _choose(tester, 'CM');
      expect(find.textContaining('Pas le bon moment'), findsNothing);
      expect(_refused, findsOneWidget);
    });

    testWidgets('les destinations proposées à la place ne le refusent pas',
        (tester) async {
      // Nationalité soudanaise, et vit en Ouganda : le Royaume-Uni refuse la
      // première, le Canada le second. Reste l'Espagne.
      await _seed(countryOfResidence: 'Ouganda');
      await _takeQuiz(tester, 'gbr');
      await _choose(tester, 'SD');
      await tester.scrollUntilVisible(find.text('Espagne'), 200,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('Espagne'), findsOneWidget);
      expect(find.text('Canada'), findsNothing);
    });
  });

  group('une nationalité inconnue : l\'écran le dit et invite à la vérifier',
      () {
    testWidgets('aucun verdict avant le choix, puis le verdict',
        (tester) async {
      await _seed(countryOfResidence: 'Sénégal');
      await _takeQuiz(tester, 'gbr');

      expect(_anyEligible, findsNothing);
      expect(_unknown, findsOneWidget);
      expect(find.text('Vérifie d\'abord ta nationalité'), findsOneWidget);
      expect(find.textContaining('Ce quiz ne connaît pas ta nationalité'),
          findsOneWidget);
      expect(find.textContaining('Afghanistan, Cameroun, Birmanie, Soudan'),
          findsOneWidget);
      expect(find.text('Choisir ma nationalité'), findsOneWidget);
      expect(_advisor, findsOneWidget);

      await _choose(tester, 'SN');
      expect(_eligibleTitle, findsOneWidget);
      expect(_clear, findsOneWidget);
      expect(find.textContaining('Nationalité choisie : Sénégal.'),
          findsOneWidget);
    });

    for (final (locale, sentence) in const [
      (Locale('fr'), 'une liste de 38 nationalités'),
      (Locale('en'), 'a list of 38 nationalities'),
    ]) {
      testWidgets(
          'États-Unis, 38 pays : le bouton se voit sans défiler sur 360 pt '
          '(${locale.languageCode})', (tester) async {
        await _seed(localeCode: locale.languageCode);
        await _takeQuiz(tester, 'usa',
            viewport: compactAndroid, locale: locale);
        // Un mur de 38 noms poussait « Choisir ma nationalité » sous le pli.
        expect(find.textContaining(sentence), findsOneWidget);
        expect(find.textContaining('Zimbabwe'), findsNothing);
        expect(
          tester.getBottomLeft(find.byKey(const ValueKey('quiz_visa_pick'))).dy,
          lessThan(compactAndroid.size.height - 24),
        );
      });
    }

    testWidgets('refermer la liste sans choisir ne donne pas de verdict',
        (tester) async {
      await _seed();
      await _takeQuiz(tester, 'gbr');
      await _tapKey(tester, 'quiz_visa_pick');
      await tester.tap(find.byIcon(Icons.close_rounded));
      await settleBounded(tester);
      expect(_anyEligible, findsNothing);
      expect(_unknown, findsOneWidget);
    });

    testWidgets('vivre dans un pays de la liste est dit, sans conclure',
        (tester) async {
      await _seed(countryOfResidence: 'Cameroun');
      await _takeQuiz(tester, 'gbr');
      expect(_unknown, findsOneWidget);
      expect(
        find.text('Ton pays de résidence (Cameroun) est dans cette liste.'),
        findsOneWidget,
      );
      expect(_anyEligible, findsNothing);

      // Un Nigérian qui vit au Cameroun n'est pas refusé par le Royaume-Uni.
      await _choose(tester, 'NG');
      expect(_eligibleTitle, findsOneWidget);
    });

    testWidgets('États-Unis : un nom voisin n\'est pas pris pour l\'autre',
        (tester) async {
      await _seed();
      await _takeQuiz(tester, 'usa');
      await _choose(tester, 'GQ');
      expect(_anyEligible, findsNothing);
      expect(_refused, findsOneWidget);
      // Guinée, Guinée-Bissau, République dominicaine, RD Congo.
      for (final other in const ['GN', 'GW', 'DO', 'CD']) {
        await _choose(tester, other, button: 'quiz_visa_change');
        expect(_refused, findsNothing, reason: other);
        expect(_eligibleTitle, findsOneWidget, reason: other);
      }
    });

    testWidgets('le choix se corrige', (tester) async {
      await _seed();
      await _takeQuiz(tester, 'gbr');
      await _choose(tester, 'SN');
      expect(_eligibleTitle, findsOneWidget);
      await _choose(tester, 'CM', button: 'quiz_visa_change');
      expect(_anyEligible, findsNothing);
      expect(_refused, findsOneWidget);
      await _choose(tester, 'SN', button: 'quiz_visa_change');
      expect(_eligibleTitle, findsOneWidget);
    });

    for (final (label, residence) in const <(String, String?)>[
      ('sans compte', null),
      ('« Autre »', 'Autre'),
      ('« Congo » seul, Brazzaville ou Kinshasa', 'Congo'),
    ]) {
      testWidgets('Canada, pays de résidence inconnu ($label)', (tester) async {
        await _seed(countryOfResidence: residence);
        await _takeQuiz(tester, 'can');
        expect(_anyEligible, findsNothing);
        expect(_unknown, findsOneWidget);
        expect(find.text('Vérifie d\'abord ton pays de résidence'),
            findsOneWidget);

        await _choose(tester, 'CD');
        expect(_refused, findsOneWidget);
        await _choose(tester, 'CG', button: 'quiz_visa_change');
        expect(_eligibleTitle, findsOneWidget);
      });
    }
  });

  group('la liste vient du serveur', () {
    testWidgets('mesure levée (liste vide) : le verdict, sans rien demander',
        (tester) async {
      await _serve(_restriction('gbr'));
      await _seed();
      await _takeQuiz(tester, 'gbr');
      expect(_eligibleTitle, findsOneWidget);
      expect(_clear, findsNothing);
    });

    testWidgets('un pays ajouté est refusé sans nouvelle version',
        (tester) async {
      await _serve(_restriction('gbr', countries: [('SN', 'Sénégal')]));
      await _seed();
      await _takeQuiz(tester, 'gbr');
      await _choose(tester, 'SN');
      expect(_refused, findsOneWidget);
      expect(find.text('Liste vérifiée le 15/01/2027.'), findsOneWidget);
    });

    testWidgets('une destination ajoutée aussi', (tester) async {
      await _serve(_restriction('mar',
          basis: 'residence', countries: [('SN', 'Sénégal')]));
      await _seed(countryOfResidence: 'Sénégal');
      await _takeQuiz(tester, 'mar');
      expect(_anyEligible, findsNothing);
      expect(_refused, findsOneWidget);
    });

    testWidgets('elle peut arriver pendant que l\'élève lit son résultat',
        (tester) async {
      await _seed(countryOfResidence: 'Sénégal');
      await _takeQuiz(tester, 'mar');
      expect(_eligibleTitle, findsOneWidget);
      await _serve(_restriction('mar',
          basis: 'residence', countries: [('SN', 'Sénégal')]));
      await settleBounded(tester);
      expect(_anyEligible, findsNothing);
      expect(_refused, findsOneWidget);
    });

    testWidgets('fin annoncée : la date, puis « vérifie », jamais une levée',
        (tester) async {
      await _seed(countryOfResidence: 'Ouganda');
      await _serve(_restriction('can',
          basis: 'residence',
          countries: [('UG', 'Ouganda')],
          endsAt: '2099-01-31'));
      await _takeQuiz(tester, 'can');
      expect(
          find.text('Fin annoncée de la mesure : 31/01/2099.'), findsOneWidget);

      await _serve(_restriction('can',
          basis: 'residence',
          countries: [('UG', 'Ouganda')],
          endsAt: '2026-01-31'));
      await settleBounded(tester);
      expect(
        find.text('La fin de la mesure était annoncée pour le 31/01/2026. '
            'Vérifie sur la page officielle si elle est bien levée.'),
        findsOneWidget,
      );
      expect(_refused, findsOneWidget,
          reason: 'une date passée n\'est pas une levée');
      expect(_anyEligible, findsNothing);
    });
  });

  testWidgets('en anglais, tout est en anglais', (tester) async {
    await _seed(countryOfResidence: 'Cameroun', localeCode: 'en');
    await _takeQuiz(tester, 'gbr', locale: const Locale('en'));
    expect(_anyEligible, findsNothing);
    expect(find.text('Check your nationality first'), findsOneWidget);
    expect(find.textContaining('Afghanistan, Cameroon, Myanmar, Sudan'),
        findsOneWidget);
    expect(find.text('Your country of residence (Cameroon) is on this list.'),
        findsOneWidget);

    await _choose(tester, 'CM');
    expect(find.text('United Kingdom: student visa refused'), findsOneWidget);
    expect(find.text('Talk to an advisor'), findsOneWidget);

    await _choose(tester, 'SN', button: 'quiz_visa_change');
    expect(find.text('🎉 You are eligible!'), findsOneWidget);
    expect(find.textContaining('Nationality chosen: Senegal.'), findsOneWidget);
  });

  testWidgets('une destination sans refus garde son verdict, sans question',
      (tester) async {
    await _seed(countryOfResidence: 'RD Congo');
    await _takeQuiz(tester, 'mar');
    expect(_eligibleTitle, findsOneWidget);
    expect(_unknown, findsNothing);
    expect(_clear, findsNothing);
  });

  testWidgets('la nationalité ne part pas et ne s\'enregistre pas',
      (tester) async {
    final controller = await _seed(countryOfResidence: 'Ouganda');
    await _takeQuiz(tester, 'gbr');
    await _choose(tester, 'CM');
    await _tapKey(tester, 'quiz_visa_advisor');

    final message = Uri.decodeFull(launcher.launched.single);
    expect(message, startsWith('https://wa.me/'));
    expect(message, contains('quiz d\'éligibilité (Royaume-Uni)'));
    for (final secret in ['Cameroun', 'CM', 'Ouganda', 'refus']) {
      expect(message, isNot(contains(secret)));
    }
    expect(controller.profile!.countryOfResidence, 'Ouganda');

    // Rouvrir le quiz : rien n'a été gardé, la question est reposée.
    await _takeQuiz(tester, 'gbr');
    expect(_unknown, findsOneWidget);
  });

  for (final locale in const [Locale('fr'), Locale('en')]) {
    for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
      final label = '${locale.languageCode}, ${mode.name}';

      /// Les trois états, à la suite, sur le même écran.
      Future<void> visitStates(
        WidgetTester tester, {
        required KpbViewport viewport,
        required double textScale,
        required Future<void> Function(String state) check,
      }) async {
        // Sur un petit écran, l'élève a fait défiler pour choisir : le nouveau
        // résultat se lit depuis son titre, pas depuis le milieu.
        void expectShownFromTheTop(Finder result) => expect(
              tester.getTopLeft(result).dy,
              greaterThan(tester.getBottomLeft(find.byType(AppBar)).dy),
            );

        await _seed(
            countryOfResidence: 'Cameroun', localeCode: locale.languageCode);
        await _takeQuiz(tester, 'are',
            viewport: viewport,
            textScale: textScale,
            locale: locale,
            themeMode: mode);
        expect(_unknown, findsOneWidget);
        await check('nationalité inconnue');
        await _choose(tester, 'CD');
        expectShownFromTheTop(_refused);
        expect(_refused, findsOneWidget);
        await check('refusée');
        await _choose(tester, 'SN', button: 'quiz_visa_change');
        expectShownFromTheTop(_anyEligible);
        expect(_refused, findsNothing);
        await check('pas dans la liste');
      }

      testWidgets('360 pt, texte ×1,5 : ni débordement ni coupure ($label)',
          (tester) async {
        await visitStates(
          tester,
          viewport: compactAndroid,
          textScale: 1.5,
          check: (state) async {
            // Tout l'écran, pas seulement ce qui tient au-dessus du pli.
            for (var step = 0; step < 8; step++) {
              expect(tester.takeException(), isNull, reason: state);
              expect(truncatedTexts(tester), isEmpty, reason: state);
              expect(_labelsTouchingTheirButton(tester), isEmpty,
                  reason: state);
              await tester.drag(
                  find.byType(Scrollable).first, const Offset(0, -250));
              await settleBounded(tester);
            }
          },
        );
      });

      testWidgets('chaque texte se lit sur son fond ($label)', (tester) async {
        await visitStates(
          tester,
          viewport: iphone14,
          textScale: 1.0,
          check: (state) async {
            final texts = find.descendant(
                of: find.byType(ListView), matching: find.byType(Text));
            expect(texts, findsAtLeastNWidgets(5), reason: state);
            for (final element in texts.evaluate().toList()) {
              final contrast = await measurePixelContrast(
                  tester, find.byElementPredicate((e) => e == element));
              expect(contrast.ratio, greaterThanOrEqualTo(4.5),
                  reason: '$state — « ${(element.widget as Text).data} » : '
                      '$contrast');
            }
          },
        );
      });
    }
  }
}
