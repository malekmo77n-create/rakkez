import 'dart:async';

import 'package:flutter/material.dart';

import '../main.dart';
import '../models.dart';
import '../theme.dart';
import 'book_screen.dart';

class SessionScreen extends StatefulWidget {
  final int sessionId;
  const SessionScreen({super.key, required this.sessionId});

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen> {
  late final Session session = store.sessionById(widget.sessionId)!;
  late final Subject subject = store.subject(session.subjectId);
  late int secondsLeft = session.minutes * 60;
  int secondsStudied = 0;
  bool paused = false;
  bool finished = false;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (paused || finished) return;
      setState(() {
        secondsLeft--;
        secondsStudied++;
      });
      if (secondsLeft <= 0) {
        finished = true;
        _finish(timeUp: true);
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  String get clock {
    final s = secondsLeft < 0 ? 0 : secondsLeft;
    return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  Future<void> _finish({bool timeUp = false}) async {
    final wasPaused = paused;
    paused = true;
    final pagesQ = session.hasPages ? 'خلصت ${session.pagesText}؟' : 'خلصت اللي كنت عايز تذاكره؟';
    final done = await showDialog<bool>(
      context: context,
      barrierDismissible: !timeUp,
      builder: (c) => AlertDialog(
        title: Text(timeUp ? 'الوقت خلص! برافو' : 'تخلص الجلسة؟'),
        content: Text('$pagesQ\nلو لسه، الصفحات اللي فاضلة هتتنقل للجلسة الجاية.'),
        actions: [
          if (!timeUp) TextButton(onPressed: () => Navigator.pop(c), child: const Text('كمّل مذاكرة')),
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لسه')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('أيوه خلصت'),
          ),
        ],
      ),
    );
    if (done == null) {
      finished = false;
      paused = wasPaused;
      return;
    }
    timer?.cancel();
    await store.completeSession(session,
        finishedPages: done, minutesStudied: (secondsStudied / 60).ceil().clamp(1, 600).toInt());
    if (!mounted) return;
    await _askCards();
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('خد راحة 5 دقايق'),
        content: Text('كسبت ${done ? 15 : 10} نقطة. قوم اشرب مية وحرّك رجلك شوية.'),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('تمام'))],
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _askCards() async {
    final q = TextEditingController();
    final a = TextEditingController();
    var added = 0;
    await showDialog(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: Text(added == 0 ? 'اكتب سؤال من اللي ذاكرته' : 'سؤال كمان؟'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('هيتحول لبطاقة مراجعة', style: TextStyle(color: kMuted)),
              const SizedBox(height: 10),
              TextField(controller: q, decoration: const InputDecoration(labelText: 'السؤال'), maxLines: 2, minLines: 1),
              const SizedBox(height: 8),
              TextField(controller: a, decoration: const InputDecoration(labelText: 'الإجابة'), maxLines: 3, minLines: 1),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(added == 0 ? 'بعدين' : 'كفاية كده')),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () async {
                if (q.text.trim().isEmpty || a.text.trim().isEmpty) return;
                await store.addCard(subject.id, q.text.trim(), a.text.trim());
                added++;
                q.clear();
                a.clear();
                if (added >= 2) {
                  if (c.mounted) Navigator.pop(c);
                } else {
                  setD(() {});
                }
              },
              child: const Text('ضيف'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finish();
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: subject.c,
          foregroundColor: Colors.white,
          titleTextStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(subject.name),
              Text(session.pagesText, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            ],
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Text(clock,
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
            ),
          ],
        ),
        body: subject.pdfPath != null
            ? BookView(path: subject.pdfPath!, page: session.hasPages ? session.fromPage : subject.currentPage)
            : Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.menu_book, size: 64, color: subject.c),
                      const SizedBox(height: 12),
                      Text(clock, style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      const Text('ذاكر من كتابك الورق. تقدر ترفع الكتاب PDF من صفحة المادة.',
                          textAlign: TextAlign.center, style: TextStyle(color: kMuted, fontSize: 15)),
                    ],
                  ),
                ),
              ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => setState(() => paused = !paused),
                    icon: Icon(paused ? Icons.play_arrow : Icons.pause),
                    label: Text(paused ? 'كمّل' : 'وقفة'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: subject.c, minimumSize: const Size.fromHeight(48)),
                    onPressed: () => _finish(),
                    child: const Text('خلصت الجلسة'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
