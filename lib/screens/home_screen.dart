import 'package:flutter/material.dart';

import '../main.dart';
import '../models.dart';
import '../quiz.dart';
import '../session_actions.dart';
import '../store.dart';
import '../theme.dart';
import 'exam_night_screen.dart';
import 'quiz_screen.dart';
import 'search_screen.dart';
import 'session_screen.dart';
import 'settings_screen.dart';
import 'subject_screen.dart';

class HomeScreen extends StatelessWidget {
  final VoidCallback onOpenSchedule;
  const HomeScreen({super.key, required this.onOpenSchedule});

  String get greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'صباح الخير';
    return 'مساء الخير';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final next = store.nextSession;
        final weekDone = store.sessions
            .where((s) => s.status == 'done' && s.start.isAfter(DateTime.now().subtract(const Duration(days: 7))))
            .length;
        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(greeting, style: const TextStyle(fontSize: 14, color: kMuted)),
                        const Text('أهلًا يا بطل', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                  _Chip(
                    icon: Icons.local_fire_department,
                    text: '${store.currentStreak} يوم',
                    bg: const Color(0xFFFFF1E3),
                    fg: const Color(0xFF9A4A00),
                  ),
                  const SizedBox(width: 6),
                  _Chip(
                    icon: Icons.star_rounded,
                    text: '${store.points}',
                    bg: const Color(0xFFE6ECFB),
                    fg: const Color(0xFF1A3FA8),
                  ),
                  IconButton(
                    tooltip: 'دوّر',
                    onPressed: () =>
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SearchScreen())),
                    icon: const Icon(Icons.search),
                  ),
                  IconButton(
                    tooltip: 'الإعدادات',
                    onPressed: () =>
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
                    icon: const Icon(Icons.settings_outlined),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (next != null) _NextCard(session: next) else _EmptyNext(onOpenSchedule: onOpenSchedule),
              for (final s in store.subjects)
                if (s.examDate != null &&
                    dateOnly(s.examDate!).difference(dateOnly(DateTime.now())).inDays >= 0 &&
                    dateOnly(s.examDate!).difference(dateOnly(DateTime.now())).inDays <= 1) ...[
                  const SizedBox(height: 12),
                  Box(
                    color: const Color(0xFF1E1B4B),
                    onTap: () =>
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExamNightScreen(subject: s))),
                    child: Row(
                      children: [
                        const Icon(Icons.nightlight_round, color: Color(0xFFFDE68A)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            dateOnly(s.examDate!) == dateOnly(DateTime.now())
                                ? 'امتحان ${s.name} النهارده! راجع الصعب بس'
                                : 'امتحان ${s.name} بكرة. افتح خطة ليلة الامتحان',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                        ),
                        const Icon(Icons.chevron_left, color: Colors.white),
                      ],
                    ),
                  ),
                ],
              if (store.dueReviews.isNotEmpty) ...[
                const SizedBox(height: 12),
                const _ReviewsCard(),
              ],
              const SizedBox(height: 12),
              const _QuizCard(),
              const SizedBox(height: 12),
              const _ExamCountdown(),
              const SizedBox(height: 18),
              Row(
                children: [
                  const Expanded(
                    child: Text('موادك', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  ),
                  Text('خلصت $weekDone جلسة الأسبوع ده', style: const TextStyle(fontSize: 13, color: kMuted)),
                ],
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, c) {
                  final half = (c.maxWidth - 10) / 2;
                  final list = store.subjects;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (int i = 0; i < list.length; i++)
                        SizedBox(
                          width: (i == list.length - 1 && list.length.isOdd) ? c.maxWidth : half,
                          child: _SubjectCard(subject: list[i]),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color bg;
  final Color fg;
  const _Chip({required this.icon, required this.text, required this.bg, required this.fg});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 4),
          Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: fg)),
        ],
      ),
    );
  }
}

class _NextCard extends StatelessWidget {
  final Session session;
  const _NextCard({required this.session});

  @override
  Widget build(BuildContext context) {
    final subj = store.subject(session.subjectId);
    return Box(
      color: kInk,
      padding: const EdgeInsets.all(18),
      onTap: () => sessionMenu(context, session),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('الجلسة الجاية',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFFB9C4D8))),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: const Color(0x1FFFFFFF), borderRadius: BorderRadius.circular(12)),
                child: Text('${dayLabel(session.start)} ${timeLabel(session.start)}',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(subj.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white)),
          Text('${session.pagesText} · ${session.minutes} دقيقة',
              style: const TextStyle(fontSize: 15, color: Color(0xFFD7DEEA))),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: kInk, minimumSize: const Size.fromHeight(48)),
            onPressed: () => startSession(context, session),
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('ابدأ دلوقتي'),
          ),
        ],
      ),
    );
  }
}

class _EmptyNext extends StatelessWidget {
  final VoidCallback onOpenSchedule;
  const _EmptyNext({required this.onOpenSchedule});

  @override
  Widget build(BuildContext context) {
    return Box(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('مفيش جلسات جاية', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text('اعمل جدول الأسبوع الجاي عشان التطبيق يفكرك بمواعيدك.', style: TextStyle(color: kMuted)),
          const SizedBox(height: 12),
          FilledButton(onPressed: onOpenSchedule, child: const Text('روح للجدول')),
        ],
      ),
    );
  }
}

class _SubjectCard extends StatelessWidget {
  final Subject subject;
  const _SubjectCard({required this.subject});

  @override
  Widget build(BuildContext context) {
    final pct = (subject.progress * 100).round();
    String sub;
    if (subject.examDate != null) {
      final d = dateOnly(subject.examDate!).difference(dateOnly(DateTime.now())).inDays;
      sub = d >= 0 ? 'الامتحان بعد $d يوم' : 'الامتحان خلص';
    } else if (subject.pdfPath == null) {
      sub = 'ارفع الكتاب';
    } else {
      sub = '${subject.remainingPages} صفحة باقية';
    }
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => SubjectScreen(subjectId: subject.id))),
        child: Container(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: subject.c, width: 4))),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(subject.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: subject.progress,
                  minHeight: 6,
                  color: subject.c,
                  backgroundColor: const Color(0xFFE3E8F0),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text('خلصت $pct%', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kMuted)),
                  const Spacer(),
                  Flexible(
                    child: Text(sub,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kMuted)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReviewsCard extends StatelessWidget {
  const _ReviewsCard();

  @override
  Widget build(BuildContext context) {
    final due = store.dueReviews;
    return Box(
      color: const Color(0xFFFFF4D6),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.replay, color: Color(0xFF8A5A00)),
              const SizedBox(width: 8),
              Expanded(
                child: Text('مراجعات النهارده (${due.length})',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF5C3D00))),
              ),
            ],
          ),
          const Text('10 دقايق لكل واحدة، عشان اللي ذاكرته ما يتنسيش.',
              style: TextStyle(fontSize: 13, color: Color(0xFF7A5200))),
          const SizedBox(height: 6),
          for (final r in due.take(5))
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: CircleAvatar(radius: 6, backgroundColor: store.subject(r.subjectId).c),
              title: Text(store.subject(r.subjectId).name, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(r.pagesText),
              trailing: const Icon(Icons.play_circle_fill, color: Color(0xFF8A5A00)),
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => SessionScreen(reviewId: r.id))),
            ),
        ],
      ),
    );
  }
}

/// امتحن نفسك: أسئلة جاهزة على كل درس.
class _QuizCard extends StatelessWidget {
  const _QuizCard();

  @override
  Widget build(BuildContext context) {
    return Box(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.fact_check_outlined, color: kPrimary),
              SizedBox(width: 8),
              Text('امتحن نفسك', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in store.subjects)
                if (quizSubjects.contains(s.id))
                  ActionChip(
                    label: Text(s.name),
                    labelStyle: TextStyle(color: s.c, fontWeight: FontWeight.w700),
                    backgroundColor: s.c.withAlpha(25),
                    side: BorderSide.none,
                    onPressed: () => Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => QuizLessonsScreen(subjectId: s.id))),
                  ),
            ],
          ),
        ],
      ),
    );
  }
}

/// عدّاد الامتحانات: أقرب امتحان كبير، وبعده الباقيين، ومعاهم الصفحات اللي فاضلة.
class _ExamCountdown extends StatelessWidget {
  const _ExamCountdown();

  @override
  Widget build(BuildContext context) {
    final today = dateOnly(DateTime.now());
    final list = [
      for (final s in store.subjects)
        if (s.examDate != null && !dateOnly(s.examDate!).isBefore(today)) s,
    ]..sort((a, b) => a.examDate!.compareTo(b.examDate!));

    if (list.isEmpty) {
      return Box(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: const Row(
          children: [
            Icon(Icons.event_outlined, color: kMuted),
            SizedBox(width: 10),
            Expanded(
              child: Text('حط مواعيد امتحاناتك من صفحة كل مادة، وهيظهرلك هنا عدّاد لكل امتحان.',
                  style: TextStyle(color: kMuted, fontSize: 13, height: 1.5)),
            ),
          ],
        ),
      );
    }

    int daysTo(Subject s) => dateOnly(s.examDate!).difference(today).inDays;
    String left(int d) => d == 0 ? 'النهارده' : d == 1 ? 'بكرة' : d == 2 ? 'بعد يومين' : 'بعد $d يوم';

    final first = list.first;
    final d0 = daysTo(first);
    return Box(
      padding: const EdgeInsets.all(16),
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => SubjectScreen(subjectId: first.id))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.timer_outlined, color: Color(0xFFC2410C)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('عدّاد الامتحانات', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              ),
              Text(dateLabel(first.examDate!), style: const TextStyle(color: kMuted, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(color: first.c, borderRadius: BorderRadius.circular(18)),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(d0 <= 1 ? '!' : '$d0',
                        style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900, height: 1.1)),
                    Text(d0 == 0 ? 'النهارده' : d0 == 1 ? 'بكرة' : 'يوم',
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('امتحان ${first.name}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(
                      first.hasPlan
                          ? (first.remainingPages == 0
                              ? 'خلصت كل الصفحات، فاضل المراجعة'
                              : 'فاضل ${first.remainingPages} صفحة من ${first.totalPages}')
                          : 'لسه ما حطيتش خطة صفحات للمادة',
                      style: const TextStyle(color: kMuted, fontSize: 13),
                    ),
                    if (first.hasPlan) ...[
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: first.progress,
                          minHeight: 8,
                          color: first.c,
                          backgroundColor: const Color(0xFFE3E8F0),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (list.length > 1) ...[
            const Divider(height: 24),
            for (final s in list.skip(1).take(4))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    CircleAvatar(radius: 5, backgroundColor: s.c),
                    const SizedBox(width: 8),
                    Expanded(child: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                    if (s.hasPlan && s.remainingPages > 0)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 10),
                        child: Text('${s.remainingPages} صفحة', style: const TextStyle(color: kMuted, fontSize: 12)),
                      ),
                    Text(left(daysTo(s)),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: daysTo(s) <= 3 ? kDanger : kInk,
                        )),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
