import 'package:expenser/core/utils/formatters/date_labels.dart';
import 'package:expenser/core/utils/formatters/money.dart';
import 'package:expenser/core/utils/formatters/report_labels.dart';
import 'package:expenser/models/financial_report.dart';
import 'package:expenser/services/reports/report_delivery_service.dart';
import 'package:expenser/services/reports/report_pdf_layout.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Renders a [FinancialReport] as an A4 PDF using the app's Inter font, so
/// any currency code or category name prints correctly.
class ReportPdfService {
  ReportPdfService();

  static const _regularFont = 'assets/fonts/inter/Inter-Regular.ttf';
  static const _boldFont = 'assets/fonts/inter/Inter-Bold.ttf';

  pw.ThemeData? _theme;

  Future<pw.ThemeData> _loadTheme() async =>
      _theme ??= pw.ThemeData.withFont(
        base: pw.Font.ttf(await rootBundle.load(_regularFont)),
        bold: pw.Font.ttf(await rootBundle.load(_boldFont)),
      );

  Future<ReportDocument> build(
    FinancialReport report, {
    required String ownerName,
  }) async {
    final layout = ReportPdfLayout(report, ownerName: ownerName);
    final range = dateRangeLabel(report.range.start, report.range.end);
    final document = pw.Document(
      title: 'Xpenser report $range',
      author: 'Xpenser',
      theme: await _loadTheme(),
    );
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        footer: layout.footer,
        build: (_) => layout.build(),
      ),
    );

    return ReportDocument(
      bytes: await document.save(),
      fileName: reportFileName(report),
      subject: 'My Xpenser report: $range',
      body: _emailBody(report, range),
    );
  }

  String _emailBody(FinancialReport report, String range) {
    String money(double v) => formatMoney(v, report.currency);
    return [
      'Here is my Xpenser financial report for $range.',
      '',
      'Income: ${money(report.income)}',
      'Expenses: ${money(report.expense)}',
      'Net: ${money(report.net)}',
      if (report.topCategory case final top?) 'Top category: ${top.name}',
      '',
      'The full report is attached as a PDF.',
    ].join('\n');
  }
}

final reportPdfServiceProvider = Provider<ReportPdfService>(
  (_) => ReportPdfService(),
);
