import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

import '../../core/controllers/app_controller.dart';
import '../../core/models/app_models.dart';
import '../../core/repositories/app_api_client.dart';
import '../../core/services/analytics_service.dart';
import '../../core/services/course_progress_store.dart';
import '../../core/ui/app_tokens.dart';
import '../../core/ui/components/kpb_error_state.dart';
import '../../core/ui/kpb_theme_ext.dart';

/// Libellé d'un type de leçon du manifest (vocab, grammar, dialogue, exam).
String courseLessonTypeLabel(String type) => switch (type) {
      'vocab' => 'courses_type_vocab'.tr,
      'grammar' => 'courses_type_grammar'.tr,
      'dialogue' => 'courses_type_dialogue'.tr,
      'exam' || 'method' => 'courses_type_exam'.tr,
      _ => 'courses_type_lesson'.tr,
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
/// encore, sinon la première non vue, sinon la première.
int courseResumeIndex(
  List<CourseLesson> lessons,
  Set<String> seen,
  String? lastSlug,
) {
  if (lessons.isEmpty) return 0;
  final last = lessons.indexWhere((l) => l.slug == lastSlug);
  if (last >= 0) return last;
  final firstUnseen = lessons.indexWhere((l) => !seen.contains(l.slug));
  return firstUnseen >= 0 ? firstUnseen : 0;
}

/// Un cours : la vidéo en haut (lue dans l'app, jamais en lecture
/// automatique — la data est chère pour notre public), la leçon en cours,
/// « Leçon suivante », puis la liste des leçons dans l'ordre du cours, une
/// coche sur celles déjà vues. Une leçon est « vue » à 90 % de la vidéo.
class CoursePlayerScreen extends StatefulWidget {
  const CoursePlayerScreen({
    super.key,
    required this.courseSlug,
    this.apiClient,
    this.progressStore,
  });

  final String courseSlug;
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
      final detail = await _api.getCourse(widget.courseSlug);
      final seen = await _progress.seenLessons(widget.courseSlug);
      final last = await _progress.lastLesson(widget.courseSlug);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _seen = seen;
        _index = courseResumeIndex(detail.lessons, seen, last);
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
    if (mounted) setState(() => _seen = {..._seen, lesson.slug});
  }

  @override
  void dispose() {
    _yt?.removeListener(_onPlayerTick);
    _yt?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    final title =
        _detail == null ? '' : controller.resolve(_detail!.course.title);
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
                        style: KpbTextStyles.body
                            .copyWith(color: context.kpb.textSecondary),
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
        appBar: AppBar(title: Text(title)),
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
                    style: KpbTextStyles.caption
                        .copyWith(color: context.kpb.textMuted),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    controller.resolve(lesson.title),
                    style: KpbTextStyles.titleLg
                        .copyWith(color: context.kpb.textPrimary),
                  ),
                  if (hasNext) ...[
                    const SizedBox(height: KpbSpacing.sm),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.icon(
                        key: const ValueKey<String>('course-next-lesson'),
                        onPressed: () => _play(_index + 1),
                        icon: const Icon(Icons.skip_next_rounded),
                        label: Text('courses_next_lesson'.tr),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Divider(color: context.kpb.gray100, height: 1),
            Expanded(
              child: ListView.builder(
                itemCount: _lessons.length,
                itemBuilder: (context, i) {
                  final l = _lessons[i];
                  final current = i == _index;
                  final seen = _seen.contains(l.slug);
                  return ListTile(
                    key: ValueKey<String>('course-lesson-${l.slug}'),
                    selected: current,
                    selectedTileColor:
                        KpbColors.actionPrimary.withValues(alpha: 0.06),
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
                        color: current
                            ? KpbColors.actionPrimary
                            : context.kpb.textPrimary,
                        fontWeight: current ? FontWeight.w700 : null,
                      ),
                    ),
                    subtitle: Text(
                      '${courseLessonTypeLabel(l.type)} · ${(l.durationSeconds / 60).ceil()} min',
                      style: KpbTextStyles.caption
                          .copyWith(color: context.kpb.textMuted),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
