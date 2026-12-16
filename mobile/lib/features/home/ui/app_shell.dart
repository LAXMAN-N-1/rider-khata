import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/notifications/notification_service.dart';
import 'package:rider_khata/core/offline/app_database.dart';
import 'package:rider_khata/core/offline/sync_service.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/entries/ui/add_entry_sheet.dart';
import 'package:rider_khata/features/home/providers/dashboard_provider.dart';
import 'package:rider_khata/features/home/ui/home_screen.dart';
import 'package:rider_khata/features/income/ui/income_screen.dart';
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
    final loggedToday = (dash?.todayIncome.totalPaise ?? 0) > 0;
    try {
      final notif = ref.read(notificationServiceProvider);
      await notif.syncDailyReminder(
            enabled: user.reminderEnabled,
            reminderTime: user.reminderTime,
            incomeLoggedToday: loggedToday,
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
                  backgroundColor: AppColors.primaryRed,
                  foregroundColor: Colors.white,
                  onPressed: () => showTargetFormSheet(context, ref, null),
                  icon: const Icon(Icons.add),
                  label: const Text(AppStrings.addTarget),
                )
              : FloatingActionButton(
                  heroTag: 'global_add_fab',
                  backgroundColor: AppColors.primaryRed,
                  foregroundColor: Colors.white,
                  onPressed: () => showAddEntrySheet(
                    context,
                    initialTab: _tabIndex == 2 ? 1 : 0,
                  ),
                  child: const Icon(Icons.add, size: 28),
                ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (index) => setState(() => _tabIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: AppStrings.navHome,
          ),
          NavigationDestination(
            icon: Icon(Icons.trending_up_outlined),
            selectedIcon: Icon(Icons.trending_up),
            label: AppStrings.navIncome,
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: AppStrings.navSpends,
          ),
          NavigationDestination(
            icon: Icon(Icons.flag_outlined),
            selectedIcon: Icon(Icons.flag),
            label: AppStrings.navTargets,
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: AppStrings.navProfile,
          ),
        ],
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
