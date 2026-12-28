import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karatou/app/core/models/app_models.dart';
import 'package:karatou/app/core/repositories/app_api_client.dart';
import 'package:karatou/app/core/services/course_progress_store.dart';
import 'package:karatou/app/core/services/remote_feature_flags.dart';
import 'package:karatou/app/core/translations/app_translations_en.dart';
import 'package:karatou/app/core/translations/app_translations_fr.dart';
import 'package:karatou/app/features/courses/course_modules_screen.dart';
import 'package:karatou/app/features/courses/course_player_screen.dart';
import 'package:karatou/app/features/courses/course_quiz_screen.dart';
import 'dart:math';
import 'package:karatou/app/features/courses/courses_entry.dart';
import 'package:karatou/app/features/courses/courses_screen.dart';
import 'package:karatou/app/features/shell/kpb_tools_drawer.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../widget_test_helpers.dart';

class _MockApi extends Mock implements AppApiClient {}

class _FakeAudio implements CourseQuizAudio {
  final played = <String>[];
  @override
  Future<void> play(String url) async => played.add(url);
  @override
  Future<void> dispose() async {}
}

Map<String, dynamic> _question(String id, {String mode = 'context'}) => {
      'id': id,
      'mode': mode,
      'promptFr': 'Question $id',
      if (mode == 'audio-only') 'chinese': {'hanzi': '买', 'pinyin': 'mǎi'},
      'hidePinyin': mode == 'audio-only',
      if (mode == 'audio-only')
        'audio': {'slow': 'a' * 64, 'natural': 'b' * 64},
      'choices': [
        {'id': 'A', 'labelFr': 'faux'},
        {'id': 'B', 'labelFr': 'vrai'},
      ],
      'correctChoiceId': 'B',
      'explanationFr': 'Explication $id',
    };

Map<String, dynamic> _course(
  String slug,
  String state, {
  String access = 'free',
  int lessons = 62,
  String track = 'hsk',
}) =>
    {
      'id': 'id-$slug',
      'slug': slug,
      'track': track,
      'level': int.tryParse(slug.split('-').last),
      'access': access,
      'state': state,
      'title': {'fr': 'Titre $slug', 'en': 'Title $slug'},
      'description': {'fr': 'd', 'en': 'd'},
      'lessonCount': lessons,
      'totalDurationSeconds': 13200,
    };

CourseLesson _lesson(String slug, int order) => CourseLesson(
      id: slug,
      slug: slug,
      type: 'vocab',
      order: order,
      title: LocalizedText(fr: slug, en: slug),
      youtubeVideoId: 'abcdefghijk',
      durationSeconds: 200,
    );

LiveScholarshipModel _scholarship({
  String countryId = 'fra',
  String title = 'Bourse',
}) =>
    LiveScholarshipModel.fromJson({
      'id': 's1',
      'title': title,
      'countryId': countryId,
      'countryName': '',
    });

void main() {
  group('modèles', () {
    test('CourseSummary lit état, accès et durée', () {
      final c = CourseSummary.fromJson(
        _course('hsk-2', 'locked', access: 'granted'),
      );
      expect(c.state, CourseState.locked);
      expect(c.isReserved, isTrue);
      expect(c.level, 2);
      expect(CourseState.parse('n’importe quoi'), CourseState.comingSoon);
    });

    test('CourseDetail trie les leçons et écarte celles sans vidéo', () {
      final d = CourseDetail.fromJson({
        'course': _course('hsk-1', 'available'),
        'lessons': [
          {
            'slug': 'b',
            'order': 2,
            'youtubeVideoId': 'abcdefghijk',
            'title': {'fr': 'b', 'en': 'b'},
          },
          {
            'slug': 'x',
            'order': 1,
            'youtubeVideoId': '',
            'title': {'fr': 'x', 'en': 'x'},
          },
          {
            'slug': 'a',
            'order': 0,
            'youtubeVideoId': 'abcdefghijk',
            'title': {'fr': 'a', 'en': 'a'},
          },
        ],
      });
      expect(d.lessons.map((l) => l.slug), ['a', 'b']);
    });
  });

  group('quiz et parties', () {
    test(
      'une leçon lit sa partie et son quiz ; une question bancale est écartée',
      () {
        final l = CourseLesson.fromJson({
          'slug': 'l1',
          'youtubeVideoId': 'abcdefghijk',
          'part': {
            'index': 3,
            'title': {'fr': 'À la cantine', 'en': 'Canteen'},
          },
          'quiz': [
            _question('q1', mode: 'audio-only'),
            {..._question('q2'), 'correctChoiceId': 'Z'},
          ],
        });
        expect(l.partIndex, 3);
        expect(l.partTitle.fr, 'À la cantine');
        expect(l.quiz.map((q) => q.id), ['q1']);
        expect(l.quiz.single.isListening, isTrue);
        expect(l.quiz.single.audioSlow, 'a' * 64);
      },
    );

    test(
      'les leçons se regroupent en parties ; le quiz de partie est plafonné',
      () {
        CourseLesson lesson(String slug, int part, int questions) =>
            CourseLesson.fromJson({
              'slug': slug,
              'youtubeVideoId': 'abcdefghijk',
              'part': {
                'index': part,
                'title': {'fr': 'P$part', 'en': 'P$part'},
              },
              'quiz': [
                for (var i = 0; i < questions; i++) _question('$slug-q$i'),
              ],
            });
        final parts = CoursePart.group([
          lesson('a', 1, 3),
          lesson('b', 1, 3),
          lesson('c', 2, 3),
          lesson('d', 2, 3),
          lesson('e', 2, 3),
          lesson('f', 2, 3),
          lesson('g', 2, 3),
        ]);
        expect(parts.map((p) => p.index), [1, 2]);
        expect(parts.first.allQuestions, hasLength(6));
        expect(coursePartQuizQuestions(parts.first, Random(1)), hasLength(6));
        expect(
          coursePartQuizQuestions(parts.last, Random(1)),
          hasLength(maxPartQuizQuestions),
        );
      },
    );

    test('score en pourcentage', () {
      expect(courseQuizPercent(2, 3), 67);
      expect(courseQuizPercent(0, 0), 0);
    });

    test('meilleur score gardé, scores relus par cours', () async {
      SharedPreferences.setMockInitialValues({});
      final store = CourseProgressStore();
      expect(await store.recordQuizScore('hsk-1', 'part:1', 60), 60);
      expect(await store.recordQuizScore('hsk-1', 'part:1', 40), 60);
      expect(await store.recordQuizScore('hsk-1', 'part:1', 90), 90);
      await store.recordQuizScore('hsk-1', 'lesson:l1', 100);
      await store.recordQuizScore('hsk-2', 'part:1', 10);
      expect(await store.quizScores('hsk-1'), {'part:1': 90, 'lesson:l1': 100});
    });

    testWidgets(
      'déroulé : écoute sans phrase avant la réponse, correction, explication, score',
      (tester) async {
        tester.view.physicalSize = const Size(800, 2000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final audio = _FakeAudio();
        int? finished;
        final questions = [
          CourseQuizQuestion.fromJson(_question('q1', mode: 'audio-only')),
          CourseQuizQuestion.fromJson(_question('q2')),
        ];
        await tester.pumpWidget(
          MaterialApp(
            home: CourseQuizScreen(
              title: 'Quiz',
              questions: questions,
              audio: audio,
              onFinished: (p) => finished = p,
            ),
          ),
        );

        // Question d'écoute : la phrase est cachée tant qu'on n'a pas répondu.
        expect(find.text('买'), findsNothing);
        await tester.tap(find.byKey(const ValueKey('quiz-play-natural')));
        await tester.tap(find.byKey(const ValueKey('quiz-play-slow')));
        await tester.pump();
        expect(audio.played, [
          courseMediaUrl('b' * 64),
          courseMediaUrl('a' * 64),
        ]);

        await tester.tap(find.byKey(const ValueKey('quiz-choice-B')));
        await tester.pump();
        expect(find.text('买'), findsOneWidget);
        expect(find.text('mǎi'), findsOneWidget);
        expect(find.text('Explication q1'), findsOneWidget);
        // Une seule réponse par question : un second choix ne change rien.
        await tester.tap(
          find.byKey(const ValueKey('quiz-choice-A')),
          warnIfMissed: false,
        );
        await tester.pump();

        await tester.ensureVisible(find.byKey(const ValueKey('quiz-next')));
        await tester.tap(find.byKey(const ValueKey('quiz-next')));
        await tester.pump();
        await tester.ensureVisible(find.byKey(const ValueKey('quiz-choice-A')));
        await tester.tap(find.byKey(const ValueKey('quiz-choice-A')));
        await tester.pump();
        await tester.ensureVisible(find.byKey(const ValueKey('quiz-next')));
        await tester.tap(find.byKey(const ValueKey('quiz-next')));
        await tester.pump();

        expect(finished, 50);
        expect(find.text('50 %'), findsOneWidget);
      },
    );
  });

  test(
    'reprise : dernière leçon ouverte, sinon première non vue, sinon la première',
    () {
      final lessons = [_lesson('a', 0), _lesson('b', 1), _lesson('c', 2)];
      expect(courseResumeIndex(lessons, {}, 'c'), 2);
      expect(courseResumeIndex(lessons, {'a'}, 'disparue'), 1);
      expect(courseResumeIndex(lessons, {'a', 'b', 'c'}, null), 0);
      expect(courseResumeIndex(const [], {}, null), 0);
    },
  );

  test('module choisi : sa dernière leçon ouverte, sinon sa première non vue',
      () {
    CourseLesson inPart(String slug, int part) => CourseLesson.fromJson({
          'slug': slug,
          'youtubeVideoId': 'abcdefghijk',
          'part': {'index': part},
        });
    final lessons = [
      inPart('a', 1),
      inPart('b', 1),
      inPart('c', 2),
      inPart('d', 2),
    ];
    expect(courseResumeIndex(lessons, {}, 'a', part: 2), 2);
    expect(courseResumeIndex(lessons, {'c'}, 'a', part: 2), 3);
    expect(courseResumeIndex(lessons, {}, 'd', part: 2), 3);
    // Module disparu du serveur : la règle du cours entier.
    expect(courseResumeIndex(lessons, {}, 'b', part: 9), 1);
  });

  test('carte HSK : bourses en Chine et bourses CSC seulement', () {
    expect(
      CoursesEntry.scholarshipNeedsHsk(_scholarship(countryId: 'chn')),
      isTrue,
    );
    expect(
      CoursesEntry.scholarshipNeedsHsk(
        _scholarship(title: 'Bourse CSC 2027 — Licence'),
      ),
      isTrue,
    );
    expect(
      CoursesEntry.scholarshipNeedsHsk(
        _scholarship(title: 'Chinese Government Scholarship'),
      ),
      isTrue,
    );
    expect(CoursesEntry.scholarshipNeedsHsk(_scholarship()), isFalse);
    // « CSC » doit être un mot : pas un fragment d'un autre.
    expect(
      CoursesEntry.scholarshipNeedsHsk(_scholarship(title: 'Bourse DCSCX')),
      isFalse,
    );
  });

  test('leçon « vue » à 90 % ou à la fin, pas avant', () {
    const d = Duration(minutes: 5);
    bool w(int s, {bool ended = false}) => courseLessonWatched(
          position: Duration(seconds: s),
          duration: d,
          ended: ended,
        );
    expect(w(269), isFalse);
    expect(w(270), isTrue);
    expect(w(10, ended: true), isTrue);
    expect(
      courseLessonWatched(
        position: Duration.zero,
        duration: Duration.zero,
        ended: false,
      ),
      isFalse,
    );
  });

  test('durée lisible', () {
    expect(formatCourseDuration(13200), '3 h 40');
    expect(formatCourseDuration(2700), '45 min');
  });

  test('chaque clé « courses_ » existe en français et en anglais', () {
    // Clés réellement traduites : `'clé'.tr`, `'clé'.trParams` ou passées
    // en `…Key: 'clé'` (mur invité, tiroir). Pas les valeurs `source:`.
    final used = RegExp(
      r"'((?:courses|tools)_[a-z_]+)'(?=\s*\.tr)|Key:\s*'((?:courses|tools)_courses[a-z_]*|courses_[a-z_]+)'",
    );
    final keys = <String>{};
    for (final f in [
      'lib/app/features/courses/courses_screen.dart',
      'lib/app/features/courses/course_modules_screen.dart',
      'lib/app/features/courses/course_player_screen.dart',
      'lib/app/features/courses/hsk_course_card.dart',
      'lib/app/features/courses/course_quiz_screen.dart',
      'lib/app/features/shell/kpb_tools_drawer.dart',
    ]) {
      keys.addAll(
        used
            .allMatches(File(f).readAsStringSync())
            .map((m) => (m.group(1) ?? m.group(2))!),
      );
    }
    expect(keys.length, greaterThan(20));
    for (final key in keys) {
      expect(
        appTranslationsFr.containsKey(key),
        isTrue,
        reason: 'FR manque $key',
      );
      expect(
        appTranslationsEn.containsKey(key),
        isTrue,
        reason: 'EN manque $key',
      );
    }
  });

  test('progression locale : vues cumulées, dernière leçon', () async {
    SharedPreferences.setMockInitialValues({});
    final store = CourseProgressStore();
    await store.markSeen('hsk-1', 'l1');
    await store.markSeen('hsk-1', 'l1');
    await store.markSeen('hsk-1', 'l2');
    await store.setLastLesson('hsk-1', 'l2');
    expect(await store.seenLessons('hsk-1'), {'l1', 'l2'});
    expect(await store.lastLesson('hsk-1'), 'l2');
    expect(await store.seenLessons('hsk-2'), isEmpty);
  });

  group('interrupteur serveur', () {
    tearDown(RemoteFeatureFlags.resetForTest);

    Future<void> serve(Map<String, dynamic> features) async {
      final api = _MockApi();
      when(
        api.getAppConfig,
      ).thenAnswer((_) async => {'minVersion': '0.0.0', 'features': features});
      await RemoteFeatureFlags.instance.refresh(api);
    }

    bool drawerHasCourses() =>
        KpbToolsDrawer.toolsForTest.any((t) => t.labelKey == 'tools_courses');

    test('fermé par défaut : ni entrée Outils, ni carte', () async {
      await serve({});
      expect(CoursesEntry.isVisible, isFalse);
      expect(drawerHasCourses(), isFalse);
    });

    test('ouvert par le serveur : l’entrée Outils apparaît', () async {
      await serve({'courses': true});
      expect(CoursesEntry.isVisible, isTrue);
      expect(drawerHasCourses(), isTrue);
    });
  });

  group('écran Cours', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));
    tearDown(resetGetxSingleton);

    CourseSummary titled(
      String slug,
      String state,
      String fr, {
      String track = 'hsk',
      String access = 'free',
    }) =>
        CourseSummary.fromJson({
          ..._course(slug, state, track: track, access: access),
          'title': {'fr': fr, 'en': fr},
        });

    List<CourseSummary> catalogue() => [
          // Le serveur trie par famille (ordre alphabétique : csca < hsk).
          titled('csca-maths', 'locked', 'Test CSCA — Mathématiques',
              track: 'csca', access: 'granted'),
          titled('csca-chimie', 'locked', 'Test CSCA — Chimie',
              track: 'csca', access: 'granted'),
          titled('hsk-1', 'available', 'HSK 1 — Bases'),
          titled('hsk-2', 'locked', 'HSK 2 — Vie quotidienne',
              access: 'granted'),
          titled('hsk-3', 'comingSoon', 'HSK 3 — Académique',
              access: 'granted'),
        ];

    testWidgets(
        'accueil des cours : une carte par type, HSK en tête, '
        'aucun cours à ce niveau', (tester) async {
      final api = _MockApi();
      when(api.listCourses).thenAnswer((_) async => catalogue());
      await pumpTestApp(tester, child: CoursesScreen(apiClient: api));

      final hsk = find.byKey(const ValueKey('course-track-hsk'));
      final csca = find.byKey(const ValueKey('course-track-csca'));
      expect(hsk, findsOneWidget);
      expect(csca, findsOneWidget);
      expect(tester.getTopLeft(hsk).dy, lessThan(tester.getTopLeft(csca).dy));
      expect(find.byKey(const ValueKey('course-card-hsk-1')), findsNothing);
    });

    testWidgets('ouvrir un type : ses cours seulement, sans second appel', (
      tester,
    ) async {
      final api = _MockApi();
      when(api.listCourses).thenAnswer((_) async => catalogue());
      await pumpTestApp(tester, child: CoursesScreen(apiClient: api));
      await tester.tap(find.byKey(const ValueKey('course-track-csca')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('course-card-csca-maths')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('course-card-hsk-1')), findsNothing);
      // « Test CSCA » est déjà le titre de la page : la matière suffit.
      expect(find.text('Mathématiques'), findsOneWidget);
      expect(find.text('courses_csca_intro'), findsOneWidget);
      verify(api.listCourses).called(1);
    });

    testWidgets(
        'page HSK : gratuit, réservé et bientôt se distinguent ; '
        'l’explication du réservé vient à l’appui', (tester) async {
      final api = _MockApi();
      when(api.listCourses).thenAnswer((_) async => catalogue());
      await pumpTestApp(
        tester,
        child: CoursesScreen(apiClient: api, track: 'hsk'),
      );

      expect(find.text('HSK 1'), findsOneWidget);
      expect(find.text('Bases'), findsOneWidget);
      expect(find.text('courses_goal_body'), findsOneWidget);
      expect(find.text('courses_badge_free'), findsOneWidget);
      expect(find.text('courses_badge_locked'), findsOneWidget);
      expect(find.text('courses_badge_coming_soon'), findsOneWidget);
      expect(find.text('courses_locked_body'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('course-card-hsk-2')));
      await tester.pumpAndSettle();
      expect(find.text('courses_locked_body'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('course-locked-contact')),
        findsOneWidget,
      );
    });

    test('groupCoursesByTrack : HSK, CSCA, puis les autres', () {
      final groups = groupCoursesByTrack([
        CourseSummary.fromJson(_course('z-1', 'available', track: 'zeta')),
        CourseSummary.fromJson(
          _course('csca-maths', 'available', track: 'csca'),
        ),
        CourseSummary.fromJson(_course('hsk-2', 'available')),
        CourseSummary.fromJson(_course('hsk-1', 'available')),
      ]);
      expect(groups.map((g) => g.track), ['hsk', 'csca', 'zeta']);
      // L'ordre du serveur est gardé dans une famille.
      expect(groups.first.courses.map((c) => c.slug), ['hsk-2', 'hsk-1']);
    });

    test('une famille inconnue de l’app prend le rang servi par le serveur',
        () {
      final groups = groupCoursesByTrack([
        CourseSummary.fromJson(
          _course('z-1', 'available', track: 'zeta')..['trackRank'] = 1,
        ),
        CourseSummary.fromJson(
          _course('anglais-1', 'available', track: 'english')
            ..['trackRank'] = 2,
        ),
        CourseSummary.fromJson(_course('hsk-1', 'available')),
      ]);
      expect(groups.map((g) => g.track), ['hsk', 'zeta', 'english']);
    });

    test('titres et libellés : ceux de l’app, sinon ceux du serveur', () {
      expect(courseTrackTitle('hsk', served: 'X'), 'courses_section_hsk');
      expect(courseTrackTitle('english'), 'courses_section_english');
      expect(courseTrackTitle('espagnol', served: 'Espagnol'), 'Espagnol');
      expect(courseTrackTitle('espagnol'), 'courses_section_other');
      expect(courseTrackIntro('csca'), 'courses_csca_intro');
      expect(courseTrackIntro('english', served: 'Intro'), 'Intro');
      expect(courseTrackIntro('hsk'), isNull);

      expect(courseLessonTypeLabel('vocab', served: 'X'), 'courses_type_vocab');
      expect(courseLessonTypeLabel('listening', served: 'Écoute'), 'Écoute');
      expect(courseLessonTypeLabel('listening'), 'courses_type_lesson');
      expect(courseLessonTypeLabel('listening', served: ' '),
          'courses_type_lesson');
    });

    test('modèle : champs servis lus, absents tolérés (ancien serveur)', () {
      final old = CourseSummary.fromJson(_course('hsk-1', 'available'));
      expect(old.trackTitle, isNull);
      expect(old.trackRank, isNull);
      expect(old.pendingLessonCount, 0);
      final recent = CourseSummary.fromJson(
        _course('anglais-1', 'available', track: 'english')
          ..addAll({
            'trackTitle': {'fr': 'Anglais', 'en': 'English'},
            'trackIntro': {'fr': '', 'en': ''},
            'trackRank': 2,
            'pendingLessonCount': 4,
          }),
      );
      expect(recent.trackTitle?.fr, 'Anglais');
      expect(recent.trackIntro, isNull);
      expect(recent.trackRank, 2);
      expect(recent.pendingLessonCount, 4);
      final lesson = CourseLesson.fromJson({
        'id': 'l',
        'slug': 'l',
        'type': 'listening',
        'typeLabel': {'fr': 'Écoute', 'en': 'Listening'},
        'youtubeVideoId': 'abcdefghijk',
      });
      expect(lesson.typeLabel?.en, 'Listening');
      expect(CourseLesson.fromJson({'id': 'l'}).typeLabel, isNull);
    });

    testWidgets('famille servie par le serveur et leçons à venir : affichées', (
      tester,
    ) async {
      final api = _MockApi();
      when(api.listCourses).thenAnswer(
        (_) async => [
          CourseSummary.fromJson(_course('hsk-1', 'available')),
          CourseSummary.fromJson(
            _course('espagnol-1', 'available', track: 'espagnol', lessons: 3)
              ..addAll({
                'trackTitle': {'fr': 'Espagnol', 'en': 'Spanish'},
                'trackIntro': {'fr': 'Bientôt complet.', 'en': 'Soon.'},
                'trackRank': 5,
                'pendingLessonCount': 7,
              }),
          ),
        ],
      );
      await pumpTestApp(tester, child: CoursesScreen(apiClient: api));

      expect(find.text('Espagnol'), findsOneWidget);
      expect(find.text('Bientôt complet.'), findsOneWidget);
      expect(find.text('courses_section_other'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('course-track-espagnol')));
      await tester.pumpAndSettle();
      final facts = tester.widget<Text>(
        find.byKey(const ValueKey('course-facts-espagnol-1')),
      );
      expect(facts.data, contains('courses_pending_lessons'));
    });

    testWidgets(
        'ouvrir un cours : ses modules, sans vidéo ; avancement lisible',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'course_progress.hsk-1.seen': ['a'],
        'course_progress.hsk-1.last': 'a',
        'course_progress.hsk-1.quiz.part:2': 90,
      });
      final api = _MockApi();
      Map<String, dynamic> lesson(String slug, int order, int part) => {
            'slug': slug,
            'order': order,
            'youtubeVideoId': 'abcdefghijk',
            'title': {'fr': slug, 'en': slug},
            'part': {
              'index': part,
              'title': {'fr': 'Module n$part', 'en': 'Module n$part'},
            },
          };
      when(() => api.getCourse('hsk-1')).thenAnswer(
        (_) async => CourseDetail.fromJson({
          'course': _course('hsk-1', 'available'),
          'lessons': [lesson('a', 0, 1), lesson('b', 1, 1), lesson('c', 2, 2)],
        }),
      );
      await pumpTestApp(
        tester,
        child: CourseModulesScreen(
          courseSlug: 'hsk-1',
          title: 'HSK 1',
          apiClient: api,
        ),
      );

      expect(find.text('HSK 1'), findsOneWidget);
      expect(find.byKey(const ValueKey('course-module-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('course-module-2')), findsOneWidget);
      expect(find.byType(CoursePlayerScreen), findsNothing);
      expect(find.text('courses_resume'), findsOneWidget);
      // Le module 2 est validé par son quiz, le 1 est en cours.
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('serveur sans les routes (404) : état vide, pas une erreur', (
      tester,
    ) async {
      final api = _MockApi();
      when(api.listCourses).thenAnswer((_) async => const <CourseSummary>[]);
      await pumpTestApp(tester, child: CoursesScreen(apiClient: api));
      expect(find.text('courses_empty'), findsOneWidget);
    });
  });
}
