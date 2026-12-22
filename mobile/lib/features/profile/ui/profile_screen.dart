import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/categories_helper.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/notifications/notification_service.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/core/widgets/server_url_dialog.dart';
import 'package:rider_khata/events/event_controller.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/fuel/providers/fuel_provider.dart';
import 'package:rider_khata/features/fuel/ui/vehicle_settings_sheet.dart';
import 'package:rider_khata/features/home/providers/dashboard_provider.dart';
import 'package:rider_khata/features/reports/providers/reports_provider.dart';
import 'package:rider_khata/features/reports/ui/export_report_sheet.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final user = auth.user;
    final themeMode = ref.watch(themeModeProvider);
    final period = ref.watch(reportPeriodProvider);
    final summaryAsync = ref.watch(reportSummaryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          AppStrings.navProfile,
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          children: [
            if (user != null) ...[
              _SectionHeading('Account'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              user.name,
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit profile',
                            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                            onPressed: () => _editProfile(context, ref, user),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text('Mobile: +91 ${user.phone} (read-only)'),
                      const SizedBox(height: 4),
                      Text('Zomato ID: ${user.zomatoId}'),
                      const SizedBox(height: 8),
                      Text(
                        '${AppStrings.dailyGoal}: ${MoneyFormatter.formatInr(user.dailyGoalPaise)}',
                        style: AppTheme.tabularAmountStyle.copyWith(
                          color: AppColors.successGreen,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            _SectionHeading('Report & Export'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Summary',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(value: 'week', label: Text('Weekly')),
                            ButtonSegment(value: 'month', label: Text('Monthly')),
                          ],
                          selected: {period},
                          onSelectionChanged: (sel) =>
                              ref.read(reportPeriodProvider.notifier).state = sel.first,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    summaryAsync.when(
                      loading: () => const Center(child: CircularProgressIndicator()),
                      error: (err, _) => Row(
                        children: [
                          Expanded(child: Text(err.toString())),
                          TextButton(
                            onPressed: () => refreshAllLedgerData(ref),
                            child: const Text(AppStrings.retry),
                          ),
                        ],
                      ),
                      data: (rep) => _ReportSummaryContent(
                        report: rep,
                        config: auth.config,
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => showExportReportSheet(context),
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: const Text('Export report (PDF / CSV)'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (user != null && !kIsWeb) ...[
              _SectionHeading('Reminder'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.notifications_active_outlined),
                      title: const Text('Daily reminder'),
                      subtitle: Text(
                        user.reminderEnabled
                            ? 'Scheduled at ${IstDateHelper.format12Hour(user.reminderTime)} — tap to change time'
                            : 'Off',
                      ),
                      onTap: () => _pickReminderTime(context, ref, user),
                      trailing: Switch(
                        value: user.reminderEnabled,
                        onChanged: (enabled) async {
                          final notif = ref.read(notificationServiceProvider);
                          if (enabled) {
                            final ok = await notif.requestPermissionWithRationale(context);
                            if (!ok) return;
                          }
                          await ref.read(authProvider.notifier).updateMe(
                                UpdateMeRequest(reminderEnabled: enabled),
                              );
                          final loggedToday = (ref
                                      .read(dashboardTodayProvider)
                                      .valueOrNull
                                      ?.todayIncome
                                      .totalPaise ??
                                  0) >
                              0;
                          final res = await notif.syncDailyReminder(
                            enabled: enabled,
                            reminderTime: user.reminderTime,
                            incomeLoggedToday: loggedToday,
                            skipIfLoggedToday: false,
                          );
                          if (context.mounted && enabled && res.scheduledAtIst != null) {
                            final whenLabel =
                                res.scheduledAtIst!.day == IstDateHelper.nowIst().day
                                    ? 'Today'
                                    : 'Tomorrow';
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Soft duty reminder set for $whenLabel at ${IstDateHelper.format12Hour(user.reminderTime)}',
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.music_note_outlined),
                      title: const Text('Test soft duty chime'),
                      subtitle: const Text('Fires a gentle 5-second test notification'),
                      trailing: const Icon(Icons.play_arrow_outlined),
                      onTap: () async {
                        final notif = ref.read(notificationServiceProvider);
                        final ok = await notif.requestPermissionWithRationale(context);
                        if (!ok) return;
                        final scheduled = await notif.scheduleTestChime();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              scheduled
                                  ? 'Listen for your soft duty chime in 5 seconds...'
                                  : 'Please allow notifications first.',
                            ),
                          ),
                        );
                      },
                    ),
                    if (defaultTargetPlatform != TargetPlatform.iOS) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.battery_saver_outlined),
                        title: const Text('Reminders not ringing?'),
                        subtitle: const Text('Exact alarms, battery & autostart guide'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/battery-guide'),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            _SectionHeading('Preferences'),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.category_outlined),
                    title: const Text('Spend categories'),
                    subtitle: Text(
                      '${CategoriesHelper.effectiveCategories(auth.config).length} active categories',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/manage-categories'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.two_wheeler_outlined),
                    title: const Text(AppStrings.vehicleSettingsTitle),
                    subtitle: Text(
                      ref.watch(vehicleProvider).valueOrNull?.name ?? 'My bike',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => showVehicleSettingsSheet(context, ref),
                  ),
                  if (!kReleaseMode) ...[
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.dns_outlined),
                      title: const Text('Server connection'),
                      subtitle: Text(ref.watch(serverUrlProvider)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        final changed = await showServerUrlDialog(context, ref);
                        if (changed == true) {
                          refreshAllLedgerData(ref);
                        }
                      },
                    ),
                  ],
                  if (ref.watch(eventControllerProvider).scheduledEvent != null) ...[
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(Icons.park_outlined),
                      title: const Text(AppStrings.festiveThemeTitle),
                      subtitle: const Text(AppStrings.festiveThemeSubtitle),
                      value: ref.watch(eventControllerProvider).festiveThemeEnabled,
                      onChanged: (val) => ref
                          .read(eventControllerProvider.notifier)
                          .setFestiveThemeEnabled(val),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(Icons.music_note_outlined),
                      title: const Text(AppStrings.festiveSoundsTitle),
                      subtitle: const Text(AppStrings.festiveSoundsSubtitle),
                      value: ref.watch(eventControllerProvider).festiveSoundsEnabled,
                      onChanged: (val) => ref
                          .read(eventControllerProvider.notifier)
                          .setFestiveSoundsEnabled(val),
                    ),
                  ],
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          AppStrings.themeLabel,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 10),
                        SegmentedButton<ThemeMode>(
                          segments: const [
                            ButtonSegment(value: ThemeMode.system, label: Text('System')),
                            ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                            ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                          ],
                          selected: {themeMode},
                          onSelectionChanged: (sel) =>
                              ref.read(themeModeProvider.notifier).setThemeMode(sel.first),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _SectionHeading('Account & Danger Zone', color: AppColors.negativeRed),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.password_outlined),
                    title: const Text('Change password'),
                    onTap: () => _showChangePasswordDialog(context),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.logout_outlined),
                    title: const Text(AppStrings.logout),
                    onTap: () => ref.read(authProvider.notifier).logout(),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.phonelink_erase_outlined),
                    title: const Text(AppStrings.logoutAll),
                    onTap: () => ref.read(authProvider.notifier).logout(allDevices: true),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.delete_forever_outlined, color: AppColors.negativeRed),
                    title: const Text(
                      'Delete account',
                      style: TextStyle(color: AppColors.negativeRed),
                    ),
                    onTap: () => _showDeleteAccountDialog(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '${AppStrings.appName} v${AppEnv.appVersion}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickReminderTime(
    BuildContext context,
    WidgetRef ref,
    UserOut user,
  ) async {
    final parts = user.reminderTime.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 22,
      minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null) {
      final hh = picked.hour.toString().padLeft(2, '0');
      final mm = picked.minute.toString().padLeft(2, '0');
      final timeStr = '$hh:$mm:00';
      await ref.read(authProvider.notifier).updateMe(
            UpdateMeRequest(reminderTime: timeStr),
          );
      final loggedToday =
          (ref.read(dashboardTodayProvider).valueOrNull?.todayIncome.totalPaise ?? 0) > 0;
      final res = await ref.read(notificationServiceProvider).syncDailyReminder(
            enabled: user.reminderEnabled,
            reminderTime: timeStr,
            incomeLoggedToday: loggedToday,
            skipIfLoggedToday: false,
          );
      if (context.mounted && user.reminderEnabled && res.scheduledAtIst != null) {
        final whenLabel = res.scheduledAtIst!.day == IstDateHelper.nowIst().day
            ? 'Today'
            : 'Tomorrow';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Soft duty chime set for $whenLabel at ${IstDateHelper.format12Hour(timeStr)}',
            ),
          ),
        );
      }
    }
  }

  Future<void> _editProfile(BuildContext context, WidgetRef ref, UserOut user) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _EditProfileDialog(user: user),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated')),
      );
    }
  }

  Future<void> _showChangePasswordDialog(BuildContext context) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => const _ChangePasswordDialog(),
    );
    if (changed == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password updated. Please login again.')),
      );
    }
  }

  Future<void> _showDeleteAccountDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => const _DeleteAccountDialog(),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  final String title;
  final Color? color;

  const _SectionHeading(this.title, {this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 6),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: color,
            ),
      ),
    );
  }
}

class _ReportSummaryContent extends StatelessWidget {
  final ReportSummaryOut report;
  final AppConfigOut? config;

  const _ReportSummaryContent({required this.report, required this.config});

  @override
  Widget build(BuildContext context) {
    final topCatStyle = report.topSpendCategory == null
        ? null
        : CategoriesHelper.styleFor(report.topSpendCategory!.category, config);
    final netChange = report.changeVsPrevious.netPercent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${IstDateHelper.formatFriendlyDate(report.fromDate)} – ${IstDateHelper.formatFriendlyDate(report.toDate)}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        _ReportRow(
          label: 'Income',
          value: MoneyFormatter.formatInr(report.income.totalPaise, showPlusSign: true),
          color: AppColors.successGreen,
        ),
        _ReportRow(
          label: 'Spend',
          value: '-${MoneyFormatter.formatInr(report.spendTotalPaise)}',
          color: AppColors.primaryRed,
        ),
        _ReportRow(
          label: 'Net Profit',
          value: MoneyFormatter.formatInr(report.netProfitPaise, showPlusSign: true),
          color: report.netProfitPaise >= 0 ? AppColors.successGreen : AppColors.primaryRed,
        ),
        _ReportRow(
          label: 'Saved to targets',
          value: MoneyFormatter.formatInr(report.contributionsTotalPaise),
        ),
        const Divider(height: 16),
        _ReportRow(label: 'Orders', value: '${report.ordersCount}'),
        _ReportRow(
          label: 'Per order',
          value: report.perOrderPaise == null
              ? '—'
              : MoneyFormatter.formatInr(report.perOrderPaise!),
        ),
        _ReportRow(
          label: 'Per hour',
          value: report.perHourPaise == null
              ? '—'
              : MoneyFormatter.formatInr(report.perHourPaise!),
        ),
        if (report.fuel != null &&
            ((report.fuel!.petrolBoughtPaise ?? report.fuel!.fuelCostPaise ?? 0) > 0 ||
                report.fuel!.averageMileage != null ||
                report.fuel!.earningsPerKmPaise != null)) ...[
          const Divider(height: 16),
          _ReportRow(
            label: 'Petrol bought',
            value: MoneyFormatter.formatInr(
              report.fuel!.petrolBoughtPaise ?? report.fuel!.fuelCostPaise ?? 0,
            ),
            color: AppColors.negativeRed,
          ),
          if (report.fuel!.fuelUsedCostPaise != null)
            _ReportRow(
              label: 'Fuel used (${report.fuel!.fuelConfidence == 'verified' ? 'Verified' : 'Est.'})',
              value:
                  '${MoneyFormatter.formatInr(report.fuel!.fuelUsedCostPaise!)} (${report.fuel!.fuelUsedLitres ?? '0'} L)',
            ),
          if (report.fuel!.averageMileage != null)
            _ReportRow(
              label: 'Avg mileage',
              value: '${report.fuel!.averageMileage} km/l',
              color: AppColors.successGreen,
            ),
          if (report.fuel!.earningsPerKmPaise != null)
            _ReportRow(
              label: 'Earnings / km (${report.fuel!.kmCoverageDays ?? 0} of ${report.fuel!.totalLoggedDays ?? 0} days)',
              value: MoneyFormatter.formatInr(
                report.fuel!.earningsPerKmPaise!,
                showDecimals: true,
              ),
              color: AppColors.successGreen,
            ),
          if (report.fuel!.incomeAfterFuelPaise != null)
            _ReportRow(
              label: 'Income after fuel (est.)',
              value: MoneyFormatter.formatInr(
                report.fuel!.incomeAfterFuelPaise!,
                showPlusSign: true,
              ),
            ),
        ],
        _ReportRow(
          label: 'Best day',
          value: report.bestDay == null
              ? '—'
              : '${IstDateHelper.formatFriendlyDate(report.bestDay!.date)} (${MoneyFormatter.formatInr(report.bestDay!.incomePaise)})',
        ),
        _ReportRow(
          label: 'Top spend category',
          value: topCatStyle == null
              ? '—'
              : '${topCatStyle.name} (${MoneyFormatter.formatInr(report.topSpendCategory!.amountPaise)})',
        ),
        if (netChange != null)
          _ReportRow(
            label: 'Net vs previous',
            value: '${(double.tryParse(netChange) ?? 0) >= 0 ? '+' : ''}$netChange%',
          ),
        if (report.insights.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: report.insights.map((ins) {
              final accent = switch (ins.tone) {
                'positive' => AppColors.successGreen,
                'warning' => AppColors.primaryRed,
                _ => Colors.blue,
              };
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accent.withValues(alpha: 0.35)),
                ),
                child: Text(
                  ins.title,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: accent),
                ),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }
}

class _ReportRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;

  const _ReportRow({required this.label, required this.value, this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(label),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppTheme.tabularAmountStyle.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditProfileDialog extends ConsumerStatefulWidget {
  final UserOut user;

  const _EditProfileDialog({required this.user});

  @override
  ConsumerState<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends ConsumerState<_EditProfileDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _zomatoCtrl;
  late final TextEditingController _goalCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.user.name);
    _zomatoCtrl = TextEditingController(text: widget.user.zomatoId);
    _goalCtrl = TextEditingController(text: '${widget.user.dailyGoalPaise ~/ 100}');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _zomatoCtrl.dispose();
    _goalCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Profile'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: AppStrings.nameLabel),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _zomatoCtrl,
              decoration: const InputDecoration(labelText: AppStrings.zomatoIdLabel),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _goalCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: AppStrings.dailyGoal,
                prefixText: '${MoneyFormatter.currencySymbol} ',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: () async {
            final name = _nameCtrl.text.trim();
            final zomato = _zomatoCtrl.text.trim();
            final goalPaise = MoneyFormatter.parsePaise(_goalCtrl.text);
            final maxGoalPaise =
                ref.read(authProvider).config?.limits.incomeMaxPaise ?? 9999900;
            if (name.isEmpty || zomato.isEmpty || goalPaise < 100 || goalPaise > maxGoalPaise) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Enter valid details and a goal up to ${MoneyFormatter.formatInr(maxGoalPaise)}',
                  ),
                ),
              );
              return;
            }

            try {
              await ref.read(authProvider.notifier).updateMe(
                    UpdateMeRequest(
                      name: name,
                      zomatoId: zomato,
                      dailyGoalPaise: goalPaise,
                    ),
                  );
              refreshAllLedgerData(ref);
              if (context.mounted) Navigator.of(context).pop(true);
            } on ApiException catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.detail)));
              }
            }
          },
          child: const Text(AppStrings.save),
        ),
      ],
    );
  }
}

class _ChangePasswordDialog extends ConsumerStatefulWidget {
  const _ChangePasswordDialog();

  @override
  ConsumerState<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends ConsumerState<_ChangePasswordDialog> {
  final _oldCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  String? _error;
  bool _submitting = false;

  @override
  void dispose() {
    _oldCtrl.dispose();
    _newCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Change password'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _oldCtrl,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Current password'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _newCtrl,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'New password (min 6 chars)'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: AppColors.primaryRed)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(false),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: _submitting
              ? null
              : () async {
                  if (_newCtrl.text.length < 6) {
                    setState(() => _error = AppStrings.errPasswordShort);
                    return;
                  }
                  setState(() {
                    _submitting = true;
                    _error = null;
                  });
                  try {
                    await ref.read(authProvider.notifier).changePassword(
                          oldPassword: _oldCtrl.text,
                          newPassword: _newCtrl.text,
                        );
                    if (context.mounted) Navigator.of(context).pop(true);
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

class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog();

  @override
  ConsumerState<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  final _pwCtrl = TextEditingController();
  String? _error;
  bool _submitting = false;

  @override
  void dispose() {
    _pwCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Delete account permanently?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('This deletes all your income, spends, targets, and account data.'),
          const SizedBox(height: 12),
          TextField(
            controller: _pwCtrl,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Enter password to confirm'),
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
                  setState(() {
                    _submitting = true;
                    _error = null;
                  });
                  try {
                    await ref.read(authProvider.notifier).deleteAccount(_pwCtrl.text);
                    if (context.mounted) Navigator.of(context).pop();
                  } on ApiException catch (e) {
                    if (context.mounted) {
                      setState(() {
                        _error = e.detail;
                        _submitting = false;
                      });
                    }
                  }
                },
          child: const Text('Delete'),
        ),
      ],
    );
  }
}
