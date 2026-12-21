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

  /// آخر خطأ حصل وإحنا بنجدول الإشعارات (بيظهر في زرار التجربة في الإعدادات).
  static String? lastError;

  /// بيجدول إشعار في ميعاده بالظبط، ولو الموبايل رفض المواعيد المظبوطة بيجدوله تقريبي.
  static Future<void> _schedule(
    int id,
    String title,
    String body,
    tz.TZDateTime when,
    NotificationDetails details, {
    String? payload,
    DateTimeComponents? repeat,
  }) async {
    try {
      await plugin.zonedSchedule(id, title, body, when, details,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: repeat,
          payload: payload);
    } catch (_) {
      await plugin.zonedSchedule(id, title, body, when, details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: repeat,
          payload: payload);
    }
  }

  static const _cardsDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'cards_daily',
      'تذكير البطاقات',
      channelDescription: 'تذكير يومي بمراجعة البطاقات',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  static Future<void> rescheduleAll(AppStore store) async {
    lastError = null;
    try {
      await plugin.cancelAll();
    } catch (e) {
      lastError = '$e';
    }
    final now = DateTime.now();
    final upcoming = store.sessions.where((s) => s.status == 'planned' && !s.extra && s.start.isAfter(now)).toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    for (final s in upcoming.take(40)) {
      try {
        final subj = store.subject(s.subjectId);
        await _schedule(
          s.id,
          'وقت ${subj.name}',
          '${s.pagesText} · ${s.minutes} دقيقة',
          tz.TZDateTime.from(s.start, tz.local),
          store.notifSound ? _withSound : _silent,
          payload: '${s.id}',
        );
      } catch (e) {
        lastError = '$e';
      }
    }
    if (store.cardReminder) {
      try {
        final now2 = tz.TZDateTime.now(tz.local);
        var t = tz.TZDateTime(tz.local, now2.year, now2.month, now2.day, store.cardReminderHour);
        if (!t.isAfter(now2)) t = t.add(const Duration(days: 1));
        await _schedule(900000, 'وقت مراجعة البطاقات', 'اختار المواد اللي هتراجعها النهارده، 10 دقايق بس.', t,
            _cardsDetails,
            payload: 'cards', repeat: DateTimeComponents.time);
      } catch (e) {
        lastError = '$e';
      }
    }
  }

  /// تجربة: إشعار دلوقتي، وإشعار بعد دقيقة. بترجع رسالة توضح اللي حصل.
  static Future<String> test(AppStore store) async {
    final out = <String>[];
    try {
      final android = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final enabled = await android?.areNotificationsEnabled();
      if (enabled == false) {
        await android?.requestNotificationsPermission();
        out.add('الإشعارات مقفولة للتطبيق. اسمح بيها من الإعدادات.');
      }
      // نجدول كل حاجة من الأول الأول (عشان ده بيلغي القديم)، وبعدين التجربة
      await rescheduleAll(store);
      await plugin.show(899998, 'تجربة من ركّز', 'لو شايف الرسالة دي يبقى الإشعارات شغالة', _cardsDetails);
      out.add('بعتلك إشعار دلوقتي.');
      await _schedule(
        899999,
        'تجربة: إشعار متأجل',
        'ده وصل بعد دقيقة، يبقى مواعيد المذاكرة هتوصلك.',
        tz.TZDateTime.now(tz.local).add(const Duration(minutes: 1)),
        store.notifSound ? _withSound : _silent,
      );
      out.add('وهيوصلك إشعار تاني بعد دقيقة، حتى لو قفلت التطبيق.');
      final pending = await plugin.pendingNotificationRequests();
      out.add('عدد الإشعارات المتجدولة: ${pending.length}.');
      if (lastError != null) out.add('خطأ: $lastError');
    } catch (e) {
      out.add('حصلت مشكلة: $e');
    }
    return out.join('\n');
  }
}
