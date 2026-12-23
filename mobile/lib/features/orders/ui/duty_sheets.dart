import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/design/mascot/ride_buddy_controller.dart';
import 'package:rider_khata/features/orders/providers/orders_provider.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';
import 'package:rider_khata/features/targets/ui/smart_set_aside_sheet.dart';

const _uuid = Uuid();

Future<void> showStartDutySheet(
  BuildContext context, {
  String? date,
  String? lastOdometerKm,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _StartDutySheet(
      date: date ?? IstDateHelper.todayIstString(),
      lastOdometerKm: lastOdometerKm,
    ),
  );
}

Future<void> showEndDutySheet(
  BuildContext context, {
  required DayMetricsOut day,
  String? lastOdometerKm,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _EndDutySheet(
      day: day,
      lastOdometerKm: lastOdometerKm,
    ),
  );
}

class _StartDutySheet extends ConsumerStatefulWidget {
  final String date;
  final String? lastOdometerKm;

  const _StartDutySheet({required this.date, this.lastOdometerKm});

  @override
  ConsumerState<_StartDutySheet> createState() => _StartDutySheetState();
}

class _StartDutySheetState extends ConsumerState<_StartDutySheet> {
  late final TextEditingController _odoCtrl;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _odoCtrl = TextEditingController(text: widget.lastOdometerKm ?? '');
  }

  @override
  void dispose() {
    _odoCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final odo = double.tryParse(_odoCtrl.text.trim());
    if (odo == null || odo < 0) {
      setState(() => _error = 'Enter your current bike odometer reading');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref.read(ordersRepositoryProvider).startDuty(
            DutyStartRequest(
              entryDate: widget.date,
              odometerStartKm: odo.toStringAsFixed(1),
              startedAt: DateTime.now().toUtc().toIso8601String(),
              clientId: _uuid.v4(),
            ),
          );
      refreshAllLedgerData(ref);
      ref.read(rideBuddyProvider.notifier).triggerPostDutyVisit();
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Duty started @ ${odo.toStringAsFixed(1)} km')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.detail;
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(left: 16, right: 16, bottom: bottomInset + 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppStrings.startDutyTitle,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            '${IstDateHelper.formatFriendlyDate(widget.date)} • Clock starts now',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _odoCtrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d{0,6}(\.\d?)?')),
            ],
            style: AppTheme.tabularAmountStyle.copyWith(fontSize: 22),
            decoration: InputDecoration(
              labelText: 'Start odometer (km)',
              suffixText: 'km',
              prefixIcon: const Icon(Icons.speed_outlined),
              errorText: _error,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _submitting ? null : _submit,
            icon: const Icon(Icons.play_arrow_outlined),
            label: Text(_submitting ? 'Starting...' : AppStrings.startDutyTitle),
          ),
        ],
      ),
    );
  }
}

class _EndDutySheet extends ConsumerStatefulWidget {
  final DayMetricsOut day;
  final String? lastOdometerKm;

  const _EndDutySheet({required this.day, this.lastOdometerKm});

  @override
  ConsumerState<_EndDutySheet> createState() => _EndDutySheetState();
}

class _EndDutySheetState extends ConsumerState<_EndDutySheet> {
  late final TextEditingController _orderEarningsCtrl;
  late final TextEditingController _incentiveCtrl;
  late final TextEditingController _tipsCtrl;
  late final TextEditingController _ordersCountCtrl;
  late final TextEditingController _hoursCtrl;
  late final TextEditingController _startOdoCtrl;
  late final TextEditingController _endOdoCtrl;
  late final String _actionClientId;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final day = widget.day;
    _actionClientId = day.dayEntryClientId ?? _uuid.v4();
    final t = day.tally;
    final hasClosed = day.dutyState == 'closed';

    final initOrderPaise = hasClosed
        ? (t.dayEntryOrderEarningsPaise ?? 0)
        : (t.ordersPayoutSumPaise ?? 0);
    final initIncPaise = hasClosed ? (t.dayEntryIncentivePaise ?? 0) : 0;
    final initTipsPaise = hasClosed
        ? (t.dayEntryTipsPaise ?? 0)
        : (t.ordersTipSumPaise ?? 0);
    final initCount = hasClosed
        ? (t.dayEntryOrdersCount ?? 0)
        : (t.ordersCountSum ?? 0);

    _orderEarningsCtrl = TextEditingController(
      text: initOrderPaise > 0 ? '${(initOrderPaise + 50) ~/ 100}' : '',
    );
    _incentiveCtrl = TextEditingController(
      text: initIncPaise > 0 ? '${(initIncPaise + 50) ~/ 100}' : '',
    );
    _tipsCtrl = TextEditingController(
      text: initTipsPaise > 0 ? '${(initTipsPaise + 50) ~/ 100}' : '',
    );
    _ordersCountCtrl = TextEditingController(
      text: initCount > 0 ? '$initCount' : '',
    );

    String initHours = '';
    final dayHoursStr = day.hoursWorked ?? '0.00';
    if (hasClosed && (double.tryParse(dayHoursStr) ?? 0) > 0) {
      initHours = dayHoursStr;
    } else if (day.dutyStartedAt != null) {
      final started = DateTime.tryParse(day.dutyStartedAt!)?.toUtc();
      if (started != null) {
        final mins = DateTime.now().toUtc().difference(started).inMinutes.clamp(0, 1440);
        initHours = (mins / 60.0).toStringAsFixed(2);
      }
    }
    _hoursCtrl = TextEditingController(text: initHours);
    _startOdoCtrl = TextEditingController(
      text: day.odometerStartKm ?? widget.lastOdometerKm ?? '',
    );
    _endOdoCtrl = TextEditingController(
      text: day.odometerEndKm ?? '',
    );

    for (final c in [
      _orderEarningsCtrl,
      _incentiveCtrl,
      _tipsCtrl,
      _ordersCountCtrl,
      _startOdoCtrl,
      _endOdoCtrl,
    ]) {
      c.addListener(() {
        if (mounted) setState(() => _error = null);
      });
    }
  }

  @override
  void dispose() {
    _orderEarningsCtrl.dispose();
    _incentiveCtrl.dispose();
    _tipsCtrl.dispose();
    _ordersCountCtrl.dispose();
    _hoursCtrl.dispose();
    _startOdoCtrl.dispose();
    _endOdoCtrl.dispose();
    super.dispose();
  }

  Future<bool> _confirmWarn(String title, String body) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Save anyway'),
          ),
        ],
      ),
    );
    return res == true;
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final oe = MoneyFormatter.parsePaise(_orderEarningsCtrl.text);
    final inc = MoneyFormatter.parsePaise(_incentiveCtrl.text);
    final tips = MoneyFormatter.parsePaise(_tipsCtrl.text);
    final orders = int.tryParse(_ordersCountCtrl.text.trim()) ?? 0;
    final hrs = double.tryParse(_hoursCtrl.text.trim().isEmpty ? '0' : _hoursCtrl.text.trim()) ?? 0;
    final startOdo = double.tryParse(_startOdoCtrl.text.trim());
    final endOdo = double.tryParse(_endOdoCtrl.text.trim());

    if (oe + inc + tips <= 0 && hrs <= 0) {
      setState(() => _error = AppStrings.errIncomeZero);
      return;
    }
    if (hrs > 24.0) {
      setState(() => _error = 'Hours worked cannot exceed 24 hours in a day');
      return;
    }
    if (startOdo != null && endOdo != null) {
      if (endOdo <= startOdo) {
        setState(() => _error = 'End odometer must be greater than start odometer');
        return;
      }
      if ((endOdo - startOdo) > 400) {
        setState(() => _error = 'Day km cannot exceed 400 km');
        return;
      }
    }

    if (hrs > 16.0) {
      final ok = await _confirmWarn(
        'Check hours worked',
        'You entered ${hrs.toStringAsFixed(1)} hours for one day. Save anyway?',
      );
      if (!ok || !mounted) return;
    }
    if (orders > 45) {
      final ok = await _confirmWarn(
        'Check order count',
        'You entered $orders orders for one day. Save anyway?',
      );
      if (!ok || !mounted) return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final res = await ref.read(ordersRepositoryProvider).upsertDayEntry(
            widget.day.date,
            DayEntryUpsertRequest(
              orderEarningsPaise: oe,
              incentivePaise: inc,
              tipsPaise: tips,
              ordersCount: orders,
              hoursWorked: hrs.toStringAsFixed(2),
              odometerStartKm: startOdo?.toStringAsFixed(1),
              odometerEndKm: endOdo?.toStringAsFixed(1),
              dutyStartedAt: widget.day.dutyStartedAt,
              dutyEndedAt: widget.day.dutyEndedAt ?? DateTime.now().toUtc().toIso8601String(),
              clientId: _actionClientId,
            ),
          );
      refreshAllLedgerData(ref);
      ref.read(rideBuddyProvider.notifier).triggerPostDutyVisit();
      if (mounted) {
        Navigator.of(context).pop();
        final netP = res.netProfitPaise ?? 0;
        final earnP = res.earningsPaise ?? 0;
        final suggestedPaise = ((netP > 0 ? netP : earnP) * 0.2).round();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Day saved • ${res.tally.badgeLabel ?? 'Updated'}'),
            action: suggestedPaise >= 10000
                ? SnackBarAction(
                    label: 'Set aside',
                    onPressed: () {
                      showSmartSetAsideSheet(
                        context,
                        suggestedAmountPaise: suggestedPaise,
                        contributionDate: widget.day.date,
                      );
                    },
                  )
                : null,
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.detail;
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final t = widget.day.tally;
    final ordersPayoutSum = t.ordersPayoutSumPaise ?? 0;
    final ordersCountSum = t.ordersCountSum ?? 0;
    final oe = MoneyFormatter.parsePaise(_orderEarningsCtrl.text);
    final count = int.tryParse(_ordersCountCtrl.text.trim()) ?? 0;
    final diff = oe - ordersPayoutSum;
    final countDiff = count - ordersCountSum;

    String previewStatus;
    Color previewColor;
    if (ordersCountSum == 0) {
      previewStatus = 'Using your day entry. Add orders to compare.';
      previewColor = AppColors.successGreen;
    } else if (diff < -100 || countDiff < 0) {
      previewStatus = 'Check: logged orders exceed day total';
      previewColor = AppColors.negativeRed;
    } else if (diff > 100 || countDiff > 0) {
      final miss = diff > 0 ? MoneyFormatter.formatInr(diff) : '₹0';
      previewStatus = 'Missing $miss ($countDiff orders not logged)';
      previewColor = Colors.amber.shade800;
    } else {
      previewStatus = 'Matched with logged orders!';
      previewColor = AppColors.successGreen;
    }

    final startOdo = double.tryParse(_startOdoCtrl.text.trim());
    final endOdo = double.tryParse(_endOdoCtrl.text.trim());
    final kmDelta = (startOdo != null && endOdo != null && endOdo > startOdo)
        ? (endOdo - startOdo)
        : null;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.day.dutyState == 'closed' ? 'Edit Day Total' : AppStrings.endDutyTitle,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              '${IstDateHelper.formatFriendlyDate(widget.day.date)} • Compare with Zomato day total',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: previewColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: previewColor.withValues(alpha: 0.35)),
              ),
              child: Text(
                kmDelta != null
                    ? '$previewStatus  •  Day km: ${kmDelta.toStringAsFixed(1)} km'
                    : previewStatus,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: previewColor),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _orderEarningsCtrl,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: AppTheme.tabularAmountStyle.copyWith(fontSize: 18),
                    decoration: InputDecoration(
                      labelText: AppStrings.orderEarningsLabel,
                      prefixText: '${MoneyFormatter.currencySymbol} ',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _incentiveCtrl,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: AppTheme.tabularAmountStyle.copyWith(fontSize: 18),
                    decoration: InputDecoration(
                      labelText: AppStrings.incentiveLabel,
                      prefixText: '${MoneyFormatter.currencySymbol} ',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _tipsCtrl,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: AppTheme.tabularAmountStyle.copyWith(fontSize: 17),
                    decoration: InputDecoration(
                      labelText: AppStrings.tipsLabel,
                      prefixText: '${MoneyFormatter.currencySymbol} ',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _ordersCountCtrl,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'Zomato orders'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _hoursCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d{0,2}(\.\d{0,2})?')),
                    ],
                    decoration: const InputDecoration(labelText: 'Hours', suffixText: 'h'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _startOdoCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d{0,6}(\.\d?)?')),
                    ],
                    decoration: const InputDecoration(labelText: 'Start odo (km)'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _endOdoCtrl,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.done,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d{0,6}(\.\d?)?')),
                    ],
                    decoration: const InputDecoration(labelText: 'End odo (km)'),
                  ),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: AppColors.primaryRed)),
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _submitting ? null : _submit,
              icon: const Icon(Icons.stop_circle_outlined),
              label: Text(_submitting ? 'Closing day...' : 'Close Day & Save'),
            ),
          ],
        ),
      ),
    );
  }
}
