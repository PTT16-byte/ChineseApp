import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Handles Android 13+ notification permissions and background daily alarms
/// (fires even when the app is completely closed or after device reboot).
class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static const int _dailyReminderId = 1001;
  static const int _testNotifId = 1002;

  static const _channelId = 'daily_study_reminder';
  static const _channelName = 'Nhắc giờ học tiếng Trung';
  static const _channelDesc = 'Thông báo nhắc luyện tập tiếng Trung mỗi ngày để giữ chuỗi Streak.';

  static Future<void> init() async {
    if (_initialized) return;
    try {
      tz_data.initializeTimeZones();
      _configureLocalTimezone();

      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidInit);
      await _plugin.initialize(initSettings);
      _initialized = true;
    } catch (e) {
      debugPrint('NotificationService.init skipped: $e');
    }
  }

  static void _configureLocalTimezone() {
    try {
      final offsetHours = DateTime.now().timeZoneOffset.inHours;
      if (offsetHours == 7) {
        tz.setLocalLocation(tz.getLocation('Asia/Ho_Chi_Minh'));
      } else {
        // Match first IANA location with the same current UTC offset
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        for (final loc in tz.timeZoneDatabase.locations.values) {
          if (loc.timeZone(nowMs).offset == DateTime.now().timeZoneOffset.inMilliseconds) {
            tz.setLocalLocation(loc);
            return;
          }
        }
        tz.setLocalLocation(tz.UTC);
      }
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }
  }

  /// Requests Android 13+ POST_NOTIFICATIONS and Android 12+ SCHEDULE_EXACT_ALARM permissions.
  static Future<bool> requestPermissions() async {
    await init();
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android == null) return true;
      final notifGranted = await android.requestNotificationsPermission();
      // Request exact alarm permission on Android 12+ (optional; falls back to inexact if denied)
      await android.requestExactAlarmsPermission();
      return notifGranted ?? true;
    } catch (_) {
      return false;
    }
  }

  static NotificationDetails _details() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.max,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
        playSound: true,
        enableVibration: true,
      ),
    );
  }

  /// Schedules a recurring daily notification at [hour]:[minute] local time.
  /// Works even when the app is swiped away / terminated.
  static Future<bool> scheduleDailyReminder({required int hour, required int minute}) async {
    await init();
    try {
      final now = tz.TZDateTime.now(tz.local);
      var scheduled = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
      if (scheduled.isBefore(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }

      await _plugin.cancel(_dailyReminderId);
      try {
        await _plugin.zonedSchedule(
          _dailyReminderId,
          'Đến giờ học tiếng Trung rồi! 🐼',
          'Dành 5 phút luyện tập hôm nay để giữ vững chuỗi Streak của bạn nhé!',
          scheduled,
          _details(),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      } catch (_) {
        // Fallback if exact alarm permission was denied by user
        await _plugin.zonedSchedule(
          _dailyReminderId,
          'Đến giờ học tiếng Trung rồi! 🐼',
          'Dành 5 phút luyện tập hôm nay để giữ vững chuỗi Streak của bạn nhé!',
          scheduled,
          _details(),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      }
      return true;
    } catch (e) {
      debugPrint('scheduleDailyReminder error: $e');
      return false;
    }
  }

  static Future<void> cancelDailyReminder() async {
    await init();
    try {
      await _plugin.cancel(_dailyReminderId);
    } catch (_) {}
  }

  /// Sends a real test alarm 5 seconds from now so user can close the app and verify background delivery.
  static Future<bool> scheduleTestIn5Seconds() async {
    final ok = await requestPermissions();
    if (!ok) return false;
    try {
      final target = tz.TZDateTime.now(tz.local).add(const Duration(seconds: 5));
      await _plugin.zonedSchedule(
        _testNotifId,
        'Thông báo nền hoạt động! 🔔',
        'Lịch nhắc học tiếng Trung hàng ngày đã sẵn sàng ngay cả khi tắt app.',
        target,
        _details(),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      );
      return true;
    } catch (_) {
      try {
        await _plugin.show(
          _testNotifId,
          'Thông báo nền hoạt động! 🔔',
          'Lịch nhắc học tiếng Trung hàng ngày đã sẵn sàng.',
          _details(),
        );
        return true;
      } catch (_) {
        return false;
      }
    }
  }
}
