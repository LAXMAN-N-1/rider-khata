import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/km_expression.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/features/orders/providers/orders_provider.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';

const _uuid = Uuid();
const _lastOrderCountPrefKey = 'order_last_count';
const _lastKmModePrefKey = 'order_last_km_mode';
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
  final _totalKmCtrl = TextEditingController();
  final _restaurantCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  final _payoutFocus = FocusNode();
  final _pickupFocus = FocusNode();
  final _dropFocus = FocusNode();
  final _totalKmFocus = FocusNode();

  late DateTime _selectedDate;
  int _orderCount = 1; // 1=Single, 2=Double, 3=Triple (unless bulk)
  String _kmMode = 'split'; // 'split' | 'total'
  String _kind = 'delivered';
  bool _submitting = false;
  String? _fieldError;
  String? _serverError;

  int _lastTripCount = 1;
  String _lastKmMode = 'split';
  String? _lastPickupKm;
  String? _lastDropKm;
  int _sessionAddedOrders = 0;
  int _sessionAddedPaise = 0;
  late String _actionClientId;

  @override
  void initState() {
    super.initState();
    _actionClientId = widget.editingOrder?.clientId ?? _uuid.v4();
    final e = widget.editingOrder;
    if (e != null) {
      _selectedDate = DateTime.parse(e.orderDate);
      _orderCount = e.kind == 'bulk' ? e.orderCount : e.orderCount.clamp(1, 3);
      _kmMode = e.kmMode == 'total' ? 'total' : 'split';
      _payoutCtrl.text = _wholeRupees(e.payoutPaise);
      _tipCtrl.text = e.tipPaise > 0 ? _wholeRupees(e.tipPaise) : '';
      if (_kmMode == 'total') {
        _totalKmCtrl.text = (double.tryParse(e.orderKm) ?? 0) > 0 ? e.orderKm : '';
      } else {
        _pickupKmCtrl.text = (double.tryParse(e.pickupKm) ?? 0) > 0 ? e.pickupKm : '';
        _dropKmCtrl.text = (double.tryParse(e.dropKm) ?? 0) > 0 ? e.dropKm : '';
      }
      _restaurantCtrl.text = e.restaurant ?? '';
      _noteCtrl.text = e.note ?? '';
      _kind = e.kind;
    } else {
      _selectedDate = widget.initialDate != null
          ? DateTime.parse(widget.initialDate!)
          : IstDateHelper.nowIst();
      _loadLastPrefs();
    }

    _payoutCtrl.addListener(_onChanged);
    _tipCtrl.addListener(_onChanged);
    _pickupKmCtrl.addListener(_onChanged);
    _dropKmCtrl.addListener(_onChanged);
    _totalKmCtrl.addListener(_onChanged);
    _pickupFocus.addListener(_onFocusChanged);
    _dropFocus.addListener(_onFocusChanged);
    _totalKmFocus.addListener(_onFocusChanged);
  }

  Future<void> _loadLastPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        final savedCount = prefs.getInt(_lastOrderCountPrefKey) ?? 1;
        _orderCount = savedCount.clamp(1, 3);
        _lastTripCount = _orderCount;
        final savedMode = prefs.getString(_lastKmModePrefKey) ?? 'split';
        _kmMode = savedMode == 'total' ? 'total' : 'split';
        _lastKmMode = _kmMode;
        _lastPickupKm = prefs.getString(_lastPickupKmPrefKey);
        _lastDropKm = prefs.getString(_lastDropKmPrefKey);
      });
    } catch (_) {}
  }

  Future<void> _rememberTripPrefs({
    required int orderCount,
    required String kmMode,
    required String pickup,
    required String drop,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_lastOrderCountPrefKey, orderCount.clamp(1, 3));
      await prefs.setString(_lastKmModePrefKey, kmMode);
      await prefs.setString(_lastPickupKmPrefKey, pickup);
      await prefs.setString(_lastDropKmPrefKey, drop);
      _lastTripCount = orderCount.clamp(1, 3);
      _lastKmMode = kmMode;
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

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _payoutCtrl.dispose();
    _tipCtrl.dispose();
    _pickupKmCtrl.dispose();
    _dropKmCtrl.dispose();
    _totalKmCtrl.dispose();
    _restaurantCtrl.dispose();
    _noteCtrl.dispose();
    _payoutFocus.dispose();
    _pickupFocus.dispose();
    _dropFocus.dispose();
    _totalKmFocus.dispose();
    super.dispose();
  }

  KmEvalResult get _pickupEval =>
      evaluateKmExpression(_pickupKmCtrl.text, maxKm: 30.0);
  KmEvalResult get _dropEval =>
      evaluateKmExpression(_dropKmCtrl.text, maxKm: 80.0);
  KmEvalResult get _totalKmEval =>
      evaluateKmExpression(_totalKmCtrl.text, maxKm: 80.0);

  TextEditingController? get _activeKmController {
    if (_totalKmFocus.hasFocus) return _totalKmCtrl;
    if (_pickupFocus.hasFocus) return _pickupKmCtrl;
    if (_dropFocus.hasFocus) return _dropKmCtrl;
    return null;
  }

  void _insertPlusIntoActiveKm() {
    final ctrl = _activeKmController;
    if (ctrl == null) return;
    final text = ctrl.text;
    if (text.isEmpty || text.endsWith('+')) return;
    final sel = ctrl.selection;
    final insertAt = sel.isValid ? sel.start : text.length;
    if (insertAt == 0 || text[insertAt - 1] == '+') return;
    final updated = '${text.substring(0, insertAt)}+${text.substring(insertAt)}';
    ctrl.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: insertAt + 1),
    );
  }

  double get _resolvedPickupKm =>
      _kmMode == 'total' ? 0.0 : (_pickupEval.value ?? 0.0);
  double get _resolvedDropKm =>
      _kmMode == 'total' ? (_totalKmEval.value ?? 0.0) : (_dropEval.value ?? 0.0);
  double get _resolvedTotalKm =>
      (((_resolvedPickupKm + _resolvedDropKm) * 10).round()) / 10.0;

  bool get _isValid {
    final payout = MoneyFormatter.parsePaise(_payoutCtrl.text);
    final tip = MoneyFormatter.parsePaise(_tipCtrl.text);
    if (payout + tip <= 0) return false;
    if (_kind != 'bulk') {
      if (_orderCount < 1 || _orderCount > 3) return false;
      if (payout > 300000) return false;
    }
    if (_kmMode == 'total') {
      if (!_totalKmEval.isValid) return false;
    } else {
      if (!_pickupEval.isValid || !_dropEval.isValid) return false;
    }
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
      setState(() => _fieldError = 'Enter trip payout above ₹0');
      return;
    }
    if (_kind != 'bulk' && payout > 300000) {
      setState(() => _fieldError = 'Trip payout max ₹3,000');
      return;
    }
    if (_kmMode == 'total') {
      if (!_totalKmEval.isValid) {
        setState(() => _fieldError = _totalKmEval.error ?? 'Total km must be 0 to 80 km');
        return;
      }
    } else {
      if (!_pickupEval.isValid) {
        setState(() => _fieldError = 'Pickup km: ${_pickupEval.error ?? '0 to 30 km'}');
        return;
      }
      if (!_dropEval.isValid) {
        setState(() => _fieldError = 'Drop km: ${_dropEval.error ?? '0 to 80 km'}');
        return;
      }
    }

    final effectiveCount = _kind == 'bulk' ? _orderCount : _orderCount.clamp(1, 3);
    final perOrderCheckPaise = effectiveCount > 0 ? (payout ~/ effectiveCount) : payout;
    if (_kind != 'bulk' &&
        payout > 0 &&
        (perOrderCheckPaise < 1000 || perOrderCheckPaise > 40000)) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Check order payout'),
          content: Text(
            'Per-order average is ${MoneyFormatter.formatInr(perOrderCheckPaise)} (usually ₹10–₹400). Save anyway?',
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
    final pStr = _resolvedPickupKm.toStringAsFixed(1);
    final dStr = _resolvedDropKm.toStringAsFixed(1);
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
            orderCount: effectiveCount,
            kind: _kind,
            kmMode: _kmMode,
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
            orderCount: effectiveCount,
            kind: _kind,
            kmMode: _kmMode,
            restaurant: rest,
            note: note,
            clientId: _actionClientId,
          ),
        );
        await _rememberTripPrefs(
          orderCount: effectiveCount,
          kmMode: _kmMode,
          pickup: pStr,
          drop: dStr,
        );
      }

      refreshAllLedgerData(ref);
      if (!mounted) return;

      if (addAnother && widget.editingOrder == null) {
        _sessionAddedOrders += effectiveCount;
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
                'Trip saved (${MoneyFormatter.formatInr(payout + tip)}) • Session: $_sessionAddedOrders orders (${MoneyFormatter.formatInr(_sessionAddedPaise)})',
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
                : 'Trip saved • $effectiveCount ${effectiveCount == 1 ? 'order' : 'orders'} (${MoneyFormatter.formatInr(payout + tip)})',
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

  void _applySameAsLast() {
    setState(() {
      _orderCount = _lastTripCount.clamp(1, 3);
      _kmMode = _lastKmMode == 'total' ? 'total' : 'split';
      if (_kmMode == 'total') {
        _totalKmCtrl.text = _lastDropKm ?? '0.0';
      } else {
        _pickupKmCtrl.text = _lastPickupKm ?? '0.0';
        _dropKmCtrl.text = _lastDropKm ?? '0.0';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final dateStr = IstDateHelper.formatYyyyMmDd(_selectedDate);
    final dayAsync = ref.watch(dayMetricsProvider(dateStr));
    final day = dayAsync.valueOrNull;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final isEditing = widget.editingOrder != null;
    final hasLastKm = !isEditing &&
        ((_lastPickupKm != null && (double.tryParse(_lastPickupKm!) ?? 0) > 0) ||
            (_lastDropKm != null && (double.tryParse(_lastDropKm!) ?? 0) > 0));

    final payoutPaise = MoneyFormatter.parsePaise(_payoutCtrl.text);
    final tipPaise = MoneyFormatter.parsePaise(_tipCtrl.text);
    final totalTripPaise = payoutPaise + tipPaise;
    final effectiveCount = _kind == 'bulk' ? _orderCount : _orderCount.clamp(1, 3);
    final perOrderPaise = effectiveCount > 0 ? (payoutPaise / effectiveCount).round() : payoutPaise;
    final totalKm = _resolvedTotalKm;
    final payPerKmPaise = totalKm > 0 && payoutPaise > 0
        ? (payoutPaise / totalKm).round()
        : null;
    final showLiveSummary = totalTripPaise > 0 || totalKm > 0;
    final kmHasFocus = _pickupFocus.hasFocus || _dropFocus.hasFocus || _totalKmFocus.hasFocus;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isEditing ? AppStrings.editOrderTitle : AppStrings.addOrderTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: ActionChip(
                            avatar: const Icon(Icons.calendar_today_outlined, size: 15),
                            label: Text(IstDateHelper.formatFriendlyDate(dateStr)),
                            onPressed: _submitting ? null : _pickDate,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (_kind != 'bulk') ...[
                    _MultiOrderSelector(
                      selectedCount: _orderCount.clamp(1, 3),
                      onSelect: (count) => setState(() => _orderCount = count),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (day != null && (day.tally.ordersCountSum ?? 0) > 0) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: AppColors.successGreen.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'Running day orders: ${day.tally.ordersCountSum}',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            MoneyFormatter.formatInr(
                              (day.tally.ordersPayoutSumPaise ?? 0) +
                                  (day.tally.ordersTipSumPaise ?? 0),
                            ),
                            style: AppTheme.tabularAmountStyle.copyWith(
                              color: AppColors.successGreen,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: _payoutCtrl,
                    focusNode: _payoutFocus,
                    autofocus: !isEditing,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: AppTheme.tabularAmountStyle.copyWith(fontSize: 24),
                    decoration: InputDecoration(
                      labelText: AppStrings.tripPayoutLabel,
                      hintText: AppStrings.tripPayoutHint,
                      prefixText: '${MoneyFormatter.currencySymbol} ',
                      errorText: _fieldError,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Trip distance (supports + e.g. 2.1+1.4)',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                AppStrings.totalKmOnlyLabel,
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(width: 4),
                              Switch.adaptive(
                                value: _kmMode == 'total',
                                onChanged: (val) {
                                  setState(() {
                                    if (val) {
                                      if (_totalKmCtrl.text.trim().isEmpty &&
                                          _resolvedTotalKm > 0) {
                                        _totalKmCtrl.text = _resolvedTotalKm.toStringAsFixed(1);
                                      }
                                      _kmMode = 'total';
                                    } else {
                                      _kmMode = 'split';
                                    }
                                  });
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_kmMode == 'total') ...[
                    TextField(
                      controller: _totalKmCtrl,
                      focusNode: _totalKmFocus,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      textInputAction: TextInputAction.next,
                      inputFormatters: [KmExpressionInputFormatter(maxKm: 80.0)],
                      style: AppTheme.tabularAmountStyle.copyWith(fontSize: 17),
                      decoration: InputDecoration(
                        labelText: AppStrings.totalKmLabel,
                        suffixText: _totalKmEval.isExpression &&
                                _totalKmEval.formattedOneDecimal != null
                            ? '= ${_totalKmEval.formattedOneDecimal} km'
                            : 'km',
                        errorText: _totalKmEval.error,
                      ),
                    ),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _pickupKmCtrl,
                            focusNode: _pickupFocus,
                            keyboardType:
                                const TextInputType.numberWithOptions(decimal: true),
                            textInputAction: TextInputAction.next,
                            inputFormatters: [KmExpressionInputFormatter(maxKm: 30.0)],
                            style: AppTheme.tabularAmountStyle.copyWith(fontSize: 17),
                            decoration: InputDecoration(
                              labelText: AppStrings.pickupKmLabel,
                              suffixText: _pickupEval.isExpression &&
                                      _pickupEval.formattedOneDecimal != null
                                  ? '= ${_pickupEval.formattedOneDecimal} km'
                                  : 'km',
                              errorText: _pickupEval.error,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _dropKmCtrl,
                            focusNode: _dropFocus,
                            keyboardType:
                                const TextInputType.numberWithOptions(decimal: true),
                            textInputAction: TextInputAction.next,
                            inputFormatters: [KmExpressionInputFormatter(maxKm: 80.0)],
                            style: AppTheme.tabularAmountStyle.copyWith(fontSize: 17),
                            decoration: InputDecoration(
                              labelText: AppStrings.dropKmLabel,
                              suffixText: _dropEval.isExpression &&
                                      _dropEval.formattedOneDecimal != null
                                  ? '= ${_dropEval.formattedOneDecimal} km'
                                  : 'km',
                              errorText: _dropEval.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (hasLastKm) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: ActionChip(
                        avatar: const Icon(Icons.replay_outlined, size: 16),
                        label: Text(
                          _lastKmMode == 'total'
                              ? '${AppStrings.sameAsLastLabel} (${_lastTripCount}x • ${_lastDropKm ?? '0'} km)'
                              : '${AppStrings.sameAsLastLabel} (${_lastTripCount}x • ${_lastPickupKm ?? '0'} + ${_lastDropKm ?? '0'} km)',
                        ),
                        onPressed: _applySameAsLast,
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
                  if (showLiveSummary) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '$effectiveCount ${effectiveCount == 1 ? 'order' : 'orders'}',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                          Text(
                            '• ${MoneyFormatter.formatInr(totalTripPaise)} total',
                            style: AppTheme.tabularAmountStyle.copyWith(fontSize: 13),
                          ),
                          if (effectiveCount > 1 && payoutPaise > 0)
                            Text(
                              '• ${MoneyFormatter.formatInr(perOrderPaise)} per order',
                              style: AppTheme.tabularAmountStyle.copyWith(
                                fontSize: 13,
                                color: AppColors.successGreen,
                              ),
                            ),
                          if (totalKm > 0)
                            Text(
                              '• ${totalKm.toStringAsFixed(1)} km',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                            ),
                          if (payPerKmPaise != null)
                            Text(
                              '• ${MoneyFormatter.formatInr(payPerKmPaise)} per km',
                              style: AppTheme.tabularAmountStyle.copyWith(
                                fontSize: 13,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  Theme(
                    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: const Text(
                        'More details (restaurant, note, type)',
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                      ),
                      children: [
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
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          initialValue: _kind,
                          decoration: const InputDecoration(labelText: 'Order type'),
                          items: const [
                            DropdownMenuItem(value: 'delivered', child: Text('Delivered')),
                            DropdownMenuItem(
                              value: 'cancelled_paid',
                              child: Text('Cancelled (paid)'),
                            ),
                            DropdownMenuItem(value: 'other', child: Text('Other / Cash')),
                            DropdownMenuItem(value: 'bulk', child: Text('Bulk catch-up')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _kind = v);
                          },
                        ),
                      ],
                    ),
                  ),
                  if (_serverError != null) ...[
                    const SizedBox(height: 6),
                    Text(_serverError!, style: const TextStyle(color: AppColors.primaryRed)),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: isEditing
                ? Row(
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
                          onPressed:
                              (_submitting || !_isValid) ? null : () => _save(addAnother: false),
                          child: const Text(AppStrings.save),
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed:
                              (_submitting || !_isValid) ? null : () => _save(addAnother: true),
                          child: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Save & add another', maxLines: 1),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed:
                              (_submitting || !_isValid) ? null : () => _save(addAnother: false),
                          child: _submitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(AppStrings.save),
                        ),
                      ),
                    ],
                  ),
          ),
          if (kmHasFocus)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
              ),
              child: Row(
                children: [
                  FilledButton.tonalIcon(
                    onPressed: _insertPlusIntoActiveKm,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('+ Add stop km'),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => FocusScope.of(context).unfocus(),
                    child: const Text('Done'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MultiOrderSelector extends StatelessWidget {
  final int selectedCount;
  final ValueChanged<int> onSelect;

  const _MultiOrderSelector({
    required this.selectedCount,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final options = <(int, String)>[
      (1, AppStrings.singleOrderLabel),
      (2, AppStrings.doubleOrderLabel),
      (3, AppStrings.tripleOrderLabel),
    ];
    final primary = Theme.of(context).colorScheme.primary;
    return Row(
      children: options.map((opt) {
        final count = opt.$1;
        final label = opt.$2;
        final selected = selectedCount == count;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: count < 3 ? 6 : 0),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => onSelect(count),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                constraints: const BoxConstraints(minHeight: 54),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                decoration: BoxDecoration(
                  color: selected
                      ? primary.withValues(alpha: 0.14)
                      : Theme.of(context).cardTheme.color,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected ? primary : Theme.of(context).dividerColor,
                    width: selected ? 1.6 : 1,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        count,
                        (_) => Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 1),
                          child: Icon(
                            Icons.inventory_2_outlined,
                            size: 15,
                            color: selected ? primary : null,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                          color: selected ? primary : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
