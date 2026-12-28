import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

import '../../core/controllers/app_controller.dart';
import '../../core/models/app_models.dart';
import '../../core/repositories/app_api_client.dart';
import '../../core/services/analytics_service.dart';
import '../../core/services/course_progress_store.dart';
import '../../core/services/store_review_service.dart';
import '../../core/ui/app_tokens.dart';
import '../../core/ui/components/kpb_error_state.dart';
import '../../core/ui/kpb_theme_ext.dart';
import '../../core/utils/external_link.dart';
import 'course_quiz_screen.dart';

/// Libellé d'un type de leçon du manifest (vocab, grammar, dialogue, exam).
/// Libellé d'un type de leçon : celui de l'app pour les types qu'elle
/// connaît, sinon celui que sert le serveur ([served], déjà dans la langue
/// de l'élève), sinon « Leçon ».
String courseLessonTypeLabel(String type, {String? served}) => switch (type) {
      'vocab' => 'courses_type_vocab'.tr,
      'grammar' => 'courses_type_grammar'.tr,
      'dialogue' => 'courses_type_dialogue'.tr,
      'exam' || 'method' => 'courses_type_exam'.tr,
      'mock_exam' => 'courses_type_mock_exam'.tr,
      _ => (served != null && served.trim().isNotEmpty)
          ? served
          : 'courses_type_lesson'.tr,
    };

/// Une leçon compte comme « vue » à 90 % de sa vidéo, ou à la fin.
bool courseLessonWatched({
  required Duration position,
  required Duration duration,
  required bool ended,
}) =>
    ended ||
    (duration.inMilliseconds > 0 &&
        position.inMilliseconds >= duration.inMilliseconds * 0.9);

/// La leçon par laquelle reprendre : la dernière ouverte si elle existe
/// encore, sinon la première non vue, sinon la première. Avec [part], la même
/// règle à l'intérieur de ce module.
int courseResumeIndex(
  List<CourseLesson> lessons,
  Set<String> seen,
  String? lastSlug, {
  int? part,
}) {
  if (lessons.isEmpty) return 0;
  if (part != null) {
    final inPart = [
      for (final l in lessons)
        if (l.partIndex == part) l,
    ];
    if (inPart.isNotEmpty) {
      return lessons.indexOf(
        inPart[courseResumeIndex(inPart, seen, lastSlug)],
      );
    }
  }
  final last = lessons.indexWhere((l) => l.slug == lastSlug);
  if (last >= 0) return last;
  final firstUnseen = lessons.indexWhere((l) => !seen.contains(l.slug));
  return firstUnseen >= 0 ? firstUnseen : 0;
}

/// Un cours : la vidéo en haut (lue dans l'app, jamais en lecture
/// automatique — la data est chère pour notre public), la leçon en cours,
/// « Leçon suivante », puis les modules du cours. Un module se déplie d'un
/// appui ; seul celui de la leçon en cours est ouvert à l'arrivée. Une coche
/// marque les leçons déjà vues. Une leçon est « vue » à 90 % de la vidéo.
class CoursePlayerScreen extends StatefulWidget {
  const CoursePlayerScreen({
    super.key,
    required this.courseSlug,
    this.title,
    this.initialDetail,
    this.initialPart,
    this.apiClient,
    this.progressStore,
  });

  final String courseSlug;

  /// Titre court du cours ; à défaut, celui du serveur.
  final String? title;

  /// Cours déjà chargé par la page des modules : pas de second appel réseau.
  final CourseDetail? initialDetail;

  /// Module choisi ; à défaut, on reprend là où l'élève s'est arrêté.
  final int? initialPart;
  final AppApiClient? apiClient;
  final CourseProgressStore? progressStore;

  @override
  State<CoursePlayerScreen> createState() => _CoursePlayerScreenState();
}

class _CoursePlayerScreenState extends State<CoursePlayerScreen> {
  late final AppApiClient _api = widget.apiClient ?? AppApiClient();
  late final CourseProgressStore _progress =
      widget.progressStore ?? CourseProgressStore();

  CourseDetail? _detail;
  Set<String> _seen = <String>{};
  int _index = 0;
  bool _loading = true;
  bool _failed = false;
  YoutubePlayerController? _yt;
  bool _currentMarked = false;
  Map<String, int> _scores = <String, int>{};

  /// Modules dépliés dans la liste.
  final Set<int> _openParts = <int>{};

  /// Leçons dont le quiz a déjà été proposé à la fin de la vidéo (une fois).
  final Set<String> _quizOffered = <String>{};

  List<CourseLesson> get _lessons => _detail?.lessons ?? const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final detail =
          widget.initialDetail ?? await _api.getCourse(widget.courseSlug);
      final seen = await _progress.seenLessons(widget.courseSlug);
      final last = await _progress.lastLesson(widget.courseSlug);
      final scores = await _progress.quizScores(widget.courseSlug);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _seen = seen;
        _scores = scores;
        _index = courseResumeIndex(
          detail.lessons,
          seen,
          last,
          part: widget.initialPart,
        );
        _loading = false;
      });
      if (detail.lessons.isNotEmpty) _play(_index, initial: true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  void _play(int index, {bool initial = false}) {
    final lesson = _lessons[index];
    _openParts.add(lesson.partIndex);
    _currentMarked = _seen.contains(lesson.slug);
    // Un lecteur NEUF par leçon. `controller.load()` ne remplace pas la vidéo
    // tant que la lecture n'a jamais démarré : l'écran montrait encore la
    // vidéo de la leçon précédente sous le titre de la nouvelle (vu en
    // simulateur le 28/11/2026). Sans lecture automatique : data chère.
    final previous = _yt;
    previous?.removeListener(_onPlayerTick);
    final next = YoutubePlayerController(
      initialVideoId: lesson.youtubeVideoId,
      flags: const YoutubePlayerFlags(autoPlay: false, mute: false),
    )..addListener(_onPlayerTick);
    if (initial) {
      _yt = next;
    } else {
      setState(() {
        _yt = next;
        _index = index;
      });
    }
    if (previous != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
    }
    _progress.setLastLesson(widget.courseSlug, lesson.slug);
    AnalyticsService.instance.logCourseLessonStarted(
      courseSlug: widget.courseSlug,
      lessonSlug: lesson.slug,
    );
  }

  void _onPlayerTick() {
    final yt = _yt;
    if (yt == null || _currentMarked || _lessons.isEmpty) return;
    final value = yt.value;
    final done = courseLessonWatched(
      position: value.position,
      duration: value.metaData.duration,
      ended: value.playerState == PlayerState.ended,
    );
    if (!done) return;
    _currentMarked = true;
    final lesson = _lessons[_index];
    _progress.markSeen(widget.courseSlug, lesson.slug);
    AnalyticsService.instance.logCourseLessonCompleted(
      courseSlug: widget.courseSlug,
      lessonSlug: lesson.slug,
    );
    if (!mounted) return;
    setState(() => _seen = {..._seen, lesson.slug});
    if (lesson.quiz.isNotEmpty && _quizOffered.add(lesson.slug)) {
      unawaited(_offerLessonQuiz(lesson));
    }
  }

  /// Fin de vidéo : « Petit quiz ? » — jamais imposé, l'élève peut passer.
  Future<void> _offerLessonQuiz(CourseLesson lesson) async {
    final controller = Get.find<AppController>();
    final start = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            KpbSpacing.pagePad,
            0,
            KpbSpacing.pagePad,
            KpbSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.quiz_outlined,
                size: 40,
                color: KpbColors.actionPrimary,
              ),
              const SizedBox(height: KpbSpacing.sm),
              Text(
                'courses_quiz_offer_title'.tr,
                textAlign: TextAlign.center,
                style: KpbTextStyles.title.copyWith(
                  color: context.kpb.textPrimary,
                ),
              ),
              const SizedBox(height: KpbSpacing.xs),
              Text(
                'courses_quiz_offer_body'.trParams({
                  'count': '${lesson.quiz.length}',
                  'lesson': controller.resolve(lesson.title),
                }),
                textAlign: TextAlign.center,
                style: KpbTextStyles.body.copyWith(
                  color: context.kpb.textSecondary,
                ),
              ),
              const SizedBox(height: KpbSpacing.md),
              FilledButton(
                key: const ValueKey<String>('quiz-offer-start'),
                onPressed: () => Navigator.of(context).pop(true),
                child: Text('courses_quiz_offer_start'.tr),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text('courses_quiz_offer_later'.tr),
              ),
            ],
          ),
        ),
      ),
    );
    if (start == true && mounted) await _openLessonQuiz(lesson);
  }

  Future<void> _openQuiz({
    required String key,
    required String title,
    required List<CourseQuizQuestion> questions,
  }) async {
    if (questions.isEmpty) return;
    _yt?.pause();
    var passed = false;
    await Get.to<int>(
      () => CourseQuizScreen(
        title: title,
        questions: questions,
        onFinished: (percent) async {
          passed = percent >= coursePassPercent;
          final best = await _progress.recordQuizScore(
            widget.courseSlug,
            key,
            percent,
          );
          unawaited(
            AnalyticsService.instance.logCourseQuizCompleted(
              courseSlug: widget.courseSlug,
              quizKey: key,
              percent: percent,
            ),
          );
          if (mounted) setState(() => _scores = {..._scores, key: best});
        },
      ),
    );
    // Un module validé est une réussite : le bon moment pour une note.
    if (passed && key.startsWith('part:')) {
      unawaited(StoreReviewService.maybeAsk());
    }
  }

  Future<void> _openLessonQuiz(CourseLesson lesson) => _openQuiz(
        key: 'lesson:${lesson.slug}',
        title: 'courses_quiz_lesson_title'.tr,
        questions: lesson.quiz,
      );

  /// Quiz de partie : les questions de toutes ses leçons, mélangées, au plus
  /// [maxPartQuizQuestions].
  Future<void> _openPartQuiz(CoursePart part) => _openQuiz(
        key: 'part:${part.index}',
        title: 'courses_quiz_part_title'.trParams({'part': '${part.index}'}),
        questions: coursePartQuizQuestions(part, Random()),
      );

  @override
  void dispose() {
    _yt?.removeListener(_onPlayerTick);
    _yt?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    final title = widget.title ??
        (_detail == null ? '' : controller.resolve(_detail!.course.title));
    final yt = _yt;
    if (_loading || _failed || yt == null) {
      return Scaffold(
        backgroundColor: context.kpb.pageBg,
        appBar: AppBar(title: Text(title)),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _failed
                ? KpbErrorState(title: 'courses_load_error'.tr, onRetry: _load)
                : Center(
                    child: Padding(
                      padding: const EdgeInsets.all(KpbSpacing.pagePad),
                      child: Text(
                        _detail?.course.state == CourseState.locked
                            ? 'courses_locked_body'.tr
                            : 'courses_coming_soon_body'.tr,
                        textAlign: TextAlign.center,
                        style: KpbTextStyles.body.copyWith(
                          color: context.kpb.textSecondary,
                        ),
                      ),
                    ),
                  ),
      );
    }

    final lesson = _lessons[_index];
    final hasNext = _index < _lessons.length - 1;
    return YoutubePlayerBuilder(
      player: YoutubePlayer(
        // Clé = la vidéo : changer de leçon reconstruit le lecteur.
        key: ValueKey<String>('course-video-${lesson.youtubeVideoId}'),
        controller: yt,
        showVideoProgressIndicator: true,
        progressIndicatorColor: KpbColors.actionPrimary,
      ),
      builder: (context, player) => Scaffold(
        backgroundColor: context.kpb.pageBg,
        appBar: AppBar(
          title: Text(title),
          actions: [
            if (_detail?.course.guideMediaId != null)
              IconButton(
                key: const ValueKey<String>('course-guide-pdf'),
                tooltip: 'courses_guide_pdf'.tr,
                icon: const Icon(Icons.picture_as_pdf_outlined),
                onPressed: () => kpbOpenExternalUrl(
                  Uri.parse(courseMediaUrl(_detail!.course.guideMediaId!)),
                ),
              ),
          ],
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ColoredBox(
              color: Colors.black,
              child: AspectRatio(aspectRatio: 16 / 9, child: player),
            ),
            Container(
              color: context.kpb.surfaceBg,
              padding: const EdgeInsets.all(KpbSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    // Le numéro des vidéos (« Leçon 02 ») : le cours part de 00.
                    'courses_lesson_position'.trParams({
                      'number': lesson.order.toString().padLeft(2, '0'),
                      'current': '${_index + 1}',
                      'total': '${_lessons.length}',
                    }),
                    style: KpbTextStyles.caption.copyWith(
                      color: context.kpb.textMuted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    controller.resolve(lesson.title),
                    style: KpbTextStyles.titleLg.copyWith(
                      color: context.kpb.textPrimary,
                    ),
                  ),
                  const SizedBox(height: KpbSpacing.sm),
                  Row(
                    spacing: KpbSpacing.sm,
                    children: [
                      if (lesson.quiz.isNotEmpty)
                        Expanded(
                            flex: 2,
                            child: OutlinedButton.icon(
                              key: const ValueKey<String>('course-lesson-quiz'),
                              onPressed: () => _openLessonQuiz(lesson),
                              icon: const Icon(Icons.quiz_outlined),
                              label: Text(
                                _quizLabel(
                                  'courses_quiz_lesson_button'.trParams({
                                    'count': '${lesson.quiz.length}',
                                  }),
                                  _scores['lesson:${lesson.slug}'],
                                ),
                              ),
                            )),
                      if (hasNext)
                        Expanded(
                            flex: 3,
                            child: FilledButton.icon(
                              key: const ValueKey<String>('course-next-lesson'),
                              onPressed: () => _play(_index + 1),
                              icon: const Icon(Icons.skip_next_rounded),
                              label: Text('courses_next_lesson'.tr),
                            )),
                    ],
                  ),
                ],
              ),
            ),
            Divider(color: context.kpb.gray100, height: 1),
            Expanded(
              child: ListView(
                children: [
                  for (final part in CoursePart.group(_lessons)) ...[
                    if (part.index > 0) _partHeader(context, part),
                    if (part.index <= 0 || _openParts.contains(part.index))
                      for (final l in part.lessons)
                        _lessonTile(context, controller, l),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _quizLabel(String base, int? best) =>
      best == null ? base : '$base · $best %';

  Widget _partHeader(BuildContext context, CoursePart part) {
    final controller = Get.find<AppController>();
    final seen = part.lessons.where((l) => _seen.contains(l.slug)).length;
    final best = _scores['part:${part.index}'];
    final passed = best != null && best >= coursePassPercent;
    final open = _openParts.contains(part.index);
    return Material(
      color: context.kpb.mutedBg,
      shape: Border(bottom: BorderSide(color: context.kpb.gray100)),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              expanded: open,
              child: InkWell(
                key: ValueKey<String>('course-part-${part.index}'),
                onTap: () => setState(() {
                  if (!_openParts.remove(part.index)) {
                    _openParts.add(part.index);
                  }
                }),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    KpbSpacing.sm,
                    KpbSpacing.sm,
                    KpbSpacing.xs,
                    KpbSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        open
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        color: context.kpb.textMuted,
                      ),
                      const SizedBox(width: KpbSpacing.xs),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'courses_part_title'.trParams({
                                'part': '${part.index}',
                                'title': controller.resolve(part.title),
                              }),
                              style: KpbTextStyles.titleSm.copyWith(
                                color: context.kpb.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'courses_part_progress'.trParams({
                                'seen': '$seen',
                                'total': '${part.lessons.length}',
                              }),
                              style: KpbTextStyles.caption.copyWith(
                                color: context.kpb.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (part.allQuestions.isNotEmpty)
            TextButton.icon(
              key: ValueKey<String>('course-part-quiz-${part.index}'),
              onPressed: () => _openPartQuiz(part),
              icon: Icon(
                passed ? Icons.verified_rounded : Icons.quiz_outlined,
                color: passed ? KpbColors.success : KpbColors.actionPrimary,
              ),
              label: Text(
                best == null
                    ? 'courses_part_quiz'.tr
                    : passed
                        ? 'courses_part_passed'.trParams({'score': '$best'})
                        : 'courses_part_quiz_score'
                            .trParams({'score': '$best'}),
              ),
            ),
        ],
      ),
    );
  }

  Widget _lessonTile(
    BuildContext context,
    AppController controller,
    CourseLesson l,
  ) {
    final i = _lessons.indexOf(l);
    final current = i == _index;
    final seen = _seen.contains(l.slug);
    final best = _scores['lesson:${l.slug}'];
    return ListTile(
      key: ValueKey<String>('course-lesson-${l.slug}'),
      selected: current,
      selectedTileColor: KpbColors.actionPrimary.withValues(alpha: 0.06),
      onTap: current ? null : () => _play(i),
      leading: Icon(
        current
            ? Icons.play_circle_fill_rounded
            : seen
                ? Icons.check_circle_rounded
                : Icons.circle_outlined,
        color: current
            ? KpbColors.actionPrimary
            : seen
                ? KpbColors.success
                : context.kpb.gray300,
      ),
      title: Text(
        '${l.order.toString().padLeft(2, '0')} · ${controller.resolve(l.title)}',
        style: KpbTextStyles.body.copyWith(
          color: current ? KpbColors.actionPrimary : context.kpb.textPrimary,
          fontWeight: current ? FontWeight.w700 : null,
        ),
      ),
      subtitle: Text(
        [
          courseLessonTypeLabel(
            l.type,
            served:
                l.typeLabel == null ? null : controller.resolve(l.typeLabel!),
          ),
          '${(l.durationSeconds / 60).ceil()} min',
          if (best != null)
            'courses_lesson_quiz_score'.trParams({'score': '$best'}),
        ].join(' · '),
        style: KpbTextStyles.caption.copyWith(color: context.kpb.textMuted),
      ),
    );
  }
}

/// Au plus tant de questions dans un quiz de partie.
const maxPartQuizQuestions = 12;

/// Les questions d'un quiz de partie : celles de ses leçons, mélangées.
List<CourseQuizQuestion> coursePartQuizQuestions(
  CoursePart part,
  Random random,
) {
  final questions = [...part.allQuestions]..shuffle(random);
  return questions.take(maxPartQuizQuestions).toList(growable: false);
}
