// Le simulateur d'éligibilité ne dit plus « Éligible » pour une destination qui
// refuse d'office le visa étudiant à l'élève.
//
// ## Ce qui n'allait pas, jusqu'à la 2.3.1 (59)
//
// Il ne demandait que le niveau, la série du bac, le budget et les langues. Un
// élève camerounais avec un bon budget lisait « 🟢 Éligible — tu peux démarrer un
// dossier dès maintenant » pour le Royaume-Uni, et partageait un PDF qui le disait
// aussi, alors que ce pays refuse les visas étudiants à sa nationalité.
//
// ## Ce que ce fichier garantit, pour l'élève
//
//  * une destination qui le refuse n'est « éligible » ni dans la liste, ni dans
//    les chiffres, ni dans le PDF : elle dit le refus, quand on l'a vérifié, où le
//    vérifier, et propose un conseiller ;
//  * sa nationalité (ou son pays de résidence) est inconnue : l'écran le dit et
//    invite à choisir — aucun verdict avant, pour les destinations concernées ;
//  * son pays de résidence vient du profil et se corrige, sans toucher au profil ;
//  * ces deux pays ne quittent pas l'écran.
//
// ## Rejouable sur l'ancien code
//
// Ce fichier n'importe QUE ce qui existait avant la correction (l'écran, le
// contrôleur, `/config/app` simulé, le PDF partagé). Il se compile donc sur
// l'ancien code, et chaque cas de refus y échoue pour la bonne raison : un
// « Éligible » affiché ou imprimé, AVANT toute recherche d'un champ nouveau.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
// ignore: implementation_imports
import 'package:printing/src/interface.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'package:karatou/app/core/controllers/app_controller.dart';
import 'package:karatou/app/core/models/student_visa_restriction.dart';
import 'package:karatou/app/core/repositories/app_snapshot.dart';
import 'package:karatou/app/core/services/remote_config_cache.dart';
import 'package:karatou/app/core/services/remote_feature_flags.dart';
import 'package:karatou/app/core/ui/kpb_components.dart';
import 'package:karatou/app/features/eligibility/eligibility_simulator_data.dart';
import 'package:karatou/app/features/eligibility/eligibility_simulator_screen.dart';

import '../../support/pdf_text.dart';
import '../../support/pixel_contrast.dart';
import '../../support/screen_harness.dart';
import '../../widget_test_helpers.dart';

class _RecordingLauncher extends Fake
    with MockPlatformInterfaceMixin
    implements UrlLauncherPlatform {
  final List<String> launched = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launched.add(url);
    return true;
  }
}

/// Reçoit le PDF à la place de la feuille de partage du téléphone.
class _SharedPdf extends Fake
    with MockPlatformInterfaceMixin
    implements PrintingPlatform {
  Uint8List? bytes;

  @override
  Future<bool> sharePdf(Uint8List bytes, String filename, Rect bounds,
      String? subject, String? body, List<String>? emails) async {
    this.bytes = bytes;
    return true;
  }
}

class _NoCache implements RemoteConfigCache {
  @override
  Future<RemoteConfigSnapshot?> read() async => null;

  @override
  Future<void> write(RemoteConfigSnapshot snapshot) async {}
}

/// Le simulateur entier tient dans cette hauteur : une liste ne construit que ce
/// qui est près de l'écran. Les gestes qui dépendent du défilement ont leur
/// propre cas, sur un vrai téléphone.
const _allOfIt = KpbViewport(
  id: 'tall393',
  name: '393×9000',
  size: Size(393, 9000),
  padding: EdgeInsets.only(top: 47),
);

/// La même chose à la largeur la plus étroite du public.
const _allOfItNarrow = KpbViewport(
  id: 'tall360',
  name: '360×12000',
  size: Size(360, 12000),
  padding: EdgeInsets.only(top: 24),
);

Future<AppController> _seed({
  String? countryOfResidence = 'Sénégal',
  String localeCode = 'fr',
  String fullName = 'Test User',
  String? currentLevel,
  String? bacSeries,
}) async {
  final controller = await seedKpbController(
    snapshot: AppSnapshot(
      localeCode: localeCode,
      hasCompletedOnboarding: true,
      profile: countryOfResidence == null
          ? null
          : createTestProfile(
                  fullName: fullName, countryOfResidence: countryOfResidence)
              .copyWith(currentLevel: currentLevel, bacSeries: bacSeries),
    ),
  );
  // L'app ne livre que le français : `hydrate` ramène « en » à « fr ». On pose
  // donc la langue APRÈS, comme `switchLanguage`, pour éprouver l'anglais.
  controller.localeCode = localeCode;
  controller.update();
  return controller;
}

/// Une réponse de `/config/app`, lue comme en production.
Future<void> _serve(
  String destinationId, {
  String basis = 'nationality',
  List<(String, String)> countries = const [],
}) async {
  final api = MockApiClient();
  when(api.getAppConfig).thenAnswer((_) async => <String, dynamic>{
        'studentVisaRestrictions': [
          {
            'destinationId': destinationId,
            'basis': basis,
            'countries': [
              for (final (code, name) in countries)
                {'code': code, 'nameFr': name, 'nameEn': name},
            ],
            'lastVerifiedAt': '2027-01-15',
            'endsAt': null,
            'sourceUrl': 'https://example.org/visa',
          },
        ],
      });
  await RemoteFeatureFlags.instance.refresh(api);
}

/// Ouvre le simulateur et l'évalue avec un dossier si bon que l'ancien code
/// disait « Éligible » partout. [budget] plus bas : « sous conditions ».
Future<void> _simulate(
  WidgetTester tester, {
  String budget = '2000',
  KpbViewport viewport = _allOfIt,
  double textScale = 1.0,
  Locale locale = const Locale('fr'),
  ThemeMode themeMode = ThemeMode.light,
}) async {
  final english = locale.languageCode == 'en';
  final report = await pumpKpbScreen(
    tester,
    screen: const EligibilitySimulatorScreen(),
    viewport: viewport,
    textScale: textScale,
    locale: locale,
    themeMode: themeMode,
    routesShareMediaQuery: true,
  );
  expect(report.errors, isEmpty);
  Future<void> tap(Finder target) async {
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(target, 200,
          scrollable: find.byType(Scrollable).first);
    }
    await tester.ensureVisible(target.last);
    await tester.pump();
    await tester.tap(target.last);
    await settleBounded(tester);
  }

  final budgetField = find.byWidgetPredicate(
      (w) => w is TextField && w.keyboardType == TextInputType.number);
  await tap(budgetField);
  await tester.enterText(budgetField, budget);
  await tap(find.text(english ? 'Fluent' : 'Courant'));
  await tap(
      find.text(english ? 'Check my eligibility' : 'Évaluer mon éligibilité'));
}

/// La carte d'une destination.
Finder _card(String destination) => find.ancestor(
    of: find.text(destination, skipOffstage: false),
    matching: find.byType(KpbCard));

Finder _inCard(String destination, Pattern text) => find.descendant(
    of: _card(destination), matching: find.textContaining(text));

/// « éligible », sous toutes ses formes, dans les deux langues.
final _eligible = RegExp('[ée]ligible', caseSensitive: false);

/// Aucune forme d'« éligible », et rien qui y ressemble : ni « tu peux démarrer un
/// dossier », ni « budget suffisant », ni barre de score.
void _expectNoVerdict(String destination, {String? reason}) {
  expect(_card(destination), findsOneWidget, reason: reason);
  for (final greenLight in [_eligible, 'dossier dès maintenant', 'Budget']) {
    expect(_inCard(destination, greenLight), findsNothing,
        reason: '$destination ${reason ?? ''}');
  }
  expect(
      find.descendant(
          of: _card(destination),
          matching: find.byType(LinearProgressIndicator)),
      findsNothing,
      reason: '$destination ${reason ?? ''}');
}

void _expectEligible(String destination, {String label = 'Éligible'}) =>
    expect(_inCard(destination, RegExp('^$label\$')), findsOneWidget,
        reason: destination);

/// Le chiffre du résumé posé au-dessus de [label].
int _count(WidgetTester tester, String label) {
  final chip = find
      .ancestor(of: find.text(label).first, matching: find.byType(Column))
      .first;
  final texts = tester
      .widgetList<Text>(find.descendant(of: chip, matching: find.byType(Text)));
  return int.parse(texts.first.data!);
}

/// Les trois chiffres : éligible, sous conditions, à préparer.
(int, int, int) _counts(WidgetTester tester) => (
      _count(tester, 'Éligible'),
      _count(tester, 'Sous conditions'),
      _count(tester, 'À préparer'),
    );

/// Le résumé : les trois chiffres, et la ligne des refus.
final _summary = find
    .ancestor(
      of: find.textContaining(RegExp(r'^[ÉE]ligible$')).first,
      matching: find.byType(MergeSemantics),
    )
    .first;

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _tapKey(WidgetTester tester, String key) async {
  final target = _key(key);
  // Le formulaire est loin au-dessus : la liste ne le garde pas construit.
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(target, -400,
        scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(target);
  await settleBounded(tester);
  await tester.tap(target);
  await settleBounded(tester);
}

/// Choisit un pays dans la feuille, comme l'élève : champ, recherche, ligne.
Future<void> _choose(
  WidgetTester tester,
  String iso2, {
  String from = 'eligibility_nationality',
}) async {
  await _tapKey(tester, from);
  await tester.enterText(_key('country-picker-search'), iso2);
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

void main() {
  late _RecordingLauncher launcher;
  late UrlLauncherPlatform previousLauncher;
  late _SharedPdf shared;
  late PrintingPlatform previousPrinting;

  setUp(() {
    RemoteFeatureFlags.resetForTest();
    RemoteFeatureFlags.cache = _NoCache();
    previousLauncher = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = launcher = _RecordingLauncher();
    previousPrinting = PrintingPlatform.instance;
    PrintingPlatform.instance = shared = _SharedPdf();
  });

  tearDown(() {
    UrlLauncherPlatform.instance = previousLauncher;
    PrintingPlatform.instance = previousPrinting;
    RemoteFeatureFlags.resetForTest();
    Get.reset();
  });

  /// Le PDF que l'élève partagerait : ses mots, et ses liens.
  Future<(String, List<String>)> exportPdf(
    WidgetTester tester, {
    String button = 'Exporter / partager en PDF',
  }) async {
    shared.bytes = null;
    await tester.ensureVisible(find.text(button));
    // Un signe que la police ne sait pas écrire sort en case barrée, et le paquet
    // le dit dans le journal.
    final boxes = <String>[];
    await runZoned(
      () => tester.tap(find.text(button)),
      zoneSpecification: ZoneSpecification(
        print: (self, parent, zone, line) =>
            line.startsWith('Unable to find a font')
                ? boxes.add(line)
                : parent.print(zone, line),
      ),
    );
    await tester.runAsync(() async {
      // S'arrête dès que le PDF arrive ; large pour une machine chargée.
      for (var i = 0; i < 1000 && shared.bytes == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pump();
    final bytes = shared.bytes;
    expect(bytes, isNotNull, reason: 'aucun PDF partagé');
    expect(boxes, isEmpty, reason: 'des cases barrées dans le PDF');
    return (pdfText(bytes!), pdfLinks(bytes));
  }

  /// Ce que le PDF écrit d'une destination, jusqu'à la suivante.
  String section(String pdf, String destination) {
    const destinations = [
      'France', 'Allemagne', 'États-Unis', 'Canada', 'Maroc', 'Turquie', //
      'EAU (Dubaï)', 'Royaume-Uni', 'Espagne', 'Belgique',
    ];
    final start = pdf.lastIndexOf('$destination ');
    expect(start, isNonNegative, reason: '$destination absente du PDF');
    final ends = [
      for (final other in [...destinations, 'Estimation indicative'])
        pdf.indexOf(other, start + destination.length),
    ].where((i) => i > start);
    return pdf.substring(start, ends.reduce((a, b) => a < b ? a : b));
  }

  group('une destination qui refuse cet élève n\'est jamais « éligible »', () {
    for (final (nationality, country, refusedBy) in const [
      ('CM', 'Cameroun', ['Royaume-Uni']),
      ('SD', 'Soudan', ['États-Unis', 'Royaume-Uni']),
      ('BF', 'Burkina Faso', ['États-Unis']),
      ('SN', 'Sénégal', ['États-Unis']),
      ('AO', 'Angola', ['États-Unis']),
      ('CD', 'RD Congo', ['EAU (Dubaï)']),
      ('SS', 'Soudan du Sud', ['États-Unis', 'EAU (Dubaï)']),
    ]) {
      testWidgets('nationalité $nationality : ${refusedBy.join(', ')}',
          (tester) async {
        await _seed(countryOfResidence: 'France');
        await _simulate(tester);
        for (final destination in refusedBy) {
          _expectNoVerdict(destination, reason: 'avant de connaître l\'élève');
        }

        await _choose(tester, nationality);
        for (final destination in refusedBy) {
          _expectNoVerdict(destination);
          expect(_inCard(destination, 'Visa étudiant refusé'), findsOneWidget);
          expect(_inCard(destination, 'ta nationalité ($country)'),
              findsOneWidget);
        }
        // Les autres gardent leur verdict : une destination qui refuse n'est
        // comptée dans aucun des trois chiffres.
        expect(_counts(tester), (10 - refusedBy.length, 0, 0));
        expect(
            find.text('Visa étudiant refusé (${refusedBy.length}) : '
                '${refusedBy.join(', ')}'),
            findsOneWidget);
      });
    }

    for (final residence in const [
      'RD Congo',
      'République démocratique du Congo',
      'Soudan du Sud',
      'Ouganda',
    ]) {
      testWidgets('Canada, qui regarde où l\'on vit : $residence',
          (tester) async {
        await _seed(countryOfResidence: residence);
        await _simulate(tester);
        _expectNoVerdict('Canada');
        expect(_inCard('Canada', 'Visa étudiant refusé'), findsOneWidget,
            reason: 'le profil porte déjà le pays de résidence');
        expect(_inCard('Canada', 'Fin annoncée de la mesure : 25/02/2027.'),
            findsOneWidget);
      });
    }

    testWidgets('elle dit quoi, vérifié quand et où, et propose un conseiller',
        (tester) async {
      await _seed();
      await _simulate(tester);
      _expectNoVerdict('Royaume-Uni');
      await _choose(tester, 'CM');

      expect(
        _inCard(
            'Royaume-Uni',
            'En ce moment, cette destination ne délivre pas de visa étudiant '
                'aux personnes de ta nationalité (Cameroun), même si ton dossier '
                'est bon.'),
        findsOneWidget,
      );
      expect(_inCard('Royaume-Uni', 'Liste vérifiée le 25/12/2026.'),
          findsOneWidget);
      await _tapKey(tester, 'eligibility_visa_official_gbr');
      expect(launcher.launched.single, startsWith('https://www.gov.uk/'));
      expect(_inCard('Royaume-Uni', 'Parler à un conseiller'), findsOneWidget);
    });

    testWidgets('« sous conditions » disparaît aussi', (tester) async {
      await _seed();
      // 1 200 € : sous le confortable du Royaume-Uni, au-dessus de son minimum.
      await _simulate(tester, budget: '1200');
      _expectNoVerdict('Royaume-Uni');
      await _choose(tester, 'CM');
      _expectNoVerdict('Royaume-Uni');
      expect(
          find.text('Visa étudiant refusé (1) : Royaume-Uni'), findsOneWidget);
      final (eligible, conditions, toPrepare) = _counts(tester);
      expect(eligible + conditions + toPrepare, 9);
    });

    testWidgets('deux refus : comptés et nommés ensemble, en fin de liste',
        (tester) async {
      await _seed(countryOfResidence: 'RD Congo');
      await _simulate(tester);
      _expectNoVerdict('Canada');
      await _choose(tester, 'CD');
      _expectNoVerdict('EAU (Dubaï)');
      expect(_counts(tester), (8, 0, 0));
      expect(find.text('Visa étudiant refusé (2) : Canada, EAU (Dubaï)'),
          findsOneWidget);
      final lastEligible = tester.getTopLeft(_card('Belgique')).dy;
      expect(tester.getTopLeft(_card('Canada')).dy, greaterThan(lastEligible));
      expect(tester.getTopLeft(_card('EAU (Dubaï)')).dy,
          greaterThan(lastEligible));
    });
  });

  group('un pays inconnu : l\'écran le dit et invite à le choisir', () {
    testWidgets('nationalité inconnue, puis choisie', (tester) async {
      await _seed(countryOfResidence: 'Sénégal');
      await _simulate(tester);
      for (final destination in ['États-Unis', 'EAU (Dubaï)', 'Royaume-Uni']) {
        _expectNoVerdict(destination);
        expect(_inCard(destination, 'Nationalité à vérifier'), findsOneWidget);
      }
      // Le Canada regarde où l'on vit, et le profil le dit.
      _expectEligible('Canada');
      expect(_counts(tester), (7, 0, 0));
      expect(find.textContaining('Visa étudiant refusé ('), findsNothing,
          reason: '« inconnu » n\'est pas « refusé »');

      expect(find.text('Vérifie d\'abord ta nationalité'), findsOneWidget);
      expect(
          find.textContaining(
              'pas de verdict pour : États-Unis, EAU (Dubaï), Royaume-Uni.'),
          findsOneWidget);
      expect(_inCard('Royaume-Uni', 'Afghanistan, Cameroun, Birmanie, Soudan'),
          findsOneWidget);

      await _choose(tester, 'NG', from: 'eligibility_visa_pick_nationality');
      expect(find.text('Vérifie d\'abord ta nationalité'), findsNothing);
      _expectNoVerdict('États-Unis');
      _expectEligible('Royaume-Uni');
      _expectEligible('EAU (Dubaï)');
      expect(_counts(tester), (9, 0, 0));
      // Pas dans la liste n'est pas une garantie : la carte le dit.
      expect(
          _inCard('Royaume-Uni',
              'ta nationalité n\'est pas dans notre liste des refus'),
          findsOneWidget);
      expect(_inCard('Royaume-Uni', 'Cette liste peut être incomplète'),
          findsOneWidget);
      await _tapKey(tester, 'eligibility_visa_official_gbr');
      expect(launcher.launched.single, startsWith('https://www.gov.uk/'));
    });

    testWidgets('une longue liste de pays est comptée, pas récitée',
        (tester) async {
      await _seed();
      await _simulate(tester);
      _expectNoVerdict('États-Unis');
      final listed = StudentVisaRestrictions.fallback
          .forDestination('usa')!
          .countries
          .length;
      expect(_inCard('États-Unis', 'une liste de $listed nationalités'),
          findsOneWidget);
      expect(_inCard('États-Unis', 'Burkina Faso'), findsNothing);
    });

    testWidgets('refermer la liste sans choisir ne donne pas de verdict',
        (tester) async {
      await _seed();
      await _simulate(tester);
      _expectNoVerdict('Royaume-Uni');
      await _tapKey(tester, 'eligibility_visa_pick_nationality');
      await tester.tap(find.byIcon(Icons.close_rounded));
      await settleBounded(tester);
      _expectNoVerdict('Royaume-Uni');
      expect(find.text('Vérifie d\'abord ta nationalité'), findsOneWidget);
    });

    testWidgets('vivre dans un pays de la liste est dit, sans conclure',
        (tester) async {
      await _seed(countryOfResidence: 'Cameroun');
      await _simulate(tester);
      _expectNoVerdict('Royaume-Uni');
      expect(
          _inCard('Royaume-Uni',
              'Ton pays de résidence (Cameroun) est dans cette liste.'),
          findsOneWidget);
      // Un Nigérian qui vit au Cameroun n'est pas refusé par le Royaume-Uni.
      await _choose(tester, 'NG');
      _expectEligible('Royaume-Uni');
    });

    for (final (label, residence) in const <(String, String?)>[
      ('sans compte', null),
      ('« Autre »', 'Autre'),
      ('« Congo » seul, Brazzaville ou Kinshasa', 'Congo'),
    ]) {
      testWidgets('pays de résidence inconnu ($label)', (tester) async {
        await _seed(countryOfResidence: residence);
        await _simulate(tester);
        _expectNoVerdict('Canada');
        expect(
            _inCard('Canada', 'Pays de résidence à vérifier'), findsOneWidget);
        expect(find.text('Vérifie d\'abord ton pays de résidence'),
            findsOneWidget);
        expect(find.textContaining('pas de verdict pour : Canada.'),
            findsOneWidget);

        await _choose(tester, 'CD', from: 'eligibility_visa_pick_residence');
        _expectNoVerdict('Canada');
        expect(_inCard('Canada', 'Visa étudiant refusé'), findsOneWidget);
        await _choose(tester, 'CG', from: 'eligibility_residence');
        _expectEligible('Canada');
      });
    }
  });

  testWidgets('le pays de résidence vient du profil, et se corrige ici',
      (tester) async {
    final controller = await _seed(countryOfResidence: 'Ouganda');
    await _simulate(tester);
    _expectNoVerdict('Canada');
    final field = _key('eligibility_residence');
    expect(find.descendant(of: field, matching: find.textContaining('Ouganda')),
        findsOneWidget);
    expect(find.textContaining('Repris de ton profil.'), findsOneWidget);

    await _choose(tester, 'FR', from: 'eligibility_residence');
    _expectEligible('Canada');
    expect(find.textContaining('Repris de ton profil.'), findsNothing);
    expect(controller.profile!.countryOfResidence, 'Ouganda');
  });

  testWidgets(
      'changer de pays après l\'évaluation ne laisse aucun « éligible » '
      'périmé, ni à l\'écran ni dans le PDF', (tester) async {
    await _seed();
    await _simulate(tester);
    _expectNoVerdict('Royaume-Uni');
    await _choose(tester, 'NG');
    _expectEligible('Royaume-Uni');

    // Sans rappuyer sur « Évaluer ».
    await _choose(tester, 'CM');
    _expectNoVerdict('Royaume-Uni');
    _expectEligible('États-Unis');
    final (text, _) = await exportPdf(tester);
    expect(section(text, 'Royaume-Uni'), isNot(contains(_eligibleInPdf)));
  });

  group('la liste vient du serveur', () {
    testWidgets('mesure levée (liste vide) : le verdict, sans rien demander',
        (tester) async {
      await _serve('gbr');
      await _seed();
      await _simulate(tester);
      _expectEligible('Royaume-Uni');
      expect(_inCard('Royaume-Uni', 'liste des refus'), findsNothing);
    });

    testWidgets('un pays ajouté est refusé sans nouvelle version',
        (tester) async {
      await _serve('gbr', countries: [('SN', 'Sénégal')]);
      await _seed();
      await _simulate(tester);
      _expectNoVerdict('Royaume-Uni');
      await _choose(tester, 'SN');
      _expectNoVerdict('Royaume-Uni');
      expect(_inCard('Royaume-Uni', 'Liste vérifiée le 15/01/2027.'),
          findsOneWidget);
    });

    testWidgets('elle peut arriver pendant que l\'élève lit ses résultats',
        (tester) async {
      await _seed(countryOfResidence: 'Sénégal');
      await _simulate(tester);
      _expectEligible('Maroc');
      await _serve('mar', basis: 'residence', countries: [('SN', 'Sénégal')]);
      await settleBounded(tester);
      _expectNoVerdict('Maroc');
      expect(_inCard('Maroc', 'Visa étudiant refusé'), findsOneWidget);
    });
  });

  group('le PDF', () {
    // Le champ « Série du bac » disparaît en Master, mais la série restait dans
    // le PDF partagé, et revenait si l'élève repassait en Terminale.
    testWidgets('n\'écrit plus une série du bac que le niveau a masquée',
        (tester) async {
      Future<void> pick(String label, String value) async {
        final field = find.ancestor(
            of: find.text(label),
            matching: find.byType(DropdownButtonFormField<String>));
        await tester.ensureVisible(field);
        await tester.tap(field);
        await settleBounded(tester);
        await tester.tap(find.text(value).last);
        await settleBounded(tester);
      }

      Future<String> exported() async {
        await tester.ensureVisible(find.text('Évaluer mon éligibilité'));
        await tester.tap(find.text('Évaluer mon éligibilité'));
        await settleBounded(tester);
        return (await exportPdf(tester)).$1;
      }

      await _seed();
      await _simulate(tester);
      await pick('Série du bac', 'C');
      expect(await exported(), contains('Série du bac'));

      await pick('Niveau d\'études actuel', 'Master 1');
      expect(find.text('Série du bac'), findsNothing);
      final pdf = await exported();
      expect(pdf, contains('Master 1'));
      expect(pdf, isNot(contains('Série du bac')));

      await pick('Niveau d\'études actuel', 'Terminale');
      expect(await exported(), isNot(contains('Série du bac')));
    });

    // Le cas le plus courant : la série vient du profil, personne ne touche au
    // niveau. « S1 », essayée au simulateur, n'est pas dans la liste de l'app :
    // elle s'effaçait déjà, et cachait le défaut.
    for (final (level, asked) in [
      ('Terminale', true),
      ('Bachelor 1', true),
      ('Bachelor 3', false),
      ('Master 1', false),
    ]) {
      testWidgets(
          'série « D » du profil, en $level : '
          '${asked ? 'écrite' : 'jamais écrite'}', (tester) async {
        await _seed(currentLevel: level, bacSeries: 'D');
        await _simulate(tester);
        expect(
            find.text('Série du bac'), asked ? findsOneWidget : findsNothing);
        final (pdf, _) = await exportPdf(tester);
        expect(pdf, contains(level));
        expect(pdf.contains('Série du bac'), asked);
      });
    }

    testWidgets('dit le refus, sa date, la page officielle et le conseiller',
        (tester) async {
      await _seed(countryOfResidence: 'Ouganda');
      await _simulate(tester);
      final (before, _) = await exportPdf(tester);
      expect(section(before, 'Canada'), isNot(contains(_eligibleInPdf)));
      expect(section(before, 'Royaume-Uni'), isNot(contains(_eligibleInPdf)));
      expect(
          section(before, 'Royaume-Uni'), contains('NATIONALITÉ À VÉRIFIER'));

      await _choose(tester, 'CM');
      final (text, links) = await exportPdf(tester);
      for (final destination in ['Canada', 'Royaume-Uni']) {
        final said = section(text, destination);
        expect(said, contains('VISA ÉTUDIANT REFUSÉ'));
        expect(said, isNot(contains(_eligibleInPdf)));
        expect(said, contains('Liste vérifiée le 25/12/2026.'));
        expect(said, contains('Voir la page officielle'));
        expect(said, contains('Parler à un conseiller KPB sur WhatsApp'));
      }
      expect(section(text, 'Canada'),
          contains('Fin annoncée de la mesure : 25/02/2027.'));
      expect(section(text, 'France'), contains('ÉLIGIBLE'));
      expect(links, contains(startsWith('https://www.gov.uk/')));
      expect(links, contains(startsWith('https://www.canada.ca/fr/')));
      expect(links.where((l) => l.startsWith('https://wa.me/')), hasLength(2));

      // L'élève partage ce document : ni sa nationalité, ni où il vit.
      final all = '$text ${links.map(Uri.decodeFull).join(' ')}';
      for (final secret in ['Cameroun', 'Ouganda']) {
        expect(all, isNot(contains(secret)));
      }
    });

    testWidgets('écrit « € » et toutes les lettres du nom, sans case barrée',
        (tester) async {
      await _seed(fullName: 'Kœnig Ŋgom');
      await _simulate(tester, budget: '900');
      final (text, _) = await exportPdf(tester);
      expect(text, contains('Kœnig Ŋgom'));
      expect(text, contains('900 € / mois'));
      for (final (destination, budget) in const [
        ('France', 'Budget suffisant (900 € pour 900 €/mois recommandés).'),
        (
          'Allemagne',
          'Budget serré (900 €) : vise 1000 €/mois ou une bourse.',
        ),
        ('Belgique', 'Budget insuffisant (900 € < 1062 €/mois minimum).'),
      ]) {
        expect(section(text, destination), contains(budget));
      }

      await _simulate(tester, budget: '');
      final (unknown, _) = await exportPdf(tester);
      expect(section(unknown, 'France'),
          contains('Budget à confirmer (environ 900 €/mois recommandés).'));
    });
  });

  testWidgets('en anglais, ce que le simulateur dit du visa est en anglais',
      (tester) async {
    await _seed(countryOfResidence: 'Cameroun', localeCode: 'en');
    await _simulate(tester, locale: const Locale('en'));
    expect(_inCard('United Kingdom', _eligible), findsNothing);
    expect(find.text('Check your nationality first'), findsOneWidget);
    expect(
        find.textContaining(
            'no verdict for: United States, UAE (Dubai), United Kingdom.'),
        findsOneWidget);
    expect(_inCard('United Kingdom', 'Nationality to check'), findsOneWidget);
    expect(
        _inCard('United Kingdom',
            'Your country of residence (Cameroon) is on this list.'),
        findsOneWidget);

    await _choose(tester, 'CM');
    expect(
        find.text('Student visa refused (1): United Kingdom'), findsOneWidget);
    expect(_inCard('United Kingdom', _eligible), findsNothing);
    expect(_inCard('United Kingdom', 'Talk to an advisor'), findsOneWidget);
    expect(
        _inCard(
            'United States', 'your nationality is not on our list of refusals'),
        findsOneWidget);
    final (text, _) = await exportPdf(tester, button: 'Export / share as PDF');
    expect(text, contains('United Kingdom STUDENT VISA REFUSED'));
    expect(text, contains('Talk to a KPB advisor on WhatsApp'));
  });

  testWidgets('la nationalité ne part pas et ne s\'enregistre pas',
      (tester) async {
    final controller = await _seed(countryOfResidence: 'Ouganda');
    final before = controller.profile;
    await _simulate(tester);
    _expectNoVerdict('Royaume-Uni');
    await _choose(tester, 'CM');
    await _tapKey(tester, 'eligibility_visa_advisor_gbr');

    final message = Uri.decodeFull(launcher.launched.single);
    expect(message, startsWith('https://wa.me/'));
    expect(message, contains('simulateur d\'éligibilité (Royaume-Uni)'));
    for (final secret in ['Cameroun', 'CM', 'Ouganda', 'refus']) {
      expect(message, isNot(contains(secret)));
    }
    expect(controller.profile, same(before), reason: 'rien n\'est enregistré');

    // Rouvrir le simulateur : rien n'a été gardé, la question est reposée.
    await _simulate(tester);
    expect(_inCard('Royaume-Uni', 'Nationalité à vérifier'), findsOneWidget);
  });

  testWidgets('choisir depuis le bas de la liste ramène au nouveau résumé',
      (tester) async {
    await _seed();
    await _simulate(tester, viewport: compactAndroid);
    await _choose(tester, 'CM', from: 'eligibility_visa_pick_gbr');
    final summary = find.text('Visa étudiant refusé (1) : Royaume-Uni');
    expect(summary, findsOneWidget);
    final screen = Offset.zero & compactAndroid.size;
    expect(screen.contains(tester.getTopLeft(summary)), isTrue);
    expect(screen.contains(tester.getBottomRight(summary)), isTrue);
  });

  testWidgets('« Évaluer » amène les résultats à l\'écran', (tester) async {
    await _seed();
    await _simulate(tester, viewport: compactAndroid);
    final screen = Offset.zero & compactAndroid.size;
    expect(screen.contains(tester.getTopLeft(_summary)), isTrue);
    expect(screen.contains(tester.getBottomRight(_summary)), isTrue);
  });

  testWidgets('au lecteur d\'écran, chaque carte se lit à part',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await _seed();
    await _simulate(tester);
    final prompt =
        tester.getSemantics(_key('eligibility_visa_prompt_nationality')).label;
    expect(prompt, contains('Vérifie d\'abord ta nationalité'));
    for (final rule in kEligibilityRules) {
      expect(prompt, isNot(contains(rule.flag)));
      final card = tester.getSemantics(_card(rule.nameFr));
      expect(card.label, startsWith('${rule.flag}\n${rule.nameFr}'));
      for (final other in kEligibilityRules) {
        if (other != rule) expect(card.label, isNot(contains(other.flag)));
      }
      expect(card.value, isEmpty, reason: 'le score, lu comme un nombre');
    }
    semantics.dispose();
  });

  testWidgets(
      'au lecteur d\'écran : les champs disent leur pays, et le résumé '
      's\'annonce quand il change', (tester) async {
    final semantics = tester.ensureSemantics();
    await _seed(countryOfResidence: 'Ouganda');
    await _simulate(tester);
    _expectNoVerdict('Royaume-Uni');
    await _choose(tester, 'CM');
    for (final (key, label) in const [
      ('eligibility_nationality', 'Nationalité, Cameroun'),
      ('eligibility_residence', 'Pays de résidence, Ouganda'),
    ]) {
      expect(tester.getSemantics(_key(key)),
          isSemantics(label: label, isButton: true, hasTapAction: true));
    }
    final summary = tester.getSemantics(_summary);
    expect(summary, isSemantics(isLiveRegion: true));
    expect(summary.label,
        contains('Visa étudiant refusé (2) : Canada, Royaume-Uni'));
    semantics.dispose();
  });

  for (final locale in const [Locale('fr'), Locale('en')]) {
    for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
      final label = '${locale.languageCode}, ${mode.name}';
      final uk = locale.languageCode == 'en' ? 'United Kingdom' : 'Royaume-Uni';

      /// Les trois états d'une carte, à la suite, sur le même écran.
      Future<void> visitStates(
        WidgetTester tester, {
        required KpbViewport viewport,
        required double textScale,
        required Future<void> Function(String state) check,
      }) async {
        await _seed(
            countryOfResidence: 'Cameroun', localeCode: locale.languageCode);
        await _simulate(tester,
            viewport: viewport,
            textScale: textScale,
            locale: locale,
            themeMode: mode);
        expect(_inCard(uk, _eligible), findsNothing);
        await check('nationalité inconnue');
        await _choose(tester, 'CM');
        await check('refusée');
        await _choose(tester, 'NG');
        await check('pas dans la liste');
      }

      testWidgets('360 pt, texte ×1,5 : ni débordement ni coupure ($label)',
          (tester) async {
        await visitStates(
          tester,
          viewport: _allOfItNarrow,
          textScale: 1.5,
          check: (state) async {
            expect(tester.takeException(), isNull, reason: state);
            expect(truncatedTexts(tester), isEmpty, reason: state);
            expect(_labelsTouchingTheirButton(tester), isEmpty, reason: state);
          },
        );
      });

      testWidgets('chaque texte se lit sur son fond ($label)', (tester) async {
        await visitStates(
          tester,
          viewport: iphone14,
          textScale: 1.0,
          check: (state) async {
            final list = find.byType(ListView);
            tester
                .state<ScrollableState>(find.byType(Scrollable).first)
                .position
                .jumpTo(0);
            await settleBounded(tester);
            for (final place in [
              _key('eligibility_nationality'),
              _key('eligibility_residence'),
              find.byType(DropdownButtonFormField<String>),
              find.byType(TextField),
              _summary,
              if (state == 'nationalité inconnue')
                _key('eligibility_visa_prompt_nationality'),
              _card(uk),
            ]) {
              if (place.evaluate().isEmpty) {
                await tester.scrollUntilVisible(place, 200,
                    scrollable: find.byType(Scrollable).first);
              }
              await tester.ensureVisible(place.first);
              await settleBounded(tester);
              // Pas les émojis : le banc de test n'a pas leur police.
              final texts = find
                  .descendant(of: place.first, matching: find.byType(Text))
                  .evaluate()
                  .where((e) =>
                      (e.widget as Text).data!.contains(RegExp('[A-Za-z0-9]')))
                  .toList();
              expect(texts, isNotEmpty, reason: '$state, $place');
              // La valeur saisie n'est pas un `Text`.
              texts.addAll(find
                  .descendant(
                      of: place.first, matching: find.byType(EditableText))
                  .evaluate());
              final body = tester.getRect(list);
              for (final element in texts) {
                final text = find.byElementPredicate((e) => e == element);
                expect(body.contains(tester.getCenter(text)), isTrue,
                    reason: 'hors de l\'écran, donc pas peint : $element');
                final contrast = await measurePixelContrast(tester, text);
                expect(contrast.ratio, greaterThanOrEqualTo(4.5),
                    reason: '$state — $element : $contrast');
              }
            }
          },
        );
      });
    }
  }
}

/// Le PDF écrit ses statuts en capitales.
final _eligibleInPdf = RegExp('[ÉE]LIGIBLE', caseSensitive: false);
