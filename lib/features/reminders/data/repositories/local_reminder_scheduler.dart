import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../domain/logic/reminders.dart';
import '../../domain/repositories/reminder_repository.dart';

/// Telefonning o'z bildirishnomalari: ovoz, tebranish va qulflangan ekranda ko'rinish.
class LocalReminderScheduler implements ReminderScheduler {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'payment_reminders',
      'To‘lov eslatmalari',
      channelDescription: 'To‘lov kuni kelgan va kechikkan mijozlar haqida',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      styleInformation: BigTextStyleInformation(''),
      icon: 'ic_stat_car',
    ),
    iOS: DarwinNotificationDetails(presentSound: true, presentAlert: true, presentBanner: true),
  );

  Future<void> _init() => _ready ??= () async {
    try {
      tzdata.initializeTimeZones();
      try {
        final local = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(local.identifier));
      } catch (_) {
        tz.setLocalLocation(tz.getLocation('Asia/Tashkent'));
      }
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_car'),
          iOS: DarwinInitializationSettings(requestAlertPermission: false, requestSoundPermission: false, requestBadgePermission: false),
        ),
        onDidReceiveNotificationResponse: (response) {
          debugPrint('Bildirishnoma bosildi: ${response.payload}');
        },
      );
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        await android.createNotificationChannel(
          const AndroidNotificationChannel(
            'payment_reminders',
            'To‘lov eslatmalari',
            description: 'To‘lov kuni kelgan va kechikkan mijozlar haqida bildirishnomalar',
            importance: Importance.high,
            playSound: true,
            enableVibration: true,
          ),
        );
      }
    } catch (e) {
      debugPrint('Notification init xatosi: $e');
    }
  }();

  @override
  Future<bool> requestPermission() async {
    await _init();
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) return await android.requestNotificationsPermission() ?? false;
      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      return await ios?.requestPermissions(alert: true, sound: true, badge: true) ?? false;
    } catch (e) {
      debugPrint('Ruxsat so‘rash xatosi: $e');
      return false;
    }
  }

  @override
  Future<void> replaceAll(List<Reminder> reminders) async {
    try {
      await _init();
      await _plugin.cancelAll();
      for (final r in reminders) {
        await _plugin.zonedSchedule(
          id: r.id,
          scheduledDate: tz.TZDateTime(tz.local, r.at.year, r.at.month, r.at.day, r.at.hour, r.at.minute),
          notificationDetails: _details,
          // Aniq vaqt ruxsatisiz ham ishlaydi; telefon bir necha daqiqa surishi mumkin.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: r.title,
          body: r.body,
        );
      }
    } catch (e) {
      // Eslatma qo'yilmasa ham ilova ishlashda davom etadi.
      debugPrint('Eslatmalar rejalashtirilmadi: $e');
    }
  }

  @override
  Future<void> showNow(Reminder reminder) async {
    try {
      await _init();
      await _plugin.show(id: reminder.id, title: reminder.title, body: reminder.body, notificationDetails: _details);
    } catch (e) {
      debugPrint('Xabar ko‘rsatilmadi: $e');
    }
  }

  @override
  Future<void> showInstant({required String title, required String body, int? id}) async {
    try {
      await _init();
      final nid = id ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);
      await _plugin.show(id: nid, title: title, body: body, notificationDetails: _details);
    } catch (e) {
      debugPrint('Tezkor xabar ko‘rsatilmadi: $e');
    }
  }

  @override
  Future<void> showTest() async {
    await _init();
    await requestPermission();
    await _plugin.show(
      id: 1,
      title: 'AvtoHisob bildirishnomasi',
      body: 'Bildirishnomalar muvaffaqiyatli ulandi! To‘lov kunlari va muhim hodisalar haqida shu yerda xabar keladi.',
      notificationDetails: _details,
    );
  }
}

class PrefsReminderSettingsRepository implements ReminderSettingsRepository {
  static const _instant = 'reminders.instant';

  @override
  Future<DateTime?> lastInstantAlert() async {
    final value = (await SharedPreferences.getInstance()).getString(_instant);
    return value == null ? null : DateTime.tryParse(value);
  }

  @override
  Future<void> saveInstantAlert(DateTime day) async => (await SharedPreferences.getInstance()).setString(_instant, day.toIso8601String());

  static const _enabled = 'reminders.enabled';
  static const _hour = 'reminders.hour';
  static const _minute = 'reminders.minute';

  @override
  Future<ReminderSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return ReminderSettings(enabled: prefs.getBool(_enabled) ?? true, hour: prefs.getInt(_hour) ?? 9, minute: prefs.getInt(_minute) ?? 0);
  }

  @override
  Future<void> save(ReminderSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabled, settings.enabled);
    await prefs.setInt(_hour, settings.hour);
    await prefs.setInt(_minute, settings.minute);
  }
}
