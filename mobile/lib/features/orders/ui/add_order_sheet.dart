import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/features/orders/providers/orders_provider.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';

const _uuid = Uuid();
const _lastPickupKmPrefKey = 'order_last_pickup_km';
const _lastDropKmPrefKey = 'order_last_drop_km';

Future<void> showAddOrderSheet(
  BuildContext context, {
  OrderOut? editingOrder,
  String? initialDate,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => AddOrderSheet(
      editingOrder: editingOrder,
      initialDate: initialDate,
    ),
  );
}

class AddOrderSheet extends ConsumerStatefulWidget {
  final OrderOut? editingOrder;
  final String? initialDate;

  const AddOrderSheet({
    super.key,
    this.editingOrder,
    this.initialDate,
  });

  @override
  ConsumerState<AddOrderSheet> createState() => _AddOrderSheetState();
}

class _AddOrderSheetState extends ConsumerState<AddOrderSheet> {
  final _payoutCtrl = TextEditingController();
  final _tipCtrl = TextEditingController();
  final _pickupKmCtrl = TextEditingController();
  final _dropKmCtrl = TextEditingController();
  final _restaurantCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _payoutFocus = FocusNode();

  late DateTime _selectedDate;
  String _kind = 'delivered';
  bool _submitting = false;
  String? _fieldError;
  String? _serverError;
  String? _lastPickupKm;
  String? _lastDropKm;
  int _sessionAddedCount = 0;
  int _sessionAddedPaise = 0;
  late String _actionClientId;

  @override
  void initState() {
    super.initState();
    _actionClientId = widget.editingOrder?.clientId ?? _uuid.v4();
    final e = widget.editingOrder;
    if (e != null) {
      _selectedDate = DateTime.parse(e.orderDate);
      _payoutCtrl.text = _wholeRupees(e.payoutPaise);
      _tipCtrl.text = e.tipPaise > 0 ? _wholeRupees(e.tipPaise) : '';
      _pickupKmCtrl.text = (double.tryParse(e.pickupKm) ?? 0) > 0 ? e.pickupKm : '';
      _dropKmCtrl.text = (double.tryParse(e.dropKm) ?? 0) > 0 ? e.dropKm : '';
      _restaurantCtrl.text = e.restaurant ?? '';
      _noteCtrl.text = e.note ?? '';
      _kind = e.kind;
    } else {
      _selectedDate = widget.initialDate != null
          ? DateTime.parse(widget.initialDate!)
          : IstDateHelper.nowIst();
      _loadLastKm();
    }
    _payoutCtrl.addListener(_onChanged);
    _tipCtrl.addListener(_onChanged);
    _pickupKmCtrl.addListener(_onChanged);
    _dropKmCtrl.addListener(_onChanged);
  }

  Future<void> _loadLastKm() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _lastPickupKm = prefs.getString(_lastPickupKmPrefKey);
        _lastDropKm = prefs.getString(_lastDropKmPrefKey);
      });
    } catch (_) {}
  }

  Future<void> _rememberLastKm(String pickup, String drop) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastPickupKmPrefKey, pickup);
      await prefs.setString(_lastDropKmPrefKey, drop);
      _lastPickupKm = pickup;
      _lastDropKm = drop;
    } catch (_) {}
  }

  String _wholeRupees(int paise) => paise <= 0 ? '' : '${(paise + 50) ~/ 100}';

  void _onChanged() {
    if (mounted) {
      setState(() {
        _fieldError = null;
        _serverError = null;
      });
    }
  }

  @override
  void dispose() {
    _payoutCtrl.dispose();
    _tipCtrl.dispose();
    _pickupKmCtrl.dispose();
    _dropKmCtrl.dispose();
    _restaurantCtrl.dispose();
    _noteCtrl.dispose();
    _payoutFocus.dispose();
    super.dispose();
  }

  bool get _isValid {
    final payout = MoneyFormatter.parsePaise(_payoutCtrl.text);
    final tip = MoneyFormatter.parsePaise(_tipCtrl.text);
    if (payout + tip <= 0) return false;
    if (_kind != 'bulk' && payout > 200000) return false;
    final pKm = double.tryParse(_pickupKmCtrl.text.trim().isEmpty ? '0' : _pickupKmCtrl.text.trim());
    final dKm = double.tryParse(_dropKmCtrl.text.trim().isEmpty ? '0' : _dropKmCtrl.text.trim());
    if (pKm == null || pKm < 0 || pKm > 60) return false;
    if (dKm == null || dKm < 0 || dKm > 60) return false;
    return true;
  }

  Future<void> _pickDate() async {
    final today = IstDateHelper.nowIst();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isAfter(today) ? today : _selectedDate,
      firstDate: DateTime(2024, 1, 1),
      lastDate: today,
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _save({required bool addAnother}) async {
    if (_submitting) return;
    final payout = MoneyFormatter.parsePaise(_payoutCtrl.text);
    final tip = MoneyFormatter.parsePaise(_tipCtrl.text);
    if (payout + tip <= 0) {
      setState(() => _fieldError = 'Enter order payout above ₹0');
      return;
    }
    if (_kind != 'bulk' && payout > 200000) {
      setState(() => _fieldError = 'Single order payout max ₹2,000');
      return;
    }
    final pKm = double.tryParse(_pickupKmCtrl.text.trim().isEmpty ? '0' : _pickupKmCtrl.text.trim()) ?? -1;
    final dKm = double.tryParse(_dropKmCtrl.text.trim().isEmpty ? '0' : _dropKmCtrl.text.trim()) ?? -1;
    if (pKm < 0 || pKm > 60 || dKm < 0 || dKm > 60) {
      setState(() => _fieldError = 'Pickup & drop km must be 0 to 60 km each');
      return;
    }

    if (_kind != 'bulk' && payout > 0 && (payout < 1000 || payout > 40000)) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Check order payout'),
          content: Text(
            'Order payout is ${MoneyFormatter.formatInr(payout)} (usually ₹10–₹400). Save anyway?',
          ),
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
      if (confirm != true || !mounted) return;
    }

    setState(() {
      _submitting = true;
      _serverError = null;
      _fieldError = null;
    });

    final repo = ref.read(ordersRepositoryProvider);
    final dateStr = IstDateHelper.formatYyyyMmDd(_selectedDate);
    final pStr = pKm.toStringAsFixed(1);
    final dStr = dKm.toStringAsFixed(1);
    final rest = _restaurantCtrl.text.trim().isEmpty ? null : _restaurantCtrl.text.trim();
    final note = _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim();

    try {
      if (widget.editingOrder != null) {
        await repo.updateOrder(
          widget.editingOrder!.id,
          OrderUpdate(
            orderDate: dateStr,
            payoutPaise: payout,
            tipPaise: tip,
            pickupKm: pStr,
            dropKm: dStr,
            kind: _kind,
            restaurant: rest,
            note: note,
          ),
          clientId: _actionClientId,
        );
      } else {
        await repo.createOrder(
          OrderCreate(
            orderDate: dateStr,
            orderedAt: DateTime.now().toUtc().toIso8601String(),
            payoutPaise: payout,
            tipPaise: tip,
            pickupKm: pStr,
            dropKm: dStr,
            orderCount: 1,
            kind: _kind,
            restaurant: rest,
            note: note,
            clientId: _actionClientId,
          ),
        );
        if (pKm > 0 || dKm > 0) {
          await _rememberLastKm(pStr, dStr);
        }
      }

      refreshAllLedgerData(ref);
      if (!mounted) return;

      if (addAnother && widget.editingOrder == null) {
        _sessionAddedCount += 1;
        _sessionAddedPaise += payout + tip;
        _actionClientId = _uuid.v4();
        setState(() {
          _submitting = false;
          _payoutCtrl.clear();
          _tipCtrl.clear();
          _restaurantCtrl.clear();
          _noteCtrl.clear();
        });
        _payoutFocus.requestFocus();
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              content: Text(
                'Order saved (${MoneyFormatter.formatInr(payout + tip)}) • Session: $_sessionAddedCount (${MoneyFormatter.formatInr(_sessionAddedPaise)})',
              ),
            ),
          );
        return;
      }

      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            widget.editingOrder != null
                ? 'Order updated'
                : 'Order saved • ${MoneyFormatter.formatInr(payout + tip)}',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _serverError = e.detail;
          _submitting = false;
        });
      }
    }
  }

  Future<void> _deleteOrder() async {
    final editing = widget.editingOrder;
    if (editing == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(AppStrings.confirmDeleteTitle),
        content: const Text(AppStrings.confirmDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(AppStrings.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final repo = ref.read(ordersRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await repo.deleteOrder(editing.id, clientId: editing.clientId);
      refreshAllLedgerData(ref);
      if (mounted) {
        Navigator.of(context).pop();
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 5),
              content: const Text('Order deleted'),
              action: SnackBarAction(
                label: AppStrings.undo,
                onPressed: () async {
                  if (!editing.id.startsWith('offline-')) {
                    await repo.restoreOrder(editing.id);
                    refreshAllLedgerData(ref);
                  }
                },
              ),
            ),
          );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _serverError = e.detail);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateStr = IstDateHelper.formatYyyyMmDd(_selectedDate);
    final dayAsync = ref.watch(dayMetricsProvider(dateStr));
    final day = dayAsync.valueOrNull;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final isEditing = widget.editingOrder != null;
    final hasRepeat = !isEditing &&
        ((_lastPickupKm != null && (double.tryParse(_lastPickupKm!) ?? 0) > 0) ||
            (_lastDropKm != null && (double.tryParse(_lastDropKm!) ?? 0) > 0));

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isEditing ? AppStrings.editOrderTitle : AppStrings.addOrderTitle,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                ActionChip(
                  avatar: const Icon(Icons.calendar_today_outlined, size: 15),
                  label: Text(IstDateHelper.formatFriendlyDate(dateStr)),
                  onPressed: _submitting ? null : _pickDate,
                ),
              ],
            ),
            if (day != null && (day.tally.ordersCountSum ?? 0) > 0) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.successGreen.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Running day orders: ${day.tally.ordersCountSum}',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    Text(
                      MoneyFormatter.formatInr(
                        (day.tally.ordersPayoutSumPaise ?? 0) + (day.tally.ordersTipSumPaise ?? 0),
                      ),
                      style: AppTheme.tabularAmountStyle.copyWith(
                        color: AppColors.successGreen,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _payoutCtrl,
              focusNode: _payoutFocus,
              autofocus: !isEditing,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: AppTheme.tabularAmountStyle.copyWith(fontSize: 24),
              decoration: InputDecoration(
                labelText: 'Order payout (₹)',
                prefixText: '${MoneyFormatter.currencySymbol} ',
                errorText: _fieldError,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _pickupKmCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d{0,2}(\.\d?)?')),
                    ],
                    style: AppTheme.tabularAmountStyle.copyWith(fontSize: 17),
                    decoration: const InputDecoration(
                      labelText: 'Pickup (km)',
                      suffixText: 'km',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _dropKmCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d{0,2}(\.\d?)?')),
                    ],
                    style: AppTheme.tabularAmountStyle.copyWith(fontSize: 17),
                    decoration: const InputDecoration(
                      labelText: 'Drop (km)',
                      suffixText: 'km',
                    ),
                  ),
                ),
              ],
            ),
            if (hasRepeat) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: ActionChip(
                  avatar: const Icon(Icons.replay_outlined, size: 16),
                  label: Text('Repeat last (${_lastPickupKm ?? '0'} + ${_lastDropKm ?? '0'} km)'),
                  onPressed: () {
                    setState(() {
                      _pickupKmCtrl.text = _lastPickupKm ?? '0.0';
                      _dropKmCtrl.text = _lastDropKm ?? '0.0';
                    });
                  },
                ),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _tipCtrl,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) {
                if (_isValid && !_submitting) _save(addAnother: false);
              },
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: AppTheme.tabularAmountStyle.copyWith(fontSize: 17),
              decoration: InputDecoration(
                labelText: 'Tip (optional)',
                prefixText: '${MoneyFormatter.currencySymbol} ',
              ),
            ),
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text(
                  'More details (type, restaurant, note)',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _kind,
                    decoration: const InputDecoration(labelText: 'Order type'),
                    items: const [
                      DropdownMenuItem(value: 'delivered', child: Text('Delivered')),
                      DropdownMenuItem(value: 'cancelled_paid', child: Text('Cancelled (paid)')),
                      DropdownMenuItem(value: 'other', child: Text('Other / Cash')),
                      DropdownMenuItem(value: 'bulk', child: Text('Bulk catch-up')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _kind = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _restaurantCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Restaurant (optional)'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _noteCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: AppStrings.noteLabel),
                  ),
                ],
              ),
            ),
            if (_serverError != null) ...[
              const SizedBox(height: 6),
              Text(_serverError!, style: const TextStyle(color: AppColors.primaryRed)),
            ],
            const SizedBox(height: 12),
            if (isEditing) ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _submitting ? null : _deleteOrder,
                      icon: const Icon(Icons.delete_outline, color: AppColors.primaryRed),
                      label: const Text(
                        AppStrings.delete,
                        style: TextStyle(color: AppColors.primaryRed),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: (_submitting || !_isValid) ? null : () => _save(addAnother: false),
                      child: const Text(AppStrings.save),
                    ),
                  ),
                ],
              ),
            ] else ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: (_submitting || !_isValid) ? null : () => _save(addAnother: true),
                      child: const Text('Save & add another'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: (_submitting || !_isValid) ? null : () => _save(addAnother: false),
                      child: _submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Text(AppStrings.save),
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
