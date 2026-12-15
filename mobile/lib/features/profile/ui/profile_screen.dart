import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final themeMode = ref.watch(themeModeProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          AppStrings.navProfile,
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            if (user != null)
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
                      Text('Phone: ${user.phone} (read-only)'),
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
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
            ),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.logout_outlined),
                    title: const Text(AppStrings.logout),
                    onTap: () => ref.read(authProvider.notifier).logout(),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.phonelink_erase_outlined, color: AppColors.primaryRed),
                    title: const Text(
                      AppStrings.logoutAll,
                      style: TextStyle(color: AppColors.primaryRed),
                    ),
                    onTap: () => ref.read(authProvider.notifier).logout(allDevices: true),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editProfile(BuildContext context, WidgetRef ref, UserOut user) async {
    final nameCtrl = TextEditingController(text: user.name);
    final zomatoCtrl = TextEditingController(text: user.zomatoId);
    final goalCtrl = TextEditingController(text: '${user.dailyGoalPaise ~/ 100}');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Profile'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: AppStrings.nameLabel),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: zomatoCtrl,
                decoration: const InputDecoration(labelText: AppStrings.zomatoIdLabel),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: goalCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: AppStrings.dailyGoal,
                  prefixText: '₹ ',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              final zomato = zomatoCtrl.text.trim();
              final goalPaise = MoneyFormatter.parsePaise(goalCtrl.text);
              if (name.isEmpty || zomato.isEmpty || goalPaise <= 0) return;

              try {
                await ref.read(authProvider.notifier).updateMe(
                      UpdateMeRequest(
                        name: name,
                        zomatoId: zomato,
                        dailyGoalPaise: goalPaise,
                      ),
                    );
                refreshAllLedgerData(ref);
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              } on ApiException catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.detail)));
                }
              }
            },
            child: const Text(AppStrings.save),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    zomatoCtrl.dispose();
    goalCtrl.dispose();

    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated')),
      );
    }
  }
}
