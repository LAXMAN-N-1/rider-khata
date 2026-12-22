import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/notifications/notification_service.dart';
import 'package:rider_khata/core/offline/app_database.dart';
import 'package:rider_khata/core/offline/sync_service.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/events/christmas/festive_widgets.dart';
import 'package:rider_khata/events/event_controller.dart';
import 'package:rider_khata/events/event_theme.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/entries/ui/add_entry_sheet.dart';
import 'package:rider_khata/features/home/providers/dashboard_provider.dart';
import 'package:rider_khata/features/home/ui/home_screen.dart';
import 'package:rider_khata/features/income/ui/income_screen.dart';
import 'package:rider_khata/features/orders/providers/orders_provider.dart';
import 'package:rider_khata/features/orders/ui/add_order_sheet.dart';
import 'package:rider_khata/features/orders/ui/duty_sheets.dart';
import 'package:rider_khata/features/profile/ui/profile_screen.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';
import 'package:rider_khata/features/spends/ui/spends_screen.dart';
import 'package:rider_khata/features/targets/ui/targets_screen.dart';

int compareSemver(String a, String b) {
  final pa = a.split('.').map((e) => int.tryParse(e) ?? 0).toList();
  final pb = b.split('.').map((e) => int.tryParse(e) ?? 0).toList();
  for (var i = 0; i < 3; i++) {
    final va = i < pa.length ? pa[i] : 0;
    final vb = i < pb.length ? pb[i] : 0;
    if (va != vb) return va.compareTo(vb);
  }
  return 0;
}

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _tabIndex = 0;
  bool _updateBannerDismissed = false;
  late final AppLifecycleListener _lifecycleListener;
  StreamSubscription<void>? _notifTapSub;

  static const _screens = <Widget>[
    HomeScreen(),
    IncomeScreen(),
    SpendsScreen(),
    TargetsScreen(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    Future.microtask(_initServices);
    _lifecycleListener = AppLifecycleListener(
      onResume: () {
        if (!mounted) return;
        ref.read(syncServiceProvider).flushQueue();
        _rescheduleReminder();
      },
    );
  }

  Future<void> _initServices() async {
    if (!mounted) return;
    try {
      final sync = ref.read(syncServiceProvider);
      sync.startListening();
      await sync.flushQueue();
    } catch (_) {
      // Connectivity/database plugins may be unavailable in headless widget tests.
    }

    try {
      final notif = ref.read(notificationServiceProvider);
      await notif.init();
      _notifTapSub = notif.onNotificationTap.listen((_) {
        if (mounted) {
          showAddEntrySheet(context, initialTab: 0);
        }
      });
      await _rescheduleReminder();
      final user = ref.read(authProvider).user;
      if (user != null && user.reminderEnabled) {
        Future.delayed(const Duration(milliseconds: 900), () async {
          if (!mounted) return;
          try {
            await notif.ensurePermissionsOnLaunchIfNeeded(context);
            await _rescheduleReminder();
          } catch (_) {
            // Safe ignore in headless widget tests.
          }
        });
      }
    } catch (_) {
      // Ignore notification initialization errors in widget test / unsupported environments.
    }
  }

  Future<void> _rescheduleReminder() async {
    if (!mounted) return;
    final user = ref.read(authProvider).user;
    if (user == null) return;
    final dash = ref.read(dashboardTodayProvider).valueOrNull;
    final todayStr = IstDateHelper.todayIstString();
    final todayMetrics = ref.read(dayMetricsProvider(todayStr)).valueOrNull;
    final loggedToday = todayMetrics != null
        ? todayMetrics.dutyState == 'closed'
        : (dash?.todayIncome.totalPaise ?? 0) > 0;

    final todayOrdersCount = todayMetrics?.tally.ordersCountSum ?? 0;
    final todayEarningsPaise = todayMetrics?.earningsPaise ?? 0;
    final todayMissingPaise = todayMetrics?.tally.missingPayoutPaise ?? 0;

    String? customBody;
    if (todayMetrics != null &&
        todayOrdersCount > 0 &&
        todayMetrics.dutyState != 'closed') {
      customBody =
          '$todayOrdersCount orders logged (${MoneyFormatter.formatInr(todayEarningsPaise)}). Close your day?';
    } else if (todayMetrics != null &&
        todayMetrics.tally.status == 'missing' &&
        todayMissingPaise > 0) {
      customBody =
          '$todayOrdersCount orders logged, ${MoneyFormatter.formatInr(todayMissingPaise)} missing. Close your day?';
    }

    try {
      final notif = ref.read(notificationServiceProvider);
      await notif.syncDailyReminder(
            enabled: user.reminderEnabled,
            reminderTime: user.reminderTime,
            incomeLoggedToday: loggedToday,
            customBody: customBody,
          );
      final fuel = dash?.fuel;
      if (fuel != null && fuel.lowRangeWarning == true) {
        await notif.notifyLowFuelRangeIfNeeded(
          lowRangeWarning: true,
          estimatedRangeKm: fuel.estimatedRangeKm,
        );
      }
    } catch (_) {
      // Ignore notification scheduling errors in widget test / unsupported environments.
    }
  }

  Future<void> _openApkUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    final validScheme = uri != null &&
        (uri.scheme == 'https' || (!kReleaseMode && uri.scheme == 'http'));
    var opened = false;
    if (validScheme) {
      try {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        opened = false;
      }
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppStrings.updateLaunchError)),
      );
    }
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    _notifTapSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(syncRevisionProvider, (_, _) => refreshAllLedgerData(ref));
    ref.listen(dashboardTodayProvider, (_, next) {
      if (next.hasValue) _rescheduleReminder();
    });

    final version = ref.watch(authProvider).config?.version;
    final updateUrl = (version == null || kIsWeb)
        ? ''
        : (defaultTargetPlatform == TargetPlatform.iOS
            ? (version.iosUrl ?? '')
            : version.apkUrl);
    if (version != null && compareSemver(AppEnv.appVersion, version.minVersion) < 0) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.system_update_outlined,
                    size: 56,
                    color: AppColors.primaryRed,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    AppStrings.updateRequiredTitle,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    AppStrings.updateRequiredBody,
                    textAlign: TextAlign.center,
                  ),
                  if (updateUrl.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: () => _openApkUrl(updateUrl),
                      icon: const Icon(Icons.download_outlined),
                      label: const Text(AppStrings.downloadUpdate),
                    ),
                    const SizedBox(height: 12),
                    SelectableText(
                      updateUrl,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.primaryRed,
                          ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    final showUpdateBanner = !_updateBannerDismissed &&
        version != null &&
        compareSemver(AppEnv.appVersion, version.latestVersion) < 0;

    final isOffline = ref.watch(isOfflineProvider);
    final queueItems = ref.watch(syncQueueItemsProvider).valueOrNull ?? const <SyncQueueItem>[];
    final pendingCount = queueItems.where((q) => q.status == 'pending').length;
    final failedItems = queueItems.where((q) => q.status == 'failed').toList();

    return Scaffold(
      body: Column(
        children: [
          if (showUpdateBanner)
            SafeArea(
              bottom: false,
              child: MaterialBanner(
                content: Text(
                  '${AppStrings.updateAvailableBanner}: v${version.latestVersion}',
                ),
                leading: const Icon(Icons.new_releases_outlined, color: AppColors.primaryRed),
                actions: [
                  if (updateUrl.isNotEmpty)
                    TextButton(
                      onPressed: () => _openApkUrl(updateUrl),
                      child: const Text(AppStrings.downloadUpdate),
                    ),
                  TextButton(
                    onPressed: () => setState(() => _updateBannerDismissed = true),
                    child: const Text('Dismiss'),
                  ),
                ],
              ),
            ),
          if (isOffline || pendingCount > 0 || failedItems.isNotEmpty)
            SafeArea(
              bottom: false,
              top: !showUpdateBanner,
              child: _SyncStatusBanner(
                isOffline: isOffline,
                pendingCount: pendingCount,
                failedItems: failedItems,
                onRetrySync: () => ref.read(syncServiceProvider).flushQueue(),
                onInspectFailed: () => _showFailedItemsDialog(context, failedItems),
              ),
            ),
          Expanded(
            child: IndexedStack(
              index: _tabIndex,
              children: _screens,
            ),
          ),
        ],
      ),
      floatingActionButton: _tabIndex == 4
          ? null
          : _tabIndex == 3
              ? FloatingActionButton.extended(
                  heroTag: 'global_add_fab',
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                  onPressed: () => showTargetFormSheet(context, ref, null),
                  icon: const Icon(Icons.add),
                  label: const Text(AppStrings.addTarget),
                )
              : (ref.watch(activeEventProvider)?.hasEffect(EventEffect.themedComponents) == true
                  ? GiftBoxFab(
                      tooltip: 'Add entry',
                      onPressed: () => _showQuickActionMenu(context),
                    )
                  : FloatingActionButton(
                      heroTag: 'global_add_fab',
                      backgroundColor: AppColors.primaryRed,
                      foregroundColor: Colors.white,
                      onPressed: () => _showQuickActionMenu(context),
                      child: const Icon(Icons.add, size: 28),
                    )),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (index) => setState(() => _tabIndex = index),
        destinations: _buildDestinations(
          festiveNavStar:
              ref.watch(activeEventProvider)?.hasEffect(EventEffect.themedComponents) == true,
        ),
      ),
    );
  }

  Widget _navSelectedIcon(IconData icon, {required bool showStar}) {
    if (!showStar) return Icon(icon);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(icon),
        const Positioned(
          right: -6,
          top: -4,
          child: SizedBox(
            width: 11,
            height: 11,
            child: CustomPaint(painter: BethlehemStarPainter()),
          ),
        ),
      ],
    );
  }

  List<NavigationDestination> _buildDestinations({required bool festiveNavStar}) {
    return [
      NavigationDestination(
        icon: const Icon(Icons.home_outlined),
        selectedIcon: _navSelectedIcon(Icons.home, showStar: festiveNavStar),
        label: AppStrings.navHome,
      ),
      NavigationDestination(
        icon: const Icon(Icons.trending_up_outlined),
        selectedIcon: _navSelectedIcon(Icons.trending_up, showStar: festiveNavStar),
        label: AppStrings.navIncome,
      ),
      NavigationDestination(
        icon: const Icon(Icons.receipt_long_outlined),
        selectedIcon: _navSelectedIcon(Icons.receipt_long, showStar: festiveNavStar),
        label: AppStrings.navSpends,
      ),
      NavigationDestination(
        icon: const Icon(Icons.flag_outlined),
        selectedIcon: _navSelectedIcon(Icons.flag, showStar: festiveNavStar),
        label: AppStrings.navTargets,
      ),
      NavigationDestination(
        icon: const Icon(Icons.person_outline),
        selectedIcon: _navSelectedIcon(Icons.person, showStar: festiveNavStar),
        label: AppStrings.navProfile,
      ),
    ];
  }

  Future<void> _showQuickActionMenu(BuildContext context) async {
    final todayStr = IstDateHelper.todayIstString();
    final day = ref.read(dayMetricsProvider(todayStr)).valueOrNull;
    final home = ref.read(homeMoneyProvider).valueOrNull;
    final isDutyOpen = (day?.dutyState ?? home?.todayDutyState) == 'in_progress';
    final lastOdo = home?.fuel?.lastOdometerKm;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'What do you want to log?',
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _ActionTileButton(
                      icon: Icons.delivery_dining_outlined,
                      color: AppColors.successGreen,
                      label: AppStrings.addOrderTitle,
                      subtitle: 'Under 10s',
                      onTap: () {
                        Navigator.of(ctx).pop();
                        showAddOrderSheet(context);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ActionTileButton(
                      icon: Icons.receipt_long_outlined,
                      color: AppColors.negativeRed,
                      label: 'Add Spend',
                      subtitle: 'Every rupee',
                      onTap: () {
                        Navigator.of(ctx).pop();
                        showAddEntrySheet(context, initialTab: 1);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _ActionTileButton(
                      icon: Icons.local_gas_station_outlined,
                      color: AppColors.warmAmber,
                      label: 'Fuel Fill',
                      subtitle: 'Auto mileage',
                      onTap: () {
                        Navigator.of(ctx).pop();
                        showAddEntrySheet(context, initialTab: 2);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ActionTileButton(
                      icon: isDutyOpen ? Icons.stop_circle_outlined : Icons.play_circle_outline,
                      color: AppColors.primaryRed,
                      label: isDutyOpen ? AppStrings.endDutyTitle : AppStrings.startDutyTitle,
                      subtitle: isDutyOpen ? 'Close & tally' : 'Log start odo',
                      onTap: () async {
                        Navigator.of(ctx).pop();
                        if (isDutyOpen || day != null) {
                          final resolvedDay = day ??
                              await ref.read(ordersRepositoryProvider).getDayMetrics(todayStr);
                          if (!context.mounted) return;
                          if (isDutyOpen) {
                            await showEndDutySheet(context, day: resolvedDay, lastOdometerKm: lastOdo);
                          } else {
                            await showStartDutySheet(context, date: todayStr, lastOdometerKm: lastOdo);
                          }
                        } else {
                          await showStartDutySheet(context, date: todayStr, lastOdometerKm: lastOdo);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showFailedItemsDialog(
    BuildContext context,
    List<SyncQueueItem> failedItems,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sync errors'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: failedItems.length,
            separatorBuilder: (_, _) => const Divider(),
            itemBuilder: (_, idx) {
              final item = failedItems[idx];
              final payload = jsonDecode(item.payloadJson) as Map<String, dynamic>;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${item.entityType.toUpperCase()} (${item.operation})',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    item.errorMessage ?? 'Rejected by server',
                    style: const TextStyle(color: AppColors.primaryRed),
                  ),
                  Text(
                    payload.toString(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () async {
                          await ref.read(appDatabaseProvider)?.retryFailedItem(item.id);
                          await ref.read(syncServiceProvider).flushQueue();
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                        child: const Text(AppStrings.retry),
                      ),
                      TextButton(
                        onPressed: () async {
                          await ref.read(appDatabaseProvider)?.removeQueueItem(item.id);
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                        child: const Text('Discard'),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _SyncStatusBanner extends StatelessWidget {
  final bool isOffline;
  final int pendingCount;
  final List<SyncQueueItem> failedItems;
  final VoidCallback onRetrySync;
  final VoidCallback onInspectFailed;

  const _SyncStatusBanner({
    required this.isOffline,
    required this.pendingCount,
    required this.failedItems,
    required this.onRetrySync,
    required this.onInspectFailed,
  });

  @override
  Widget build(BuildContext context) {
    final isError = failedItems.isNotEmpty;
    final bg = isError
        ? AppColors.primaryRed.withValues(alpha: 0.12)
        : Colors.amber.withValues(alpha: 0.16);
    final fg = isError ? AppColors.primaryRed : Colors.amber.shade900;

    final message = isError
        ? '${failedItems.length} item(s) failed to sync'
        : (isOffline
            ? (pendingCount > 0
                ? 'Offline • $pendingCount pending sync'
                : 'Offline mode — showing saved data')
            : '$pendingCount item(s) pending sync');

    return InkWell(
      onTap: isError ? onInspectFailed : onRetrySync,
      child: Container(
        width: double.infinity,
        color: bg,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            Icon(
              isError
                  ? Icons.sync_problem_outlined
                  : (isOffline ? Icons.cloud_off_outlined : Icons.sync_outlined),
              size: 18,
              color: fg,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: fg),
              ),
            ),
            Text(
              isError ? 'Review' : 'Sync now',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: fg),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionTileButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  const _ActionTileButton({
    required this.icon,
    required this.color,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.28)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 26),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
