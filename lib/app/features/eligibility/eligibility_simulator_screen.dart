import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/controllers/app_controller.dart';
import '../../core/models/app_models.dart';
import '../../core/models/student_visa_restriction.dart';
import '../../core/observability/unrecorded_screen.dart';
import '../../core/services/remote_feature_flags.dart';
import '../../core/ui/components/country_picker_sheet.dart';
import '../../core/ui/kpb_components.dart';
import '../../core/utils/study_level.dart';
import '../onboarding/onboarding_m2_constants.dart';
import 'eligibility_pdf.dart';
import 'eligibility_result_ui.dart';
import 'eligibility_simulator_data.dart';
import 'eligibility_visa_widgets.dart';
import 'student_visa_texts.dart';

/// M11 — Simulateur d'éligibilité : quelques réponses → 🟢/🟡/🔴 par destination,
/// ou ⛔ quand elle refuse le visa étudiant à cet élève, + PDF.
///
/// Vie privée : la nationalité et le pays de résidence choisis ici ne vivent que
/// dans cet écran. Ils ne sont ni enregistrés (le profil ne change pas), ni
/// envoyés, ni mesurés ([UnrecordedScreen]), et le PDF ne les écrit pas.
class EligibilitySimulatorScreen extends StatefulWidget {
  const EligibilitySimulatorScreen({super.key});

  @override
  State<EligibilitySimulatorScreen> createState() =>
      _EligibilitySimulatorScreenState();
}

class _EligibilitySimulatorScreenState
    extends State<EligibilitySimulatorScreen> {
  static const _engine = EligibilityEngine();

  late EligibilityInput _input;
  final _budgetCtrl = TextEditingController();

  /// Le pays de résidence du profil, pour dire à l'élève d'où vient la réponse.
  String? _profileResidenceCode;

  /// Les réponses du dernier « Évaluer », ou `null` avant. Les résultats en sont
  /// recalculés à chaque affichage : la liste des refus de visa peut arriver du
  /// serveur pendant que l'élève les lit.
  EligibilityInput? _evaluated;

  /// Le début des résultats : un pays choisi plus bas les réordonne.
  final _resultsKey = GlobalKey();

  AppController get _controller => Get.find<AppController>();

  @override
  void initState() {
    super.initState();
    final profile = _controller.profile;
    _input = profile != null
        ? EligibilityInput.fromProfile(profile)
        : const EligibilityInput();
    _profileResidenceCode = _input.residenceCode;
    // Normalise any legacy/raw level ("L1", "M1"…) to a canonical label so the
    // dropdown (whose items are canonical) never receives an unknown value.
    final level = normalizeStudentLevel(_input.studyLevel);
    _input = _input.copyWith(
      studyLevel: level?.labelFr,
      clearStudyLevel: level == null,
    );
    // La série ne se demande qu'en Terminale et en première année. Reprise du
    // profil d'un élève plus avancé, elle restait cachée à l'écran mais
    // s'imprimait dans le bilan en PDF.
    final asksBacSeries = level?.needsBacSeries ?? false;
    if (!asksBacSeries || !onboardingBacSeries.contains(_input.bacSeries)) {
      _input = _input.copyWith(clearBacSeries: true);
    }
    if (_input.monthlyBudgetEur != null) {
      _budgetCtrl.text = _input.monthlyBudgetEur.toString();
    }
  }

  @override
  void dispose() {
    _budgetCtrl.dispose();
    super.dispose();
  }

  void _evaluate() {
    FocusScope.of(context).unfocus();
    final budget = int.tryParse(_budgetCtrl.text.trim());
    setState(() {
      _input = _input.copyWith(
        monthlyBudgetEur: budget,
        clearBudget: budget == null,
      );
      _evaluated = _input;
    });
    // Les résultats s'affichent sous le bouton, hors de l'écran : sans cela, rien
    // ne semble se passer.
    _showResultsStart();
  }

  List<EligibilityResult> _resultsFor(EligibilityInput input) =>
      _engine.evaluate(
        input,
        visaRestrictions: RemoteFeatureFlags.instance.studentVisaRestrictions,
      );

  /// Ouvre le choix de la nationalité ou du pays de résidence.
  ///
  /// Le choix vaut tout de suite pour les résultats DÉJÀ affichés, sans attendre
  /// « Évaluer » : un « Éligible » calculé pour un autre pays ne doit ni rester à
  /// l'écran, ni partir dans le PDF.
  Future<void> _pickCountry(
    VisaRestrictionBasis basis, {
    bool fromResults = false,
  }) async {
    // Sinon le clavier du budget remonte quand la feuille se ferme.
    FocusScope.of(context).unfocus();
    final residence = basis == VisaRestrictionBasis.residence;
    final pick = await showCountryPickerSheet(
      context,
      title: residence
          ? 'quiz_visa_pick_residence'.tr
          : 'quiz_visa_pick_nationality'.tr,
      selectedIso2: residence ? _input.residenceCode : _input.nationalityCode,
    );
    final code = pick?.country?.iso2;
    if (!mounted || code == null) return;
    EligibilityInput withCountry(EligibilityInput input) => residence
        ? input.copyWith(residenceCode: code)
        : input.copyWith(nationalityCode: code);
    setState(() {
      _input = withCountry(_input);
      final evaluated = _evaluated;
      if (evaluated != null) _evaluated = withCountry(evaluated);
    });
    if (fromResults) _showResultsStart();
  }

  void _showResultsStart() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final start = _resultsKey.currentContext;
      if (start == null || !start.mounted) return;
      final motion = KpbMotion.of(start);
      Scrollable.ensureVisible(
        start,
        duration: motion.page,
        curve: motion.curve,
      );
    });
  }

  Future<void> _exportPdf() async {
    final evaluated = _evaluated;
    if (evaluated == null) return;
    try {
      await shareEligibilityPdf(
        input: evaluated,
        results: _resultsFor(evaluated),
        localeCode: _controller.localeCode,
        studentName: _controller.profile?.fullName,
      );
    } catch (_) {
      KpbToast.error(
        'eligibility_export_failed_body'.tr,
        title: 'eligibility_export_failed_title'.tr,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final evaluated = _evaluated;
    return UnrecordedScreen(
      child: Scaffold(
        backgroundColor: context.kpb.pageBg,
        appBar: AppBar(
          // Le titre se réduit au lieu d'être coupé (360 pt, texte ×1,5).
          title: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text('eligibility_simulator_title'.tr),
          ),
          backgroundColor: Colors.transparent,
        ),
        body: ListView(
          padding: const EdgeInsets.all(KpbSpacing.pagePad),
          children: [
            const _IntroCard(),
            const SizedBox(height: KpbSpacing.lg),
            _buildForm(context),
            const SizedBox(height: KpbSpacing.lg),
            FilledButton.icon(
              style: FilledButton.styleFrom(padding: eligibilityButtonPadding),
              onPressed: _evaluate,
              icon: const Icon(Icons.travel_explore_rounded),
              label: Text('evaluate_eligibility'.tr),
            ),
            if (evaluated != null)
              ValueListenableBuilder<int>(
                valueListenable: RemoteFeatureFlags.instance.flagsVersion,
                builder: (context, _, __) => _buildResults(evaluated),
              ),
          ],
        ),
      ),
    );
  }

  /// Une seule colonne : son début reste joignable depuis « Évaluer » et depuis le
  /// bas de la liste (voir [_showResultsStart]).
  Widget _buildResults(EligibilityInput evaluated) {
    final results = _resultsFor(evaluated);
    final localeCode = _controller.localeCode;
    void pick(VisaRestrictionBasis basis) =>
        _pickCountry(basis, fromResults: true);

    // Une annonce par carte : TalkBack et VoiceOver liraient sinon les dix
    // destinations d'une traite, sans pouvoir passer de l'une à l'autre.
    Widget card(Widget child) => Padding(
          padding: const EdgeInsets.only(bottom: KpbSpacing.md),
          child: Semantics(container: true, child: child),
        );

    return Column(
      key: _resultsKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: KpbSpacing.xl),
        _Summary(results: results, localeCode: localeCode),
        const SizedBox(height: KpbSpacing.md),
        for (final basis in VisaRestrictionBasis.values)
          if (results.any((r) => r.missing == basis))
            card(EligibilityVisaPrompt(
              key: ValueKey('eligibility_visa_prompt_${basis.name}'),
              basis: basis,
              destinations:
                  _names(results.where((r) => r.missing == basis), localeCode),
              onPick: () => pick(basis),
            )),
        for (final result in results)
          card(_ResultCard(
            key: ValueKey('eligibility_result_${result.rule.countryId}'),
            result: result,
            localeCode: localeCode,
            onPickCountry: pick,
          )),
        const SizedBox(height: KpbSpacing.sm),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(padding: eligibilityButtonPadding),
          onPressed: _exportPdf,
          icon: const Icon(Icons.picture_as_pdf_outlined),
          label: Text('eligibility_export_pdf'.tr),
        ),
        const SizedBox(height: KpbSpacing.lg),
      ],
    );
  }

  Widget _buildForm(BuildContext context) {
    final localeCode = _controller.localeCode;
    final residenceCode = _input.residenceCode;
    // Le thème sombre laisse un texte foncé dans ces champs : la couleur se pose
    // ici, avec le fond du menu qu'ils ouvrent.
    final textTheme = Theme.of(context).textTheme;
    final fieldColor = context.kpb.textPrimary;
    final choiceStyle = textTheme.titleMedium?.copyWith(color: fieldColor);
    final menuColor = context.kpb.cardBg;
    return KpbCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('eligibility_your_info'.tr, style: context.kpb.tsTitleMd),
          const SizedBox(height: KpbSpacing.md),
          EligibilityCountryField(
            key: const ValueKey('eligibility_nationality'),
            label: 'eligibility_nationality'.tr,
            help: 'eligibility_nationality_help'.tr,
            icon: Icons.badge_outlined,
            countryCode: _input.nationalityCode,
            localeCode: localeCode,
            onTap: () => _pickCountry(VisaRestrictionBasis.nationality),
          ),
          const SizedBox(height: KpbSpacing.lg),
          EligibilityCountryField(
            key: const ValueKey('eligibility_residence'),
            label: 'eligibility_residence'.tr,
            help:
                residenceCode != null && residenceCode == _profileResidenceCode
                    ? 'eligibility_residence_from_profile'.tr
                    : 'eligibility_residence_help'.tr,
            icon: Icons.home_outlined,
            countryCode: residenceCode,
            localeCode: localeCode,
            onTap: () => _pickCountry(VisaRestrictionBasis.residence),
          ),
          const SizedBox(height: KpbSpacing.lg),
          DropdownButtonFormField<String>(
            initialValue: _input.studyLevel,
            isExpanded: true,
            style: choiceStyle,
            dropdownColor: menuColor,
            decoration: InputDecoration(
              labelText: 'eligibility_current_study_level'.tr,
              prefixIcon: Icon(Icons.school_outlined, size: 20),
            ),
            items: onboardingStudyLevels
                .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                .toList(),
            onChanged: (v) => setState(() {
              _input = _input.copyWith(studyLevel: v);
              if (v == null || !studyLevelNeedsBacSeries(v)) {
                _input = _input.copyWith(clearBacSeries: true);
              }
            }),
          ),
          if (_input.studyLevel != null &&
              studyLevelNeedsBacSeries(_input.studyLevel!)) ...[
            const SizedBox(height: KpbSpacing.md),
            DropdownButtonFormField<String>(
              initialValue: _input.bacSeries,
              isExpanded: true,
              style: choiceStyle,
              dropdownColor: menuColor,
              decoration: InputDecoration(
                labelText: 'eligibility_bac_series'.tr,
                prefixIcon: Icon(Icons.workspace_premium_outlined, size: 20),
              ),
              items: onboardingBacSeries
                  .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                  .toList(),
              onChanged: (v) =>
                  setState(() => _input = _input.copyWith(bacSeries: v)),
            ),
          ],
          const SizedBox(height: KpbSpacing.md),
          TextField(
            controller: _budgetCtrl,
            style: textTheme.bodyLarge?.copyWith(color: fieldColor),
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: 'eligibility_monthly_budget_eur'.tr,
              hintText: 'eligibility_budget_hint'.tr,
              prefixIcon: Icon(Icons.euro_rounded, size: 20),
            ),
          ),
          const SizedBox(height: KpbSpacing.lg),
          _LangSelector(
            label: 'eligibility_french_level'.tr,
            value: _input.frenchLevel,
            onChanged: (v) =>
                setState(() => _input = _input.copyWith(frenchLevel: v)),
          ),
          const SizedBox(height: KpbSpacing.md),
          _LangSelector(
            label: 'eligibility_english_level'.tr,
            value: _input.englishLevel,
            onChanged: (v) =>
                setState(() => _input = _input.copyWith(englishLevel: v)),
          ),
        ],
      ),
    );
  }
}

/// Des destinations nommées, séparées par des virgules.
String _names(Iterable<EligibilityResult> results, String localeCode) =>
    results.map((r) => r.rule.nameFor(localeCode)).join(', ');

class _IntroCard extends StatelessWidget {
  const _IntroCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(KpbSpacing.md),
      decoration: BoxDecoration(
        gradient: KpbColors.heroGradient,
        borderRadius: KpbRadius.lgBr,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'eligibility_hook'.tr,
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'eligibility_intro'
                .trParams({'count': '${kEligibilityRules.length}'}),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.9),
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _LangSelector extends StatelessWidget {
  const _LangSelector({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final LangLevel value;
  final ValueChanged<LangLevel> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.kpb.tsLabel),
        const SizedBox(height: 6),
        Wrap(
          spacing: KpbSpacing.sm,
          children: LangLevel.values.map((level) {
            return ChoiceChip(
              label: Text(level.labelFr),
              selected: value == level,
              onSelected: (_) => onChanged(level),
            );
          }).toList(),
        ),
      ],
    );
  }
}

/// Le résumé chiffré : les verdicts, et eux seuls. Une destination qui refuse le
/// visa étudiant est comptée à part, nommée, dans sa propre ligne.
class _Summary extends StatelessWidget {
  const _Summary({required this.results, required this.localeCode});

  final List<EligibilityResult> results;
  final String localeCode;

  @override
  Widget build(BuildContext context) {
    int count(EligibilityVerdict verdict) =>
        results.where((r) => r.verdict == verdict).length;
    final refused = results.where((r) => r.visaRefused);
    final (accent, background) = EligibilityTone.error.colors(context);

    // Relu par TalkBack / VoiceOver quand un pays choisi change les chiffres.
    return MergeSemantics(
      child: Semantics(
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: _SummaryChip(
                    count: count(EligibilityVerdict.eligible),
                    label: 'eligibility_summary_eligible'.tr,
                    tone: EligibilityTone.success,
                  ),
                ),
                const SizedBox(width: KpbSpacing.sm),
                Expanded(
                  child: _SummaryChip(
                    count: count(EligibilityVerdict.eligibleWithConditions),
                    label: 'eligibility_summary_conditions'.tr,
                    tone: EligibilityTone.warning,
                  ),
                ),
                const SizedBox(width: KpbSpacing.sm),
                Expanded(
                  child: _SummaryChip(
                    count: count(EligibilityVerdict.notEligible),
                    label: 'eligibility_summary_to_prepare'.tr,
                    tone: EligibilityTone.error,
                  ),
                ),
              ],
            ),
            if (refused.isNotEmpty)
              Container(
                key: const ValueKey('eligibility_visa_refused_summary'),
                margin: const EdgeInsets.only(top: KpbSpacing.sm),
                padding: const EdgeInsets.all(KpbSpacing.sm),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: KpbRadius.mdBr,
                  border: Border.all(color: accent.withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.block_rounded, color: accent, size: 20),
                    const SizedBox(width: KpbSpacing.sm),
                    Expanded(
                      child: Text(
                        'eligibility_visa_refused_summary'.trParams({
                          'count': '${refused.length}',
                          'destinations': _names(refused, localeCode),
                        }),
                        style: KpbTextStyles.label.copyWith(color: accent),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({
    required this.count,
    required this.label,
    required this.tone,
  });

  final int count;
  final String label;
  final EligibilityTone tone;

  @override
  Widget build(BuildContext context) {
    final (accent, background) = tone.colors(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: KpbSpacing.sm),
      decoration: BoxDecoration(
        color: background,
        borderRadius: KpbRadius.mdBr,
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          Text('$count', style: KpbTextStyles.titleLg.copyWith(color: accent)),
          Text(label,
              style: KpbTextStyles.caption.copyWith(color: accent),
              textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    super.key,
    required this.result,
    required this.localeCode,
    required this.onPickCountry,
  });

  final EligibilityResult result;
  final String localeCode;
  final ValueChanged<VisaRestrictionBasis> onPickCountry;

  EligibilityTone get _tone => switch (result.verdict) {
        final verdict? => EligibilityTone.of(verdict),
        null =>
          result.visaRefused ? EligibilityTone.error : EligibilityTone.warning,
      };

  @override
  Widget build(BuildContext context) {
    final (accent, _) = _tone.colors(context);
    return KpbCard(
      border: Border.all(color: accent.withValues(alpha: 0.35)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(result.rule.flag, style: const TextStyle(fontSize: 26)),
              const SizedBox(width: KpbSpacing.sm),
              Expanded(
                child: Text(
                  result.rule.nameFor(localeCode),
                  style: context.kpb.tsTitleMd,
                ),
              ),
              KpbBadge(
                // Le verdict, jamais un pourcentage : le score est une somme
                // de points budget/langue/niveau, pas une probabilité, et un
                // « 80 % » se lit comme des chances.
                label: result.statusEmoji,
                color: accent,
                small: true,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(result.statusLabel,
              style: KpbTextStyles.label.copyWith(color: accent)),
          const SizedBox(height: KpbSpacing.sm),
          if (result.verdict == null)
            EligibilityVisaDetails(
              result: result,
              localeCode: localeCode,
              onPick: onPickCountry,
            )
          else
            ..._verdictBody(context, accent),
        ],
      ),
    );
  }

  List<Widget> _verdictBody(BuildContext context, Color accent) {
    // La destination refuse des visas étudiants, mais pas à cet élève.
    final visa = result.visa.restriction == null
        ? null
        : StudentVisaTexts(result.visa, localeCode: localeCode);
    final sourceUrl = visa?.sourceUrl;
    return [
      // Muette : lue, elle dirait « 80 » (voir la pastille du verdict).
      ExcludeSemantics(
        child: ClipRRect(
          borderRadius: KpbRadius.pillBr,
          child: LinearProgressIndicator(
            value: result.score / 100,
            minHeight: 6,
            backgroundColor: context.kpb.gray100,
            color: accent,
          ),
        ),
      ),
      const SizedBox(height: KpbSpacing.md),
      for (final reason in [
        ...result.reasons,
        if (visa != null) visa.clearReason,
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.circle, size: 6, color: context.kpb.textMuted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(reason, style: context.kpb.tsBodySm),
              ),
            ],
          ),
        ),
      const SizedBox(height: KpbSpacing.sm),
      Container(
        padding: const EdgeInsets.all(KpbSpacing.sm),
        decoration: BoxDecoration(
          color: context.kpb.gray50,
          borderRadius: KpbRadius.smBr,
        ),
        child: Text(
          result.advice,
          style:
              KpbTextStyles.caption.copyWith(color: context.kpb.textSecondary),
        ),
      ),
      if (sourceUrl != null)
        SizedBox(
          width: double.infinity,
          child:
              EligibilityVisaOfficialButton(result.rule.countryId, sourceUrl),
        ),
    ];
  }
}
