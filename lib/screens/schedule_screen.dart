import 'package:flutter/material.dart';

import '../main.dart';
import '../models.dart';
import '../session_actions.dart';
import '../store.dart';
import '../theme.dart';
import 'free_time_screen.dart';

class ScheduleScreen extends StatelessWidget {
  const ScheduleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('جدول الأسبوع'),
        actions: [
          IconButton(
            tooltip: 'عدّل أوقات الفراغ والمواد',
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FreeTimeScreen())),
            icon: const Icon(Icons.edit_calendar),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final today = dateOnly(DateTime.now());
          final days = List.generate(7, (i) => today.add(Duration(days: i)));
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              for (final d in days) ..._day(context, d),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _regenerate(context),
                icon: const Icon(Icons.refresh),
                label: const Text('اعمل الجدول من جديد'),
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _day(BuildContext context, DateTime d) {
    final list = store.sessions.where((s) => dateOnly(s.start) == d).toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    return [
      Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Text('${dayLabel(d)} · ${d.day}/${d.month}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: kMuted)),
      ),
      if (list.isEmpty)
        const Padding(
          padding: EdgeInsets.only(bottom: 4),
          child: Text('يوم راحة', style: TextStyle(color: kMuted)),
        ),
      for (final s in list)
        Padding(padding: const EdgeInsets.only(bottom: 8), child: _SessionTile(session: s)),
    ];
  }

  Future<void> _regenerate(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تعمل الجدول من جديد؟'),
        content: const Text('الجلسات الجاية هتتوزع تاني على أوقات فراغك وأولوياتك الحالية.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لأ')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('أيوه')),
        ],
      ),
    );
    if (ok == true) await store.generateWeek();
  }
}

class _SessionTile extends StatelessWidget {
  final Session session;
  const _SessionTile({required this.session});

  @override
  Widget build(BuildContext context) {
    final subj = store.subject(session.subjectId);
    final (label, color) = switch (session.status) {
      'done' => ('خلصت', kGood),
      'cancelled' => ('اتلغت', kMuted),
      'missed' => ('فاتت', kDanger),
      _ => ('جاية', kPrimary),
    };
    final planned = session.status == 'planned';
    return Opacity(
      opacity: planned || session.status == 'done' ? 1 : 0.6,
      child: Box(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: planned ? () => sessionMenu(context, session) : null,
        child: Row(
          children: [
            Container(width: 4, height: 40, decoration: BoxDecoration(color: subj.c, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(subj.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  Text('${timeLabel(session.start)} · ${session.pagesText}',
                      style: const TextStyle(fontSize: 13, color: kMuted)),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: color.withAlpha(25), borderRadius: BorderRadius.circular(12)),
              child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
            ),
          ],
        ),
      ),
    );
  }
}
