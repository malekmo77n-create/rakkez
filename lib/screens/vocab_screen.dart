import 'package:flutter/material.dart';

import '../main.dart';
import '../models.dart';
import '../quiz.dart';
import '../theme.dart';
import 'quiz_screen.dart';

/// جدول الكلمات: عربي (الكلمة، المعنى، المضاد، المفرد/الجمع) أو English (Word، المعنى).
class VocabScreen extends StatefulWidget {
  final Subject subject;
  const VocabScreen({super.key, required this.subject});

  @override
  State<VocabScreen> createState() => _VocabScreenState();
}

class _VocabScreenState extends State<VocabScreen> {
  /// «اختبر نفسك»: يخفي كل الخانات ما عدا الكلمة، ويدوس على الخانة عشان يشوفها.
  bool quiz = false;
  final Set<String> shown = {};
  bool mine = false; // «كلماتي» اللي كتبها هو، غير كلمات الكتاب الجاهزة
  QuizBank? bank;

  @override
  void initState() {
    super.initState();
    QuizBank.load(widget.subject.id).then((b) {
      if (mounted) setState(() => bank = b);
    }).catchError((_) {
      if (mounted) setState(() => mine = true);
    });
  }

  void _exam(QuizBank b, String scoreId, String title, List<QuizQ> pool) {
    final qs = QuizBank.pick(store, pool, 10);
    if (qs.isEmpty) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => QuizScreen(bank: b, scoreId: scoreId, title: title, pool: pool, questions: qs),
    ));
  }

  Subject get s => widget.subject;
  List<String> get cols => vocabColumns(s);

  Future<void> _edit({int? index}) async {
    final row = index == null ? List.filled(cols.length, '') : [...s.vocab[index]];
    while (row.length < cols.length) {
      row.add('');
    }
    final ctrls = [for (var i = 0; i < cols.length; i++) TextEditingController(text: row[i])];
    final res = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(index == null ? 'كلمة جديدة' : 'عدّل الكلمة'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < cols.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(
                    controller: ctrls[i],
                    autofocus: i == 0,
                    maxLength: 30,
                    textDirection: s.id == 'en' && i == 0 ? TextDirection.ltr : null,
                    decoration: InputDecoration(labelText: cols[i], counterText: ''),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          if (index != null)
            TextButton(
              onPressed: () => Navigator.pop(c, 'delete'),
              child: const Text('امسح', style: TextStyle(color: kDanger)),
            ),
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('رجوع')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () {
              if (ctrls.first.text.trim().isEmpty) return;
              Navigator.pop(c, 'save');
            },
            child: const Text('احفظ'),
          ),
        ],
      ),
    );
    if (res == 'save') {
      await store.saveVocabRow(s, index, [for (final c in ctrls) c.text.trim()]);
    } else if (res == 'delete' && index != null) {
      await store.deleteVocabRow(s, index);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(vocabTitle(s)),
        actions: [
          TextButton.icon(
            onPressed: () => setState(() {
              quiz = !quiz;
              shown.clear();
            }),
            icon: Icon(quiz ? Icons.visibility : Icons.quiz_outlined),
            label: Text(quiz ? 'اظهر الكل' : 'اختبر نفسك'),
          ),
        ],
      ),
      floatingActionButton: mine
          ? FloatingActionButton.extended(
              onPressed: () => _edit(),
              icon: const Icon(Icons.add),
              label: const Text('كلمة جديدة'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('كلمات الكتاب')),
                  ButtonSegment(value: true, label: Text('كلماتي')),
                ],
                selected: {mine},
                onSelectionChanged: (v) => setState(() {
                  mine = v.first;
                  shown.clear();
                }),
              ),
            ),
          ),
          if (quiz)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('افتكر الإجابة، وبعدين دوس على الخانة عشان تتأكد.', style: TextStyle(color: kMuted)),
            ),
          Expanded(
            child: ListenableBuilder(
              listenable: store,
              builder: (context, _) => mine ? _myWords() : _bookWords(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bookWords() {
    final b = bank;
    if (b == null) return const Center(child: CircularProgressIndicator());
    final dir = s.id == 'en' ? TextDirection.ltr : TextDirection.rtl;
    final lessons = [for (final l in b.lessons) if (l.words.isNotEmpty) l];
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
      itemCount: lessons.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: s.c),
              onPressed: () => _exam(b, '${s.id}:words', 'امتحان الكلمات', b.allWordQuestions),
              icon: const Icon(Icons.fact_check_outlined),
              label: Text('امتحان 10 أسئلة من ${b.wordCount} كلمة'),
            ),
          );
        }
        final l = lessons[i - 1];
        return Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (i == 1 || lessons[i - 2].unit != l.unit)
                Text(l.unit,
                    textDirection: dir, style: TextStyle(color: s.c, fontSize: 13, fontWeight: FontWeight.w700)),
              Text(l.title,
                  textDirection: dir, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.5)),
              const SizedBox(height: 8),
              _table(l.words, prefix: l.id),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => _exam(b, '${l.id}:v', 'كلمات: ${l.title}', l.wordQuestions),
                  icon: const Icon(Icons.fact_check_outlined, size: 18),
                  label: const Text('امتحن نفسك في كلمات الدرس'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _myWords() {
    if (s.vocab.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            s.id == 'en'
                ? 'اكتب هنا أي كلمة صعبة مش موجودة في كلمات الكتاب ومعناها.'
                : 'اكتب هنا أي كلمة مش موجودة في كلمات الكتاب، ومعناها ومضادها ومفردها أو جمعها.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: kMuted, height: 1.6),
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 96),
      children: [
        _table(s.vocab),
        const SizedBox(height: 8),
        Text('دوس على أي كلمة عشان تعدّلها أو تمسحها. (${s.vocab.length} كلمة)',
            textAlign: TextAlign.center, style: const TextStyle(color: kMuted, fontSize: 12)),
      ],
    );
  }

  /// جدول الكلمات. لو prefix موجود يبقى كلمات الكتاب (مش بتتعدل).
  Widget _table(List<List<String>> rows, {String? prefix}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Table(
        border: TableBorder.symmetric(inside: const BorderSide(color: kLine)),
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          TableRow(
            decoration: BoxDecoration(color: s.c),
            children: [
              for (final h in cols)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                  child: Text(h,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                ),
            ],
          ),
          for (var r = 0; r < rows.length; r++)
            TableRow(
              decoration: BoxDecoration(color: r.isEven ? Colors.white : const Color(0xFFF6F8FB)),
              children: [
                for (var c = 0; c < cols.length; c++) _cell(rows[r], r, c, prefix),
              ],
            ),
        ],
      ),
    );
  }

  Widget _cell(List<String> row, int r, int c, String? prefix) {
    final text = c < row.length ? row[c] : '';
    final key = '${prefix ?? 'mine'}-$r-$c';
    final hidden = quiz && c > 0 && !shown.contains(key) && text.isNotEmpty;
    return InkWell(
      onTap: hidden
          ? () => setState(() => shown.add(key))
          : (quiz || prefix != null ? null : () => _edit(index: r)),
      onLongPress: prefix != null ? null : () => _edit(index: r),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
        child: hidden
            ? Container(
                height: 18,
                decoration: BoxDecoration(color: s.c.withAlpha(40), borderRadius: BorderRadius.circular(6)),
              )
            : Text(
                text.isEmpty ? '—' : text,
                textAlign: TextAlign.center,
                textDirection: s.id == 'en' && c == 0 ? TextDirection.ltr : null,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: c == 0 ? FontWeight.w800 : FontWeight.w500,
                  color: text.isEmpty ? kMuted : kInk,
                ),
              ),
      ),
    );
  }
}
