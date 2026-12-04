import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/config/app_config.dart';
import '../../core/models/app_models.dart';
import '../../core/ui/app_tokens.dart';
import '../../core/ui/components/kpb_toast.dart';
import '../../core/ui/kpb_theme_ext.dart';

/// Seuil pour valider une partie (et féliciter sur un quiz de leçon).
const coursePassPercent = 70;

/// URL d'un son de quiz servi par l'API.
String courseMediaUrl(String id) =>
    '${AppConfig.apiBaseUrl}/content/courses/media/$id';

/// Score en pourcentage, arrondi.
int courseQuizPercent(int correct, int total) =>
    total == 0 ? 0 : ((correct * 100) / total).round();

/// Lecteur des sons de quiz. Une interface pour que les tests n'aient pas à
/// ouvrir le vrai lecteur audio.
abstract class CourseQuizAudio {
  Future<void> play(String url);
  Future<void> dispose();
}

class JustAudioCourseQuizAudio implements CourseQuizAudio {
  final AudioPlayer _player = AudioPlayer();

  @override
  Future<void> play(String url) async {
    await _player.stop();
    await _player.setUrl(url);
    await _player.play();
  }

  @override
  Future<void> dispose() => _player.dispose();
}

/// Un quiz : une question à la fois, réponse corrigée tout de suite avec son
/// explication, puis le score. [onFinished] reçoit le score (en %) une seule
/// fois, à l'affichage du résultat.
///
/// Questions d'écoute : la phrase chinoise reste cachée jusqu'à la réponse —
/// on écoute (« Écouter », « Lentement »), on ne lit pas. Questions de
/// lecture : le pinyin reste caché jusqu'à la réponse. Choix en caractères :
/// leur traduction n'apparaît qu'après la réponse (sinon elle la donnerait).
class CourseQuizScreen extends StatefulWidget {
  const CourseQuizScreen({
    super.key,
    required this.title,
    required this.questions,
    required this.onFinished,
    this.audio,
  });

  final String title;
  final List<CourseQuizQuestion> questions;
  final void Function(int percent) onFinished;
  final CourseQuizAudio? audio;

  @override
  State<CourseQuizScreen> createState() => _CourseQuizScreenState();
}

class _CourseQuizScreenState extends State<CourseQuizScreen> {
  late final CourseQuizAudio _audio =
      widget.audio ?? JustAudioCourseQuizAudio();
  int _index = 0;
  int _correct = 0;
  String? _chosen;
  bool _finished = false;

  CourseQuizQuestion get _q => widget.questions[_index];
  bool get _answered => _chosen != null;

  @override
  void dispose() {
    unawaited(_audio.dispose());
    super.dispose();
  }

  Future<void> _play(String? id) async {
    if (id == null) return;
    try {
      await _audio.play(courseMediaUrl(id));
    } catch (_) {
      if (!mounted) return;
      KpbToast.error('courses_quiz_audio_error'.tr, context: context);
    }
  }

  void _choose(String id) {
    if (_answered) return;
    setState(() {
      _chosen = id;
      if (id == _q.correctChoiceId) _correct++;
    });
  }

  void _next() {
    if (_index < widget.questions.length - 1) {
      setState(() {
        _index++;
        _chosen = null;
      });
      return;
    }
    setState(() => _finished = true);
    widget.onFinished(courseQuizPercent(_correct, widget.questions.length));
  }

  void _restart() => setState(() {
        _index = 0;
        _correct = 0;
        _chosen = null;
        _finished = false;
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.kpb.pageBg,
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(child: _finished ? _result(context) : _question(context)),
    );
  }

  Widget _question(BuildContext context) {
    final q = _q;
    final total = widget.questions.length;
    final tag = q.isListening
        ? 'courses_quiz_tag_listening'.tr
        : q.hanzi != null
            ? 'courses_quiz_tag_reading'.tr
            : 'courses_quiz_tag_understanding'.tr;
    final showHanzi = q.hanzi != null && (!q.isListening || _answered);
    final showPinyin = q.pinyin != null && (!q.hidePinyin || _answered);
    return ListView(
      padding: const EdgeInsets.all(KpbSpacing.pagePad),
      children: [
        Text(
          'courses_quiz_progress'.trParams({
            'current': '${_index + 1}',
            'total': '$total',
          }),
          style: KpbTextStyles.caption.copyWith(color: context.kpb.textMuted),
        ),
        const SizedBox(height: KpbSpacing.xs),
        ClipRRect(
          borderRadius: KpbRadius.smBr,
          child: LinearProgressIndicator(
            value: (_index + (_answered ? 1 : 0)) / total,
            minHeight: 6,
            backgroundColor: context.kpb.gray100,
            color: KpbColors.actionPrimary,
          ),
        ),
        const SizedBox(height: KpbSpacing.md),
        Text(
          tag,
          style: KpbTextStyles.labelSm.copyWith(color: KpbColors.actionPrimary),
        ),
        const SizedBox(height: KpbSpacing.xs),
        Text(
          q.promptFr,
          style: KpbTextStyles.titleLg.copyWith(color: context.kpb.textPrimary),
        ),
        if (q.hasAudio) ...[
          const SizedBox(height: KpbSpacing.md),
          Wrap(
            spacing: KpbSpacing.sm,
            runSpacing: KpbSpacing.sm,
            children: [
              FilledButton.icon(
                key: const ValueKey<String>('quiz-play-natural'),
                onPressed: () => _play(q.audioNatural ?? q.audioSlow),
                icon: const Icon(Icons.volume_up_rounded),
                label: Text('courses_quiz_listen'.tr),
              ),
              if (q.audioSlow != null && q.audioNatural != null)
                OutlinedButton.icon(
                  key: const ValueKey<String>('quiz-play-slow'),
                  onPressed: () => _play(q.audioSlow),
                  icon: const Icon(Icons.slow_motion_video_rounded),
                  label: Text('courses_quiz_listen_slow'.tr),
                ),
            ],
          ),
        ],
        if (showHanzi) ...[
          const SizedBox(height: KpbSpacing.md),
          Container(
            padding: const EdgeInsets.all(KpbSpacing.md),
            decoration: BoxDecoration(
              color: context.kpb.surfaceBg,
              borderRadius: KpbRadius.mdBr,
              border: Border.all(color: context.kpb.border),
            ),
            child: Column(
              children: [
                Text(
                  q.hanzi!,
                  textAlign: TextAlign.center,
                  style: KpbTextStyles.displaySm.copyWith(
                    color: context.kpb.textPrimary,
                  ),
                ),
                if (showPinyin) ...[
                  const SizedBox(height: KpbSpacing.xs),
                  Text(
                    q.pinyin!,
                    textAlign: TextAlign.center,
                    style: KpbTextStyles.body.copyWith(
                      color: context.kpb.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: KpbSpacing.md),
        for (final c in q.choices) ...[
          _choiceTile(context, q, c),
          const SizedBox(height: KpbSpacing.sm),
        ],
        if (_answered) ...[
          const SizedBox(height: KpbSpacing.sm),
          _feedback(context, q),
          const SizedBox(height: KpbSpacing.md),
          FilledButton(
            key: const ValueKey<String>('quiz-next'),
            onPressed: _next,
            child: Text(
              _index < total - 1
                  ? 'courses_quiz_next'.tr
                  : 'courses_quiz_see_result'.tr,
            ),
          ),
        ],
      ],
    );
  }

  Widget _choiceTile(
    BuildContext context,
    CourseQuizQuestion q,
    CourseQuizChoice c,
  ) {
    final isCorrect = c.id == q.correctChoiceId;
    final isChosen = c.id == _chosen;
    final Color border;
    final Color background;
    if (!_answered) {
      border = context.kpb.border;
      background = context.kpb.surfaceBg;
    } else if (isCorrect) {
      border = KpbColors.success;
      background = context.kpb.successLight;
    } else if (isChosen) {
      border = KpbColors.error;
      background = context.kpb.errorLight;
    } else {
      border = context.kpb.border;
      background = context.kpb.surfaceBg;
    }
    final hasHanzi = c.hanzi != null && c.hanzi!.isNotEmpty;
    final showPinyin = c.pinyin != null && (!q.hidePinyin || _answered);
    // Traduction d'un choix en caractères : seulement après la réponse.
    final showLabel = !hasHanzi || _answered;
    return Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: KpbRadius.mdBr,
        side: BorderSide(color: border, width: _answered ? 2 : 1),
      ),
      child: InkWell(
        key: ValueKey<String>('quiz-choice-${c.id}'),
        borderRadius: KpbRadius.mdBr,
        onTap: _answered ? null : () => _choose(c.id),
        child: Padding(
          padding: const EdgeInsets.all(KpbSpacing.md),
          child: Row(
            children: [
              Text(
                '${c.id}.',
                style: KpbTextStyles.label.copyWith(
                  color: context.kpb.textMuted,
                ),
              ),
              const SizedBox(width: KpbSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (hasHanzi)
                      Text(
                        showPinyin ? '${c.hanzi}  ${c.pinyin}' : c.hanzi!,
                        style: KpbTextStyles.title.copyWith(
                          color: context.kpb.textPrimary,
                        ),
                      ),
                    if (showLabel)
                      Text(
                        c.labelFr,
                        style: KpbTextStyles.body.copyWith(
                          color: context.kpb.textPrimary,
                        ),
                      ),
                  ],
                ),
              ),
              if (_answered && isCorrect)
                const Icon(
                  Icons.check_circle_rounded,
                  color: KpbColors.success,
                ),
              if (_answered && isChosen && !isCorrect)
                const Icon(Icons.cancel_rounded, color: KpbColors.error),
            ],
          ),
        ),
      ),
    );
  }

  Widget _feedback(BuildContext context, CourseQuizQuestion q) {
    final good = _chosen == q.correctChoiceId;
    return Container(
      key: const ValueKey<String>('quiz-feedback'),
      padding: const EdgeInsets.all(KpbSpacing.md),
      decoration: BoxDecoration(
        color: good ? context.kpb.successLight : context.kpb.warningLight,
        borderRadius: KpbRadius.mdBr,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            good ? 'courses_quiz_correct'.tr : 'courses_quiz_wrong'.tr,
            style: KpbTextStyles.titleSm.copyWith(
              color: good ? KpbColors.success : KpbColors.warning,
            ),
          ),
          if (q.explanationFr.isNotEmpty) ...[
            const SizedBox(height: KpbSpacing.xs),
            Text(
              q.explanationFr,
              style: KpbTextStyles.body.copyWith(
                color: context.kpb.textPrimary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _result(BuildContext context) {
    final total = widget.questions.length;
    final percent = courseQuizPercent(_correct, total);
    final passed = percent >= coursePassPercent;
    return ListView(
      padding: const EdgeInsets.all(KpbSpacing.pagePad),
      children: [
        const SizedBox(height: KpbSpacing.xl),
        Icon(
          passed ? Icons.emoji_events_rounded : Icons.replay_rounded,
          size: 64,
          color: passed ? KpbColors.gold : KpbColors.actionPrimary,
        ),
        const SizedBox(height: KpbSpacing.md),
        Text(
          '$percent %',
          key: const ValueKey<String>('quiz-score'),
          textAlign: TextAlign.center,
          style: KpbTextStyles.display.copyWith(color: context.kpb.textPrimary),
        ),
        Text(
          'courses_quiz_score'.trParams({
            'correct': '$_correct',
            'total': '$total',
          }),
          textAlign: TextAlign.center,
          style: KpbTextStyles.body.copyWith(color: context.kpb.textSecondary),
        ),
        const SizedBox(height: KpbSpacing.md),
        Text(
          passed ? 'courses_quiz_passed'.tr : 'courses_quiz_retry_hint'.tr,
          textAlign: TextAlign.center,
          style: KpbTextStyles.body.copyWith(color: context.kpb.textPrimary),
        ),
        const SizedBox(height: KpbSpacing.xl),
        FilledButton(
          key: const ValueKey<String>('quiz-done'),
          onPressed: () => Navigator.of(context).pop(percent),
          child: Text('courses_quiz_done'.tr),
        ),
        const SizedBox(height: KpbSpacing.sm),
        OutlinedButton(
          key: const ValueKey<String>('quiz-restart'),
          onPressed: _restart,
          child: Text('courses_quiz_restart'.tr),
        ),
      ],
    );
  }
}
