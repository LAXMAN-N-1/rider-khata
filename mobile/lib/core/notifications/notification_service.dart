import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

final notificationServiceProvider = Provider<NotificationService>((ref) {
  final svc = NotificationService();
  ref.onDispose(svc.dispose);
  return svc;
});

class NotificationService {
  static const int _dailyReminderId = 1001;
  static const String _channelId = 'daily_earnings_reminder';
  static const String _channelName = 'Daily Earnings Reminder';

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  final StreamController<void> _tapController = StreamController<void>.broadcast();
  bool _initialized = false;

  Stream<void> get onNotificationTap => _tapController.stream;

  Future<void> init() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);

    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (_) => _tapController.add(null),
    );

    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp == true) {
      Future.microtask(() => _tapController.add(null));
    }
    _initialized = true;
  }

  Future<bool> requestPermissionWithRationale(BuildContext context) async {
    await init();
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) return true;

    final alreadyEnabled = await androidPlugin.areNotificationsEnabled() ?? true;
    if (alreadyEnabled) return true;
    if (!context.mounted) return false;

    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Allow Daily Reminders?'),
        content: const Text(
          'Rider Khata sends one gentle reminder at your chosen time so you never forget to log a shift.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Allow'),
          ),
        ],
      ),
    );
    if (proceed != true) return false;

    return await androidPlugin.requestNotificationsPermission() ?? false;
  }

  Future<void> syncDailyReminder({
    required bool enabled,
    required String reminderTime,
    required bool incomeLoggedToday,
  }) async {
    await init();
    await _plugin.cancel(_dailyReminderId);
    if (!enabled) return;

    final parts = reminderTime.split(':');
    final hour = int.tryParse(parts[0]) ?? 22;
    final minute = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;

    final ist = tz.getLocation('Asia/Kolkata');
    final nowIst = tz.TZDateTime.now(ist);
    var scheduled = tz.TZDateTime(ist, nowIst.year, nowIst.month, nowIst.day, hour, minute);

    if (incomeLoggedToday || !scheduled.isAfter(nowIst)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: 'Daily reminder to log your Zomato shift earnings',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );

    await _plugin.zonedSchedule(
      _dailyReminderId,
      'Rider Khata',
      'Time to log your earnings',
      scheduled,
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  void dispose() {
    _tapController.close();
  }
}
