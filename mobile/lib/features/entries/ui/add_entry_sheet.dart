import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/categories_helper.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/home/providers/dashboard_provider.dart';
import 'package:rider_khata/features/income/providers/income_provider.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';
import 'package:rider_khata/features/targets/providers/targets_provider.dart';

const _uuid = Uuid();

Future<void> showAddEntrySheet(
  BuildContext context, {
  int initialTab = 0,
  IncomeOut? editingIncome,
  SpendOut? editingSpend,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => AddEntrySheet(
      initialTab: editingSpend != null ? 1 : initialTab,
      editingIncome: editingIncome,
      editingSpend: editingSpend,
    ),
  );
}

class AddEntrySheet extends ConsumerStatefulWidget {
  final int initialTab;
  final IncomeOut? editingIncome;
  final SpendOut? editingSpend;

  const AddEntrySheet({
    super.key,
    this.initialTab = 0,
    this.editingIncome,
    this.editingSpend,
  });

  @override
  ConsumerState<AddEntrySheet> createState() => _AddEntrySheetState();
}

class _AddEntrySheetState extends ConsumerState<AddEntrySheet> {
  static final TextInputFormatter _moneyInputFormatter =
      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'));

  late int _segment;
  late DateTime _selectedDate;

  // Income controllers
  final _ordersAmountCtrl = TextEditingController();
  final _incentiveCtrl = TextEditingController();
  final _tipsCtrl = TextEditingController();
  final _ordersCountCtrl = TextEditingController();
  final _hoursCtrl = TextEditingController();
  final _incomeNoteCtrl = TextEditingController();
  final _setAsideAmountCtrl = TextEditingController();
  String? _selectedTargetId;

  // Spend controllers
  final _spendAmountCtrl = TextEditingController();
  final _spendNoteCtrl = TextEditingController();
  String? _selectedCategory;

  bool _submitting = false;
  String? _errorText;

  bool get _isEditing => widget.editingIncome != null || widget.editingSpend != null;

  @override
  void initState() {
    super.initState();
    _segment = widget.initialTab;
    _selectedDate = IstDateHelper.nowIst();

    final inc = widget.editingIncome;
    if (inc != null) {
      _segment = 0;
      _selectedDate = DateTime.tryParse(inc.entryDate) ?? _selectedDate;
      _ordersAmountCtrl.text = _stripTrailingZero(inc.orderEarningsPaise);
      _incentiveCtrl.text = _stripTrailingZero(inc.incentivePaise);
      _tipsCtrl.text = _stripTrailingZero(inc.tipsPaise);
      if (inc.ordersCount > 0) _ordersCountCtrl.text = '${inc.ordersCount}';
      final hrs = double.tryParse(inc.hoursWorked) ?? 0;
      if (hrs > 0) _hoursCtrl.text = inc.hoursWorked;
      _incomeNoteCtrl.text = inc.note ?? '';
    }

    final spd = widget.editingSpend;
    if (spd != null) {
      _segment = 1;
      _selectedDate = DateTime.tryParse(spd.entryDate) ?? _selectedDate;
      _spendAmountCtrl.text = _stripTrailingZero(spd.amountPaise);
      _selectedCategory = spd.category;
      _spendNoteCtrl.text = spd.note ?? '';
    }

    _ordersAmountCtrl.addListener(_onAmountChanged);
    _incentiveCtrl.addListener(_onAmountChanged);
    _tipsCtrl.addListener(_onAmountChanged);
    _setAsideAmountCtrl.addListener(_onAmountChanged);
  }

  String _stripTrailingZero(int paise) {
    if (paise == 0) return '';
    if (paise % 100 == 0) return '${paise ~/ 100}';
    return MoneyFormatter.paiseToApiString(paise);
  }

  void _onAmountChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ordersAmountCtrl.dispose();
    _incentiveCtrl.dispose();
    _tipsCtrl.dispose();
    _ordersCountCtrl.dispose();
    _hoursCtrl.dispose();
    _incomeNoteCtrl.dispose();
    _setAsideAmountCtrl.dispose();
    _spendAmountCtrl.dispose();
    _spendNoteCtrl.dispose();
    super.dispose();
  }

  int get _liveIncomeTotalPaise {
    return MoneyFormatter.parsePaise(_ordersAmountCtrl.text) +
        MoneyFormatter.parsePaise(_incentiveCtrl.text) +
        MoneyFormatter.parsePaise(_tipsCtrl.text);
  }

  Future<void> _pickDate() async {
    final today = IstDateHelper.nowIst();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isAfter(today) ? today : _selectedDate,
      firstDate: DateTime(2024, 1, 1),
      lastDate: today,
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  String _dateLabel() {
    final todayStr = IstDateHelper.todayIstString();
    final chosenStr = IstDateHelper.formatYyyyMmDd(_selectedDate);
    if (chosenStr == todayStr) return 'Today ($chosenStr)';
    return chosenStr;
  }

  Future<void> _saveIncome() async {
    final orderPaise = MoneyFormatter.parsePaise(_ordersAmountCtrl.text);
    final incentivePaise = MoneyFormatter.parsePaise(_incentiveCtrl.text);
    final tipsPaise = MoneyFormatter.parsePaise(_tipsCtrl.text);
    final totalPaise = orderPaise + incentivePaise + tipsPaise;
    final ordersCount = int.tryParse(_ordersCountCtrl.text.trim()) ?? 0;
    final hoursRaw = _hoursCtrl.text.trim();
    final hoursVal = double.tryParse(hoursRaw.isEmpty ? '0' : hoursRaw) ?? 0;

    if (totalPaise <= 0 && hoursVal <= 0) {
      setState(() => _errorText = AppStrings.errIncomeZero);
      return;
    }

    final maxPaise =
        ref.read(authProvider).config?.limits.incomeMaxPaise ?? 9999900;
    if (orderPaise > maxPaise || incentivePaise > maxPaise || tipsPaise > maxPaise) {
      setState(
        () => _errorText = 'Each field can be at most ${MoneyFormatter.formatInr(maxPaise)}',
      );
      return;
    }

    final setAsidePaise = MoneyFormatter.parsePaise(_setAsideAmountCtrl.text);
    TargetOut? setAsideTarget;
    if (!_isEditing && _selectedTargetId != null && setAsidePaise > 0) {
      final targets = ref.read(targetsListProvider).valueOrNull ?? const <TargetOut>[];
      setAsideTarget = targets.where((t) => t.id == _selectedTargetId).firstOrNull;
      if (setAsideTarget != null && setAsidePaise > setAsideTarget.remainingPaise) {
        setState(
          () => _errorText =
              'Set-aside exceeds remaining balance (${MoneyFormatter.formatInr(setAsideTarget!.remainingPaise)})',
        );
        return;
      }
    }

    setState(() {
      _submitting = true;
      _errorText = null;
    });

    final repo = ref.read(incomeRepositoryProvider);
    final dateStr = IstDateHelper.formatYyyyMmDd(_selectedDate);
    final note = _incomeNoteCtrl.text.trim().isEmpty ? null : _incomeNoteCtrl.text.trim();
    final hoursStr = hoursRaw.isEmpty ? '0.00' : hoursRaw;

    try {
      if (widget.editingIncome != null) {
        await repo.updateIncome(
          widget.editingIncome!.id,
          IncomeUpdate(
            entryDate: dateStr,
            orderEarningsPaise: orderPaise,
            incentivePaise: incentivePaise,
            tipsPaise: tipsPaise,
            ordersCount: ordersCount,
            hoursWorked: hoursStr,
            note: note,
          ),
          clientId: widget.editingIncome!.clientId,
        );
      } else {
        final createdIncome = await repo.createIncome(
          IncomeCreate(
            entryDate: dateStr,
            orderEarningsPaise: orderPaise,
            incentivePaise: incentivePaise,
            tipsPaise: tipsPaise,
            ordersCount: ordersCount,
            hoursWorked: hoursStr,
            note: note,
            clientId: _uuid.v4(),
          ),
        );
        if (setAsideTarget != null && setAsidePaise > 0) {
          await ref.read(targetsRepositoryProvider).addContribution(
                setAsideTarget.id,
                ContributionCreate(
                  amountPaise: setAsidePaise,
                  contributionDate: dateStr,
                  incomeEntryId: createdIncome.id,
                  clientId: _uuid.v4(),
                ),
              );
        }
      }

      refreshAllLedgerData(ref);
      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              widget.editingIncome != null ? AppStrings.entryUpdated : AppStrings.entrySaved,
            ),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorText = e.detail);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _saveSpend() async {
    final amountPaise = MoneyFormatter.parsePaise(_spendAmountCtrl.text);
    final limits = ref.read(authProvider).config?.limits;
    final minPaise = limits?.spendMinPaise ?? 100;
    final maxPaise = limits?.spendMaxPaise ?? 9999900;

    if (amountPaise < minPaise || amountPaise > maxPaise) {
      setState(() => _errorText = AppStrings.errSpendAmount);
      return;
    }
    if (_selectedCategory == null || _selectedCategory!.isEmpty) {
      setState(() => _errorText = AppStrings.errSelectCategory);
      return;
    }

    setState(() {
      _submitting = true;
      _errorText = null;
    });

    final repo = ref.read(spendsRepositoryProvider);
    final dateStr = IstDateHelper.formatYyyyMmDd(_selectedDate);
    final note = _spendNoteCtrl.text.trim().isEmpty ? null : _spendNoteCtrl.text.trim();

    try {
      if (widget.editingSpend != null) {
        await repo.updateSpend(
          widget.editingSpend!.id,
          SpendUpdate(
            entryDate: dateStr,
            amountPaise: amountPaise,
            category: _selectedCategory,
            note: note,
          ),
          clientId: widget.editingSpend!.clientId,
        );
      } else {
        await repo.createSpend(
          SpendCreate(
            entryDate: dateStr,
            amountPaise: amountPaise,
            category: _selectedCategory!,
            note: note,
            clientId: _uuid.v4(),
          ),
        );
      }

      refreshAllLedgerData(ref);
      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              widget.editingSpend != null ? AppStrings.entryUpdated : AppStrings.entrySaved,
            ),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorText = e.detail);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _confirmAndDelete() async {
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

    setState(() => _submitting = true);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);

    try {
      if (widget.editingIncome != null) {
        final id = widget.editingIncome!.id;
        final cid = widget.editingIncome!.clientId;
        final repo = ref.read(incomeRepositoryProvider);
        await repo.deleteIncome(id, clientId: cid);
        refreshAllLedgerData(ref);
        nav.pop();
        messenger.showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 5),
            content: const Text(AppStrings.entryDeleted),
            action: id.startsWith('offline-')
                ? null
                : SnackBarAction(
                    label: AppStrings.undo,
                    onPressed: () async {
                      await repo.restoreIncome(id);
                      refreshAllLedgerData(ref);
                    },
                  ),
          ),
        );
      } else if (widget.editingSpend != null) {
        final id = widget.editingSpend!.id;
        final cid = widget.editingSpend!.clientId;
        final repo = ref.read(spendsRepositoryProvider);
        await repo.deleteSpend(id, clientId: cid);
        refreshAllLedgerData(ref);
        nav.pop();
        messenger.showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 5),
            content: const Text(AppStrings.entryDeleted),
            action: id.startsWith('offline-')
                ? null
                : SnackBarAction(
                    label: AppStrings.undo,
                    onPressed: () async {
                      await repo.restoreSpend(id);
                      refreshAllLedgerData(ref);
                    },
                  ),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorText = e.detail);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(authProvider).config;
    final categories = CategoriesHelper.effectiveCategories(config);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    final title = widget.editingIncome != null
        ? AppStrings.editIncomeTitle
        : (widget.editingSpend != null
            ? AppStrings.editSpendTitle
            : AppStrings.addEntryTitle);

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: bottomInset + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                if (_isEditing)
                  IconButton(
                    tooltip: AppStrings.delete,
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    onPressed: _submitting ? null : _confirmAndDelete,
                    icon: const Icon(Icons.delete_outline, color: AppColors.primaryRed),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (!_isEditing) ...[
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment<int>(
                    value: 0,
                    icon: Icon(Icons.trending_up_outlined),
                    label: Text(AppStrings.addIncomeTab),
                  ),
                  ButtonSegment<int>(
                    value: 1,
                    icon: Icon(Icons.receipt_long_outlined),
                    label: Text(AppStrings.addSpendTab),
                  ),
                ],
                selected: {_segment},
                onSelectionChanged: _submitting
                    ? null
                    : (sel) => setState(() {
                          _segment = sel.first;
                          _errorText = null;
                        }),
              ),
              const SizedBox(height: 14),
            ],
            OutlinedButton.icon(
              onPressed: _submitting ? null : _pickDate,
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text('${AppStrings.dateLabel}: ${_dateLabel()}'),
            ),
            const SizedBox(height: 12),
            if (_errorText != null) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primaryRed.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.primaryRed),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: AppColors.primaryRed, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorText!,
                        style: const TextStyle(
                          color: AppColors.primaryRed,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (_segment == 0) ...[
              _MoneyField(
                controller: _ordersAmountCtrl,
                label: AppStrings.orderEarningsLabel,
                autofocus: !_isEditing,
                formatter: _moneyInputFormatter,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _MoneyField(
                      controller: _incentiveCtrl,
                      label: AppStrings.incentiveLabel,
                      formatter: _moneyInputFormatter,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MoneyField(
                      controller: _tipsCtrl,
                      label: AppStrings.tipsLabel,
                      formatter: _moneyInputFormatter,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.successGreen.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total earned',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      MoneyFormatter.formatInr(_liveIncomeTotalPaise, showPlusSign: true),
                      style: AppTheme.tabularAmountStyle.copyWith(
                        color: AppColors.successGreen,
                        fontSize: 18,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ordersCountCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: AppStrings.ordersCountLabel,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _hoursCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [_moneyInputFormatter],
                      decoration: const InputDecoration(
                        labelText: AppStrings.hoursWorkedLabel,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _incomeNoteCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: AppStrings.noteLabel),
              ),
              if (!_isEditing) _buildSetAsideSection(),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _submitting ? null : _saveIncome,
                child: _submitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                      )
                    : const Text(AppStrings.save),
              ),
            ] else ...[
              _MoneyField(
                controller: _spendAmountCtrl,
                label: AppStrings.spendAmountLabel,
                autofocus: !_isEditing,
                formatter: _moneyInputFormatter,
                largeFont: true,
              ),
              const SizedBox(height: 12),
              Text(
                AppStrings.categoryLabel,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ...categories.map((cat) {
                    final selected = _selectedCategory == cat.slug;
                    final color = CategoriesHelper.parseHexColor(cat.color);
                    return ChoiceChip(
                      selected: selected,
                      onSelected: _submitting
                          ? null
                          : (_) => setState(() => _selectedCategory = cat.slug),
                      avatar: Icon(
                        CategoriesHelper.iconForName(cat.icon),
                        size: 18,
                        color: selected ? Colors.white : color,
                      ),
                      label: Text(cat.name),
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      selectedColor: AppColors.primaryRed,
                      labelStyle: TextStyle(
                        color: selected ? Colors.white : null,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    );
                  }),
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 18),
                    label: const Text('+ Custom'),
                    onPressed: _submitting ? null : _createCustomCategory,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _spendNoteCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: AppStrings.noteLabel),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _submitting ? null : _saveSpend,
                child: _submitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                      )
                    : const Text(AppStrings.save),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _createCustomCategory() async {
    final slug = await showDialog<String>(
      context: context,
      builder: (_) => const _CreateCustomCategoryDialog(),
    );
    if (slug != null && mounted) {
      setState(() => _selectedCategory = slug);
    }
  }

  Widget _buildSetAsideSection() {
    final targets = ref.watch(targetsListProvider).valueOrNull ?? const <TargetOut>[];
    final active = targets
        .where((t) => t.status == 'active' && t.remainingPaise > 0)
        .toList();
    if (active.isEmpty) return const SizedBox.shrink();

    final validSelection = active.any((t) => t.id == _selectedTargetId)
        ? _selectedTargetId
        : null;
    final setAsidePaise = MoneyFormatter.parsePaise(_setAsideAmountCtrl.text);

    final dashNet = ref.watch(dashboardTodayProvider).valueOrNull?.netProfitPaise ?? 0;
    final isToday = IstDateHelper.formatYyyyMmDd(_selectedDate) == IstDateHelper.todayIstString();
    final netEstimate = isToday ? (dashNet + _liveIncomeTotalPaise) : _liveIncomeTotalPaise;
    final exceedsNet = validSelection != null && setAsidePaise > 0 && setAsidePaise > netEstimate;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Text(
          'Set aside for a target (optional)',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String?>(
          initialValue: validSelection,
          decoration: const InputDecoration(
            labelText: 'Pick target',
            prefixIcon: Icon(Icons.savings_outlined),
          ),
          items: [
            const DropdownMenuItem<String?>(
              value: null,
              child: Text('None'),
            ),
            ...active.map(
              (t) => DropdownMenuItem<String?>(
                value: t.id,
                child: Text(
                  '${t.name} (${MoneyFormatter.formatInr(t.remainingPaise)} left)',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
          onChanged: _submitting
              ? null
              : (val) => setState(() => _selectedTargetId = val),
        ),
        if (validSelection != null) ...[
          const SizedBox(height: 10),
          _MoneyField(
            controller: _setAsideAmountCtrl,
            label: 'Set aside amount (₹)',
            formatter: _moneyInputFormatter,
          ),
        ],
        if (exceedsNet) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.amber.shade700),
            ),
            child: const Row(
              children: [
                Icon(Icons.warning_amber_outlined, color: Colors.amber, size: 18),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'This is more than your net profit, but you can still save it.',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _MoneyField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final TextInputFormatter formatter;
  final bool autofocus;
  final bool largeFont;

  const _MoneyField({
    required this.controller,
    required this.label,
    required this.formatter,
    this.autofocus = false,
    this.largeFont = false,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      autofocus: autofocus,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [formatter],
      style: largeFont
          ? AppTheme.tabularAmountStyle.copyWith(fontSize: 22)
          : AppTheme.tabularAmountStyle.copyWith(fontSize: 17),
      decoration: InputDecoration(
        labelText: label,
        prefixText: '₹ ',
      ),
    );
  }
}

class _CreateCustomCategoryDialog extends ConsumerStatefulWidget {
  const _CreateCustomCategoryDialog();

  @override
  ConsumerState<_CreateCustomCategoryDialog> createState() =>
      _CreateCustomCategoryDialogState();
}

class _CreateCustomCategoryDialogState
    extends ConsumerState<_CreateCustomCategoryDialog> {
  final _nameCtrl = TextEditingController();
  String? _error;
  bool _submitting = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New spend category'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameCtrl,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Category name (e.g. Toll)'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: AppColors.primaryRed)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: _submitting
              ? null
              : () async {
                  final name = _nameCtrl.text.trim();
                  if (name.isEmpty) {
                    setState(() => _error = 'Enter category name');
                    return;
                  }
                  setState(() {
                    _submitting = true;
                    _error = null;
                  });
                  try {
                    final created = await ref
                        .read(spendsRepositoryProvider)
                        .createCustomCategory(CategoryCreate(name: name));
                    await ref.read(authProvider.notifier).refreshAppConfig();
                    if (context.mounted) Navigator.of(context).pop(created.slug);
                  } on ApiException catch (e) {
                    if (context.mounted) {
                      setState(() {
                        _error = e.detail;
                        _submitting = false;
                      });
                    }
                  }
                },
          child: const Text(AppStrings.save),
        ),
      ],
    );
  }
}
