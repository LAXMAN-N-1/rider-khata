import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/entries/ui/add_entry_sheet.dart';
import 'package:rider_khata/features/home/ui/home_screen.dart';
import 'package:rider_khata/features/income/ui/income_screen.dart';
import 'package:rider_khata/features/profile/ui/profile_screen.dart';
import 'package:rider_khata/features/spends/ui/spends_screen.dart';
import 'package:rider_khata/features/targets/ui/targets_placeholder_screen.dart';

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

  static const _screens = <Widget>[
    HomeScreen(),
    IncomeScreen(),
    SpendsScreen(),
    TargetsPlaceholderScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final version = ref.watch(authProvider).config?.version;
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
                  if (version.apkUrl.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    SelectableText(
                      version.apkUrl,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.primaryRed),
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
                  TextButton(
                    onPressed: () => setState(() => _updateBannerDismissed = true),
                    child: const Text('Dismiss'),
                  ),
                ],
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
      floatingActionButton: FloatingActionButton(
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
}
