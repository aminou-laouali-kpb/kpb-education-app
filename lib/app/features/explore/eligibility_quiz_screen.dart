import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/utils/program_intakes.dart';
import '../../core/controllers/app_controller.dart';
import '../../core/models/app_models.dart';
import '../../core/models/student_visa_restriction.dart';
import '../../core/observability/unrecorded_screen.dart';
import '../../core/services/remote_feature_flags.dart';
import '../../core/ui/components/country_picker_sheet.dart';
import '../../core/ui/kpb_components.dart';
import '../../core/utils/country_utils.dart';
import '../cases/case_composer_sheet.dart';
import '../eligibility/eligibility_result_ui.dart';
import '../eligibility/eligibility_simulator_data.dart';
import '../eligibility/student_visa_check.dart';
import 'country_detail_screen.dart';
import 'quiz_visa_check_view.dart';

class EligibilityQuizScreen extends StatefulWidget {
  const EligibilityQuizScreen({super.key, required this.countryId});

  final String countryId;

  @override
  State<EligibilityQuizScreen> createState() => _EligibilityQuizScreenState();
}

class _EligibilityQuizScreenState extends State<EligibilityQuizScreen> {
  late final AppController _controller;
  CountryModel? _country;
  var _loading = true;
  String? _error;
  var _questionIndex = 0;
  final Map<String, String> _answers = <String, String>{};
  var _submitted = false;

  /// La nationalité et le pays de résidence choisis sur l'écran de résultat
  /// (codes ISO alpha-2). Ils ne vivent QUE dans cet écran : jamais enregistrés,
  /// envoyés ni mesurés ([UnrecordedScreen]). La nationalité du test « Mes 10
  /// bourses » n'est pas reprise ici : l'élève l'a donnée pour ce seul test.
  String? _nationalityCode;
  String? _residenceCode;

  @override
  void initState() {
    super.initState();
    _controller = Get.find<AppController>();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final country = await _controller.loadCountryDetail(widget.countryId);
      if (!mounted) return;
      if (country.eligibilityQuiz == null ||
          country.eligibilityQuiz!.questions.isEmpty) {
        setState(() {
          _error = 'quiz_unavailable_for_country'.tr;
          _loading = false;
        });
        return;
      }
      setState(() {
        _country = country;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'quiz_load_failed'.tr;
        _loading = false;
      });
    }
  }

  /// L'élève face au refus de visa de [countryId] : son choix sur cet écran, et
  /// pour la résidence, à défaut, le pays de son profil.
  StudentVisaCheck _visaCheckFor(String countryId) => StudentVisaCheck.of(
        restriction: RemoteFeatureFlags.instance.studentVisaRestrictions
            .forDestination(countryId),
        nationalityCode: _nationalityCode,
        residenceCode: _residenceCode ??
            StudentVisaRestriction.countryCodeOf(
              _controller.profile?.countryOfResidence,
            ),
      );

  /// Les destinations proposées à la place, sans celles qui refuseraient AUSSI
  /// le visa de cet élève.
  List<String> _alternatives(QuizVerdictModel? copy) => [
        for (final id in copy?.alternativeCountryIds ?? const <String>[])
          if (_visaCheckFor(id).status != StudentVisaStatus.refused) id,
      ];

  Future<void> _pickCountry(StudentVisaCheck visa) async {
    final asksResidence =
        visa.restriction?.basis == VisaRestrictionBasis.residence;
    final pick = await showCountryPickerSheet(
      context,
      title: asksResidence
          ? 'quiz_visa_pick_residence'.tr
          : 'quiz_visa_pick_nationality'.tr,
      selectedIso2: visa.countryCode,
    );
    final code = pick?.country?.iso2;
    if (!mounted || code == null) return;
    setState(() {
      if (asksResidence) {
        _residenceCode = code;
      } else {
        _nationalityCode = code;
      }
    });
  }

  void _selectOption(String questionId, String value) {
    setState(() => _answers[questionId] = value);
  }

  void _next() {
    final quiz = _country?.eligibilityQuiz;
    if (quiz == null) return;
    if (_questionIndex < quiz.questions.length - 1) {
      setState(() => _questionIndex++);
      return;
    }
    setState(() => _submitted = true);
  }

  void _back() {
    if (_questionIndex == 0) {
      Get.back<void>();
      return;
    }
    setState(() => _questionIndex--);
  }

  @override
  Widget build(BuildContext context) {
    final country = _country;
    return Scaffold(
      backgroundColor: context.kpb.pageBg,
      appBar: AppBar(
        // Un nom de pays long se réduit au lieu d'être coupé (360 pt, ×1,5).
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(country != null
              ? 'quiz_title_with_country'
                  .trParams({'country': _controller.resolve(country.name)})
              : 'eligibility_quiz_title'.tr),
        ),
        backgroundColor: context.kpb.cardBg,
        foregroundColor: context.kpb.textPrimary,
        surfaceTintColor: Colors.transparent,
      ),
      body: _buildBody(context),
    );
  }

  Widget _buildResult(String countryId, StudentVisaCheck visa) {
    final country = _country!;
    final quiz = country.eligibilityQuiz!;
    final locale = _controller.localeCode;

    // KPB-62: the verdict comes from the single client-side EligibilityEngine
    // (no backend round-trip, no second scorer); the display copy comes from
    // the country's verdict templates already loaded with the detail.
    final verdict = const EligibilityEngine()
        .countryQuizVerdict(countryId, _answers, visa: visa);

    if (verdict == null) {
      final alternatives = _alternatives(
        quiz.verdicts[eligibilityVerdictToKey(EligibilityVerdict.notEligible)],
      );
      return QuizVisaCheckView(
        // Un écran neuf par état : l'alerte s'affiche depuis son titre, même si
        // l'élève avait fait défiler pour choisir sa nationalité.
        key: ValueKey(visa.status),
        visa: visa,
        destinationName: _controller.resolve(country.name),
        localeCode: locale,
        onPickCountry: () => _pickCountry(visa),
        alternatives: alternatives.isEmpty
            ? null
            : _AlternativeCountries(
                countryIds: alternatives,
                controller: _controller,
              ),
      );
    }

    final copy = quiz.verdicts[eligibilityVerdictToKey(verdict)];
    return _ResultView(
      country: country,
      result: CountryQuizResultModel(
        verdict: verdict,
        verdictTitle: copy?.titleFor(locale) ?? '',
        verdictMessage: copy?.messageFor(locale) ?? '',
        ctaLabel: copy?.ctaFor(locale) ?? 'continue'.tr,
        countryId: country.id,
        alternativeCountryIds: _alternatives(copy),
      ),
      controller: _controller,
      visaNote: visa.status == StudentVisaStatus.clear
          ? QuizVisaClearNote(
              visa: visa,
              localeCode: locale,
              onPickCountry: () => _pickCountry(visa),
            )
          : null,
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return KpbEmptyState(
        icon: Icons.quiz_outlined,
        title: 'quiz_unavailable_title'.tr,
        subtitle: _error!,
        action: FilledButton(
          onPressed: _load,
          child: Text('retry'.tr),
        ),
      );
    }

    if (_submitted) {
      // La liste des refus peut arriver du serveur pendant que l'élève lit son
      // résultat : l'écran se reconstruit alors.
      return ValueListenableBuilder<int>(
        valueListenable: RemoteFeatureFlags.instance.flagsVersion,
        builder: (context, _, __) {
          final countryId = normalizeCountryId(widget.countryId);
          final visa = _visaCheckFor(countryId);
          final result = _buildResult(countryId, visa);
          // Le pays de l'élève n'entre en jeu que si la destination en refuse.
          return visa.restriction == null
              ? result
              : UnrecordedScreen(child: result);
        },
      );
    }

    final quiz = _country!.eligibilityQuiz!;
    final question = quiz.questions[_questionIndex];
    final selected = _answers[question.id];
    final progress = (_questionIndex + 1) / quiz.questions.length;

    return Column(
      children: [
        LinearProgressIndicator(
          value: progress,
          minHeight: 4,
          backgroundColor: context.kpb.gray100,
          color: KpbColors.blue,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(KpbSpacing.pagePad),
            children: [
              Text(
                'quiz_question_progress'.trParams({
                  'current': '${_questionIndex + 1}',
                  'total': '${quiz.questions.length}'
                }),
                style: KpbTextStyles.caption,
              ),
              const SizedBox(height: 8),
              Text(
                question.textFor(_controller.localeCode),
                style: KpbTextStyles.titleLg,
              ),
              const SizedBox(height: 20),
              ...question.options.map(
                (option) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _OptionTile(
                    label: option.labelFor(_controller.localeCode),
                    selected: selected == option.value,
                    onTap: () => _selectOption(question.id, option.value),
                  ),
                ),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              KpbSpacing.pagePad,
              8,
              KpbSpacing.pagePad,
              12,
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _back,
                    child: Text(_questionIndex == 0 ? 'cancel'.tr : 'back'.tr),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: selected == null ? null : _next,
                    child: Text(
                      _questionIndex == quiz.questions.length - 1
                          ? 'quiz_see_verdict'.tr
                          : 'next'.tr,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Les destinations proposées à la place de celle du quiz.
class _AlternativeCountries extends StatelessWidget {
  const _AlternativeCountries({
    required this.countryIds,
    required this.controller,
  });

  final List<String> countryIds;
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('alternative_destinations'.tr, style: context.kpb.tsTitleMd),
        const SizedBox(height: 10),
        ...countryIds.map((id) {
          final alt = controller.countryByIdOrNull(id);
          if (alt == null) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: KpbCard(
              // Une `ListTile` peint son effet d'appui sur le `Material` le plus
              // proche : sans celui-ci, la carte opaque le cachait.
              child: Material(
                type: MaterialType.transparency,
                child: ListTile(
                  leading: Text(
                    displayCountryFlag(id: alt.id, flagEmoji: alt.flagEmoji),
                    style: const TextStyle(fontSize: 28),
                  ),
                  title: Text(controller.resolve(alt.name)),
                  // Un libellé de rentrée PASSÉ n'est pas affiché.
                  subtitle: upcomingIntakeText(
                            controller.resolve(alt.nextIntakeLabel),
                          ) !=
                          null
                      ? Text(controller.resolve(alt.nextIntakeLabel))
                      : null,
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () =>
                      Get.to(() => CountryDetailScreen(countryId: alt.id)),
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? KpbColors.skyLight : context.kpb.cardBg,
      borderRadius: KpbRadius.mdBr,
      child: InkWell(
        onTap: onTap,
        borderRadius: KpbRadius.mdBr,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: KpbRadius.mdBr,
            border: Border.all(
              color: selected ? KpbColors.blue : context.kpb.gray200,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? KpbColors.blue : context.kpb.gray400,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: context.kpb.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultView extends StatelessWidget {
  const _ResultView({
    required this.country,
    required this.result,
    required this.controller,
    this.visaNote,
  });

  final CountryModel country;
  final CountryQuizResultModel result;
  final AppController controller;

  /// Le pays comparé au refus de visa de la destination, ou `null` quand elle
  /// n'en a pas.
  final Widget? visaNote;

  IconData _icon() {
    switch (result.verdict) {
      case EligibilityVerdict.eligible:
        return Icons.check_circle_rounded;
      case EligibilityVerdict.eligibleWithConditions:
        return Icons.info_rounded;
      case EligibilityVerdict.notEligible:
        return Icons.cancel_rounded;
    }
  }

  void _primaryCta(BuildContext context) {
    if (result.verdict == EligibilityVerdict.notEligible &&
        result.alternativeCountryIds.isNotEmpty) {
      final altId = result.alternativeCountryIds.first;
      Get.off(() => CountryDetailScreen(countryId: altId));
      return;
    }

    final normalizedCountryId = normalizeCountryId(country.id);
    final recommended = result.verdict != EligibilityVerdict.notEligible
        ? controller.topProgramForCountry(normalizedCountryId)
        : null;
    final institution = recommended != null
        ? controller.institutionByIdOrNull(recommended.institutionId)
        : null;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => CaseComposerSheet(
        caseType: result.verdict == EligibilityVerdict.eligible
            ? CaseType.applicationSupport
            : CaseType.consultation,
        title: recommended != null
            ? 'quiz_enrollment_with_program'
                .trParams({'program': controller.resolve(recommended.name)})
            : 'country_study_in'
                .trParams({'country': controller.resolve(country.name)}),
        contextLabel: result.verdictTitle,
        countryId: normalizedCountryId,
        institutionId: recommended?.institutionId ?? institution?.id,
        programId: recommended?.id,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(KpbSpacing.pagePad),
      children: [
        EligibilityResultCard(
          tone: EligibilityTone.of(result.verdict),
          icon: _icon(),
          title: result.verdictTitle,
          children: [
            Text(result.verdictMessage, style: context.kpb.tsBody),
          ],
        ),
        const SizedBox(height: 16),
        if (visaNote != null) ...[visaNote!, const SizedBox(height: 16)],
        if (result.alternativeCountryIds.isNotEmpty &&
            result.verdict == EligibilityVerdict.notEligible)
          _AlternativeCountries(
            countryIds: result.alternativeCountryIds,
            controller: controller,
          ),
        FilledButton(
          style: FilledButton.styleFrom(padding: eligibilityButtonPadding),
          onPressed: () => _primaryCta(context),
          child: Text(result.ctaLabel, textAlign: TextAlign.center),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          style: OutlinedButton.styleFrom(padding: eligibilityButtonPadding),
          onPressed: () => Get.back<void>(),
          child: Text('back_to_country'.tr, textAlign: TextAlign.center),
        ),
      ],
    );
  }
}
