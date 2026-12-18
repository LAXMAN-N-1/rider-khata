import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/categories_helper.dart';
import 'package:rider_khata/core/formatters.dart';

class DailyReportRow {
  final String date;
  final int orders;
  final double hours;
  final int incomePaise;
  final int spendPaise;
  final String? dayKm;
  final String? orderKm;
  final String? deadKm;
  final String? mileage;
  final String? tallyLabel;

  const DailyReportRow({
    required this.date,
    required this.orders,
    required this.hours,
    required this.incomePaise,
    required this.spendPaise,
    this.dayKm,
    this.orderKm,
    this.deadKm,
    this.mileage,
    this.tallyLabel,
  });

  int get netPaise => incomePaise - spendPaise;
}

class ReportExportPayload {
  final UserOut user;
  final AppConfigOut? config;
  final String fromDate;
  final String toDate;
  final ReportSummaryOut summary;
  final SpendAnalysisOut spendAnalysis;
  final List<IncomeOut> incomes;
  final List<SpendOut> spends;
  final List<TargetOut> targets;
  final List<DayMetricsOut> days;
  final List<OrderOut> orders;
  final bool includeSpendList;

  const ReportExportPayload({
    required this.user,
    required this.config,
    required this.fromDate,
    required this.toDate,
    required this.summary,
    required this.spendAnalysis,
    required this.incomes,
    required this.spends,
    required this.targets,
    this.days = const [],
    this.orders = const [],
    required this.includeSpendList,
  });

  String get fileStem => 'RiderKhata_${fromDate}_to_$toDate';
}

class ReportPdfService {
  ReportPdfService._();

  static Future<pw.ThemeData> loadPdfTheme({
    ByteData? regularFont,
    ByteData? boldFont,
  }) async {
    final regData =
        regularFont ?? await rootBundle.load('assets/fonts/NotoSans-Regular.ttf');
    final boldData =
        boldFont ?? await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');
    return pw.ThemeData.withFont(
      base: pw.Font.ttf(regData),
      bold: pw.Font.ttf(boldData),
    );
  }

  static List<DailyReportRow> buildDailyRows(
    List<IncomeOut> incomes,
    List<SpendOut> spends, {
    List<DayMetricsOut> days = const [],
  }) {
    if (days.isNotEmpty) {
      final activeDays = days
          .where(
            (d) =>
                (d.earningsPaise ?? 0) > 0 ||
                (d.spendPaise ?? 0) > 0 ||
                (d.ordersCount ?? 0) > 0 ||
                d.dayKm != null,
          )
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date));
      return activeDays
          .map(
            (d) => DailyReportRow(
              date: d.date,
              orders: d.ordersCount ?? 0,
              hours: double.tryParse(d.hoursWorked ?? '0.00') ?? 0.0,
              incomePaise: d.earningsPaise ?? 0,
              spendPaise: d.spendPaise ?? 0,
              dayKm: d.dayKm,
              orderKm: d.orderKm,
              deadKm: d.deadKm,
              mileage: d.fuel.dayMileageKmL,
              tallyLabel: d.tally.badgeLabel,
            ),
          )
          .toList();
    }
    final byDate = <String, ({int orders, double hours, int inc, int spd})>{};
    for (final inc in incomes) {
      final cur = byDate[inc.entryDate] ?? (orders: 0, hours: 0.0, inc: 0, spd: 0);
      byDate[inc.entryDate] = (
        orders: cur.orders + inc.ordersCount,
        hours: cur.hours + (double.tryParse(inc.hoursWorked) ?? 0.0),
        inc: cur.inc + inc.totalPaise,
        spd: cur.spd,
      );
    }
    for (final spd in spends) {
      final cur = byDate[spd.entryDate] ?? (orders: 0, hours: 0.0, inc: 0, spd: 0);
      byDate[spd.entryDate] = (
        orders: cur.orders,
        hours: cur.hours,
        inc: cur.inc,
        spd: cur.spd + spd.amountPaise,
      );
    }

    final dates = byDate.keys.toList()..sort();
    return dates.map((d) {
      final r = byDate[d]!;
      return DailyReportRow(
        date: d,
        orders: r.orders,
        hours: r.hours,
        incomePaise: r.inc,
        spendPaise: r.spd,
      );
    }).toList();
  }

  static Future<Uint8List> buildPdfBytes(
    ReportExportPayload data, {
    ByteData? regularFont,
    ByteData? boldFont,
    String? generatedOnDate,
  }) async {
    final theme = await loadPdfTheme(
      regularFont: regularFont,
      boldFont: boldFont,
    );
    final doc = pw.Document(theme: theme);
    final summary = data.summary;
    final keptPercent = summary.income.totalPaise > 0
        ? ((summary.netProfitPaise * 100) / summary.income.totalPaise).round()
        : 0;
    final dailyRows = buildDailyRows(data.incomes, data.spends, days: data.days);
    final generatedStr =
        generatedOnDate ?? IstDateHelper.formatFriendlyDate(IstDateHelper.todayIstString());

    const brandRed = PdfColor.fromInt(0xFFE23744);
    const brandGreen = PdfColor.fromInt(0xFF1F9D55);
    const softGray = PdfColor.fromInt(0xFFF4F4F6);
    const borderGray = PdfColor.fromInt(0xFFE0E0E5);
    const mutedText = PdfColor.fromInt(0xFF666670);

    final isEmptyPeriod = summary.income.totalPaise == 0 &&
        summary.spendTotalPaise == 0 &&
        data.incomes.isEmpty &&
        data.spends.isEmpty;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        footer: (context) => pw.Container(
          margin: const pw.EdgeInsets.only(top: 10),
          padding: const pw.EdgeInsets.only(top: 6),
          decoration: const pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: borderGray)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Generated by Rider Khata',
                style: const pw.TextStyle(fontSize: 9, color: mutedText),
              ),
              pw.Text(
                'Page ${context.pageNumber} of ${context.pagesCount}',
                style: const pw.TextStyle(fontSize: 9, color: mutedText),
              ),
            ],
          ),
        ),
        build: (context) {
          final widgets = <pw.Widget>[
            // Header
            pw.Container(
              padding: const pw.EdgeInsets.all(14),
              decoration: pw.BoxDecoration(
                color: softGray,
                borderRadius: pw.BorderRadius.circular(8),
                border: pw.Border.all(color: borderGray),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Rider Khata',
                        style: pw.TextStyle(
                          fontSize: 20,
                          fontWeight: pw.FontWeight.bold,
                          color: brandRed,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        '${data.user.name} • Zomato ID: ${data.user.zomatoId}',
                        style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
                      ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'Period: ${IstDateHelper.formatFriendlyDate(data.fromDate)} – ${IstDateHelper.formatFriendlyDate(data.toDate)}',
                        style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                      ),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        'Generated: $generatedStr',
                        style: const pw.TextStyle(fontSize: 9, color: mutedText),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 14),
          ];

          if (isEmptyPeriod) {
            widgets.add(
              pw.Container(
                padding: const pw.EdgeInsets.all(20),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: borderGray),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Center(
                  child: pw.Text(
                    'No earnings or spends logged for this period (${data.fromDate} to ${data.toDate}).',
                    style: const pw.TextStyle(fontSize: 12, color: mutedText),
                  ),
                ),
              ),
            );
            return widgets;
          }

          // Summary & Performance boxes
          widgets.addAll([
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(12),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: borderGray),
                      borderRadius: pw.BorderRadius.circular(8),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'Summary',
                          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
                        ),
                        pw.SizedBox(height: 6),
                        _kv(
                          'Total Income',
                          MoneyFormatter.formatInr(summary.income.totalPaise, showPlusSign: true),
                          color: brandGreen,
                        ),
                        _kv(
                          '  Order Earnings',
                          MoneyFormatter.formatInr(summary.income.orderEarningsPaise),
                        ),
                        _kv(
                          '  Incentive',
                          MoneyFormatter.formatInr(summary.income.incentivePaise),
                        ),
                        _kv(
                          '  Tips',
                          MoneyFormatter.formatInr(summary.income.tipsPaise),
                        ),
                        _kv(
                          'Total Spend',
                          '-${MoneyFormatter.formatInr(summary.spendTotalPaise)}',
                          color: brandRed,
                        ),
                        _kv(
                          'Net Profit ($keptPercent% kept)',
                          MoneyFormatter.formatInr(summary.netProfitPaise, showPlusSign: true),
                          color: summary.netProfitPaise >= 0 ? brandGreen : brandRed,
                          bold: true,
                        ),
                        _kv(
                          'Saved to Targets',
                          MoneyFormatter.formatInr(summary.contributionsTotalPaise),
                        ),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 12),
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(12),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: borderGray),
                      borderRadius: pw.BorderRadius.circular(8),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'Performance',
                          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
                        ),
                        pw.SizedBox(height: 6),
                        _kv('Total Orders', '${summary.ordersCount}'),
                        _kv('Hours Worked', '${summary.hoursWorked}h'),
                        _kv(
                          'Per Order',
                          summary.perOrderPaise == null
                              ? '—'
                              : MoneyFormatter.formatInr(summary.perOrderPaise!),
                        ),
                        _kv(
                          'Per Hour',
                          summary.perHourPaise == null
                              ? '—'
                              : MoneyFormatter.formatInr(summary.perHourPaise!),
                        ),
                        _kv(
                          'Best Day',
                          summary.bestDay == null
                              ? '—'
                              : '${IstDateHelper.formatFriendlyDate(summary.bestDay!.date)} (${MoneyFormatter.formatInr(summary.bestDay!.incomePaise)})',
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 14),
          ]);

          final fuel = summary.fuel;
          if (fuel != null &&
              ((fuel.fuelCostPaise ?? 0) > 0 ||
                  fuel.averageMileage != null ||
                  (double.tryParse(fuel.kmRidden ?? '0') ?? 0) > 0)) {
            widgets.addAll([
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: borderGray),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Fuel & Mileage',
                      style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.SizedBox(height: 6),
                    _kv('KM Ridden', '${fuel.kmRidden ?? '0.0'} km'),
                    _kv('Fuel Bought', '${fuel.litres ?? '0.00'} L'),
                    _kv(
                      'Petrol Bought',
                      MoneyFormatter.formatInr(fuel.petrolBoughtPaise ?? fuel.fuelCostPaise ?? 0),
                      color: brandRed,
                    ),
                    if (fuel.fuelUsedCostPaise != null)
                      _kv(
                        'Fuel Used (${fuel.fuelConfidence == 'verified' ? 'Verified' : 'Est.'})',
                        '${MoneyFormatter.formatInr(fuel.fuelUsedCostPaise!)} (${fuel.fuelUsedLitres ?? '0'} L)',
                      ),
                    _kv(
                      'Average Mileage',
                      fuel.averageMileage != null ? '${fuel.averageMileage} km/l' : '-',
                      color: brandGreen,
                    ),
                    _kv(
                      'Earnings / km (${fuel.kmCoverageDays ?? 0} of ${fuel.totalLoggedDays ?? 0} days)',
                      fuel.earningsPerKmPaise != null
                          ? MoneyFormatter.formatInr(
                              fuel.earningsPerKmPaise!,
                              showDecimals: true,
                            )
                          : '-',
                    ),
                    if (fuel.incomeAfterFuelPaise != null)
                      _kv(
                        'Income after fuel (est.)',
                        MoneyFormatter.formatInr(fuel.incomeAfterFuelPaise!, showPlusSign: true),
                        color: brandGreen,
                      ),
                  ],
                ),
              ),
              pw.SizedBox(height: 14),
            ]);
          }

          // Daily Breakdown Table
          if (dailyRows.isNotEmpty) {
            widgets.addAll([
              pw.Text(
                'Daily Breakdown',
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 6),
              pw.TableHelper.fromTextArray(
                headerStyle: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
                cellStyle: const pw.TextStyle(fontSize: 9.5),
                headerDecoration: const pw.BoxDecoration(color: softGray),
                border: pw.TableBorder.all(color: borderGray, width: 0.5),
                cellAlignments: {
                  0: pw.Alignment.centerLeft,
                  1: pw.Alignment.centerRight,
                  2: pw.Alignment.centerRight,
                  3: pw.Alignment.centerRight,
                  4: pw.Alignment.centerRight,
                  5: pw.Alignment.centerRight,
                },
                headers: const ['Date', 'Orders', 'KM', 'km/l', 'Income', 'Spend', 'Net', 'Tally'],
                data: dailyRows
                    .map(
                      (r) => [
                        IstDateHelper.formatFriendlyDate(r.date),
                        '${r.orders}',
                        r.dayKm ?? (r.orderKm ?? '-'),
                        r.mileage ?? '-',
                        MoneyFormatter.formatInr(r.incomePaise),
                        MoneyFormatter.formatInr(r.spendPaise),
                        MoneyFormatter.formatInr(r.netPaise, showPlusSign: true),
                        r.tallyLabel ?? 'Day entry',
                      ],
                    )
                    .toList(),
              ),
              pw.SizedBox(height: 14),
            ]);
          }

          // Spend by category with colors
          if (data.spendAnalysis.categories.isNotEmpty) {
            widgets.addAll([
              pw.Text(
                'Spend by Category',
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 6),
              ...data.spendAnalysis.categories.map((cat) {
                final style = CategoriesHelper.styleFor(
                  cat.category,
                  data.config,
                  categoryId: cat.categoryId,
                  overrideName: cat.categoryName,
                  overrideColor: cat.color,
                  overrideIcon: cat.icon,
                );
                final pdfColor = PdfColor.fromInt(style.color.toARGB32());
                final pct = (double.tryParse(cat.percent) ?? 0).clamp(0.0, 100.0);
                return pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 6),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Row(
                            children: [
                              pw.Container(
                                width: 8,
                                height: 8,
                                decoration: pw.BoxDecoration(
                                  color: pdfColor,
                                  shape: pw.BoxShape.circle,
                                ),
                              ),
                              pw.SizedBox(width: 6),
                              pw.Text(style.name, style: const pw.TextStyle(fontSize: 10)),
                            ],
                          ),
                          pw.Text(
                            '${MoneyFormatter.formatInr(cat.amountPaise)} (${pct.toStringAsFixed(0)}%)',
                            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 3),
                      pw.Container(
                        height: 6,
                        width: double.infinity,
                        color: softGray,
                        child: pw.Align(
                          alignment: pw.Alignment.centerLeft,
                          child: pw.Container(
                            height: 6,
                            width: (pct / 100.0) * 530,
                            color: pdfColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
              pw.SizedBox(height: 10),
            ]);
          }

          // Targets table
          if (data.targets.isNotEmpty) {
            widgets.addAll([
              pw.Text(
                'Targets',
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 6),
              pw.TableHelper.fromTextArray(
                headerStyle: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
                cellStyle: const pw.TextStyle(fontSize: 9.5),
                headerDecoration: const pw.BoxDecoration(color: softGray),
                border: pw.TableBorder.all(color: borderGray, width: 0.5),
                headers: const ['Target', 'Paid', 'Remaining', 'Progress'],
                data: data.targets
                    .map(
                      (t) => [
                        t.name,
                        MoneyFormatter.formatInr(t.paidPaise),
                        MoneyFormatter.formatInr(t.remainingPaise),
                        '${(double.tryParse(t.progressPercent) ?? 0).toStringAsFixed(0)}%',
                      ],
                    )
                    .toList(),
              ),
              pw.SizedBox(height: 12),
            ]);
          }

          // Optional full spend ledger
          if (data.includeSpendList && data.spends.isNotEmpty) {
            widgets.addAll([
              pw.Text(
                'All Spends (${data.spends.length})',
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 6),
              pw.TableHelper.fromTextArray(
                headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
                cellStyle: const pw.TextStyle(fontSize: 9),
                headerDecoration: const pw.BoxDecoration(color: softGray),
                border: pw.TableBorder.all(color: borderGray, width: 0.5),
                headers: const ['Date', 'Category', 'Amount', 'Note'],
                data: data.spends.map((s) {
                  final style = CategoriesHelper.styleFor(
                    s.category,
                    data.config,
                    categoryId: s.categoryId,
                    overrideName: s.categoryName,
                    overrideColor: s.categoryColor,
                    overrideIcon: s.categoryIcon,
                  );
                  return [
                    IstDateHelper.formatFriendlyDate(s.entryDate),
                    style.name,
                    MoneyFormatter.formatInr(s.amountPaise),
                    s.note ?? '',
                  ];
                }).toList(),
              ),
            ]);
          }

          return widgets;
        },
      ),
    );

    return doc.save();
  }

  static String buildCsv(ReportExportPayload data) {
    final buf = StringBuffer();
    buf.writeln('Type,Date,CategoryOrSplit,AmountINR,Orders,Hours,Note');
    for (final inc in data.incomes) {
      final note = (inc.note ?? '').replaceAll('"', '""');
      buf.writeln(
        'Income,${inc.entryDate},Total,${MoneyFormatter.paiseToApiString(inc.totalPaise)},${inc.ordersCount},${inc.hoursWorked},"$note"',
      );
    }
    for (final spd in data.spends) {
      final style = CategoriesHelper.styleFor(
        spd.category,
        data.config,
        categoryId: spd.categoryId,
        overrideName: spd.categoryName,
        overrideColor: spd.categoryColor,
        overrideIcon: spd.categoryIcon,
      );
      final note = (spd.note ?? '').replaceAll('"', '""');
      final name = style.name.replaceAll('"', '""');
      buf.writeln(
        'Spend,${spd.entryDate},"$name",-${MoneyFormatter.paiseToApiString(spd.amountPaise)},,,"$note"',
      );
    }
    for (final ord in data.orders) {
      final note = (ord.note ?? '').replaceAll('"', '""');
      buf.writeln(
        'Order,${ord.orderDate},${ord.kind},${MoneyFormatter.paiseToApiString(ord.totalPaise)},${ord.orderCount},${ord.orderKm},"$note"',
      );
    }
    for (final d in data.days) {
      if (d.dayKm == null && d.fuel.fuelUsedCostPaise == null) continue;
      buf.writeln(
        'DayMetrics,${d.date},"${d.tally.badgeLabel ?? ''}",${MoneyFormatter.paiseToApiString(d.earningsPaise ?? 0)},${d.ordersCount ?? 0},${d.dayKm ?? ''},"Fuel used: ${d.fuel.litres ?? ''} L (${d.fuel.dayMileageKmL ?? ''} km/l)"',
      );
    }
    return buf.toString();
  }

  static pw.Widget _kv(
    String label,
    String value, {
    PdfColor? color,
    bool bold = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: const pw.TextStyle(fontSize: 9.5)),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 9.5,
              color: color,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}
