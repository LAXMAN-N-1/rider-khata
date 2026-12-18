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
import 'package:rider_khata/core/widgets/custom_category_dialog.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/fuel/providers/fuel_provider.dart';
import 'package:rider_khata/features/home/providers/dashboard_provider.dart';
import 'package:rider_khata/features/income/providers/income_provider.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';
import 'package:rider_khata/features/targets/providers/targets_provider.dart';

const _uuid = Uuid();
const List<int> _spendQuickRupees = [20, 50, 100, 250];

Future<void> showAddEntrySheet(
  BuildContext context, {
  int initialTab = 0,
  IncomeOut? editingIncome,
  SpendOut? editingSpend,
  FuelLogOut? editingFuelLog,
  UnlinkedPetrolSpendOut? linkingUnlinkedSpend,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(ctx).height * 0.90,
      ),
      child: AddEntrySheet(
        initialTab: (editingFuelLog != null || linkingUnlinkedSpend != null)
            ? 2
            : (editingSpend != null ? 1 : initialTab),
        editingIncome: editingIncome,
        editingSpend: editingSpend,
        editingFuelLog: editingFuelLog,
        linkingUnlinkedSpend: linkingUnlinkedSpend,
      ),
    ),
  );
}

class AddEntrySheet extends ConsumerStatefulWidget {
  final int initialTab;
  final IncomeOut? editingIncome;
  final SpendOut? editingSpend;
  final FuelLogOut? editingFuelLog;
  final UnlinkedPetrolSpendOut? linkingUnlinkedSpend;

  const AddEntrySheet({
    super.key,
    this.initialTab = 0,
    this.editingIncome,
    this.editingSpend,
    this.editingFuelLog,
    this.linkingUnlinkedSpend,
  });

  @override
  ConsumerState<AddEntrySheet> createState() => _AddEntrySheetState();
}

class _AddEntrySheetState extends ConsumerState<AddEntrySheet> {
  static final IndianAmountInputFormatter _indianMoneyFormatter =
      IndianAmountInputFormatter(maxDigits: 5);

  late int _segment;
  late DateTime _selectedDate;

  // Income controllers
  final _ordersAmountCtrl = TextEditingController();
  final _incentiveCtrl = TextEditingController();
  final _tipsCtrl = TextEditingController();
  final _ordersCountCtrl = TextEditingController();
  final _hoursCtrl = TextEditingController();
  final _incomeNoteCtrl = TextEditingController();
  final _incomeOdoCtrl = TextEditingController();
  final _setAsideAmountCtrl = TextEditingController();
  String? _selectedTargetId;

  // Spend controllers
  final _spendAmountCtrl = TextEditingController();
  final _spendNoteCtrl = TextEditingController();
  final _spendOdoCtrl = TextEditingController();
  final _spendLitresCtrl = TextEditingController();
  final _spendRateCtrl = TextEditingController();
  bool _spendFullTank = true;
  String? _selectedCategory;

  // Fuel controllers
  final _fuelOdoCtrl = TextEditingController();
  final _fuelAmountCtrl = TextEditingController();
  final _fuelLitresCtrl = TextEditingController();
  final _fuelRateCtrl = TextEditingController();
  final _fuelPumpCtrl = TextEditingController();
  final _fuelNoteCtrl = TextEditingController();
  bool _fuelFullTank = true;
  bool _fuelOdoReset = false;
  bool _updatingCalc = false;
  String? _lastFuelEditSource; // 'amount' | 'litres' | 'rate'

  bool _submitting = false;
  String? _serverError;
  String? _incomeFieldError;
  String? _setAsideFieldError;
  String? _spendFieldError;
  String? _categoryFieldError;
  String? _fuelFieldError;
  late final String _actionClientId;
  late final String _extraClientId;

  final _incomeErrKey = GlobalKey();
  final _spendErrKey = GlobalKey();
  final _fuelErrKey = GlobalKey();

  bool get _isEditing =>
      widget.editingIncome != null ||
      widget.editingSpend != null ||
      widget.editingFuelLog != null;

  @override
  void initState() {
    super.initState();
    _segment = widget.initialTab;
    _selectedDate = IstDateHelper.nowIst();
    _actionClientId = widget.editingIncome?.clientId ??
        widget.editingSpend?.clientId ??
        widget.editingFuelLog?.clientId ??
        _uuid.v4();
    _extraClientId = _uuid.v4();

    final inc = widget.editingIncome;
    if (inc != null) {
      _segment = 0;
      _selectedDate = DateTime.tryParse(inc.entryDate) ?? _selectedDate;
      _ordersAmountCtrl.text = _wholeGroupedFromPaise(inc.orderEarningsPaise);
      _incentiveCtrl.text = _wholeGroupedFromPaise(inc.incentivePaise);
      _tipsCtrl.text = _wholeGroupedFromPaise(inc.tipsPaise);
      if (inc.ordersCount > 0) _ordersCountCtrl.text = '${inc.ordersCount}';
      final hrs = (double.tryParse(inc.hoursWorked) ?? 0).round();
      if (hrs > 0) _hoursCtrl.text = '$hrs';
      _incomeNoteCtrl.text = inc.note ?? '';
    }

    final spd = widget.editingSpend;
    if (spd != null) {
      _segment = 1;
      _selectedDate = DateTime.tryParse(spd.entryDate) ?? _selectedDate;
      _spendAmountCtrl.text = _wholeGroupedFromPaise(spd.amountPaise);
      _selectedCategory = spd.category;
      _spendNoteCtrl.text = spd.note ?? '';
    }

    final fl = widget.editingFuelLog;
    if (fl != null) {
      _segment = 2;
      _selectedDate = DateTime.tryParse(fl.logDate) ?? _selectedDate;
      _fuelOdoCtrl.text = fl.odometerKm;
      _fuelLitresCtrl.text = fl.litres;
      _fuelRateCtrl.text = MoneyFormatter.paiseToApiString(fl.pricePerLitrePaise);
      _fuelAmountCtrl.text = (fl.amountPaise / 100).toStringAsFixed(0);
      _fuelFullTank = fl.isFullTank;
      _fuelOdoReset = fl.odometerReset;
      _fuelPumpCtrl.text = fl.pump ?? '';
      _fuelNoteCtrl.text = fl.note ?? '';
    } else {
      // Prefill rate from last fuel fill
      final dashFuel = ref.read(dashboardTodayProvider).valueOrNull?.fuel;
      final sumFuel = ref.read(fuelSummaryProvider).valueOrNull;
      final lastRatePaise =
          dashFuel?.lastRatePerLitrePaise ?? sumFuel?.lastRatePerLitrePaise;
      if (lastRatePaise != null && lastRatePaise > 0) {
        final rStr = (lastRatePaise / 100).toStringAsFixed(2);
        _fuelRateCtrl.text = rStr;
        _spendRateCtrl.text = rStr;
      }
      if (sumFuel?.lastIsFullTank != null) {
        _fuelFullTank = sumFuel!.lastIsFullTank!;
      }
      final unlinked = widget.linkingUnlinkedSpend;
      if (unlinked != null) {
        _segment = 2;
        _selectedDate = DateTime.tryParse(unlinked.entryDate) ?? _selectedDate;
        _fuelAmountCtrl.text = (unlinked.amountPaise / 100).toStringAsFixed(0);
        _fuelNoteCtrl.text = unlinked.note ?? '';
        final rateVal = double.tryParse(_fuelRateCtrl.text.trim());
        if (rateVal != null && rateVal > 0) {
          _fuelLitresCtrl.text = ((unlinked.amountPaise / 100.0) / rateVal).toStringAsFixed(2);
        }
      }
    }

    _ordersAmountCtrl.addListener(_onFieldChanged);
    _incentiveCtrl.addListener(_onFieldChanged);
    _tipsCtrl.addListener(_onFieldChanged);
    _hoursCtrl.addListener(_onFieldChanged);
    _setAsideAmountCtrl.addListener(_onFieldChanged);
    _spendAmountCtrl.addListener(_onFieldChanged);
    _spendOdoCtrl.addListener(_onSpendMileageChanged);
    _spendLitresCtrl.addListener(_onSpendMileageChanged);
    _spendRateCtrl.addListener(_onSpendMileageChanged);
    _fuelOdoCtrl.addListener(_onFieldChanged);
    _fuelAmountCtrl.addListener(() => _recalcFuel('amount'));
    _fuelLitresCtrl.addListener(() => _recalcFuel('litres'));
    _fuelRateCtrl.addListener(() => _recalcFuel('rate'));
  }

  void _onSpendMileageChanged() {
    if (_updatingCalc) return;
    final amtRupees = MoneyFormatter.parsePaise(_spendAmountCtrl.text) / 100.0;
    final rate = double.tryParse(_spendRateCtrl.text.trim());
    if (amtRupees > 0 && rate != null && rate >= 50 && _spendLitresCtrl.text.trim().isEmpty) {
      _updatingCalc = true;
      _spendLitresCtrl.text = (amtRupees / rate).toStringAsFixed(2);
      _updatingCalc = false;
    }
    _onFieldChanged();
  }

  void _recalcFuel(String source) {
    if (_updatingCalc) return;
    _updatingCalc = true;
    try {
      final amt = double.tryParse(_fuelAmountCtrl.text.trim().replaceAll(',', ''));
      final lit = double.tryParse(_fuelLitresCtrl.text.trim());
      final rate = double.tryParse(_fuelRateCtrl.text.trim());

      // Compute whichever missing 3rd field is needed (or overwrite the non-edited sibling when all 3 exist)
      if (source == 'amount') {
        if (amt != null && amt > 0 && rate != null && rate > 0) {
          _fuelLitresCtrl.text = (amt / rate).toStringAsFixed(2);
        } else if (amt != null && amt > 0 && lit != null && lit > 0) {
          _fuelRateCtrl.text = (amt / lit).toStringAsFixed(2);
        }
      } else if (source == 'litres') {
        if (lit != null && lit > 0 && rate != null && rate > 0) {
          _fuelAmountCtrl.text = (lit * rate).round().toString();
        } else if (lit != null && lit > 0 && amt != null && amt > 0) {
          _fuelRateCtrl.text = (amt / lit).toStringAsFixed(2);
        }
      } else if (source == 'rate') {
        if (_lastFuelEditSource == 'litres' && lit != null && lit > 0 && rate != null && rate > 0) {
          _fuelAmountCtrl.text = (lit * rate).round().toString();
        } else if (amt != null && amt > 0 && rate != null && rate > 0) {
          _fuelLitresCtrl.text = (amt / rate).toStringAsFixed(2);
        } else if (lit != null && lit > 0 && rate != null && rate > 0) {
          _fuelAmountCtrl.text = (lit * rate).round().toString();
        }
      }
      if (source != 'rate') _lastFuelEditSource = source;
    } finally {
      _updatingCalc = false;
    }
    _onFieldChanged();
  }

  String _wholeGroupedFromPaise(int paise) {
    if (paise <= 0) return '';
    final whole = (paise + 50) ~/ 100;
    return MoneyFormatter.groupIndianDigits('$whole');
  }

  void _onFieldChanged() {
    if (mounted) {
      setState(() {
        _incomeFieldError = null;
        _setAsideFieldError = null;
        _spendFieldError = null;
        _fuelFieldError = null;
        _serverError = null;
      });
    }
  }

  @override
  void dispose() {
    _ordersAmountCtrl.dispose();
    _incentiveCtrl.dispose();
    _tipsCtrl.dispose();
    _ordersCountCtrl.dispose();
    _hoursCtrl.dispose();
    _incomeNoteCtrl.dispose();
    _incomeOdoCtrl.dispose();
    _setAsideAmountCtrl.dispose();
    _spendAmountCtrl.dispose();
    _spendNoteCtrl.dispose();
    _spendOdoCtrl.dispose();
    _spendLitresCtrl.dispose();
    _spendRateCtrl.dispose();
    _fuelOdoCtrl.dispose();
    _fuelAmountCtrl.dispose();
    _fuelLitresCtrl.dispose();
    _fuelRateCtrl.dispose();
    _fuelPumpCtrl.dispose();
    _fuelNoteCtrl.dispose();
    super.dispose();
  }

  int get _liveIncomeTotalPaise =>
      MoneyFormatter.parsePaise(_ordersAmountCtrl.text) +
      MoneyFormatter.parsePaise(_incentiveCtrl.text) +
      MoneyFormatter.parsePaise(_tipsCtrl.text);

  bool get _isIncomeValid {
    final hoursVal = int.tryParse(_hoursCtrl.text.trim()) ?? 0;
    if (_liveIncomeTotalPaise <= 0 && hoursVal <= 0) return false;
    final maxPaise =
        ref.read(authProvider).config?.limits.incomeMaxPaise ?? 9999900;
    if (MoneyFormatter.parsePaise(_ordersAmountCtrl.text) > maxPaise ||
        MoneyFormatter.parsePaise(_incentiveCtrl.text) > maxPaise ||
        MoneyFormatter.parsePaise(_tipsCtrl.text) > maxPaise) {
      return false;
    }
    return true;
  }

  bool get _isSpendValid {
    final limits = ref.read(authProvider).config?.limits;
    final minPaise = limits?.spendMinPaise ?? 100;
    final maxPaise = limits?.spendMaxPaise ?? 9999900;
    final amountPaise = MoneyFormatter.parsePaise(_spendAmountCtrl.text);
    return amountPaise >= minPaise &&
        amountPaise <= maxPaise &&
        _selectedCategory != null &&
        _selectedCategory!.isNotEmpty;
  }

  bool get _isFuelValid {
    final odo = double.tryParse(_fuelOdoCtrl.text.trim());
    final lit = double.tryParse(_fuelLitresCtrl.text.trim());
    final rate = double.tryParse(_fuelRateCtrl.text.trim());
    final amt = double.tryParse(_fuelAmountCtrl.text.trim().replaceAll(',', ''));
    if (odo == null || odo < 0) return false;
    if (lit == null || lit < 0.5 || lit > 60.0) return false;
    if (rate == null || rate < 50.0 || rate > 250.0) return false;
    if (amt == null || amt <= 0) return false;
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
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  void _scrollErrorIntoView(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 220),
        alignment: 0.2,
      );
    }
  }

  Future<void> _saveIncome() async {
    if (_submitting) return;
    final orderPaise = MoneyFormatter.parsePaise(_ordersAmountCtrl.text);
    final incentivePaise = MoneyFormatter.parsePaise(_incentiveCtrl.text);
    final tipsPaise = MoneyFormatter.parsePaise(_tipsCtrl.text);
    final totalPaise = orderPaise + incentivePaise + tipsPaise;
    final ordersCount = int.tryParse(_ordersCountCtrl.text.trim()) ?? 0;
    final hoursInt = int.tryParse(_hoursCtrl.text.trim()) ?? 0;

    if (totalPaise <= 0 && hoursInt <= 0) {
      setState(() => _incomeFieldError = AppStrings.errIncomeZero);
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollErrorIntoView(_incomeErrKey));
      return;
    }
    if (hoursInt > 24) {
      setState(() => _incomeFieldError = 'Hours worked cannot exceed 24 hours in a day');
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollErrorIntoView(_incomeErrKey));
      return;
    }
    if (hoursInt > 16 || ordersCount > 45) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Check day entry numbers'),
          content: Text(
            ordersCount > 45
                ? 'You entered $ordersCount orders for one day. Save anyway?'
                : 'You entered $hoursInt hours for one day. Save anyway?',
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
      if (ok != true || !mounted) return;
    }

    final maxPaise =
        ref.read(authProvider).config?.limits.incomeMaxPaise ?? 9999900;
    if (orderPaise > maxPaise || incentivePaise > maxPaise || tipsPaise > maxPaise) {
      setState(
        () => _incomeFieldError =
            'Each field can be at most ${MoneyFormatter.formatInr(maxPaise)}',
      );
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollErrorIntoView(_incomeErrKey));
      return;
    }

    final setAsidePaise = MoneyFormatter.parsePaise(_setAsideAmountCtrl.text);
    TargetOut? setAsideTarget;
    if (!_isEditing && _selectedTargetId != null && setAsidePaise > 0) {
      final targets = ref.read(targetsListProvider).valueOrNull ?? const <TargetOut>[];
      setAsideTarget = targets.where((t) => t.id == _selectedTargetId).firstOrNull;
      if (setAsideTarget != null && setAsidePaise > setAsideTarget.remainingPaise) {
        setState(
          () => _setAsideFieldError =
              'Exceeds remaining balance (${MoneyFormatter.formatInr(setAsideTarget!.remainingPaise)})',
        );
        return;
      }
    }

    setState(() {
      _submitting = true;
      _serverError = null;
    });

    final repo = ref.read(incomeRepositoryProvider);
    final dateStr = IstDateHelper.formatYyyyMmDd(_selectedDate);
    final note = _incomeNoteCtrl.text.trim().isEmpty ? null : _incomeNoteCtrl.text.trim();
    final hoursStr = hoursInt <= 0 ? '0.00' : '$hoursInt.00';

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
            clientId: _actionClientId,
          ),
        );
        if (setAsideTarget != null && setAsidePaise > 0) {
          await ref.read(targetsRepositoryProvider).addContribution(
                setAsideTarget.id,
                ContributionCreate(
                  amountPaise: setAsidePaise,
                  contributionDate: dateStr,
                  incomeEntryId: createdIncome.id,
                  clientId: _extraClientId,
                ),
              );
        }
      }

      final odoText = _incomeOdoCtrl.text.trim();
      final odoVal = odoText.isEmpty ? null : double.tryParse(odoText);
      if (odoVal != null && odoVal >= 0) {
        await ref.read(fuelRepositoryProvider).createOdometerReading(
              OdometerReadingCreate(
                readingDate: dateStr,
                odometerKm: odoVal.toStringAsFixed(1),
                clientId: _extraClientId,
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
      if (mounted) setState(() => _serverError = e.detail);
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
      setState(
        () => _spendFieldError =
            'Enter ${MoneyFormatter.formatInr(minPaise)} to ${MoneyFormatter.formatInr(maxPaise)}',
      );
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollErrorIntoView(_spendErrKey));
      return;
    }
    if (_selectedCategory == null || _selectedCategory!.isEmpty) {
      setState(() => _categoryFieldError = AppStrings.errSelectCategory);
      return;
    }

    setState(() {
      _submitting = true;
      _serverError = null;
    });

    final repo = ref.read(spendsRepositoryProvider);
    final dateStr = IstDateHelper.formatYyyyMmDd(_selectedDate);
    final note = _spendNoteCtrl.text.trim().isEmpty ? null : _spendNoteCtrl.text.trim();
    final matchedCat = CategoriesHelper.effectiveCategories(ref.read(authProvider).config)
        .where((c) => c.slug == _selectedCategory)
        .firstOrNull;
    final isPetrol = (matchedCat?.systemKey == 'petrol') || _selectedCategory == 'petrol';
    final spendOdo = double.tryParse(_spendOdoCtrl.text.trim());
    final spendLit = double.tryParse(_spendLitresCtrl.text.trim());
    final spendRate = double.tryParse(_spendRateCtrl.text.trim());
    final hasMileageDetails =
        widget.editingSpend == null && isPetrol && spendOdo != null;

    if (hasMileageDetails) {
      final finalRate = spendRate ?? 100.0;
      final finalLit = spendLit ?? ((amountPaise / 100.0) / finalRate);
      if (finalLit < 0.5 || finalLit > 60.0 || finalRate < 50.0 || finalRate > 250.0) {
        setState(() {
          _submitting = false;
          _serverError = 'Check litres (0.5–60 L) and rate (₹50–₹250/L)';
        });
        return;
      }
      try {
        final savedLog = await ref.read(fuelRepositoryProvider).createFuelLog(
              FuelLogCreate(
                logDate: dateStr,
                odometerKm: spendOdo.toStringAsFixed(1),
                litres: finalLit.toStringAsFixed(2),
                pricePerLitrePaise: (finalRate * 100).round(),
                amountPaise: amountPaise,
                isFullTank: _spendFullTank,
                note: note,
                clientId: _actionClientId,
              ),
            );
        refreshAllLedgerData(ref);
        if (mounted) {
          final messenger = ScaffoldMessenger.of(context);
          Navigator.of(context).pop();
          messenger.showSnackBar(
            SnackBar(
              content: Text(
                savedLog.mileageKmPerL != null
                    ? 'Petrol saved • Mileage: ${savedLog.mileageKmPerL} km/l'
                    : 'Petrol & fuel log saved',
              ),
            ),
          );
        }
      } on ApiException catch (e) {
        if (mounted) setState(() => _serverError = e.detail);
      } finally {
        if (mounted) setState(() => _submitting = false);
      }
      return;
    }

    try {
      if (widget.editingSpend != null) {
        await repo.updateSpend(
          widget.editingSpend!.id,
          SpendUpdate(
            entryDate: dateStr,
            amountPaise: amountPaise,
            category: _selectedCategory,
            categoryId: matchedCat != null && !matchedCat.id.startsWith('default-')
                ? matchedCat.id
                : null,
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
            categoryId: matchedCat != null && !matchedCat.id.startsWith('default-')
                ? matchedCat.id
                : null,
            note: note,
            clientId: _actionClientId,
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
      if (mounted) setState(() => _serverError = e.detail);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _saveFuel() async {
    final odo = double.tryParse(_fuelOdoCtrl.text.trim());
    final lit = double.tryParse(_fuelLitresCtrl.text.trim());
    final rate = double.tryParse(_fuelRateCtrl.text.trim());
    final amt = double.tryParse(_fuelAmountCtrl.text.trim().replaceAll(',', ''));

    if (odo == null || odo < 0) {
      setState(() => _fuelFieldError = 'Enter a valid odometer reading in km');
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollErrorIntoView(_fuelErrKey));
      return;
    }
    if (lit == null || lit < 0.5 || lit > 60.0) {
      setState(() => _fuelFieldError = 'Litres must be between 0.5 and 60.0 L');
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollErrorIntoView(_fuelErrKey));
      return;
    }
    if (rate == null || rate < 50.0 || rate > 250.0) {
      setState(() => _fuelFieldError = 'Rate per litre must be ₹50 to ₹250');
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollErrorIntoView(_fuelErrKey));
      return;
    }
    if (amt == null || amt < 1 || amt > 99999) {
      setState(() => _fuelFieldError = 'Enter valid fuel amount');
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollErrorIntoView(_fuelErrKey));
      return;
    }

    setState(() {
      _submitting = true;
      _serverError = null;
      _fuelFieldError = null;
    });

    final repo = ref.read(fuelRepositoryProvider);
    final dateStr = IstDateHelper.formatYyyyMmDd(_selectedDate);
    final note = _fuelNoteCtrl.text.trim().isEmpty ? null : _fuelNoteCtrl.text.trim();
    final pump = _fuelPumpCtrl.text.trim().isEmpty ? null : _fuelPumpCtrl.text.trim();
    final amountPaise = (amt * 100).round();
    final ratePaise = (rate * 100).round();

    try {
      final FuelLogOut saved;
      if (widget.editingFuelLog != null) {
        saved = await repo.updateFuelLog(
          widget.editingFuelLog!.id,
          FuelLogUpdate(
            logDate: dateStr,
            odometerKm: odo.toStringAsFixed(1),
            litres: lit.toStringAsFixed(2),
            pricePerLitrePaise: ratePaise,
            amountPaise: amountPaise,
            isFullTank: _fuelFullTank,
            odometerReset: _fuelOdoReset,
            note: note,
            pump: pump,
          ),
          clientId: widget.editingFuelLog!.clientId,
        );
      } else {
        saved = await repo.createFuelLog(
          FuelLogCreate(
            logDate: dateStr,
            odometerKm: odo.toStringAsFixed(1),
            litres: lit.toStringAsFixed(2),
            pricePerLitrePaise: ratePaise,
            amountPaise: amountPaise,
            isFullTank: _fuelFullTank,
            odometerReset: _fuelOdoReset,
            spendEntryId: widget.linkingUnlinkedSpend?.id,
            note: note,
            pump: pump,
            clientId: _actionClientId,
          ),
        );
      }

      final avgStr = ref.read(dashboardTodayProvider).valueOrNull?.fuel?.averageMileage ??
          ref.read(fuelSummaryProvider).valueOrNull?.lifetimeAvgMileage;
      final avgVal = double.tryParse(avgStr ?? '');
      refreshAllLedgerData(ref);
      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        String msg;
        if (saved.mileageKmPerL != null) {
          final m = double.tryParse(saved.mileageKmPerL!) ?? 0;
          if (avgVal != null && avgVal > 0) {
            final diff = m - avgVal;
            final arrow = diff >= 0 ? '▲' : '▼';
            msg =
                'Fuel logged • ${saved.mileageKmPerL} km/l ($arrow ${diff.abs().toStringAsFixed(1)} vs avg)';
          } else {
            msg = 'Fuel logged • Mileage: ${saved.mileageKmPerL} km/l';
          }
        } else if (!saved.isFullTank) {
          msg = 'Partial fill logged — mileage updates on next full tank';
        } else {
          msg = widget.editingFuelLog != null
              ? 'Fuel fill updated'
              : 'Baseline saved! Add one more full-tank fill to see mileage.';
        }
        messenger.showSnackBar(SnackBar(content: Text(msg)));
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _serverError = e.detail);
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
      } else if (widget.editingFuelLog != null) {
        final id = widget.editingFuelLog!.id;
        final cid = widget.editingFuelLog!.clientId;
        final repo = ref.read(fuelRepositoryProvider);
        await repo.deleteFuelLog(id, clientId: cid);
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
                      await repo.restoreFuelLog(id);
                      refreshAllLedgerData(ref);
                    },
                  ),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _serverError = e.detail);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(authProvider).config;
    final spendItems = ref.watch(spendsListProvider).valueOrNull?.items ?? const <SpendOut>[];
    final usageCounts = <String, int>{};
    for (final sp in spendItems) {
      usageCounts[sp.category] = (usageCounts[sp.category] ?? 0) + 1;
    }
    final categories = CategoriesHelper.effectiveCategories(config, usageCounts: usageCounts);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final dateStr = IstDateHelper.formatYyyyMmDd(_selectedDate);
    final canSave = switch (_segment) {
      0 => _isIncomeValid,
      1 => _isSpendValid,
      _ => _isFuelValid,
    };

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header: compact Toggle + Date chip (no "Log Entry" heading)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(
              children: [
                if (_isEditing)
                  Expanded(
                    child: Text(
                      widget.editingIncome != null
                          ? AppStrings.editIncomeTitle
                          : (widget.editingFuelLog != null
                              ? AppStrings.editFuelTitle
                              : AppStrings.editSpendTitle),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  )
                else
                  Expanded(
                    child: SegmentedButton<int>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment<int>(
                          value: 0,
                          label: Text(AppStrings.addIncomeTab),
                        ),
                        ButtonSegment<int>(
                          value: 1,
                          label: Text(AppStrings.addSpendTab),
                        ),
                        ButtonSegment<int>(
                          value: 2,
                          label: Text(AppStrings.addFuelTab),
                        ),
                      ],
                      selected: {_segment},
                      onSelectionChanged: _submitting
                          ? null
                          : (sel) => setState(() {
                                _segment = sel.first;
                                _serverError = null;
                                _incomeFieldError = null;
                                _spendFieldError = null;
                                _categoryFieldError = null;
                                _fuelFieldError = null;
                              }),
                    ),
                  ),
                const SizedBox(width: 8),
                ActionChip(
                  avatar: const Icon(Icons.calendar_today_outlined, size: 15),
                  label: Text(
                    IstDateHelper.formatFriendlyDate(dateStr),
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                  onPressed: _submitting ? null : _pickDate,
                ),
                if (_isEditing)
                  IconButton(
                    tooltip: AppStrings.delete,
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    onPressed: _submitting ? null : _confirmAndDelete,
                    icon: const Icon(Icons.delete_outline, color: AppColors.negativeRed),
                  ),
              ],
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_serverError != null) ...[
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
                              _serverError!,
                              style: const TextStyle(
                                color: AppColors.primaryRed,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (_segment == 0) ...[
                    _MoneyField(
                      controller: _ordersAmountCtrl,
                      label: 'Order earnings (${MoneyFormatter.currencySymbol})',
                      autofocus: !_isEditing,
                      formatter: _indianMoneyFormatter,
                      action: TextInputAction.next,
                      errorText: _incomeFieldError,
                      errorKey: _incomeErrKey,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _MoneyField(
                            controller: _incentiveCtrl,
                            label: 'Incentive (${MoneyFormatter.currencySymbol})',
                            formatter: _indianMoneyFormatter,
                            action: TextInputAction.next,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _MoneyField(
                            controller: _tipsCtrl,
                            label: 'Tips (${MoneyFormatter.currencySymbol})',
                            formatter: _indianMoneyFormatter,
                            action: TextInputAction.done,
                            onSubmitted: (_) {
                              if (_isIncomeValid && !_submitting) _saveIncome();
                            },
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
                    const SizedBox(height: 6),
                    Theme(
                      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: const Text(
                          'More details',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                        ),
                        subtitle: const Text(
                          'Orders, hours, note & set aside',
                          style: TextStyle(fontSize: 12),
                        ),
                        children: [
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _ordersCountCtrl,
                                  keyboardType: TextInputType.number,
                                  textInputAction: TextInputAction.next,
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
                                  keyboardType: TextInputType.number,
                                  textInputAction: TextInputAction.next,
                                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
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
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(labelText: AppStrings.noteLabel),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _incomeOdoCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(RegExp(r'^\d{0,6}(\.\d?)?')),
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Odometer now (optional)',
                              suffixText: 'km',
                              prefixIcon: Icon(Icons.speed_outlined),
                            ),
                          ),
                          if (!_isEditing) _buildSetAsideSection(),
                        ],
                      ),
                    ),
                  ] else if (_segment == 1) ...[
                    _MoneyField(
                      controller: _spendAmountCtrl,
                      label: 'Amount (${MoneyFormatter.currencySymbol})',
                      autofocus: !_isEditing,
                      formatter: _indianMoneyFormatter,
                      largeFont: true,
                      action: TextInputAction.next,
                      errorText: _spendFieldError,
                      errorKey: _spendErrKey,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: _spendQuickRupees.map((amt) {
                        return ActionChip(
                          label: Text('${MoneyFormatter.currencySymbol}$amt'),
                          onPressed: _submitting
                              ? null
                              : () {
                                  _spendAmountCtrl.text =
                                      MoneyFormatter.groupIndianDigits('$amt');
                                },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      AppStrings.categoryLabel,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    if (_categoryFieldError != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        _categoryFieldError!,
                        style: const TextStyle(color: AppColors.primaryRed, fontSize: 12.5),
                      ),
                    ],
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
                                : (_) => setState(() {
                                      _selectedCategory = cat.slug;
                                      _categoryFieldError = null;
                                    }),
                            avatar: Icon(
                              CategoriesHelper.iconForName(cat.icon),
                              size: 18,
                              color: selected ? Colors.white : color,
                            ),
                            label: Text(cat.name),
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            selectedColor: color,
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
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) {
                        if (_isSpendValid && !_submitting) _saveSpend();
                      },
                      decoration: const InputDecoration(labelText: AppStrings.noteLabel),
                    ),
                    if (!_isEditing &&
                        ((categories
                                    .where((c) => c.slug == _selectedCategory)
                                    .firstOrNull
                                    ?.systemKey ==
                                'petrol') ||
                            _selectedCategory == 'petrol'))
                      _buildSpendMileageDetails(),
                  ] else ...[
                    _buildFuelFormSection(),
                  ],
                ],
              ),
            ),
          ),

          // Pinned Save button outside scroll view directly above the keyboard
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            width: double.infinity,
            child: FilledButton(
              onPressed: (_submitting || !canSave)
                  ? null
                  : switch (_segment) {
                      0 => _saveIncome,
                      1 => _saveSpend,
                      _ => _saveFuel,
                    },
              child: _submitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                    )
                  : const Text(AppStrings.save),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _createCustomCategory() async {
    final slug = await showCreateCustomCategoryDialog(context);
    if (slug != null && mounted) {
      setState(() {
        _selectedCategory = slug;
        _categoryFieldError = null;
      });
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

    final tenPercentWhole = ((_liveIncomeTotalPaise * 0.10) / 100).round();
    final fullNetWhole = (netEstimate / 100).round();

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
            label: 'Set aside amount (${MoneyFormatter.currencySymbol})',
            formatter: _indianMoneyFormatter,
            action: TextInputAction.done,
            errorText: _setAsideFieldError,
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              if (tenPercentWhole > 0)
                ActionChip(
                  label: Text('10% (${MoneyFormatter.formatInr(tenPercentWhole * 100)})'),
                  onPressed: () => _setAsideAmountCtrl.text =
                      MoneyFormatter.groupIndianDigits('$tenPercentWhole'),
                ),
              if (fullNetWhole > 0)
                ActionChip(
                  label: Text('Full net (${MoneyFormatter.formatInr(fullNetWhole * 100)})'),
                  onPressed: () => _setAsideAmountCtrl.text =
                      MoneyFormatter.groupIndianDigits('$fullNetWhole'),
                ),
            ],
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

  Widget _buildSpendMileageDetails() {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: const Text(
          'Mileage details (optional)',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        subtitle: const Text(
          'Add odometer & litres to track km/l alongside this Petrol spend',
          style: TextStyle(fontSize: 12),
        ),
        children: [
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _spendOdoCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d{0,6}(\.\d?)?')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Odometer (km)',
                    suffixText: 'km',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _spendRateCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d{0,3}(\.\d{0,2})?')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Rate (₹/L)',
                    prefixText: '₹ ',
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
                  controller: _spendLitresCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d{0,2}(\.\d{0,2})?')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Litres',
                    suffixText: 'L',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Full tank', style: TextStyle(fontSize: 13.5)),
                  value: _spendFullTank,
                  onChanged: (v) => setState(() => _spendFullTank = v),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFuelFormSection() {
    final dashFuel = ref.watch(dashboardTodayProvider).valueOrNull?.fuel;
    final sumFuel = ref.watch(fuelSummaryProvider).valueOrNull;
    final lastOdo = double.tryParse(
      dashFuel?.lastOdometerKm ?? sumFuel?.lastOdometerKm ?? '',
    );
    final lastRate =
        (dashFuel?.lastRatePerLitrePaise ?? sumFuel?.lastRatePerLitrePaise) != null
            ? (dashFuel?.lastRatePerLitrePaise ?? sumFuel?.lastRatePerLitrePaise)! / 100.0
            : null;
    final tankCap = double.tryParse(sumFuel?.vehicle.tankCapacityL ?? '');
    final avgMileage = double.tryParse(
      dashFuel?.averageMileage ?? sumFuel?.lifetimeAvgMileage ?? '',
    );

    final odo = double.tryParse(_fuelOdoCtrl.text.trim());
    final lit = double.tryParse(_fuelLitresCtrl.text.trim());
    final rate = double.tryParse(_fuelRateCtrl.text.trim());
    final amt = double.tryParse(_fuelAmountCtrl.text.trim().replaceAll(',', ''));

    final lowerThanLast =
        widget.editingFuelLog == null && odo != null && lastOdo != null && odo <= lastOdo;
    final bigRateChange =
        rate != null && lastRate != null && (rate - lastRate).abs() >= 3.0;
    final distSince =
        (odo != null && lastOdo != null && odo > lastOdo) ? (odo - lastOdo) : null;
    final missedFillJump = distSince != null &&
        tankCap != null &&
        avgMileage != null &&
        distSince > (2.5 * tankCap * avgMileage);

    String previewText;
    if (lastOdo == null) {
      previewText = 'First fill? Add one more full-tank fill next time to see your mileage.';
    } else if (distSince != null && _fuelFullTank && lit != null && lit >= 0.5 && amt != null && amt > 0) {
      final estMileage = distSince / lit;
      final estCostKm = amt / distSince;
      previewText =
          'Since last fill: ${distSince.toStringAsFixed(0)} km • '
          'Mileage this tank: ${estMileage.toStringAsFixed(1)} km/l • '
          'Cost/km: ${MoneyFormatter.currencySymbol}${estCostKm.toStringAsFixed(1)}';
    } else if (distSince != null) {
      previewText = 'Since last fill: ${distSince.toStringAsFixed(0)} km'
          '${_fuelFullTank ? '' : ' (partial fill accumulates until full)'}';
    } else {
      previewText = 'Enter odometer, litres, rate or amount — the 3rd fills automatically.';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: _fuelErrKey,
          controller: _fuelOdoCtrl,
          autofocus: widget.editingFuelLog == null,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d{0,6}(\.\d?)?')),
          ],
          style: AppTheme.tabularAmountStyle.copyWith(fontSize: 20),
          decoration: InputDecoration(
            labelText: 'Odometer reading (km)',
            suffixText: 'km',
            helperText: lastOdo != null ? 'Last reading: ${lastOdo.toStringAsFixed(1)} km' : null,
            errorText: _fuelFieldError,
            prefixIcon: const Icon(Icons.speed_outlined),
          ),
        ),
        if (lowerThanLast || _fuelOdoReset) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text(
                'Odometer replaced / reset (starts a new mileage chain)',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
              value: _fuelOdoReset,
              onChanged: (v) => setState(() => _fuelOdoReset = v ?? false),
            ),
          ),
        ],
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _fuelAmountCtrl,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: AppTheme.tabularAmountStyle.copyWith(fontSize: 17),
                decoration: InputDecoration(
                  labelText: 'Amount (${MoneyFormatter.currencySymbol})',
                  prefixText: '${MoneyFormatter.currencySymbol} ',
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _fuelLitresCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.next,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d{0,2}(\.\d{0,2})?')),
                ],
                style: AppTheme.tabularAmountStyle.copyWith(fontSize: 17),
                decoration: const InputDecoration(
                  labelText: 'Litres',
                  suffixText: 'L',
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
                controller: _fuelRateCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.next,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d{0,3}(\.\d{0,2})?')),
                ],
                style: AppTheme.tabularAmountStyle.copyWith(fontSize: 17),
                decoration: InputDecoration(
                  labelText: 'Rate (${MoneyFormatter.currencySymbol}/L)',
                  prefixText: '${MoneyFormatter.currencySymbol} ',
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Full tank', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                value: _fuelFullTank,
                onChanged: (v) => setState(() => _fuelFullTank = v),
              ),
            ),
          ],
        ),
        if (bigRateChange) ...[
          const SizedBox(height: 6),
          Text(
            'Rate differs by ₹${(rate - lastRate).abs().toStringAsFixed(0)}/L from last fill — check rate.',
            style: const TextStyle(color: AppColors.warmAmber, fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ],
        if (missedFillJump) ...[
          const SizedBox(height: 6),
          const Text(
            'Distance jump looks large — did you skip logging a fill?',
            style: TextStyle(color: AppColors.warmAmber, fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ],
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.successGreen.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(Icons.local_gas_station_outlined, color: AppColors.successGreen, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  previewText,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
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
                controller: _fuelPumpCtrl,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Pump (optional)'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _fuelNoteCtrl,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) {
                  if (_isFuelValid && !_submitting) _saveFuel();
                },
                decoration: const InputDecoration(labelText: AppStrings.noteLabel),
              ),
            ),
          ],
        ),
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
  final TextInputAction action;
  final ValueChanged<String>? onSubmitted;
  final String? errorText;
  final Key? errorKey;

  const _MoneyField({
    required this.controller,
    required this.label,
    required this.formatter,
    this.autofocus = false,
    this.largeFont = false,
    this.action = TextInputAction.next,
    this.onSubmitted,
    this.errorText,
    this.errorKey,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: errorKey,
      controller: controller,
      autofocus: autofocus,
      keyboardType: TextInputType.number,
      textInputAction: action,
      onSubmitted: onSubmitted,
      inputFormatters: [formatter],
      style: largeFont
          ? AppTheme.tabularAmountStyle.copyWith(fontSize: 22)
          : AppTheme.tabularAmountStyle.copyWith(fontSize: 17),
      decoration: InputDecoration(
        labelText: label,
        prefixText: '${MoneyFormatter.currencySymbol} ',
        errorText: errorText,
      ),
    );
  }
}
