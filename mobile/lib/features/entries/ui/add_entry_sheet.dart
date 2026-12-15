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
import 'package:rider_khata/features/income/providers/income_provider.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';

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
        );
      } else {
        await repo.createIncome(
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
        final repo = ref.read(incomeRepositoryProvider);
        await repo.deleteIncome(id);
        refreshAllLedgerData(ref);
        nav.pop();
        messenger.showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 5),
            content: const Text(AppStrings.entryDeleted),
            action: SnackBarAction(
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
        final repo = ref.read(spendsRepositoryProvider);
        await repo.deleteSpend(id);
        refreshAllLedgerData(ref);
        nav.pop();
        messenger.showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 5),
            content: const Text(AppStrings.entryDeleted),
            action: SnackBarAction(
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
                children: categories.map((cat) {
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
                }).toList(),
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
