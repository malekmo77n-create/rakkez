import 'package:flutter/material.dart';

import '../main.dart';
import '../models.dart';
import '../quiz.dart';
import '../theme.dart';
import 'quiz_screen.dart';

/// جدول الكلمات: عربي (الكلمة، المعنى، المضاد، المفرد/الجمع) أو English (Word، المعنى).
class VocabScreen extends StatefulWidget {
  final Subject subject;
  final int tab; // 0 كلمات الكتاب، 1 اللي اختارها للامتحان، 2 كلماته هو
  const VocabScreen({super.key, required this.subject, this.tab = 0});

  @override
  State<VocabScreen> createState() => _VocabScreenState();
}

class _VocabScreenState extends State<VocabScreen> {
  /// «اختبر نفسك»: يخفي كل الخانات ما عدا الكلمة، ويدوس على الخانة عشان يشوفها.
  bool quiz = false;
  final Set<String> shown = {};
  late int tab = widget.tab;
  final Set<String> open = {}; // الدروس المفتوحة
  QuizBank? bank;

  @override
  void initState() {
    super.initState();
    QuizBank.load(widget.subject.id).then((b) {
      if (mounted) setState(() => bank = b);
    }).catchError((_) {
      if (mounted) setState(() => tab = 2);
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
    // لو الكلمة متعلّمة بالنجمة واتغيّر اسمها أو اتمسحت، النجمة تمشي معاها
    final oldKey = index == null || (res != 'save' && res != 'delete') ? null : _ownKey(s.vocab[index]);
    if (oldKey != null && store.isExamWord(s.id, oldKey)) {
      await store.setExamWords(s.id, [oldKey], false);
      if (res == 'save') await store.setExamWords(s.id, ['mine|${ctrls.first.text.trim()}'], true);
    }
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
      floatingActionButton: tab == 2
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
              child: ListenableBuilder(
                listenable: store,
                builder: (context, _) => SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: [
                    const ButtonSegment(value: 0, label: Text('كل الكلمات')),
                    ButtonSegment(value: 1, label: Text('للامتحان (${store.examWords[s.id]?.length ?? 0})')),
                    const ButtonSegment(value: 2, label: Text('كلماتي')),
                  ],
                  selected: {tab},
                  onSelectionChanged: (v) => setState(() {
                    tab = v.first;
                    shown.clear();
                  }),
                ),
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
              builder: (context, _) => switch (tab) {
                1 => _examWords(),
                2 => _myWords(),
                _ => _bookWords(),
              },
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
        final rows = l.wordRows;
        final picked = rows.where((r) => store.isExamWord(s.id, l.wordKey(r))).length;
        final isOpen = open.contains(l.id);
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (i == 1 || lessons[i - 2].unit != l.unit)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6, top: 4),
                  child: Text(l.unit,
                      textDirection: dir, style: TextStyle(color: s.c, fontSize: 14, fontWeight: FontWeight.w800)),
                ),
              Box(
                padding: const EdgeInsets.all(14),
                onTap: () => setState(() => isOpen ? open.remove(l.id) : open.add(l.id)),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(l.title,
                              textDirection: dir,
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.4)),
                          Text('${rows.length} كلمة${picked > 0 ? ' · اخترت $picked للامتحان' : ''}',
                              style: const TextStyle(color: kMuted, fontSize: 13)),
                        ],
                      ),
                    ),
                    Icon(isOpen ? Icons.expand_less : Icons.expand_more, color: kMuted),
                  ],
                ),
              ),
              if (isOpen) ...[
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () => _exam(b, '${l.id}:v', 'كلمات: ${l.title}', l.wordQuestions),
                      icon: const Icon(Icons.fact_check_outlined, size: 18),
                      label: const Text('امتحن نفسك'),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () =>
                          store.setExamWords(s.id, [for (final r in rows) l.wordKey(r)], picked < rows.length),
                      icon: Icon(picked < rows.length ? Icons.star_border_rounded : Icons.star_rounded, size: 18),
                      label: Text(picked < rows.length ? 'اختار الكل' : 'شيل الكل'),
                    ),
                  ],
                ),
                ..._sections(l),
              ],
            ],
          ),
        );
      },
    );
  }

  /// كلمات الدرس مقسومة زي الكتاب (الكلمات، المتلازمات، التعبيرات...).
  List<Widget> _sections(QuizLesson l) {
    final out = <Widget>[];
    var part = <List<String>>[];
    void flush() {
      if (part.isEmpty) return;
      out.add(_table(part, prefix: '${l.id}-${out.length}', keyOf: l.wordKey));
      out.add(const SizedBox(height: 10));
      part = [];
    }

    for (final r in l.words) {
      if (r.first == '#') {
        flush();
        out.add(Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(r[1], style: TextStyle(color: s.c, fontWeight: FontWeight.w800)),
        ));
      } else {
        part.add(r);
      }
    }
    flush();
    return out;
  }

  /// الكلمات اللي اختارها بالنجمة: هي اللي هتظهرله ليلة الامتحان.
  Widget _examWords() {
    final b = bank;
    if (b == null) return const Center(child: CircularProgressIndicator());
    final dir = s.id == 'en' ? TextDirection.ltr : TextDirection.rtl;
    final groups = <(QuizLesson, List<List<String>>)>[];
    final pool = <QuizQ>[];
    for (final l in b.lessons) {
      final rows = [for (final r in l.wordRows) if (store.isExamWord(s.id, l.wordKey(r))) r];
      if (rows.isEmpty) continue;
      groups.add((l, rows));
      for (final q in l.wordQuestions) {
        if (q.row >= 0 && q.row < l.words.length && store.isExamWord(s.id, l.wordKey(l.words[q.row]))) pool.add(q);
      }
    }
    final own = [for (final r in s.vocab) if (store.isExamWord(s.id, _ownKey(r))) r];
    if (groups.isEmpty && own.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'افتح «كل الكلمات»، ودوس على النجمة اللي جنب أي كلمة عايز تراجعها. هتتجمع هنا وتظهرلك في ليلة الامتحان.',
            textAlign: TextAlign.center,
            style: TextStyle(color: kMuted, height: 1.6),
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
      children: [
        if (pool.isNotEmpty) ...[
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: s.c),
            onPressed: () => _exam(b, '${s.id}:star', 'كلمات الامتحان', pool),
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('امتحن نفسك في اللي اخترته'),
          ),
          const SizedBox(height: 14),
        ],
        for (final (l, rows) in groups) ...[
          Text(l.title,
              textDirection: dir, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.5)),
          const SizedBox(height: 6),
          _table(rows, prefix: 'star-${l.id}', keyOf: l.wordKey),
          const SizedBox(height: 14),
        ],
        if (own.isNotEmpty) ...[
          const Text('كلماتي', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          _table(own, prefix: 'star-own', keyOf: _ownKey),
        ],
      ],
    );
  }

  String _ownKey(List<String> row) => 'mine|${row.first}';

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
        _table(s.vocab, keyOf: _ownKey),
        const SizedBox(height: 8),
        Text('دوس على أي كلمة عشان تعدّلها أو تمسحها. (${s.vocab.length} كلمة)',
            textAlign: TextAlign.center, style: const TextStyle(color: kMuted, fontSize: 12)),
      ],
    );
  }

  /// جدول الكلمات. لو prefix موجود يبقى كلمات الكتاب (مش بتتعدل).
  Widget _table(List<List<String>> rows, {String? prefix, required String Function(List<String>) keyOf}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Table(
        border: TableBorder.symmetric(inside: const BorderSide(color: kLine)),
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        columnWidths: {
          if (cols.length == 4) 1: const FlexColumnWidth(1.35),
          cols.length: const FixedColumnWidth(42), // النجمة
        },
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
              const Icon(Icons.star_rounded, color: Colors.white, size: 18),
            ],
          ),
          for (var r = 0; r < rows.length; r++)
            TableRow(
              decoration: BoxDecoration(color: r.isEven ? Colors.white : const Color(0xFFF6F8FB)),
              children: [
                for (var c = 0; c < cols.length; c++) _cell(rows[r], r, c, prefix),
                _star(keyOf(rows[r])),
              ],
            ),
        ],
      ),
    );
  }

  Widget _star(String key) {
    final on = store.isExamWord(s.id, key);
    return Semantics(
      button: true,
      selected: on,
      label: 'كلمة للامتحان',
      child: InkWell(
        onTap: () => store.setExamWords(s.id, [key], !on),
        child: SizedBox(
          height: 48,
          child: Icon(on ? Icons.star_rounded : Icons.star_border_rounded,
              color: on ? const Color(0xFFD97706) : kMuted, size: 24),
        ),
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
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    text.isEmpty ? '—' : text,
                    textAlign: TextAlign.center,
                    textDirection: s.id == 'en' && c == 0 ? TextDirection.ltr : null,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: c == 0 ? FontWeight.w800 : FontWeight.w500,
                      color: text.isEmpty ? kMuted : kInk,
                    ),
                  ),
                  if (s.id == 'en' && c == 1 && row.length == 4) ...[
                    if (row[2].isNotEmpty) _extra('مرادف', row[2], const Color(0xFF0F5C2C)),
                    if (row[3].isNotEmpty) _extra('مضاد', row[3], kDanger),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _extra(String label, String text, Color color) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Column(
          children: [
            Text(label, style: const TextStyle(fontSize: 11, color: kMuted)),
            Text(text,
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color)),
          ],
        ),
      );
}
