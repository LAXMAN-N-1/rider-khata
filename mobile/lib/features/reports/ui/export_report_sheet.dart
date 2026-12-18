import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/income/providers/income_provider.dart';
import 'package:rider_khata/features/orders/providers/orders_provider.dart';
import 'package:rider_khata/features/reports/data/report_pdf_service.dart';
import 'package:rider_khata/features/reports/providers/reports_provider.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';
import 'package:rider_khata/features/targets/providers/targets_provider.dart';

enum ExportPeriodPreset { thisWeek, lastWeek, thisMonth, lastMonth, custom }

Future<void> showExportReportSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const _ExportReportSheet(),
  );
}

class _ExportReportSheet extends ConsumerStatefulWidget {
  const _ExportReportSheet();

  @override
  ConsumerState<_ExportReportSheet> createState() => _ExportReportSheetState();
}

class _ExportReportSheetState extends ConsumerState<_ExportReportSheet> {
  ExportPeriodPreset _preset = ExportPeriodPreset.thisWeek;
  DateTimeRange? _customRange;
  bool _includeSpendList = true;
  bool _busy = false;
  String? _error;

  (String, String) _resolveBounds() {
    final now = IstDateHelper.nowIst();
    final today = DateTime(now.year, now.month, now.day);
    final thisMon = today.subtract(Duration(days: today.weekday - 1));
    switch (_preset) {
      case ExportPeriodPreset.thisWeek:
        return (
          IstDateHelper.formatYyyyMmDd(thisMon),
          IstDateHelper.formatYyyyMmDd(thisMon.add(const Duration(days: 6))),
        );
      case ExportPeriodPreset.lastWeek:
        final prevMon = thisMon.subtract(const Duration(days: 7));
        return (
          IstDateHelper.formatYyyyMmDd(prevMon),
          IstDateHelper.formatYyyyMmDd(prevMon.add(const Duration(days: 6))),
        );
      case ExportPeriodPreset.thisMonth:
        final start = DateTime(today.year, today.month, 1);
        final end = DateTime(today.year, today.month + 1, 0);
        return (IstDateHelper.formatYyyyMmDd(start), IstDateHelper.formatYyyyMmDd(end));
      case ExportPeriodPreset.lastMonth:
        final start = DateTime(today.year, today.month - 1, 1);
        final end = DateTime(today.year, today.month, 0);
        return (IstDateHelper.formatYyyyMmDd(start), IstDateHelper.formatYyyyMmDd(end));
      case ExportPeriodPreset.custom:
        final r = _customRange ?? DateTimeRange(start: thisMon, end: today);
        return (
          IstDateHelper.formatYyyyMmDd(r.start),
          IstDateHelper.formatYyyyMmDd(r.end),
        );
    }
  }

  Future<List<IncomeOut>> _fetchAllIncome(String from, String to) async {
    final repo = ref.read(incomeRepositoryProvider);
    final items = <IncomeOut>[];
    var offset = 0;
    while (true) {
      final page = await repo.listIncome(from: from, to: to, limit: 200, offset: offset);
      items.addAll(page.items);
      if (items.length >= page.total || page.items.isEmpty) break;
      offset += page.items.length;
    }
    return items;
  }

  Future<List<SpendOut>> _fetchAllSpends(String from, String to) async {
    final repo = ref.read(spendsRepositoryProvider);
    final items = <SpendOut>[];
    var offset = 0;
    while (true) {
      final page = await repo.listSpends(from: from, to: to, limit: 200, offset: offset);
      items.addAll(page.items);
      if (items.length >= page.total || page.items.isEmpty) break;
      offset += page.items.length;
    }
    return items;
  }

  Future<List<OrderOut>> _fetchAllOrders(String from, String to) async {
    final repo = ref.read(ordersRepositoryProvider);
    final items = <OrderOut>[];
    var offset = 0;
    while (true) {
      final page = await repo.listOrders(from: from, to: to, limit: 200, offset: offset);
      items.addAll(page.items);
      if (items.length >= page.total || page.items.isEmpty) break;
      offset += page.items.length;
    }
    return items;
  }

  Future<ReportExportPayload> _loadPayload() async {
    final auth = ref.read(authProvider);
    final user = auth.user!;
    final (from, to) = _resolveBounds();
    final reportsRepo = ref.read(reportsRepositoryProvider);
    final targetsRepo = ref.read(targetsRepositoryProvider);
    final ordersRepo = ref.read(ordersRepositoryProvider);

    final periodParam = (_preset == ExportPeriodPreset.thisMonth ||
            _preset == ExportPeriodPreset.lastMonth)
        ? 'month'
        : 'week';

    final results = await Future.wait([
      reportsRepo.getSummary(period: periodParam, from: from, to: to),
      reportsRepo.getSpendAnalysis(period: periodParam, from: from, to: to),
      _fetchAllIncome(from, to),
      _fetchAllSpends(from, to),
      targetsRepo.listTargets(),
      ordersRepo.listDays(from: from, to: to),
      _fetchAllOrders(from, to),
    ]);

    return ReportExportPayload(
      user: user,
      config: auth.config,
      fromDate: from,
      toDate: to,
      summary: results[0] as ReportSummaryOut,
      spendAnalysis: results[1] as SpendAnalysisOut,
      incomes: results[2] as List<IncomeOut>,
      spends: results[3] as List<SpendOut>,
      targets: results[4] as List<TargetOut>,
      days: (results[5] as DayMetricsListOut).items,
      orders: results[6] as List<OrderOut>,
      includeSpendList: _includeSpendList,
    );
  }

  Future<void> _runAction(String mode) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final payload = await _loadPayload();
      if (mode == 'csv') {
        final csvBytes = Uint8List.fromList(utf8.encode(ReportPdfService.buildCsv(payload)));
        await FilePicker.saveFile(
          dialogTitle: 'Save CSV report',
          fileName: '${payload.fileStem}.csv',
          bytes: csvBytes,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('CSV exported')),
          );
          Navigator.of(context).pop();
        }
        return;
      }

      final pdfBytes = await ReportPdfService.buildPdfBytes(payload);
      final fileName = '${payload.fileStem}.pdf';
      if (mode == 'share') {
        await Printing.sharePdf(bytes: pdfBytes, filename: fileName);
      } else if (mode == 'preview') {
        await Printing.layoutPdf(
          name: fileName,
          onLayout: (_) async => pdfBytes,
        );
      } else if (mode == 'save') {
        await FilePicker.saveFile(
          dialogTitle: 'Save PDF report',
          fileName: fileName,
          bytes: pdfBytes,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Saved $fileName')),
          );
        }
      }
      if (mounted && mode != 'preview') {
        Navigator.of(context).pop();
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.detail);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (from, to) = _resolveBounds();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Export Report',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                '${IstDateHelper.formatFriendlyDate(from)} – ${IstDateHelper.formatFriendlyDate(to)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _presetChip(ExportPeriodPreset.thisWeek, 'This week'),
                  _presetChip(ExportPeriodPreset.lastWeek, 'Last week'),
                  _presetChip(ExportPeriodPreset.thisMonth, 'This month'),
                  _presetChip(ExportPeriodPreset.lastMonth, 'Last month'),
                  ChoiceChip(
                    selected: _preset == ExportPeriodPreset.custom,
                    label: const Text('Custom range'),
                    onSelected: _busy
                        ? null
                        : (_) async {
                            final now = IstDateHelper.nowIst();
                            final picked = await showDateRangePicker(
                              context: context,
                              firstDate: DateTime(2024, 1, 1),
                              lastDate: now,
                              initialDateRange: _customRange ??
                                  DateTimeRange(
                                    start: now.subtract(const Duration(days: 6)),
                                    end: now,
                                  ),
                            );
                            if (picked != null) {
                              setState(() {
                                _customRange = picked;
                                _preset = ExportPeriodPreset.custom;
                              });
                            }
                          },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Include full spend list'),
                subtitle: const Text('Lists every rupee spent with reason and note'),
                value: _includeSpendList,
                onChanged: _busy ? null : (v) => setState(() => _includeSpendList = v),
              ),
              if (_error != null) ...[
                const SizedBox(height: 6),
                Text(_error!, style: const TextStyle(color: AppColors.primaryRed)),
              ],
              if (_busy) ...[
                const SizedBox(height: 10),
                const LinearProgressIndicator(),
              ],
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _busy ? null : () => _runAction('share'),
                icon: const Icon(Icons.share_outlined),
                label: const Text('Share PDF (WhatsApp / Others)'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : () => _runAction('save'),
                      icon: const Icon(Icons.download_outlined),
                      label: const Text('Save PDF'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : () => _runAction('preview'),
                      icon: const Icon(Icons.visibility_outlined),
                      label: const Text('Preview'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _busy ? null : () => _runAction('csv'),
                icon: const Icon(Icons.table_chart_outlined),
                label: const Text('Export CSV (Excel / Sheets)'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _presetChip(ExportPeriodPreset preset, String label) {
    return ChoiceChip(
      selected: _preset == preset,
      label: Text(label),
      onSelected: _busy ? null : (_) => setState(() => _preset = preset),
    );
  }
}
