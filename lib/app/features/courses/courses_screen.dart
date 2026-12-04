import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/controllers/app_controller.dart';
import '../../core/models/app_models.dart';
import '../../core/repositories/app_api_client.dart';
import '../../core/services/analytics_service.dart';
import '../../core/services/course_progress_store.dart';
import '../../core/ui/app_tokens.dart';
import '../../core/ui/components/kpb_card.dart';
import '../../core/ui/components/kpb_empty_state.dart';
import '../../core/ui/components/kpb_error_state.dart';
import '../../core/ui/components/kpb_guest_gate.dart';
import '../../core/ui/kpb_theme_ext.dart';
import '../../core/utils/whatsapp_utils.dart';
import 'course_player_screen.dart';
import '../../core/utils/external_link.dart';
import 'course_quiz_screen.dart';

/// Durée lisible : « 3 h 40 » ou « 45 min ».
String formatCourseDuration(int seconds) {
  final minutes = (seconds / 60).round();
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '$m min';
  return '$h h ${m.toString().padLeft(2, '0')}';
}

/// Le catalogue « Cours » : une section par famille (HSK 1 → 4 avec
/// l'objectif bourse CSC en tête, puis le test CSCA), une carte par cours.
/// Connexion obligatoire (décision du 28/11/2026).
class CoursesScreen extends StatefulWidget {
  const CoursesScreen({
    super.key,
    this.source = 'unknown',
    this.apiClient,
    this.progressStore,
  });

  /// D'où l'élève arrive : `tools_drawer`, `scholarship_detail`…
  final String source;
  final AppApiClient? apiClient;
  final CourseProgressStore? progressStore;

  @override
  State<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends State<CoursesScreen> {
  late final AppApiClient _api = widget.apiClient ?? AppApiClient();
  late final CourseProgressStore _progress =
      widget.progressStore ?? CourseProgressStore();

  List<CourseSummary>? _courses;
  final Map<String, int> _seenCounts = {};
  final Map<String, int> _passedParts = {};

  Future<void> _refreshProgress(String slug) async {
    _seenCounts[slug] = (await _progress.seenLessons(slug)).length;
    final scores = await _progress.quizScores(slug);
    _passedParts[slug] = scores.entries
        .where((e) => e.key.startsWith('part:') && e.value >= coursePassPercent)
        .length;
  }

  bool _loading = true;
  bool _failed = false;

  bool get _isGuest =>
      Get.isRegistered<AppController>() &&
      Get.find<AppController>().isGuestMode;

  @override
  void initState() {
    super.initState();
    if (!_isGuest) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final courses = await _api.listCourses();
      for (final c in courses) {
        await _refreshProgress(c.slug);
      }
      if (!mounted) return;
      setState(() {
        _courses = courses;
        _loading = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      // Un serveur sans les routes (404) : rien à montrer, pas une panne.
      final notDeployed = e.response?.statusCode == 404;
      setState(() {
        _courses = notDeployed ? const <CourseSummary>[] : null;
        _failed = !notDeployed;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  Future<void> _open(CourseSummary course) async {
    final controller = Get.find<AppController>();
    unawaited(
      AnalyticsService.instance.logCourseOpened(
        courseSlug: course.slug,
        state: course.state.name,
        source: widget.source,
      ),
    );
    switch (course.state) {
      case CourseState.available:
        await Get.to<void>(
          () => CoursePlayerScreen(
            courseSlug: course.slug,
            apiClient: _api,
            progressStore: _progress,
          ),
        );
        await _refreshProgress(course.slug);
        if (mounted) setState(() {});
      case CourseState.locked:
        await openWhatsAppOrToast(
          prefill: 'courses_whatsapp_prefill'.trParams({
            'course': controller.resolve(course.title),
          }),
          source: 'courses_locked',
          contextType: 'course',
        );
      case CourseState.comingSoon:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.kpb.pageBg,
      appBar: AppBar(title: Text('courses_title'.tr)),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    if (_isGuest) {
      return Center(
        child: KpbGuestGate(
          source: 'courses_gate',
          titleKey: 'courses_guest_title',
          bodyKey: 'courses_guest_body',
          ctaKey: 'courses_guest_cta',
          icon: Icons.school_outlined,
        ),
      );
    }
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_failed) {
      return KpbErrorState(title: 'courses_load_error'.tr, onRetry: _load);
    }
    final courses = _courses ?? const <CourseSummary>[];
    final tracks = groupCoursesByTrack(courses);
    final hasHsk = tracks.any((t) => t.track == 'hsk');
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(KpbSpacing.pagePad),
        children: [
          if (courses.isEmpty || hasHsk) ...[
            const _CscGoalBanner(),
            const SizedBox(height: KpbSpacing.md),
          ],
          if (courses.isEmpty)
            KpbEmptyState(
              icon: Icons.school_outlined,
              title: 'courses_empty'.tr,
            )
          else
            for (final group in tracks) ...[
              // Un titre de section seulement quand il y a plusieurs familles.
              if (tracks.length > 1)
                _TrackHeader(
                  key: ValueKey<String>('course-track-${group.track}'),
                  track: group.track,
                  servedTitle: _served(group.courses, (c) => c.trackTitle),
                  servedIntro: _served(group.courses, (c) => c.trackIntro),
                ),
              for (final course in group.courses) ...[
                _CourseCard(
                  course: course,
                  seenCount: _seenCounts[course.slug] ?? 0,
                  passedParts: _passedParts[course.slug] ?? 0,
                  onTap: () => _open(course),
                ),
                const SizedBox(height: KpbSpacing.sm),
              ],
            ],
        ],
      ),
    );
  }
}

/// Cours rangés par famille : HSK d'abord, puis CSCA, puis le reste ; l'ordre
/// du serveur est gardé à l'intérieur de chaque famille. Le rang servi par le
/// serveur (`trackRank`) l'emporte : une famille ajoutée après la sortie de
/// cette version prend la place que le serveur lui donne.
List<({String track, List<CourseSummary> courses})> groupCoursesByTrack(
  List<CourseSummary> courses,
) {
  const localRank = {'hsk': 0, 'csca': 1};
  final byTrack = <String, List<CourseSummary>>{};
  for (final c in courses) {
    byTrack.putIfAbsent(c.track, () => []).add(c);
  }
  int rank(String track) {
    for (final c in byTrack[track]!) {
      if (c.trackRank != null) return c.trackRank!;
    }
    return localRank[track] ?? 99;
  }

  final keys = byTrack.keys.toList()
    ..sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      return r != 0 ? r : a.compareTo(b);
    });
  return [for (final k in keys) (track: k, courses: byTrack[k]!)];
}

/// Titre d'une famille : celui de l'app pour les familles qu'elle connaît,
/// sinon celui que sert le serveur ([served]), sinon « Autres cours ».
String courseTrackTitle(String track, {String? served}) => switch (track) {
      'hsk' => 'courses_section_hsk'.tr,
      'csca' => 'courses_section_csca'.tr,
      'english' => 'courses_section_english'.tr,
      _ => (served != null && served.trim().isNotEmpty)
          ? served
          : 'courses_section_other'.tr,
    };

/// Phrase d'introduction d'une famille, ou `null` s'il n'y en a pas.
String? courseTrackIntro(String track, {String? served}) {
  if (track == 'csca') return 'courses_csca_intro'.tr;
  return (served != null && served.trim().isNotEmpty) ? served : null;
}

/// Le premier texte servi non vide d'une famille, dans la langue de l'élève.
String? _served(
  List<CourseSummary> courses,
  LocalizedText? Function(CourseSummary course) pick,
) {
  for (final c in courses) {
    final text = pick(c);
    if (text != null) return Get.find<AppController>().resolve(text);
  }
  return null;
}

class _TrackHeader extends StatelessWidget {
  const _TrackHeader({
    super.key,
    required this.track,
    this.servedTitle,
    this.servedIntro,
  });

  final String track;
  final String? servedTitle;
  final String? servedIntro;

  @override
  Widget build(BuildContext context) {
    final title = courseTrackTitle(track, served: servedTitle);
    final intro = courseTrackIntro(track, served: servedIntro);
    return Padding(
      padding: const EdgeInsets.only(top: KpbSpacing.sm, bottom: KpbSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: KpbTextStyles.titleSm.copyWith(
              color: context.kpb.textPrimary,
            ),
          ),
          if (intro != null) ...[
            const SizedBox(height: 4),
            Text(
              intro,
              style: KpbTextStyles.bodySm.copyWith(
                color: context.kpb.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CscGoalBanner extends StatelessWidget {
  const _CscGoalBanner();

  @override
  Widget build(BuildContext context) {
    return KpbCard(
      color: KpbColors.actionPrimarySoft,
      shadow: const [],
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.flag_outlined, color: KpbColors.actionPrimary),
          const SizedBox(width: KpbSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'courses_goal_title'.tr,
                  style: KpbTextStyles.titleSm.copyWith(
                    color: KpbColors.heroIndigo,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'courses_goal_body'.tr,
                  style: KpbTextStyles.bodySm.copyWith(
                    color: KpbColors.heroIndigo,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({
    required this.course,
    required this.seenCount,
    required this.onTap,
    this.passedParts = 0,
  });

  final CourseSummary course;
  final int seenCount;
  final int passedParts;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    final (label, color, icon) = switch (course.state) {
      CourseState.available when course.isReserved => (
          'courses_badge_unlocked'.tr,
          KpbColors.success,
          Icons.lock_open_rounded,
        ),
      CourseState.available => (
          'courses_badge_free'.tr,
          KpbColors.success,
          Icons.play_circle_outline_rounded,
        ),
      CourseState.locked => (
          'courses_badge_locked'.tr,
          KpbColors.warning,
          Icons.lock_outline_rounded,
        ),
      CourseState.comingSoon => (
          'courses_badge_coming_soon'.tr,
          context.kpb.textMuted,
          Icons.schedule_rounded,
        ),
    };
    final available = course.state == CourseState.available;
    return KpbCard(
      key: ValueKey<String>('course-card-${course.slug}'),
      onTap: course.state == CourseState.comingSoon ? null : onTap,
      semanticLabel: controller.resolve(course.title),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  controller.resolve(course.title),
                  style: KpbTextStyles.title.copyWith(
                    color: context.kpb.textPrimary,
                  ),
                ),
              ),
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 4),
              Text(label, style: KpbTextStyles.labelSm.copyWith(color: color)),
            ],
          ),
          if (available) ...[
            const SizedBox(height: 4),
            Text(
              'courses_lessons_duration'.trParams({
                'count': '${course.lessonCount}',
                'duration': formatCourseDuration(course.totalDurationSeconds),
              }),
              style: KpbTextStyles.bodySm.copyWith(
                color: context.kpb.textSecondary,
              ),
            ),
            if (course.pendingLessonCount > 0) ...[
              const SizedBox(height: 2),
              Text(
                'courses_pending_lessons'.trParams({
                  'count': '${course.pendingLessonCount}',
                }),
                key: ValueKey<String>('course-pending-${course.slug}'),
                style: KpbTextStyles.caption.copyWith(
                  color: context.kpb.textMuted,
                ),
              ),
            ],
            if (course.lessonCount > 0) ...[
              const SizedBox(height: KpbSpacing.sm),
              ClipRRect(
                borderRadius: KpbRadius.smBr,
                child: LinearProgressIndicator(
                  value:
                      (seenCount / course.lessonCount).clamp(0, 1).toDouble(),
                  minHeight: 6,
                  backgroundColor: context.kpb.gray100,
                  color: KpbColors.success,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                [
                  'courses_progress'.trParams({
                    'seen': '$seenCount',
                    'total': '${course.lessonCount}',
                  }),
                  if (course.partCount > 0)
                    'courses_parts_passed'.trParams({
                      'passed': '$passedParts',
                      'total': '${course.partCount}',
                    }),
                ].join(' · '),
                style: KpbTextStyles.caption.copyWith(
                  color: context.kpb.textMuted,
                ),
              ),
            ],
            if (course.guideMediaId != null) ...[
              const SizedBox(height: KpbSpacing.sm),
              InkWell(
                key: ValueKey<String>('course-guide-${course.slug}'),
                onTap: () => kpbOpenExternalUrl(
                  Uri.parse(courseMediaUrl(course.guideMediaId!)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.picture_as_pdf_outlined,
                      size: 18,
                      color: KpbColors.actionPrimary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'courses_guide_pdf'.tr,
                      style: KpbTextStyles.label.copyWith(
                        color: KpbColors.actionPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ] else if (course.state == CourseState.locked) ...[
            const SizedBox(height: KpbSpacing.xs),
            Text(
              'courses_locked_body'.tr,
              style: KpbTextStyles.bodySm.copyWith(
                color: context.kpb.textSecondary,
              ),
            ),
            const SizedBox(height: KpbSpacing.sm),
            Row(
              children: [
                const Icon(
                  Icons.chat_outlined,
                  size: 18,
                  color: KpbColors.actionPrimary,
                ),
                const SizedBox(width: 6),
                Text(
                  'courses_contact_advisor'.tr,
                  style: KpbTextStyles.label.copyWith(
                    color: KpbColors.actionPrimary,
                  ),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: KpbSpacing.xs),
            Text(
              'courses_coming_soon_body'.tr,
              style: KpbTextStyles.bodySm.copyWith(
                color: context.kpb.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
