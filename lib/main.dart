import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'dnd.dart';
import 'notifications.dart';
import 'quiz.dart';
import 'screens/cards_screen.dart';
import 'screens/free_time_screen.dart';
import 'screens/main_shell.dart';
import 'session_actions.dart';
import 'store.dart';
import 'theme.dart';

final navKey = GlobalKey<NavigatorState>();
final store = AppStore();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await QuizBank.loadAll();
  await store.load();
  await Notif.init();
  // لو التطبيق اتقفل في نص جلسة، نرجّع «عدم الإزعاج» زي ما كان
  await Dnd.reset();
  // نجدول الإشعارات من جديد كل ما التطبيق يفتح (بعد تحديث أو ريستارت للموبايل)
  Notif.rescheduleAll(store);
  runApp(const RakkezApp());
}

class RakkezApp extends StatefulWidget {
  const RakkezApp({super.key});

  @override
  State<RakkezApp> createState() => _RakkezAppState();
}

class _RakkezAppState extends State<RakkezApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Notif.onResponse = _handle;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final p = Notif.pending;
      Notif.pending = null;
      if (p != null) _handle(p);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) store.refreshOnResume();
  }

  void _handle(NotificationResponse r) {
    if (r.payload == 'cards') {
      final ctx = navKey.currentContext;
      if (ctx != null) startCardReview(ctx);
      return;
    }
    final id = int.tryParse(r.payload ?? '');
    if (id == null) return;
    final s = store.sessionById(id);
    final ctx = navKey.currentContext;
    if (s == null || ctx == null) return;
    switch (r.actionId) {
      case 'cancel':
        confirmCancel(ctx, s);
        break;
      case 'later':
        showReschedule(ctx, s);
        break;
      default:
        startSession(ctx, s);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ركّز',
      debugShowCheckedModeBanner: false,
      navigatorKey: navKey,
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: store.setupDone ? const MainShell() : const FreeTimeScreen(),
    );
  }
}
