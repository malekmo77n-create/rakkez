import 'package:flutter/material.dart';

import 'backup.dart';
import 'main.dart';
import 'screens/main_shell.dart';
import 'theme.dart';

/// شاشة «استنى» وإحنا بنحفظ أو بنرجّع. بترجّع دالة بتقفلها.
VoidCallback _wait(BuildContext context, String text) {
  final nav = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 18),
            Expanded(child: Text(text, style: const TextStyle(height: 1.5))),
          ],
        ),
      ),
    ),
  );
  return () => nav.pop();
}

String _reason(Object e) => e is FormatException ? e.message : '$e';

void _say(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 6)));
}

Future<void> saveBackup(BuildContext context) async {
  final close = _wait(context, 'بجهّز النسخة. ممكن تاخد دقيقة، وبعدها اختار تحفظها فين.');
  int? mb;
  Object? err;
  try {
    mb = await Backup.save(store);
  } catch (e) {
    err = e;
  }
  close();
  if (!context.mounted) return;
  if (err != null) {
    _say(context, 'النسخة ما اتحفظتش: ${_reason(err)}');
  } else if (mb != null) {
    _say(context, 'النسخة اتحفظت ($mb ميجا). ابعتها لنفسك أو حطها على Drive عشان تفضل معاك لو الموبايل ضاع.');
  }
}

Future<void> restoreBackup(BuildContext context) async {
  if (store.setupDone) {
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('ترجّع نسخة قديمة؟'),
        content: const Text(
            'كل اللي في التطبيق دلوقتي (الجدول والبطاقات والحلول والكتب) هيتبدّل باللي في النسخة. لو عايز تحتفظ بالحالي، احفظ نسخة منه الأول.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('رجوع')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44), backgroundColor: kDanger),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('اختار النسخة'),
          ),
        ],
      ),
    );
    if (go != true || !context.mounted) return;
  }
  final close = _wait(context, 'برجّع بياناتك. ما تقفلش التطبيق.');
  var done = false;
  Object? err;
  try {
    final path = await Backup.pick();
    if (path != null) {
      await Backup.restore(store, path);
      done = true;
    }
  } catch (e) {
    err = e;
  }
  close();
  if (!context.mounted) return;
  if (err != null) {
    _say(context, 'النسخة ما رجعتش: ${_reason(err)}. بياناتك الحالية زي ما هي.');
    return;
  }
  if (!done) return;
  _say(context, 'رجعت كل حاجة زي ما كانت.');
  if (store.setupDone) {
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const MainShell()), (_) => false);
  }
}
