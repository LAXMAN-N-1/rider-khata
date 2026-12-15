import 'package:flutter/material.dart';

import 'package:rider_khata/core/theme.dart';

class BatteryGuideScreen extends StatelessWidget {
  const BatteryGuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
          children: const [
            Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.battery_saver_outlined, color: AppColors.primaryRed, size: 28),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Budget & mid-range Android phones often stop background reminders to save battery. Follow your phone brand steps below so your 10 PM reminder always fires.',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 12),
            _BrandGuideCard(
              brand: 'Xiaomi / Redmi / POCO (MIUI & HyperOS)',
              steps: [
                'Open Settings → Apps → Manage apps → Rider Khata.',
                'Turn ON Autostart.',
                'Tap Battery saver → choose No restrictions.',
                'Tap Notifications → ensure Show notifications is ON.',
              ],
            ),
            SizedBox(height: 10),
            _BrandGuideCard(
              brand: 'Realme / Oppo (Realme UI & ColorOS)',
              steps: [
                'Open Settings → Apps → App management → Rider Khata.',
                'Tap Battery usage → enable Allow background activity & Allow auto-launch.',
                'Tap Manage notifications → allow all.',
              ],
            ),
            SizedBox(height: 10),
            _BrandGuideCard(
              brand: 'Vivo / iQOO (FuntouchOS)',
              steps: [
                'Open Settings → Apps → Rider Khata → Battery → choose Unrestricted.',
                'Open iManager → App manager → Autostart → enable Rider Khata.',
              ],
            ),
            SizedBox(height: 10),
            _BrandGuideCard(
              brand: 'Samsung / Motorola / Pixel / Stock Android',
              steps: [
                'Open Settings → Apps → Rider Khata → App battery usage.',
                'Select Unrestricted (not Optimized or Restricted).',
                'Check Notifications are enabled.',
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
