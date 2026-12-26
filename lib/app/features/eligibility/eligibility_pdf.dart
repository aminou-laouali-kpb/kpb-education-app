// M11 — PDF export for the eligibility simulator.
//
// Builds a one-page summary (student inputs + per-country verdicts) and hands
// it to the OS share sheet via the `printing` package. Avoids emoji/flags in
// the document because no font of the app draws them; uses coloured text labels
// instead.
//
// Vie privée : l'élève partage ce document avec qui il veut. Sa nationalité et
// son pays de résidence n'y sont jamais écrits — d'où des phrases propres au PDF
// (`eligibility_pdf_visa_*`), qui ne nomment pas le pays comparé.

import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/models/app_models.dart';
import '../../core/utils/whatsapp_utils.dart';
import 'eligibility_simulator_data.dart';
import 'student_visa_texts.dart';

/// Le petit corps du document, en points de papier.
const _small = 8.0;

PdfColor _statusColor(EligibilityResult result) => switch (result.verdict) {
      EligibilityVerdict.eligible => PdfColors.green700,
      EligibilityVerdict.eligibleWithConditions => PdfColors.orange700,
      EligibilityVerdict.notEligible => PdfColors.red700,
      null => result.visaRefused ? PdfColors.red700 : PdfColors.orange700,
    };

/// Ce que le document dit d'une destination : les raisons du verdict, ou
/// pourquoi il n'y en a pas.
List<String> _lines(EligibilityResult result, StudentVisaTexts? visa) {
  if (visa == null) return result.reasons;
  if (result.verdict != null) return [...result.reasons, visa.clearReason];
  final endLine = result.visaRefused ? visa.endLine(DateTime.now()) : null;
  final verifiedLine = visa.verifiedLine;
  return [
    result.visaRefused
        ? visa.byBasis(
            nationality: 'eligibility_pdf_visa_refused_nationality',
            residence: 'eligibility_pdf_visa_refused_residence',
          )
        : visa.byBasis(
            nationality: 'eligibility_pdf_visa_unknown_nationality',
            residence: 'eligibility_pdf_visa_unknown_residence',
          ),
    if (endLine != null) endLine,
    if (verifiedLine != null) verifiedLine,
  ];
}

pw.Widget _link(String label, String url) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 3),
      child: pw.UrlLink(
        destination: url,
        child: pw.Text(
          label,
          style: const pw.TextStyle(
            fontSize: _small,
            color: PdfColors.blue700,
            decoration: pw.TextDecoration.underline,
          ),
        ),
      ),
    );

/// La page officielle, et un conseiller quand le visa est refusé.
List<pw.Widget> _links(
  EligibilityResult result,
  StudentVisaTexts? visa,
  String localeCode,
) {
  final sourceUrl = visa?.sourceUrl;
  return [
    if (sourceUrl != null)
      // L'adresse du site : une fois imprimé, le lien ne se touche plus.
      _link(
        '${'student_visa_official_cta'.tr} (${Uri.parse(sourceUrl).host})',
        sourceUrl,
      ),
    if (result.visaRefused)
      _link(
        'eligibility_pdf_advisor'.tr,
        buildWhatsAppUri(
          prefill: 'eligibility_visa_whatsapp_prefill'
              .trParams({'destination': result.rule.nameFor(localeCode)}),
        ).toString(),
      ),
  ];
}

/// Inter, la police de l'app. Celles que tout lecteur de PDF connaît s'arrêtent au
/// latin de base : « € » sortait en case barrée, et des lettres de noms avec lui
/// (œ, ŋ, ɗ).
Future<pw.ThemeData> _theme() async {
  Future<pw.Font> inter(String weight) async =>
      pw.Font.ttf(await rootBundle.load('assets/fonts/Inter-$weight.ttf'));
  return pw.ThemeData.withFont(
    base: await inter('Regular'),
    bold: await inter('Bold'),
  );
}

Future<void> shareEligibilityPdf({
  required EligibilityInput input,
  required List<EligibilityResult> results,
  required String localeCode,
  String? studentName,
}) async {
  final doc = pw.Document(theme: await _theme());
  final now = DateTime.now();
  final dateStr =
      '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';

  pw.Widget inputLine(String label, String value) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(
              width: 130,
              child: pw.Text(label,
                  style: pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
            ),
            pw.Expanded(
              child: pw.Text(value, style: const pw.TextStyle(fontSize: 9)),
            ),
          ],
        ),
      );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (context) => [
        pw.Header(
          level: 0,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('KPB Education',
                  style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColor.fromInt(0xFF004AAD))),
              pw.Text('eligibility_pdf_title'.tr,
                  style: const pw.TextStyle(fontSize: 13)),
              pw.SizedBox(height: 2),
              pw.Text(
                  'eligibility_pdf_generated_on'
                      .trParams({'date': dateStr}), // date
                  style:
                      pw.TextStyle(fontSize: _small, color: PdfColors.grey600)),
            ],
          ),
        ),
        pw.SizedBox(height: 8),
        pw.Text('eligibility_pdf_your_profile'.tr,
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        if (studentName != null && studentName.trim().isNotEmpty)
          inputLine('eligibility_pdf_name'.tr, studentName),
        inputLine('eligibility_pdf_study_level'.tr,
            input.studyLevel ?? 'eligibility_pdf_not_provided'.tr),
        if ((input.bacSeries ?? '').isNotEmpty)
          inputLine('eligibility_bac_series'.tr, input.bacSeries!),
        inputLine(
            'eligibility_pdf_monthly_budget'.tr,
            input.monthlyBudgetEur != null
                ? 'eligibility_pdf_budget_per_month'
                    .trParams({'budget': '${input.monthlyBudgetEur}'})
                : 'eligibility_pdf_to_confirm'.tr),
        inputLine('eligibility_french_level'.tr, input.frenchLevel.labelFr),
        inputLine('eligibility_english_level'.tr, input.englishLevel.labelFr),
        pw.SizedBox(height: 4),
        pw.Text('eligibility_pdf_visa_privacy'.tr,
            style: pw.TextStyle(fontSize: _small, color: PdfColors.grey600)),
        pw.SizedBox(height: 14),
        pw.Text('eligibility_pdf_verdicts_by_destination'.tr,
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        ...results.map((r) {
          final visa = r.visa.restriction == null
              ? null
              : StudentVisaTexts(r.visa, localeCode: localeCode);
          // D'un seul tenant : un refus ne se lit pas à cheval sur deux pages, son
          // statut d'un côté et sa raison de l'autre.
          return pw.Inseparable(
            child: pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 8),
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey300),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(r.rule.nameFor(localeCode),
                          style: pw.TextStyle(
                              fontSize: 11, fontWeight: pw.FontWeight.bold)),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: pw.BoxDecoration(
                          color: _statusColor(r),
                          borderRadius: pw.BorderRadius.circular(4),
                        ),
                        child: pw.Text(
                          // Le statut seul : pas de « % » qui se lirait comme des
                          // chances (voir eligibility_simulator_screen.dart).
                          r.statusLabel.toUpperCase(),
                          style: const pw.TextStyle(
                              fontSize: _small, color: PdfColors.white),
                        ),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 3),
                  ..._lines(r, visa).map(
                    (line) => pw.Bullet(
                      text: line,
                      style: const pw.TextStyle(fontSize: _small),
                      bulletColor: PdfColors.grey500,
                    ),
                  ),
                  ..._links(r, visa, localeCode),
                ],
              ),
            ),
          );
        }),
        pw.SizedBox(height: 8),
        pw.Text(
          'eligibility_pdf_disclaimer'.tr,
          style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600),
        ),
      ],
    ),
  );

  await Printing.sharePdf(
    bytes: await doc.save(),
    filename: 'eligibilite_kpb.pdf',
  );
}
