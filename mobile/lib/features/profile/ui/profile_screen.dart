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
import 'package:rider_khata/core/widgets/server_url_dialog.dart';
import 'package:rider_khata/design/design.dart';
import 'package:rider_khata/design/appearance_controller.dart';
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
    final appearance = ref.watch(appearanceProvider);
    final scheduledEvent = ref.watch(eventControllerProvider).scheduledEvent;
    final activeStyle = appearance.effectiveStyle(scheduledEvent);
    final period = ref.watch(reportPeriodProvider);
    final summaryAsync = ref.watch(reportSummaryProvider);
    final c = context.rkColors;
    final t = context.rkType;
    final s = context.rkSpacing;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          AppStrings.navProfile,
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(s.md, s.xs, s.md, s.scrollBottomClearance),
          children: [
            if (user != null) ...[
              const _SectionHeading('Account'),
              RkCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(user.name, style: t.title),
                        ),
                        IconButton(
                          tooltip: 'Edit profile',
                          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                          onPressed: () => _editProfile(context, ref, user),
                          icon: const Icon(AppIcons.edit, size: 19),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('Mobile: +91 ${user.phone} (read-only)', style: t.caption),
                    const SizedBox(height: 4),
                    Text('Partner ID: ${user.zomatoId}', style: t.caption),
                    const SizedBox(height: 10),
                    RkBadge(
                      label:
                          '${AppStrings.dailyGoal}: ${MoneyFormatter.formatInr(user.dailyGoalPaise)}',
                      tone: RkBadgeTone.income,
                      icon: AppIcons.targets,
                    ),
                  ],
                ),
              ),
              SizedBox(height: s.md),
            ],
            const _SectionHeading('Report & Export'),
            RkCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('Summary', style: t.subtitle),
                      ),
                      RkSegmentedBar<String>(
                        selected: period,
                        onChanged: (next) =>
                            ref.read(reportPeriodProvider.notifier).state = next,
                        options: const [
                          RkSegmentOption(value: 'week', label: 'Weekly'),
                          RkSegmentOption(value: 'month', label: 'Monthly'),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  summaryAsync.when(
                    loading: () => const RkSkeletonBox(width: double.infinity, height: 84),
                    error: (err, _) => RkEmptyState(
                      icon: AppIcons.alert,
                      isError: true,
                      title: 'Could not load summary',
                      message: err.toString(),
                      actionLabel: AppStrings.retry,
                      onAction: () => refreshAllLedgerData(ref),
                    ),
                    data: (rep) => _ReportSummaryContent(
                      report: rep,
                      config: auth.config,
                    ),
                  ),
                  const SizedBox(height: 12),
                  RkButton(
                    label: 'Export report (PDF / CSV)',
                    variant: RkButtonVariant.outline,
                    icon: AppIcons.spends,
                    compact: true,
                    onPressed: () => showExportReportSheet(context),
                  ),
                ],
              ),
            ),
            SizedBox(height: s.md),
            if (user != null && !kIsWeb) ...[
              const _SectionHeading('Reminder'),
              RkCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(AppIcons.bell, color: c.violet),
                      title: const Text('Daily reminder'),
                      subtitle: Text(
                        user.reminderEnabled
                            ? 'Scheduled at ${IstDateHelper.format12Hour(user.reminderTime)} — tap to change'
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
                      leading: Icon(AppIcons.soundOn, color: c.aquaInk),
                      title: const Text('Test soft duty chime'),
                      subtitle: const Text('Fires a gentle 5-second test notification'),
                      trailing: const Icon(AppIcons.chevronRight),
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
                        leading: Icon(AppIcons.shield, color: c.warningInk),
                        title: const Text('Reminders not ringing?'),
                        subtitle: const Text('Exact alarms, battery & autostart guide'),
                        trailing: const Icon(AppIcons.chevronRight),
                        onTap: () => context.push('/battery-guide'),
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(height: s.md),
            ],
            const _SectionHeading('Preferences'),
            RkCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(AppIcons.trophy, color: c.goldInk),
                    title: const Text('Achievements & Badges'),
                    subtitle: const Text('View milestones, streaks & share cards'),
                    trailing: const Icon(AppIcons.chevronRight),
                    onTap: () => context.push('/achievements'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(AppIcons.appearance, color: c.violet),
                    title: const Text('Appearance'),
                    subtitle: Text(
                      '${activeStyle.label} • ${appearance.themeMode.name[0].toUpperCase()}${appearance.themeMode.name.substring(1)} • Ride buddy ${appearance.rideBuddyEnabled ? 'on' : 'off'}',
                    ),
                    trailing: const Icon(AppIcons.chevronRight),
                    onTap: () => context.push('/appearance'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(AppIcons.spends, color: c.aquaInk),
                    title: const Text('Spend categories'),
                    subtitle: Text(
                      '${CategoriesHelper.effectiveCategories(auth.config).length} active categories',
                    ),
                    trailing: const Icon(AppIcons.chevronRight),
                    onTap: () => context.push('/manage-categories'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(AppIcons.bike, color: c.incomeInk),
                    title: const Text(AppStrings.vehicleSettingsTitle),
                    subtitle: Text(
                      ref.watch(vehicleProvider).valueOrNull?.name ?? 'My bike',
                    ),
                    trailing: const Icon(AppIcons.chevronRight),
                    onTap: () => showVehicleSettingsSheet(context, ref),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(AppIcons.sparkles, color: c.goldInk),
                    title: const Text(AppStrings.onboardingTourTitle),
                    subtitle: const Text('Replay quick intro & notification tips'),
                    trailing: const Icon(AppIcons.chevronRight),
                    onTap: () => context.push('/onboarding'),
                  ),
                  if (!kReleaseMode) ...[
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(AppIcons.systemMode, color: c.textMuted),
                      title: const Text('Server connection'),
                      subtitle: Text(ref.watch(serverUrlProvider)),
                      trailing: const Icon(AppIcons.chevronRight),
                      onTap: () async {
                        final changed = await showServerUrlDialog(context, ref);
                        if (changed == true) {
                          refreshAllLedgerData(ref);
                        }
                      },
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(height: s.md),
            _SectionHeading('Account & Danger Zone', color: c.destructive),
            RkCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RkButton(
                    label: 'Change password',
                    variant: RkButtonVariant.outline,
                    icon: AppIcons.edit,
                    compact: true,
                    onPressed: () => _showChangePasswordDialog(context),
                  ),
                  SizedBox(height: s.xs),
                  RkButton(
                    label: AppStrings.logout,
                    variant: RkButtonVariant.destructive,
                    icon: AppIcons.logout,
                    compact: true,
                    onPressed: () => _confirmLogout(context, ref, allDevices: false),
                  ),
                  SizedBox(height: s.xs),
                  RkButton(
                    label: AppStrings.logoutAll,
                    variant: RkButtonVariant.destructive,
                    icon: AppIcons.logout,
                    compact: true,
                    onPressed: () => _confirmLogout(context, ref, allDevices: true),
                  ),
                  SizedBox(height: s.xs),
                  RkButton(
                    label: 'Delete account',
                    variant: RkButtonVariant.destructive,
                    icon: AppIcons.delete,
                    compact: true,
                    onPressed: () => _showDeleteAccountDialog(context),
                  ),
                ],
              ),
            ),
            SizedBox(height: s.md),
            Text(
              '${AppStrings.appName} v${AppEnv.appVersion}',
              textAlign: TextAlign.center,
              style: t.caption,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmLogout(
    BuildContext context,
    WidgetRef ref, {
    required bool allDevices,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(allDevices ? 'Logout everywhere?' : 'Logout?'),
        content: Text(
          allDevices
              ? 'This will sign out all phones using your account.'
              : 'Your synced entries remain safely backed up on the server.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(AppStrings.cancel),
          ),
          RkButton(
            label: AppStrings.logout,
            variant: RkButtonVariant.destructive,
            icon: AppIcons.logout,
            fullWidth: false,
            compact: true,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(authProvider.notifier).logout(allDevices: allDevices);
    }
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
    final c = context.rkColors;
    final t = context.rkType;
    final topCatStyle = report.topSpendCategory == null
        ? null
        : CategoriesHelper.styleFor(report.topSpendCategory!.category, config);
    final netChange = report.changeVsPrevious.netPercent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${IstDateHelper.formatFriendlyDate(report.fromDate)} – ${IstDateHelper.formatFriendlyDate(report.toDate)}',
          style: t.caption,
        ),
        const SizedBox(height: 10),
        _ReportRow(
          label: 'Income',
          value: MoneyFormatter.formatInr(report.income.totalPaise, showPlusSign: true),
          color: c.incomeInk,
        ),
        _ReportRow(
          label: 'Spend',
          value: '-${MoneyFormatter.formatInr(report.spendTotalPaise)}',
          color: c.spendInk,
        ),
        _ReportRow(
          label: 'Net Profit',
          value: MoneyFormatter.formatInr(report.netProfitPaise, showPlusSign: true),
          color: report.netProfitPaise >= 0 ? c.incomeInk : c.spendInk,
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
            color: c.spendInk,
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
              color: c.incomeInk,
            ),
          if (report.fuel!.earningsPerKmPaise != null)
            _ReportRow(
              label: 'Earnings / km (${report.fuel!.kmCoverageDays ?? 0} of ${report.fuel!.totalLoggedDays ?? 0} days)',
              value: MoneyFormatter.formatInr(
                report.fuel!.earningsPerKmPaise!,
                showDecimals: true,
              ),
              color: c.incomeInk,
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
              final tone = switch (ins.tone) {
                'positive' => RkBadgeTone.income,
                'warning' => RkBadgeTone.warning,
                _ => RkBadgeTone.aqua,
              };
              return RkBadge(
                label: ins.title,
                tone: tone,
                icon: AppIcons.utilities,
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
    final t = context.rkType;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(label, style: t.body)),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: t.tabularMetric.copyWith(fontSize: 14, color: color),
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
            Text(_error!, style: TextStyle(color: context.rkColors.destructive)),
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
            Text(_error!, style: TextStyle(color: context.rkColors.destructive)),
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
