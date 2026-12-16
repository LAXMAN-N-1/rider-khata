import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/features/fuel/providers/fuel_provider.dart';
import 'package:rider_khata/features/home/providers/dashboard_provider.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';

const _uuid = Uuid();

Future<void> showVehicleSettingsSheet(BuildContext context, WidgetRef ref) async {
  VehicleOut? existing = ref.read(vehicleProvider).valueOrNull;
  existing ??= await ref.read(fuelRepositoryProvider).getVehicle();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => _VehicleSettingsSheet(initial: existing!),
  );
}

Future<void> showUpdateOdometerDialog(BuildContext context, WidgetRef ref) async {
  final lastOdo = ref.read(dashboardTodayProvider).valueOrNull?.fuel?.lastOdometerKm ??
      ref.read(fuelSummaryProvider).valueOrNull?.lastOdometerKm;
  final ctrl = TextEditingController(text: lastOdo ?? '');
  String? err;
  var saving = false;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: const Text('Update Odometer'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              lastOdo != null
                  ? 'Last recorded: $lastOdo km'
                  : 'Enter your current bike odometer reading.',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d{0,6}(\.\d?)?')),
              ],
              decoration: InputDecoration(
                labelText: 'Odometer reading (km)',
                suffixText: 'km',
                errorText: err,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Navigator.of(ctx).pop(),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: saving
                ? null
                : () async {
                    final parsed = double.tryParse(ctrl.text.trim());
                    if (parsed == null || parsed < 0) {
                      setLocal(() => err = 'Enter a valid odometer reading');
                      return;
                    }
                    setLocal(() {
                      saving = true;
                      err = null;
                    });
                    try {
                      await ref.read(fuelRepositoryProvider).createOdometerReading(
                            OdometerReadingCreate(
                              readingDate: IstDateHelper.todayIstString(),
                              odometerKm: parsed.toStringAsFixed(1),
                              clientId: _uuid.v4(),
                            ),
                          );
                      refreshAllLedgerData(ref);
                      if (ctx.mounted) {
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Odometer updated to ${parsed.toStringAsFixed(1)} km'),
                          ),
                        );
                      }
                    } on ApiException catch (e) {
                      setLocal(() {
                        saving = false;
                        err = e.detail;
                      });
                    }
                  },
            child: const Text(AppStrings.save),
          ),
        ],
      ),
    ),
  );
}

class _VehicleSettingsSheet extends ConsumerStatefulWidget {
  final VehicleOut initial;

  const _VehicleSettingsSheet({required this.initial});

  @override
  ConsumerState<_VehicleSettingsSheet> createState() => _VehicleSettingsSheetState();
}

class _VehicleSettingsSheetState extends ConsumerState<_VehicleSettingsSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _tankCtrl;
  late final TextEditingController _odoCtrl;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initial.name);
    _tankCtrl = TextEditingController(text: widget.initial.tankCapacityL ?? '');
    _odoCtrl = TextEditingController(text: widget.initial.initialOdometerKm ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _tankCtrl.dispose();
    _odoCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter your bike name');
      return;
    }
    final tankText = _tankCtrl.text.trim();
    double? tankVal;
    if (tankText.isNotEmpty) {
      tankVal = double.tryParse(tankText);
      if (tankVal == null || tankVal <= 0 || tankVal > 100) {
        setState(() => _error = 'Tank capacity must be between 1 and 100 L');
        return;
      }
    }
    final odoText = _odoCtrl.text.trim();
    double? odoVal;
    if (odoText.isNotEmpty) {
      odoVal = double.tryParse(odoText);
      if (odoVal == null || odoVal < 0) {
        setState(() => _error = 'Enter a valid starting odometer');
        return;
      }
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(fuelRepositoryProvider).updateVehicle(
            VehicleUpdate(
              name: name,
              tankCapacityL: tankVal?.toStringAsFixed(2),
              initialOdometerKm: odoVal?.toStringAsFixed(1),
            ),
          );
      refreshAllLedgerData(ref);
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vehicle settings saved')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.detail);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset + 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppStrings.vehicleSettingsTitle,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _nameCtrl,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Bike name',
              hintText: 'e.g. Honda Shine / Activa 6G',
              prefixIcon: Icon(Icons.two_wheeler_outlined),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _tankCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d{0,3}(\.\d{0,2})?')),
            ],
            decoration: const InputDecoration(
              labelText: 'Tank capacity (litres)',
              hintText: 'e.g. 10.5',
              suffixText: 'L',
              helperText: 'Used for estimated range & missed-fill checks',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _odoCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d{0,6}(\.\d?)?')),
            ],
            decoration: const InputDecoration(
              labelText: 'Starting odometer (optional)',
              suffixText: 'km',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                  )
                : const Text(AppStrings.save),
          ),
        ],
      ),
    );
  }
}
