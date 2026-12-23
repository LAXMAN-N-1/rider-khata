import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/design/design.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';
import 'package:rider_khata/features/targets/providers/targets_provider.dart';

/// Post-duty & quick-split modal that proposes an automatic priority/deadline
/// split across active unpaused targets with 1-tap `Accept` or manual edit.
Future<void> showSmartSetAsideSheet(
  BuildContext context, {
  required int suggestedAmountPaise,
  String? contributionDate,
  String? incomeEntryId,
}) async {
  await showRkSheet<void>(
    context: context,
    builder: (ctx) => _SmartSetAsideSheet(
      suggestedAmountPaise: suggestedAmountPaise,
      contributionDate: contributionDate ?? IstDateHelper.todayIstString(),
      incomeEntryId: incomeEntryId,
    ),
  );
}

class _SmartSetAsideSheet extends ConsumerStatefulWidget {
  final int suggestedAmountPaise;
  final String contributionDate;
  final String? incomeEntryId;

  const _SmartSetAsideSheet({
    required this.suggestedAmountPaise,
    required this.contributionDate,
    this.incomeEntryId,
  });

  @override
  ConsumerState<_SmartSetAsideSheet> createState() =>
      _SmartSetAsideSheetState();
}

class _SmartSetAsideSheetState extends ConsumerState<_SmartSetAsideSheet> {
  late final TextEditingController _totalCtrl;
  final Map<String, TextEditingController> _allocCtrls = {};
  SmartSetAsidePreviewOut? _preview;
  bool _loading = true;
  bool _editing = false;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final startPaise = widget.suggestedAmountPaise > 0
        ? widget.suggestedAmountPaise
        : 20000;
    _totalCtrl = TextEditingController(text: '${startPaise ~/ 100}');
    _loadPreview(startPaise);
  }

  @override
  void dispose() {
    _totalCtrl.dispose();
    for (final c in _allocCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadPreview(int amountPaise) async {
    if (amountPaise <= 0) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref
          .read(targetsRepositoryProvider)
          .previewSmartSetAside(
            totalAmountPaise: amountPaise,
            contributionDate: widget.contributionDate,
          );
      if (!mounted) return;
      for (final item in res.allocations) {
        _allocCtrls[item.targetId]?.dispose();
        _allocCtrls[item.targetId] = TextEditingController(
          text: '${item.amountPaise ~/ 100}',
        );
      }
      setState(() {
        _preview = res;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.detail;
          _loading = false;
        });
      }
    }
  }

  Future<void> _commit() async {
    final preview = _preview;
    if (preview == null || preview.allocations.isEmpty) return;

    final minPaise =
        ref.read(authProvider).config?.limits.targetMinPaise ?? 100;
    List<({String targetId, int amountPaise})>? manual;
    var sumPaise = preview.allocatedTotalPaise;

    if (_editing) {
      manual = [];
      sumPaise = 0;
      for (final item in preview.allocations) {
        final val = MoneyFormatter.parsePaise(
          _allocCtrls[item.targetId]?.text ?? '0',
        );
        if (val >= minPaise) {
          manual.add((targetId: item.targetId, amountPaise: val));
          sumPaise += val;
        }
      }
      if (manual.isEmpty) {
        setState(() => _error = 'Enter at least ₹1 for one target');
        return;
      }
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await ref
          .read(targetsRepositoryProvider)
          .commitSmartSetAside(
            totalAmountPaise: sumPaise,
            contributionDate: widget.contributionDate,
            incomeEntryId: widget.incomeEntryId,
            allocations: manual,
          );
      refreshAllLedgerData(ref);
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Set aside ${MoneyFormatter.formatInr(sumPaise)} cleanly!',
            ),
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
    final c = context.rkColors;
    final t = context.rkType;

    return RkSheet(
      title: 'Split the plan',
      subtitle: 'Suggested split by nearest deadline & priority',
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _totalCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: t.tabularMetric.copyWith(fontSize: 18),
                    decoration: InputDecoration(
                      labelText:
                          'Total to set aside (${MoneyFormatter.currencySymbol})',
                      prefixText: '${MoneyFormatter.currencySymbol} ',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                RkButton(
                  label: 'Recalc',
                  variant: RkButtonVariant.outline,
                  compact: true,
                  fullWidth: false,
                  onPressed: _loading
                      ? null
                      : () => _loadPreview(
                          MoneyFormatter.parsePaise(_totalCtrl.text),
                        ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_error != null) ...[
              Text(_error!, style: t.caption.copyWith(color: c.destructive)),
              const SizedBox(height: 8),
            ],
            if (_loading)
              const RkSkeletonCard()
            else if (_preview == null || _preview!.allocations.isEmpty)
              const RkEmptyState(
                icon: AppIcons.targets,
                title: 'No active targets need funds',
                message: 'Add or resume an active target first.',
              )
            else ...[
              ..._preview!.allocations.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: RkCard(
                    raised: true,
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.targetName, style: t.label),
                              Text(item.reason, style: t.caption),
                            ],
                          ),
                        ),
                        if (_editing)
                          SizedBox(
                            width: 110,
                            child: TextField(
                              controller: _allocCtrls[item.targetId],
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              style: t.tabularMetric,
                              decoration: InputDecoration(
                                isDense: true,
                                prefixText: '${MoneyFormatter.currencySymbol} ',
                              ),
                            ),
                          )
                        else
                          Text(
                            MoneyFormatter.formatInr(item.amountPaise),
                            style: t.tabularMetric.copyWith(
                              fontSize: 16,
                              color: c.incomeInk,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: RkButton(
                      label: _editing ? 'Use auto' : 'Edit split',
                      variant: RkButtonVariant.outline,
                      compact: true,
                      onPressed: _submitting
                          ? null
                          : () => setState(() => _editing = !_editing),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: RkButton(
                      label: 'Accept & Save',
                      icon: AppIcons.check,
                      loading: _submitting,
                      onPressed: _submitting ? null : _commit,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
