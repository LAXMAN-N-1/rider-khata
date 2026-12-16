import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/notifications/notification_service.dart';
import 'package:rider_khata/core/theme.dart';

class BatteryGuideScreen extends ConsumerStatefulWidget {
  const BatteryGuideScreen({super.key});

  @override
  ConsumerState<BatteryGuideScreen> createState() => _BatteryGuideScreenState();
}

class _BatteryGuideScreenState extends ConsumerState<BatteryGuideScreen> {
  ReminderStatus? _status;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
  }

  Future<void> _refreshStatus() async {
    try {
      final status = await ref.read(notificationServiceProvider).getStatus();
      if (mounted) setState(() => _status = status);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Fix Missing Reminders',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          status?.allReady == true
                              ? Icons.verified_outlined
                              : Icons.notifications_active_outlined,
                          color: status?.allReady == true
                              ? AppColors.successGreen
                              : AppColors.primaryRed,
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            status == null
                                ? 'Checking reminder permissions...'
                                : status.allReady
                                    ? 'Notifications & Exact Alarms are both active!'
                                    : !status.notificationsEnabled
                                        ? 'Notifications permission is disabled for Rider Khata.'
                                        : 'Exact Alarms ("Alarms & reminders") permission is off — Android may delay your duty chime.',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (status != null && !status.allReady)
                          FilledButton.icon(
                            onPressed: () async {
                              final notif = ref.read(notificationServiceProvider);
                              await notif.requestPermissionWithRationale(context);
                              await notif.requestExactAlarmPermissionOnly();
                              await _refreshStatus();
                            },
                            icon: const Icon(Icons.alarm_on_outlined),
                            label: const Text('Grant Reminder Permissions'),
                          ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final notif = ref.read(notificationServiceProvider);
                            final ok = await notif.requestPermissionWithRationale(context);
                            if (!ok) return;
                            final scheduled = await notif.scheduleTestChime();
                            await _refreshStatus();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  scheduled
                                      ? 'Soft duty chime will play in 5 seconds...'
                                      : 'Allow notifications first.',
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.music_note_outlined),
                          label: const Text('Test 5s Duty Chime'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            const _BrandGuideCard(
              brand: 'Nothing Phone / Pixel / Motorola / Stock Android',
              steps: [
                'Open Settings → Apps → Rider Khata → Alarms & reminders → enable Allow setting alarms and reminders.',
                'Open App battery usage → choose Unrestricted (not Optimized).',
                'Open Notifications → ensure Daily Duty & Earnings Reminder is ON with sound.',
              ],
            ),
            const SizedBox(height: 10),
            const _BrandGuideCard(
              brand: 'Xiaomi / Redmi / POCO (MIUI & HyperOS)',
              steps: [
                'Open Settings → Apps → Manage apps → Rider Khata.',
                'Turn ON Autostart and Allow setting alarms & reminders.',
                'Tap Battery saver → choose No restrictions.',
                'Tap Notifications → ensure Show notifications & Sound are ON.',
              ],
            ),
            const SizedBox(height: 10),
            const _BrandGuideCard(
              brand: 'Realme / Oppo / OnePlus (Realme UI / ColorOS / OxygenOS)',
              steps: [
                'Open Settings → Apps → App management → Rider Khata.',
                'Tap Battery usage → enable Allow background activity & Allow auto-launch.',
                'Enable Alarms & reminders and Manage notifications.',
              ],
            ),
            const SizedBox(height: 10),
            const _BrandGuideCard(
              brand: 'Vivo / iQOO (FuntouchOS)',
              steps: [
                'Open Settings → Apps → Rider Khata → Battery → choose Unrestricted.',
                'Open iManager → App manager → Autostart → enable Rider Khata.',
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandGuideCard extends StatelessWidget {
  final String brand;
  final List<String> steps;

  const _BrandGuideCard({required this.brand, required this.steps});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              brand,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            ...steps.asMap().entries.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('${entry.key + 1}. ${entry.value}'),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
