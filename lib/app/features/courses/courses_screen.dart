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
import 'course_modules_screen.dart';
import 'course_quiz_screen.dart';

/// Durée lisible : « 3 h 40 » ou « 45 min ».
String formatCourseDuration(int seconds) {
  final minutes = (seconds / 60).round();
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '$m min';
  return '$h h ${m.toString().padLeft(2, '0')}';
}

/// Le catalogue « Cours », en deux niveaux (décision du 28/12/2026) :
/// d'abord les types de cours (Chinois · HSK, Test CSCA, Anglais…), puis, sur
/// la page d'un type ([track]), ses cours. Les modules sont dans le cours.
/// Connexion obligatoire (décision du 28/11/2026).
class CoursesScreen extends StatefulWidget {
  const CoursesScreen({
    super.key,
    this.source = 'unknown',
    this.track,
    this.initialCourses,
    this.apiClient,
    this.progressStore,
  });

  /// D'où l'élève arrive : `tools_drawer`, `scholarship_detail`…
  final String source;

  /// Le type affiché (`hsk`, `csca`, `english`…) ; `null` = la liste des types.
  final String? track;

  /// Cours déjà chargés par l'écran des types : pas de second appel réseau.
  final List<CourseSummary>? initialCourses;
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
    if (_isGuest) return;
    final initial = widget.initialCourses;
    if (initial == null) {
      _load();
    } else {
      _courses = initial;
      _loading = false;
      unawaited(_refreshAllProgress(initial));
    }
  }

  Future<void> _refreshAllProgress(List<CourseSummary> courses) async {
    for (final c in courses) {
      await _refreshProgress(c.slug);
    }
    if (mounted) setState(() {});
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
        final label = courseShortLabel(course, [
          for (final c in _courses ?? const <CourseSummary>[])
            if (c.track == course.track) c,
        ]);
        await Get.to<void>(
          () => CourseModulesScreen(
            courseSlug: course.slug,
            title: label.title,
            subtitle: label.subtitle,
            apiClient: _api,
            progressStore: _progress,
          ),
        );
        await _refreshProgress(course.slug);
        if (mounted) setState(() {});
      case CourseState.locked:
        final talk = await _explainLocked(controller.resolve(course.title));
        if (talk != true) return;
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

  /// Pourquoi ce cours est réservé, et comment y accéder.
  Future<bool?> _explainLocked(String title) => showModalBottomSheet<bool>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (context) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              KpbSpacing.pagePad,
              0,
              KpbSpacing.pagePad,
              KpbSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: KpbTextStyles.title.copyWith(
                    color: context.kpb.textPrimary,
                  ),
                ),
                const SizedBox(height: KpbSpacing.xs),
                Text(
                  'courses_locked_body'.tr,
                  style: KpbTextStyles.body.copyWith(
                    color: context.kpb.textSecondary,
                  ),
                ),
                const SizedBox(height: KpbSpacing.md),
                FilledButton.icon(
                  key: const ValueKey<String>('course-locked-contact'),
                  onPressed: () => Navigator.of(context).pop(true),
                  icon: const Icon(Icons.chat_outlined),
                  label: Text('courses_contact_advisor'.tr),
                ),
              ],
            ),
          ),
        ),
      );

  Future<void> _openTrack(String track) async {
    await Get.to<void>(
      () => CoursesScreen(
        source: widget.source,
        track: track,
        initialCourses: _courses,
        apiClient: _api,
        progressStore: _progress,
      ),
      // Même classe d'écran que celui-ci : sans cela, GetX refuse de l'ouvrir.
      preventDuplicates: false,
    );
    await _refreshAllProgress(_courses ?? const <CourseSummary>[]);
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.track;
    final ofTrack = [
      for (final c in _courses ?? const <CourseSummary>[])
        if (c.track == track) c,
    ];
    return Scaffold(
      backgroundColor: context.kpb.pageBg,
      appBar: AppBar(
        title: Text(
          track == null
              ? 'courses_title'.tr
              : courseTrackTitle(
                  track,
                  served: _served(ofTrack, (c) => c.trackTitle),
                ),
        ),
      ),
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
    final groups = groupCoursesByTrack(_courses ?? const <CourseSummary>[]);
    final track = widget.track;
    final shown = track == null
        ? groups
        : groups.where((g) => g.track == track).toList(growable: false);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(KpbSpacing.pagePad),
        children: [
          if (shown.isEmpty)
            KpbEmptyState(
              icon: Icons.school_outlined,
              title: 'courses_empty'.tr,
            )
          else if (track == null)
            for (final group in shown) ...[
              _TrackCard(
                track: group.track,
                courses: group.courses,
                seenCounts: _seenCounts,
                onTap: () => _openTrack(group.track),
              ),
              const SizedBox(height: KpbSpacing.sm),
            ]
          else ...[
            _TrackIntro(
              track: track,
              served: _served(shown.single.courses, (c) => c.trackIntro),
            ),
            for (final course in shown.single.courses) ...[
              _CourseCard(
                course: course,
                label: courseShortLabel(course, shown.single.courses),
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

/// Ce qu'il faut lire d'un cours dans la page de son type : « HSK 1 » puis
/// « Bases et survie… », ou « Mathématiques » seul quand le début du titre
/// (« Test CSCA — … ») se répète d'un cours à l'autre.
({String title, String? subtitle}) courseShortLabel(
  CourseSummary course,
  List<CourseSummary> siblings,
) {
  final controller = Get.find<AppController>();
  (String, String?) split(CourseSummary c) {
    final full = controller.resolve(c.title).trim();
    final cut = full.indexOf(' — ');
    if (cut <= 0) return (full, null);
    return (full.substring(0, cut).trim(), full.substring(cut + 3).trim());
  }

  final (head, tail) = split(course);
  if (tail == null || tail.isEmpty) return (title: head, subtitle: null);
  final repeated = siblings.any((c) => c != course && split(c).$1 == head);
  return repeated
      ? (title: tail, subtitle: null)
      : (title: head, subtitle: tail);
}

IconData _trackIcon(String track) => switch (track) {
      'hsk' => Icons.translate_rounded,
      'csca' => Icons.calculate_outlined,
      'english' => Icons.record_voice_over_outlined,
      _ => Icons.school_outlined,
    };

/// Une ligne sous le nom du type, sur la liste des types.
String? _trackTagline(String track, String? served) => switch (track) {
      'hsk' => 'courses_tagline_hsk'.tr,
      'csca' => 'courses_tagline_csca'.tr,
      _ => courseTrackIntro(track, served: served),
    };

/// Un type de cours : son nom, une ligne, le nombre de cours, l'avancement.
class _TrackCard extends StatelessWidget {
  const _TrackCard({
    required this.track,
    required this.courses,
    required this.seenCounts,
    required this.onTap,
  });

  final String track;
  final List<CourseSummary> courses;
  final Map<String, int> seenCounts;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = courseTrackTitle(
      track,
      served: _served(courses, (c) => c.trackTitle),
    );
    final tagline = _trackTagline(track, _served(courses, (c) => c.trackIntro));
    var seen = 0;
    var total = 0;
    for (final c in courses) {
      if (c.state != CourseState.available) continue;
      seen += seenCounts[c.slug] ?? 0;
      total += c.lessonCount;
    }
    final hasFree = courses.any(
      (c) => c.state == CourseState.available && !c.isReserved,
    );
    final facts = [
      courses.length == 1
          ? 'courses_count_one'.tr
          : 'courses_count'.trParams({'count': '${courses.length}'}),
      if (seen > 0)
        'courses_progress'.trParams({'seen': '$seen', 'total': '$total'})
      else if (hasFree)
        'courses_starts_free'.tr,
    ].join(' · ');
    return KpbCard(
      key: ValueKey<String>('course-track-$track'),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: KpbColors.actionPrimary.withValues(alpha: 0.10),
              borderRadius: KpbRadius.mdBr,
            ),
            child: Icon(_trackIcon(track), color: KpbColors.actionPrimary),
          ),
          const SizedBox(width: KpbSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: KpbTextStyles.title.copyWith(
                    color: context.kpb.textPrimary,
                  ),
                ),
                if (tagline != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    tagline,
                    style: KpbTextStyles.bodySm.copyWith(
                      color: context.kpb.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: KpbSpacing.xs),
                Text(
                  facts,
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

/// Ce que le type demande, en tête de sa page.
class _TrackIntro extends StatelessWidget {
  const _TrackIntro({required this.track, this.served});

  final String track;
  final String? served;

  @override
  Widget build(BuildContext context) {
    final intro = track == 'hsk'
        ? 'courses_goal_body'.tr
        : courseTrackIntro(track, served: served);
    if (intro == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: KpbSpacing.md),
      child: Text(
        intro,
        key: const ValueKey<String>('course-track-intro'),
        style: KpbTextStyles.body.copyWith(color: context.kpb.textSecondary),
      ),
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({
    required this.course,
    required this.label,
    required this.seenCount,
    required this.onTap,
    this.passedParts = 0,
  });

  final CourseSummary course;
  final ({String title, String? subtitle}) label;
  final int seenCount;
  final int passedParts;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (badge, color, icon) = switch (course.state) {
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
    final started = available && seenCount > 0 && course.lessonCount > 0;
    final facts = [
      if (started)
        'courses_progress'.trParams({
          'seen': '$seenCount',
          'total': '${course.lessonCount}',
        })
      else if (available)
        'courses_lessons_duration'.trParams({
          'count': '${course.lessonCount}',
          'duration': formatCourseDuration(course.totalDurationSeconds),
        }),
      if (available && passedParts > 0 && course.partCount > 0)
        'courses_parts_passed'.trParams({
          'passed': '$passedParts',
          'total': '${course.partCount}',
        }),
      if (available && course.pendingLessonCount > 0)
        'courses_pending_lessons'.trParams({
          'count': '${course.pendingLessonCount}',
        }),
    ].join(' · ');
    return KpbCard(
      key: ValueKey<String>('course-card-${course.slug}'),
      onTap: course.state == CourseState.comingSoon ? null : onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label.title,
                  style: KpbTextStyles.title.copyWith(
                    color: context.kpb.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: KpbSpacing.xs),
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 4),
              Text(badge, style: KpbTextStyles.labelSm.copyWith(color: color)),
            ],
          ),
          if (label.subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              label.subtitle!,
              style: KpbTextStyles.bodySm.copyWith(
                color: context.kpb.textSecondary,
              ),
            ),
          ],
          if (facts.isNotEmpty) ...[
            const SizedBox(height: KpbSpacing.xs),
            Text(
              facts,
              key: ValueKey<String>('course-facts-${course.slug}'),
              style: KpbTextStyles.caption.copyWith(
                color: context.kpb.textMuted,
              ),
            ),
          ],
          if (started) ...[
            const SizedBox(height: KpbSpacing.xs),
            ClipRRect(
              borderRadius: KpbRadius.smBr,
              child: LinearProgressIndicator(
                value: (seenCount / course.lessonCount).clamp(0, 1).toDouble(),
                minHeight: 6,
                backgroundColor: context.kpb.gray100,
                color: KpbColors.success,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
