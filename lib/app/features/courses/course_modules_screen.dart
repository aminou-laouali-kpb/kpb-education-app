import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/controllers/app_controller.dart';
import '../../core/models/app_models.dart';
import '../../core/repositories/app_api_client.dart';
import '../../core/services/course_progress_store.dart';
import '../../core/ui/app_tokens.dart';
import '../../core/ui/components/kpb_card.dart';
import '../../core/ui/components/kpb_error_state.dart';
import '../../core/ui/kpb_theme_ext.dart';
import '../../core/utils/external_link.dart';
import 'course_player_screen.dart';
import 'course_quiz_screen.dart';
import 'courses_screen.dart';

/// Un cours ouvert : ses modules, un par ligne (décision du 28/12/2026).
///
/// « Commencer » ou « Reprendre » mène à la bonne leçon ; toucher un module
/// mène à la sienne. La vidéo est sur l'écran suivant ([CoursePlayerScreen]).
/// Un cours sans modules montre directement ses leçons.
class CourseModulesScreen extends StatefulWidget {
  const CourseModulesScreen({
    super.key,
    required this.courseSlug,
    required this.title,
    this.subtitle,
    this.apiClient,
    this.progressStore,
  });

  final String courseSlug;

  /// « HSK 1 », « Mathématiques »… (voir [courseShortLabel]).
  final String title;
  final String? subtitle;
  final AppApiClient? apiClient;
  final CourseProgressStore? progressStore;

  @override
  State<CourseModulesScreen> createState() => _CourseModulesScreenState();
}

class _CourseModulesScreenState extends State<CourseModulesScreen> {
  late final AppApiClient _api = widget.apiClient ?? AppApiClient();
  late final CourseProgressStore _progress =
      widget.progressStore ?? CourseProgressStore();

  CourseDetail? _detail;
  Set<String> _seen = const <String>{};
  Map<String, int> _scores = const <String, int>{};
  String? _last;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_failed) setState(() => _failed = false);
    try {
      final detail = await _api.getCourse(widget.courseSlug);
      await _readProgress();
      if (mounted) setState(() => _detail = detail);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _readProgress() async {
    final seen = await _progress.seenLessons(widget.courseSlug);
    final scores = await _progress.quizScores(widget.courseSlug);
    final last = await _progress.lastLesson(widget.courseSlug);
    if (!mounted) return;
    setState(() {
      _seen = seen;
      _scores = scores;
      _last = last;
    });
  }

  Future<void> _openPlayer({int? part}) async {
    await Get.to<void>(() => _player(part: part));
    await _readProgress();
  }

  Widget _player({int? part}) => CoursePlayerScreen(
        courseSlug: widget.courseSlug,
        title: widget.title,
        initialDetail: _detail,
        initialPart: part,
        apiClient: _api,
        progressStore: _progress,
      );

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    if (detail == null) {
      return Scaffold(
        backgroundColor: context.kpb.pageBg,
        appBar: AppBar(title: Text(widget.title)),
        body: _failed
            ? KpbErrorState(title: 'courses_load_error'.tr, onRetry: _load)
            : const Center(child: CircularProgressIndicator()),
      );
    }
    final parts = [
      for (final p in CoursePart.group(detail.lessons))
        if (p.index > 0) p,
    ];
    if (parts.length < 2) return _player();

    final started = _last != null || _seen.isNotEmpty;
    final guide = detail.course.guideMediaId;
    return Scaffold(
      backgroundColor: context.kpb.pageBg,
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          if (guide != null)
            IconButton(
              key: const ValueKey<String>('course-modules-guide-pdf'),
              tooltip: 'courses_guide_pdf'.tr,
              icon: const Icon(Icons.picture_as_pdf_outlined),
              onPressed: () =>
                  kpbOpenExternalUrl(Uri.parse(courseMediaUrl(guide))),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(KpbSpacing.pagePad),
        children: [
          if (widget.subtitle != null) ...[
            Text(
              widget.subtitle!,
              style: KpbTextStyles.body.copyWith(
                color: context.kpb.textSecondary,
              ),
            ),
            const SizedBox(height: KpbSpacing.xs),
          ],
          Text(
            [
              'courses_modules_count'.trParams({'count': '${parts.length}'}),
              'courses_lessons_duration'.trParams({
                'count': '${detail.lessons.length}',
                'duration': formatCourseDuration(
                  detail.lessons.fold(0, (sum, l) => sum + l.durationSeconds),
                ),
              }),
            ].join(' · '),
            style: KpbTextStyles.caption.copyWith(color: context.kpb.textMuted),
          ),
          const SizedBox(height: KpbSpacing.md),
          FilledButton.icon(
            key: const ValueKey<String>('course-resume'),
            onPressed: _openPlayer,
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(started ? 'courses_resume'.tr : 'courses_start'.tr),
          ),
          const SizedBox(height: KpbSpacing.md),
          for (final part in parts) ...[
            _ModuleCard(
              part: part,
              seen: part.lessons.where((l) => _seen.contains(l.slug)).length,
              best: _scores['part:${part.index}'],
              onTap: () => _openPlayer(part: part.index),
            ),
            const SizedBox(height: KpbSpacing.sm),
          ],
        ],
      ),
    );
  }
}

class _ModuleCard extends StatelessWidget {
  const _ModuleCard({
    required this.part,
    required this.seen,
    required this.best,
    required this.onTap,
  });

  final CoursePart part;
  final int seen;
  final int? best;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = Get.find<AppController>().resolve(part.title);
    final total = part.lessons.length;
    final passed = best != null && best! >= coursePassPercent;
    final done = passed || seen >= total;
    final minutes =
        part.lessons.fold<int>(0, (sum, l) => sum + l.durationSeconds);
    return KpbCard(
      key: ValueKey<String>('course-module-${part.index}'),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: (done ? KpbColors.success : KpbColors.actionPrimary)
                  .withValues(alpha: 0.10),
              borderRadius: KpbRadius.mdBr,
            ),
            child: done
                ? const Icon(
                    Icons.check_rounded,
                    size: 20,
                    color: KpbColors.success,
                  )
                : Text(
                    '${part.index}',
                    style: KpbTextStyles.titleSm.copyWith(
                      color: KpbColors.actionPrimary,
                    ),
                  ),
          ),
          const SizedBox(width: KpbSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.isEmpty
                      ? 'courses_module_untitled'
                          .trParams({'part': '${part.index}'})
                      : title,
                  style: KpbTextStyles.titleSm.copyWith(
                    color: context.kpb.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (seen > 0)
                      'courses_part_progress'
                          .trParams({'seen': '$seen', 'total': '$total'})
                    else
                      'courses_lessons_duration'.trParams({
                        'count': '$total',
                        'duration': formatCourseDuration(minutes),
                      }),
                    if (best != null)
                      (passed
                              ? 'courses_part_passed'
                              : 'courses_part_quiz_score')
                          .trParams({'score': '$best'}),
                  ].join(' · '),
                  style: KpbTextStyles.caption.copyWith(
                    color: context.kpb.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: KpbSpacing.xs),
          Icon(Icons.chevron_right_rounded, color: context.kpb.textMuted),
        ],
      ),
    );
  }
}
