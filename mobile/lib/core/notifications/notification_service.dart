import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:rider_khata/core/formatters.dart';

final notificationServiceProvider = Provider<NotificationService>((ref) {
  final svc = NotificationService();
  ref.onDispose(svc.dispose);
  return svc;
});

class ReminderStatus {
  final bool notificationsEnabled;
  final bool exactAlarmsEnabled;

  const ReminderStatus({
    required this.notificationsEnabled,
    required this.exactAlarmsEnabled,
  });

  bool get allReady => notificationsEnabled && exactAlarmsEnabled;
}

class ReminderScheduleResult {
  final DateTime? scheduledAtIst;
  final bool isExact;
  final bool skippedTodayBecauseLogged;

  const ReminderScheduleResult({
    required this.scheduledAtIst,
    required this.isExact,
    this.skippedTodayBecauseLogged = false,
  });
}

class NotificationService {
  static const int _dailyReminderId = 1001;
  static const int _testChimeId = 1002;
  static const int _lowFuelReminderId = 1003;
  static const String _lowFuelDateKey = 'last_low_fuel_notif_date';
  // Fresh channel id so Android picks up the custom soft duty chime sound cleanly.
  static const String _channelId = 'daily_duty_chime_v2';
  static const String _channelName = 'Daily Duty & Earnings Reminder';

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  final StreamController<void> _tapController = StreamController<void>.broadcast();
  bool _initialized = false;
  bool _promptedLaunchPermissions = false;

  Stream<void> get onNotificationTap => _tapController.stream;

  NotificationDetails _dutyChannelDetails({bool includeBigText = true}) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription:
            'Soft chime to get ready for duty or log your shift earnings',
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        sound: const RawResourceAndroidNotificationSound('duty_chime'),
        audioAttributesUsage: AudioAttributesUsage.alarm,
        enableVibration: true,
        styleInformation: includeBigText
            ? const BigTextStyleInformation(
                'Gentle reminder from Rider Khata — gear up for duty or log today\'s earnings.',
              )
            : null,
      ),
      iOS: const DarwinNotificationDetails(
        sound: 'duty_chime.caf',
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        presentBanner: true,
        presentList: true,
      ),
    );
  }

  Future<void> init() async {
    if (kIsWeb || _initialized) return;
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestSoundPermission: false,
      requestBadgePermission: false,
    );
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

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

  Future<ReminderStatus> getStatus() async {
    if (kIsWeb) {
      return const ReminderStatus(
        notificationsEnabled: false,
        exactAlarmsEnabled: false,
      );
    }
    await init();
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      final notifEnabled = await androidPlugin.areNotificationsEnabled() ?? true;
      final exactEnabled =
          await androidPlugin.canScheduleExactNotifications() ?? true;
      return ReminderStatus(
        notificationsEnabled: notifEnabled,
        exactAlarmsEnabled: exactEnabled,
      );
    }

    final iosPlugin = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    if (iosPlugin != null) {
      final perms = await iosPlugin.checkPermissions();
      return ReminderStatus(
        notificationsEnabled: perms?.isEnabled ?? false,
        exactAlarmsEnabled: true,
      );
    }

    return const ReminderStatus(
      notificationsEnabled: true,
      exactAlarmsEnabled: true,
    );
  }

  /// Ensures Android 13+ notification & Android 12+ exact alarm permissions are requested
  /// even when `reminderEnabled` starts `true` from account registration.
  Future<void> ensurePermissionsOnLaunchIfNeeded(BuildContext context) async {
    if (_promptedLaunchPermissions) return;
    _promptedLaunchPermissions = true;
    final status = await getStatus();
    if (status.allReady || !context.mounted) return;
    await requestPermissionWithRationale(context);
  }

  Future<bool> requestPermissionWithRationale(BuildContext context) async {
    if (kIsWeb) return false;
    await init();
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final iosPlugin = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null && iosPlugin == null) return true;

    if (iosPlugin != null) {
      final current = await iosPlugin.checkPermissions();
      if (current?.isEnabled == true) return true;
      if (!context.mounted) return false;
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Allow Soft Duty Reminders?'),
          content: const Text(
            'Rider Khata sends one soft chime at your chosen time for duty & earnings.',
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
      return await iosPlugin.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }

    var notifEnabled = await androidPlugin!.areNotificationsEnabled() ?? true;
    var exactEnabled =
        await androidPlugin.canScheduleExactNotifications() ?? true;

    if (notifEnabled && exactEnabled) return true;
    if (!context.mounted) return false;

    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Allow Soft Duty Reminders?'),
        content: Text(
          !notifEnabled && !exactEnabled
              ? 'Rider Khata needs notification and exact alarm permissions so your soft duty chime rings right on time.'
              : !notifEnabled
                  ? 'Rider Khata plays one soft chime at your chosen time for duty & earnings.'
                  : 'Allow "Alarms & reminders" so Android does not delay your soft duty chime.',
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
    if (proceed != true) return notifEnabled;

    if (!notifEnabled) {
      notifEnabled = await androidPlugin.requestNotificationsPermission() ?? false;
    }
    if (!exactEnabled) {
      await androidPlugin.requestExactAlarmsPermission();
    }
    return notifEnabled;
  }

  Future<bool> requestExactAlarmPermissionOnly() async {
    await init();
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) return true;
    final granted = await androidPlugin.requestExactAlarmsPermission();
    return granted ??
        (await androidPlugin.canScheduleExactNotifications() ?? false);
  }

  Future<ReminderScheduleResult> syncDailyReminder({
    required bool enabled,
    required String reminderTime,
    required bool incomeLoggedToday,
    bool skipIfLoggedToday = true,
    String? customBody,
  }) async {
    if (kIsWeb) {
      return const ReminderScheduleResult(
        scheduledAtIst: null,
        isExact: false,
      );
    }
    await init();
    await _plugin.cancel(_dailyReminderId);
    if (!enabled) {
      return const ReminderScheduleResult(
        scheduledAtIst: null,
        isExact: false,
      );
    }

    final parts = reminderTime.split(':');
    final hour = int.tryParse(parts[0]) ?? 22;
    final minute = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;

    final ist = tz.getLocation('Asia/Kolkata');
    final nowIst = tz.TZDateTime.now(ist);
    var scheduled = tz.TZDateTime(ist, nowIst.year, nowIst.month, nowIst.day, hour, minute);

    var skippedToday = false;
    if (!scheduled.isAfter(nowIst)) {
      scheduled = scheduled.add(const Duration(days: 1));
    } else if (skipIfLoggedToday && incomeLoggedToday) {
      scheduled = scheduled.add(const Duration(days: 1));
      skippedToday = true;
    }

    final status = await getStatus();
    final usedExact = await _zonedScheduleWithFallback(
      id: _dailyReminderId,
      title: 'Rider Khata • Duty & Earnings',
      body: customBody ??
          'Soft reminder: ready for your next shift or close today\'s earnings.',
      scheduledDate: scheduled,
      preferExact: status.exactAlarmsEnabled,
      matchDateTimeComponents: DateTimeComponents.time,
    );

    return ReminderScheduleResult(
      scheduledAtIst: scheduled,
      isExact: usedExact,
      skippedTodayBecauseLogged: skippedToday,
    );
  }

  /// Schedules a 5-second test chime through Android's exact alarm pipeline so the rider
  /// can verify both permissions and hear the gentle soft duty chime right away.
  Future<bool> scheduleTestChime() async {
    if (kIsWeb) return false;
    await init();
    final status = await getStatus();
    if (!status.notificationsEnabled) return false;

    final ist = tz.getLocation('Asia/Kolkata');
    final target = tz.TZDateTime.now(ist).add(const Duration(seconds: 5));
    await _plugin.cancel(_testChimeId);
    return _zonedScheduleWithFallback(
      id: _testChimeId,
      title: 'Rider Khata • Soft Duty Chime',
      body: 'Test successful! Your gentle duty & earnings reminder is ready.',
      scheduledDate: target,
      preferExact: status.exactAlarmsEnabled,
    );
  }

  /// Gentle once-a-day refill notice when estimated bike range drops below 40 km.
  Future<void> notifyLowFuelRangeIfNeeded({
    required bool lowRangeWarning,
    String? estimatedRangeKm,
  }) async {
    if (kIsWeb || !lowRangeWarning) return;
    await init();
    final status = await getStatus();
    if (!status.notificationsEnabled) return;

    final today = IstDateHelper.todayIstString();
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_lowFuelDateKey) == today) return;

    final rangeText = estimatedRangeKm != null ? ' (~$estimatedRangeKm km left)' : '';
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription:
            'Soft chime to get ready for duty or log your shift earnings',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        playSound: true,
        sound: const RawResourceAndroidNotificationSound('duty_chime'),
      ),
      iOS: const DarwinNotificationDetails(
        sound: 'duty_chime.caf',
        presentAlert: true,
        presentBadge: false,
        presentSound: true,
      ),
    );
    await _plugin.show(
      _lowFuelReminderId,
      'Rider Khata • Refill Estimate',
      'Estimated fuel range is under 40 km$rangeText — plan a fuel stop.',
      details,
    );
    await prefs.setString(_lowFuelDateKey, today);
  }

  Future<bool> _zonedScheduleWithFallback({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required bool preferExact,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    final details = _dutyChannelDetails();
    if (preferExact) {
      try {
        await _plugin.zonedSchedule(
          id,
          title,
          body,
          scheduledDate,
          details,
          androidScheduleMode: AndroidScheduleMode.alarmClock,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: matchDateTimeComponents,
        );
        return true;
      } catch (_) {
        // Fall back safely if Android revokes exact alarm privileges.
      }
    }

    await _plugin.zonedSchedule(
      id,
      title,
      body,
      scheduledDate,
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: matchDateTimeComponents,
    );
    return false;
  }

  void dispose() {
    _tapController.close();
  }
}
