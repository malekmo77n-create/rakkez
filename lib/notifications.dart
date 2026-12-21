import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'store.dart';

class Notif {
  static final plugin = FlutterLocalNotificationsPlugin();

  /// الإشعار اللي فتح التطبيق وهو مقفول.
  static NotificationResponse? pending;
  static void Function(NotificationResponse r)? onResponse;

  static Future<void> init() async {
    tzdata.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
    } catch (_) {}

    await plugin.initialize(
      const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
      onDidReceiveNotificationResponse: (r) {
        if (onResponse != null) {
          onResponse!(r);
        } else {
          pending = r;
        }
      },
    );

    final launch = await plugin.getNotificationAppLaunchDetails();
    if (launch != null && launch.didNotificationLaunchApp) {
      pending = launch.notificationResponse;
    }

    final android = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    try {
      await android?.requestNotificationsPermission();
    } catch (_) {}
  }

  static const _actions = [
    AndroidNotificationAction('start', 'أذاكر دلوقتي', showsUserInterface: true),
    AndroidNotificationAction('later', 'ميعاد تاني', showsUserInterface: true),
    AndroidNotificationAction('cancel', 'إلغاء', showsUserInterface: true),
  ];

  static const _withSound = NotificationDetails(
    android: AndroidNotificationDetails(
      'study_sessions',
      'مواعيد المذاكرة',
      channelDescription: 'تنبيه وقت كل جلسة مذاكرة',
      importance: Importance.max,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      actions: _actions,
    ),
  );

  static const _silent = NotificationDetails(
    android: AndroidNotificationDetails(
      'study_sessions_silent',
      'مواعيد المذاكرة (من غير صوت)',
      channelDescription: 'تنبيه صامت وقت كل جلسة مذاكرة',
      importance: Importance.high,
      priority: Priority.high,
      playSound: false,
      enableVibration: false,
      category: AndroidNotificationCategory.reminder,
      actions: _actions,
    ),
  );

  static Future<void> rescheduleAll(AppStore store) async {
    try {
      await plugin.cancelAll();
      final now = DateTime.now();
      final upcoming = store.sessions.where((s) => s.status == 'planned' && !s.extra && s.start.isAfter(now)).toList()
        ..sort((a, b) => a.start.compareTo(b.start));
      for (final s in upcoming.take(40)) {
        final subj = store.subject(s.subjectId);
        await plugin.zonedSchedule(
          s.id,
          'وقت ${subj.name}',
          '${s.pagesText} · ${s.minutes} دقيقة',
          tz.TZDateTime.from(s.start, tz.local),
          store.notifSound ? _withSound : _silent,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          payload: '${s.id}',
        );
      }
      if (store.cardReminder) {
        final now2 = tz.TZDateTime.now(tz.local);
        var t = tz.TZDateTime(tz.local, now2.year, now2.month, now2.day, store.cardReminderHour);
        if (!t.isAfter(now2)) t = t.add(const Duration(days: 1));
        await plugin.zonedSchedule(
          900000,
          'وقت مراجعة البطاقات',
          'اختار المواد اللي هتراجعها النهارده، 10 دقايق بس.',
          t,
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'cards_daily',
              'تذكير البطاقات',
              channelDescription: 'تذكير يومي بمراجعة البطاقات',
              importance: Importance.high,
              priority: Priority.high,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: DateTimeComponents.time,
          payload: 'cards',
        );
      }
    } catch (_) {
      // الإشعارات مش أساسية لتشغيل التطبيق
    }
  }
}
