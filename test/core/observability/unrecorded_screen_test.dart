// Là où l'élève choisit sa nationalité ou son pays de résidence, PostHog
// n'enregistre rien : ni l'image de l'écran, ni la place du doigt.
//
// L'app dit à cet endroit « Ton choix reste sur ton téléphone ». Les textes d'un
// enregistrement sont masqués, mais la largeur d'un nom de pays, la couleur d'un
// refus et la ligne touchée dans la liste en disaient trop.
//
// Le SDK ne répond que sur un téléphone : ces tests lui substituent un
// enregistreur qui se comporte comme lui, relances spontanées comprises. Le dernier
// garde le vrai code de PostHog, sans sa partie native.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:posthog_flutter/posthog_flutter.dart';
// ignore: implementation_imports
import 'package:posthog_flutter/src/posthog_flutter_platform_interface.dart';

import 'package:karatou/app/core/models/app_models.dart';
import 'package:karatou/app/core/observability/unrecorded_screen.dart';
import 'package:karatou/app/core/services/remote_config_cache.dart';
import 'package:karatou/app/core/services/remote_feature_flags.dart';
import 'package:karatou/app/features/eligibility/eligibility_simulator_screen.dart';
import 'package:karatou/app/features/explore/eligibility_quiz_screen.dart';

import '../../support/screen_harness.dart';

/// L'enregistrement tourne, comme chez un élève qui a accepté la mesure.
class _FakeRecorder implements ScreenRecorder {
  bool recording = true;

  /// Combien de fois il a repris. Une reprise trop tôt se verrait ici, même suivie
  /// d'un nouvel arrêt.
  int resumed = 0;

  /// La réponse à « tu enregistres ? », quand elle se fait attendre.
  Completer<bool>? pending;

  bool broken = false;

  Future<void> _set(bool value) async {
    if (broken) throw StateError('le SDK ne répond pas');
    recording = value;
  }

  @override
  Future<bool> isRecording() => pending?.future ?? Future.value(recording);

  @override
  Future<void> stop() => _set(false);

  @override
  Future<void> resume() {
    resumed++;
    return _set(true);
  }
}

/// La partie native de PostHog, absente d'un test.
class _NoNative extends PosthogFlutterPlatformInterface {
  @override
  Future<void> setup(PostHogConfig config) async {}

  @override
  Future<void> startSessionRecording({bool resumeCurrent = true}) async {}

  @override
  Future<void> stopSessionRecording() async {}

  @override
  Future<bool> isSessionReplayActive() async => true;
}

class _NoCache implements RemoteConfigCache {
  @override
  Future<RemoteConfigSnapshot?> read() async => null;

  @override
  Future<void> write(RemoteConfigSnapshot snapshot) async {}
}

/// Dit si l'enregistrement tournait encore quand l'écran a été peint.
class _PaintProbe extends CustomPainter {
  _PaintProbe(this.recorder, this.seen);

  final _FakeRecorder recorder;
  final List<bool> seen;

  @override
  void paint(Canvas canvas, Size size) => seen.add(recorder.recording);

  @override
  bool shouldRepaint(_PaintProbe oldDelegate) => true;
}

/// Tout l'écran tient dans cette hauteur : une liste ne construit que ce qui est
/// près de l'écran.
const _allOfIt = KpbViewport(
  id: 'tall393',
  name: '393×9000',
  size: Size(393, 9000),
  padding: EdgeInsets.only(top: 47),
);

const _text = LocalizedText(fr: 'Pays', en: 'Country');

/// Une fiche pays dont le quiz n'a qu'une question.
CountryModel _country(String id) => CountryModel(
      id: id,
      name: _text,
      whyStudy: _text,
      tuitionRange: _text,
      livingCostRange: _text,
      visaOverview: _text,
      admissionDifficulty: _text,
      popularFieldIds: const [],
      eligibilityQuiz: const CountryEligibilityQuizModel(
        questions: [
          QuizQuestionModel(
            id: 'q2_diploma',
            textFr: 'Ton diplôme ?',
            textEn: 'Your diploma?',
            options: [
              QuizOptionModel(
                  value: 'yes_obtained', labelFr: 'Oui', labelEn: 'Yes'),
            ],
          ),
        ],
        verdicts: {},
      ),
    );

void main() {
  late _FakeRecorder recorder;

  setUp(() {
    UnrecordedScreen.recorder = recorder = _FakeRecorder();
    RemoteFeatureFlags.resetForTest();
    RemoteFeatureFlags.cache = _NoCache();
  });

  tearDown(() {
    UnrecordedScreen.recorder = null;
    RemoteFeatureFlags.resetForTest();
    Get.reset();
  });

  Future<void> leave(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox.shrink());

  group('UnrecordedScreen', () {
    const hidden = UnrecordedScreen(child: SizedBox());

    testWidgets('coupe avant la première image, et rend en partant',
        (tester) async {
      final seen = <bool>[];
      await tester.pumpWidget(UnrecordedScreen(
        child: CustomPaint(painter: _PaintProbe(recorder, seen)),
      ));
      expect(seen, isNotEmpty);
      expect(seen, everyElement(isFalse));

      await leave(tester);
      expect(recorder.recording, isTrue);
    });

    testWidgets(
        'deux écrans l\'un sur l\'autre : ne reprend qu\'après le '
        'dernier', (tester) async {
      Widget screens(int count) => Column(
            children: [
              for (var i = 0; i < count; i++)
                UnrecordedScreen(key: ValueKey(i), child: const SizedBox()),
            ],
          );
      await tester.pumpWidget(screens(2));
      await tester.pumpWidget(screens(1));
      expect(recorder.recording, isFalse);
      expect(recorder.resumed, 0);

      await tester.pumpWidget(screens(0));
      expect(recorder.recording, isTrue);
    });

    testWidgets('relancé tout seul par PostHog : recoupé aussitôt',
        (tester) async {
      await tester.pumpWidget(hidden);
      for (var i = 0; i < 2; i++) {
        recorder.recording = true;
        await tester.pump(const Duration(milliseconds: 100));
        expect(recorder.recording, isFalse);
      }

      // Une fois l'écran parti, on ne le surveille plus.
      await leave(tester);
      await tester.pump(const Duration(seconds: 5));
      expect(recorder.recording, isTrue);
    });

    testWidgets('l\'écran part pendant la vérification : la reprise tient',
        (tester) async {
      await tester.pumpWidget(hidden);
      final answer = recorder.pending = Completer<bool>();
      await tester.pump(const Duration(seconds: 1));
      await leave(tester);
      answer.complete(true);
      await tester.pump();
      expect(recorder.recording, isTrue);
    });

    testWidgets('un SDK en panne ne casse pas l\'écran', (tester) async {
      recorder.broken = true;
      await tester.pumpWidget(hidden);
      await leave(tester);
      expect(tester.takeException(), isNull);
    });
  });

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await settleBounded(tester);
    await tester.tap(target);
    await settleBounded(tester);
  }

  /// Choisit le Cameroun dans la liste, comme l'élève.
  Future<void> chooseCountry(WidgetTester tester, String button) async {
    await tap(tester, find.byKey(ValueKey(button)));
    expect(recorder.recording, isFalse, reason: 'la liste des pays');
    await tester.enterText(
        find.byKey(const ValueKey('country-picker-search')), 'CM');
    await settleBounded(tester);
    await tap(tester, find.byKey(const ValueKey('country-picker-CM')));
    expect(recorder.recording, isFalse, reason: 'le pays choisi');
  }

  testWidgets('le simulateur n\'est jamais enregistré', (tester) async {
    await seedKpbController();
    await pumpKpbScreen(tester,
        screen: const EligibilitySimulatorScreen(), viewport: _allOfIt);
    expect(recorder.recording, isFalse, reason: 'le formulaire');
    await chooseCountry(tester, 'eligibility_nationality');
    await tap(tester, find.text('Évaluer mon éligibilité'));
    expect(recorder.recording, isFalse, reason: 'les résultats');
    expect(recorder.resumed, 0);

    await leave(tester);
    expect(recorder.recording, isTrue);
  });

  Future<void> takeQuiz(WidgetTester tester, String countryId) async {
    final controller = await seedKpbController();
    controller.countries
      ..clear()
      ..add(_country(countryId));
    await pumpKpbScreen(tester,
        screen: EligibilityQuizScreen(countryId: countryId),
        viewport: _allOfIt);
    expect(recorder.recording, isTrue, reason: 'les questions du quiz');
    await tap(tester, find.text('Oui'));
    await tap(tester, find.byType(FilledButton));
  }

  testWidgets(
      'un quiz dont la destination refuse des visas n\'est plus '
      'enregistré dès le résultat', (tester) async {
    await takeQuiz(tester, 'gbr');
    expect(recorder.recording, isFalse, reason: 'le résultat');
    await chooseCountry(tester, 'quiz_visa_pick');
    expect(recorder.resumed, 0);

    await leave(tester);
    expect(recorder.recording, isTrue);
  });

  testWidgets('un quiz qui ne demande aucun pays reste enregistré',
      (tester) async {
    await takeQuiz(tester, 'mar');
    expect(find.byKey(const ValueKey('quiz_visa_pick')), findsNothing);
    expect(recorder.recording, isTrue);
  });

  // PostHog demande au téléphone s'il enregistre, puis attend l'image suivante. Quand
  // cette image est celle du résultat, il l'a déjà en main au moment de l'arrêt.
  testWidgets('une capture déjà lancée ne part pas', (tester) async {
    const channel = MethodChannel('posthog_flutter');
    final messenger = tester.binding.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    PosthogFlutterPlatformInterface.instance = _NoNative();
    UnrecordedScreen.recorder = const ScreenRecorder();

    Future<bool> leaks(Widget result) async {
      var sent = false;
      var asked = false;
      Completer<bool>? answer;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'sendFullSnapshot') sent = true;
        if (call.method != 'isSessionReplayActive') return null;
        asked = true;
        return answer == null ? true : await answer.future;
      });
      // Une image se fabrique hors du temps simulé du test. PostHog en veut une par
      // seconde, si l'écran a bougé.
      Future<void> until(bool Function() done, {int tries = 200}) async {
        for (var i = 0; i < tries && !done(); i++) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 20)));
          tester.binding.scheduleFrame();
          await tester.pump(const Duration(seconds: 1));
        }
      }

      await Posthog().setup(PostHogConfig('test')..sessionReplay = true);
      final shown = ValueNotifier<Widget>(const Placeholder());
      await tester.pumpWidget(PostHogWidget(
        child: ValueListenableBuilder<Widget>(
          valueListenable: shown,
          builder: (_, child, __) => child,
        ),
      ));
      await until(() => sent);
      expect(sent, isTrue, reason: 'l\'écran d\'avant est enregistré');

      answer = Completer<bool>();
      asked = false;
      await until(() => asked);
      expect(asked, isTrue, reason: 'une capture attend la réponse');
      answer.complete(true);
      await tester.idle();
      sent = false;
      shown.value = result;
      await tester.pump();
      await until(() => sent, tries: 25);
      await leave(tester);
      return sent;
    }

    const result = ColoredBox(color: Colors.red);
    expect(await leaks(result), isTrue, reason: 'sans protection, elle part');
    expect(await leaks(const UnrecordedScreen(child: result)), isFalse);
  });
}
