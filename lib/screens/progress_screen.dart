import 'package:flutter/material.dart';

import '../main.dart';
import '../theme.dart';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تقدمي')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final logs = store.weekLogs;
          final minutes = logs.fold<int>(0, (a, l) => a + l.minutes);
          final pages = logs.fold<int>(0, (a, l) => a + l.pages);
          final bySubject = {for (final s in store.subjects) s.id: 0};
          for (final l in logs) {
            bySubject[l.subjectId] = (bySubject[l.subjectId] ?? 0) + l.minutes;
          }
          final maxMin = bySubject.values.fold<int>(1, (a, b) => b > a ? b : a);
          String? best;
          if (minutes > 0) {
            final id = bySubject.entries.reduce((a, b) => b.value > a.value ? b : a).key;
            best = store.subject(id).name;
          }
          final h = minutes ~/ 60;
          final m = minutes % 60;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              Box(
                color: kInk,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('ملخص آخر 7 أيام', style: TextStyle(color: Color(0xFFB9C4D8), fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Text(
                      minutes == 0
                          ? 'لسه ما ذاكرتش الأسبوع ده. يلا نبدأ!'
                          : 'ذاكرت $h ساعة${m > 0 ? ' و$m دقيقة' : ''}، وخلصت $pages صفحة${best != null ? '. أحسن مادة: $best' : ''}',
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800, height: 1.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _stat('${store.points}', 'نقطة', Icons.star_rounded, kPrimary)),
                  const SizedBox(width: 10),
                  Expanded(
                      child: _stat('${store.currentStreak}', 'يوم ورا بعض', Icons.local_fire_department,
                          const Color(0xFFC2410C))),
                  const SizedBox(width: 10),
                  Expanded(child: _stat('${logs.length}', 'جلسة', Icons.check_circle, kGood)),
                ],
              ),
              const SizedBox(height: 12),
              _badges(),
              const SizedBox(height: 12),
              Box(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('وقت كل مادة', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 12),
                    for (final s in store.subjects)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            SizedBox(width: 110, child: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: bySubject[s.id]! / maxMin,
                                  minHeight: 10,
                                  color: s.c,
                                  backgroundColor: const Color(0xFFE3E8F0),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 56,
                              child: Text('${bySubject[s.id]} د',
                                  textAlign: TextAlign.end, style: const TextStyle(color: kMuted, fontSize: 13)),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  await store.generateWeek();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(const SnackBar(content: Text('اتعمل جدول الأيام السبعة الجاية')));
                  }
                },
                child: const Text('اعمل جدول الأسبوع الجاي'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _stat(String n, String label, IconData icon, Color color) => Box(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          children: [
            Icon(icon, color: color),
            Text(n, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            Text(label, style: const TextStyle(fontSize: 12, color: kMuted)),
          ],
        ),
      );

  Widget _badges() {
    final total = store.logs.length;
    final badges = [
      ('أول جلسة', total >= 1, Icons.flag),
      ('10 جلسات', total >= 10, Icons.military_tech),
      ('3 أيام ورا بعض', store.streak >= 3, Icons.local_fire_department),
      ('أسبوع كامل', store.streak >= 7, Icons.emoji_events),
      ('20 بطاقة', store.cards.length >= 20, Icons.style),
    ];
    return Box(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('الشارات', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, on, icon) in badges)
                Chip(
                  avatar: Icon(icon, size: 18, color: on ? const Color(0xFFC2410C) : kLine),
                  label: Text(label),
                  labelStyle: TextStyle(color: on ? kInk : kMuted, fontWeight: FontWeight.w600),
                  backgroundColor: on ? const Color(0xFFFFF1E3) : kBg,
                  side: BorderSide.none,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
