import 'package:flutter/material.dart';

import 'main.dart';
import 'models.dart';
import 'screens/session_screen.dart';
import 'store.dart';
import 'theme.dart';

void startSession(BuildContext context, Session s) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => SessionScreen(sessionId: s.id)));
}

Future<void> confirmCancel(BuildContext context, Session s) async {
  final subj = store.subject(s.subjectId);
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('إلغاء جلسة ${subj.name}؟'),
      content: const Text('الصفحات مش هتضيع، هتتوزع على الجلسات الجاية لوحدها.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('رجوع')),
        TextButton(
          onPressed: () => Navigator.pop(c, true),
          child: const Text('إلغاء الجلسة', style: TextStyle(color: kDanger)),
        ),
      ],
    ),
  );
  if (ok == true) {
    await store.cancelSession(s);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتلغت، والصفحات اتوزعت على الجلسات الجاية')));
    }
  }
}

Future<void> showReschedule(BuildContext context, Session s) async {
  final times = store.availableTimes(except: s).take(12).toList();
  final picked = await showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('اختار ميعاد تاني', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('من أوقات فراغك اللي لسه فاضية', style: TextStyle(color: kMuted)),
            const SizedBox(height: 12),
            if (times.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text('مفيش أوقات فاضية تانية الأسبوع ده. زوّد أوقات فراغك من الجدول.', textAlign: TextAlign.center),
              ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final t in times)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(c, t),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [Text(dayLabel(t)), Text(timeLabel(t))],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () {
                Navigator.pop(c);
                confirmCancel(context, s);
              },
              child: const Text('ألغيها خالص', style: TextStyle(color: kDanger)),
            ),
          ],
        ),
      ),
    ),
  );
  if (picked != null) {
    await store.moveSession(s, picked);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('الجلسة اتنقلت لـ ${dayLabel(picked)} ${timeLabel(picked)}')),
      );
    }
  }
}

/// قايمة الاختيارات لما تدوس على جلسة جاية.
Future<void> sessionMenu(BuildContext context, Session s) async {
  final subj = store.subject(s.subjectId);
  await showModalBottomSheet(
    context: context,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(subj.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            Text('${dayLabel(s.start)} ${timeLabel(s.start)} · ${s.pagesText}', style: const TextStyle(color: kMuted)),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                Navigator.pop(c);
                startSession(context, s);
              },
              child: const Text('أذاكر دلوقتي'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () {
                Navigator.pop(c);
                showReschedule(context, s);
              },
              child: const Text('ميعاد تاني'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                Navigator.pop(c);
                confirmCancel(context, s);
              },
              child: const Text('إلغاء', style: TextStyle(color: kDanger)),
            ),
          ],
        ),
      ),
    ),
  );
}
