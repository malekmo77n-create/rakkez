import 'package:flutter/material.dart';

import '../main.dart';
import '../models.dart';
import '../theme.dart';

class CardsScreen extends StatelessWidget {
  const CardsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('بطاقات المراجعة')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => addCardDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('بطاقة جديدة'),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final due = store.dueCards();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              Box(
                color: kInk,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('${due.length} بطاقة مستنياك النهارده',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
                    const SizedBox(height: 4),
                    const Text('البطاقة الصعبة بترجعلك بدري، والسهلة بعد مدة أطول.',
                        style: TextStyle(color: Color(0xFFD7DEEA))),
                    const SizedBox(height: 12),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: kInk),
                      onPressed: due.isEmpty
                          ? null
                          : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReviewScreen())),
                      child: const Text('ابدأ المراجعة'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              for (final s in store.subjects) ...[
                if (store.cards.any((c) => c.subjectId == s.id)) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6, top: 6),
                    child: Text(s.name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: s.c)),
                  ),
                  for (final c in store.cards.where((c) => c.subjectId == s.id))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Box(
                        padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(c.front, style: const TextStyle(fontWeight: FontWeight.w700)),
                                  Text(c.back, maxLines: 1, overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: kMuted, fontSize: 13)),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'امسح البطاقة',
                              onPressed: () => store.deleteCard(c),
                              icon: const Icon(Icons.delete_outline, color: kMuted),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ],
              if (store.cards.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('لسه مفيش بطاقات. بعد كل جلسة التطبيق هيطلب منك تكتب سؤالين.',
                      textAlign: TextAlign.center, style: TextStyle(color: kMuted)),
                ),
            ],
          );
        },
      ),
    );
  }
}

Future<void> addCardDialog(BuildContext context) async {
  final q = TextEditingController();
  final a = TextEditingController();
  var subjectId = store.subjects.first.id;
  await showDialog(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setD) => AlertDialog(
        title: const Text('بطاقة جديدة'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              value: subjectId,
              decoration: const InputDecoration(labelText: 'المادة'),
              items: [for (final s in store.subjects) DropdownMenuItem(value: s.id, child: Text(s.name))],
              onChanged: (v) => setD(() => subjectId = v ?? subjectId),
            ),
            const SizedBox(height: 8),
            TextField(controller: q, decoration: const InputDecoration(labelText: 'السؤال'), maxLines: 2, minLines: 1),
            const SizedBox(height: 8),
            TextField(controller: a, decoration: const InputDecoration(labelText: 'الإجابة'), maxLines: 3, minLines: 1),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('رجوع')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () async {
              if (q.text.trim().isEmpty || a.text.trim().isEmpty) return;
              await store.addCard(subjectId, q.text.trim(), a.text.trim());
              if (c.mounted) Navigator.pop(c);
            },
            child: const Text('ضيف'),
          ),
        ],
      ),
    ),
  );
}

class ReviewScreen extends StatefulWidget {
  final String? subjectId;
  final List<Flashcard>? cards;
  const ReviewScreen({super.key, this.subjectId, this.cards});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  late final List<Flashcard> queue = [...(widget.cards ?? store.dueCards(widget.subjectId))]..shuffle();
  int index = 0;
  bool showAnswer = false;

  Future<void> _grade(int g) async {
    await store.reviewCard(queue[index], g);
    setState(() {
      index++;
      showAnswer = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final done = index >= queue.length;
    return Scaffold(
      appBar: AppBar(title: Text(done ? 'المراجعة' : 'بطاقة ${index + 1} من ${queue.length}')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: done
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.celebration, size: 64, color: kPrimary),
                      const SizedBox(height: 12),
                      Text(queue.isEmpty ? 'مفيش بطاقات مستنياك دلوقتي' : 'خلصت المراجعة! برافو',
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 16),
                      FilledButton(onPressed: () => Navigator.pop(context), child: const Text('رجوع')),
                    ],
                  ),
                )
              : _card(queue[index]),
        ),
      ),
    );
  }

  Widget _card(Flashcard c) {
    final subj = store.subject(c.subjectId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Box(
            onTap: () => setState(() => showAnswer = true),
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(subj.name, style: TextStyle(color: subj.c, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                Text(c.front, textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.5)),
                if (showAnswer) ...[
                  const Divider(height: 40),
                  Text(c.back, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, height: 1.6)),
                ] else ...[
                  const SizedBox(height: 24),
                  const Text('فكّر في الإجابة وبعدين دوس هنا', style: TextStyle(color: kMuted)),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (!showAnswer)
          FilledButton(onPressed: () => setState(() => showAnswer = true), child: const Text('اظهر الإجابة'))
        else
          Row(
            children: [
              Expanded(child: _gradeBtn('صعب', kDanger, 0)),
              const SizedBox(width: 8),
              Expanded(child: _gradeBtn('متوسط', const Color(0xFFA16207), 1)),
              const SizedBox(width: 8),
              Expanded(child: _gradeBtn('سهل', kGood, 2)),
            ],
          ),
      ],
    );
  }

  Widget _gradeBtn(String label, Color color, int g) => FilledButton(
        style: FilledButton.styleFrom(backgroundColor: color),
        onPressed: () => _grade(g),
        child: Text(label),
      );
}
