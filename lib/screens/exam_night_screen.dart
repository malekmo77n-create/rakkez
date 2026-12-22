import 'package:flutter/material.dart';

import '../main.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'book_screen.dart';
import 'cards_screen.dart';
import 'formulas_screen.dart';
import 'mistakes_box.dart';
import 'notebook_screen.dart';
import 'vocab_screen.dart';

/// وضع ليلة الامتحان: خطة جاهزة فيها الصعب بس.
class ExamNightScreen extends StatefulWidget {
  final Subject subject;
  const ExamNightScreen({super.key, required this.subject});

  @override
  State<ExamNightScreen> createState() => _ExamNightScreenState();
}

class _ExamNightScreenState extends State<ExamNightScreen> {
  final Set<int> done = {};

  Widget _step(int i, String title, String sub, IconData icon, VoidCallback? onTap) {
    final ok = done.contains(i);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Box(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
        child: Row(
          children: [
            Checkbox(
              value: ok,
              onChanged: (v) => setState(() => v == true ? done.add(i) : done.remove(i)),
            ),
            Icon(icon, color: ok ? kGood : widget.subject.c),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        decoration: ok ? TextDecoration.lineThrough : null,
                      )),
                  Text(sub, style: const TextStyle(fontSize: 13, color: kMuted)),
                ],
              ),
            ),
            if (onTap != null) const Icon(Icons.chevron_left, color: kMuted),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.subject;
    return Scaffold(
      appBar: AppBar(title: Text('ليلة امتحان ${s.name}')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final redCards = store.cards.where((c) => c.subjectId == s.id && (c.grade == 0 || c.lapses > 0)).toList();
          final words = store.examWords[s.id]?.length ?? 0;
          final hard = s.hardPages.toList()..sort();
          String when = '';
          if (s.examDate != null) {
            final d = dateOnly(s.examDate!).difference(dateOnly(DateTime.now())).inDays;
            when = d == 0 ? 'الامتحان النهارده' : d == 1 ? 'الامتحان بكرة' : d > 0 ? 'الامتحان بعد $d يوم' : '';
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              Box(
                color: kInk,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (when.isNotEmpty)
                      Text(when, style: const TextStyle(color: Color(0xFFB9C4D8), fontWeight: FontWeight.w600)),
                    const Text('راجع الصعب بس، ومتفتحش حاجة جديدة.',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800, height: 1.5)),
                    Text('خلصت ${done.length} من 5', style: const TextStyle(color: Color(0xFFD7DEEA))),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _step(
                0,
                formulasTitle(s),
                s.formulas.isEmpty ? 'لسه ما كتبتش حاجة هنا للمادة دي' : '${s.formulas.length} ${formulaItem(s)}، في دقيقتين',
                Icons.functions,
                () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => FormulasScreen(subject: s))),
              ),
              _step(
                1,
                'البطاقات الحمرا',
                redCards.isEmpty ? 'مفيش بطاقات غلطت فيها، برافو' : '${redCards.length} بطاقة غلطت فيها قبل كده',
                Icons.style,
                redCards.isEmpty
                    ? null
                    : () => Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => ReviewScreen(cards: redCards))),
              ),
              _step(
                2,
                'الصفحات الصعبة',
                hard.isEmpty ? 'ما علّمتش على صفحات صعبة' : 'صفحة ${hard.join('، ')}',
                Icons.flag,
                hard.isEmpty || s.pdfPath == null
                    ? null
                    : () => Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => BookScreen(subject: s, page: hard.first))),
              ),
              _step(
                3,
                'ملاحظاتي',
                s.notes.isEmpty ? 'مفيش ملاحظات' : '${s.notes.length} ملاحظة',
                Icons.sticky_note_2,
                () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => NotebookScreen(subjectId: s.id))),
              ),
              if (vocabColumns(s).isNotEmpty)
                _step(
                  5,
                  'كلمات الامتحان',
                  words == 0 ? 'لسه ما اخترتش كلمات. علّم عليها بالنجمة' : 'الـ$words كلمة اللي اخترتهم بالنجمة',
                  Icons.translate,
                  () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => VocabScreen(subject: s, tab: words == 0 ? 0 : 1))),
                ),
              _step(4, 'غلطاتي في كتاب الأسئلة', 'الصفحات اللي علّمت فيها بالأحمر، تحت', Icons.close_rounded, null),
              MistakesBox(subject: s),
              const SizedBox(height: 12),
              const Box(
                color: Color(0xFFE6ECFB),
                child: Row(
                  children: [
                    Icon(Icons.bedtime, color: kPrimary),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text('نام بدري الليلة. النوم هو اللي بيثبّت اللي راجعته، والسهر بيضيّعه.',
                          style: TextStyle(color: Color(0xFF1A3FA8), fontWeight: FontWeight.w600, height: 1.5)),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
