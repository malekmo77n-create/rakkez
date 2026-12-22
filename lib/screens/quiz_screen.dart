import 'package:flutter/material.dart';

import '../drawing.dart';
import '../main.dart';
import '../models.dart';
import '../quiz.dart';
import '../theme.dart';
import 'book_screen.dart';
import 'cards_screen.dart';

const _okBg = Color(0xFFE5F5EA);
const _okLine = Color(0xFF15803D);
const _okInk = Color(0xFF0F5C2C);
const _noBg = Color(0xFFFDECEA);
const _noLine = Color(0xFFDC2626);
const _noInk = Color(0xFFA11B14);
const _warnBg = Color(0xFFFFF1D6);
const _warnInk = Color(0xFF7A4A00);

/// أسئلة Science وEnglish بالإنجليزي، فالكلام بيتكتب من الشمال.
TextDirection _dir(String subjectId) =>
    subjectId == 'sc' || subjectId == 'en' ? TextDirection.ltr : TextDirection.rtl;

/// قايمة دروس المادة: يختار درس ويمتحن فيه.
class QuizLessonsScreen extends StatefulWidget {
  final String subjectId;
  const QuizLessonsScreen({super.key, required this.subjectId});

  @override
  State<QuizLessonsScreen> createState() => _QuizLessonsScreenState();
}

class _QuizLessonsScreenState extends State<QuizLessonsScreen> {
  QuizBank? bank;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final b = await QuizBank.load(widget.subjectId);
      if (mounted) setState(() => bank = b);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  void _start(QuizBank b, String scoreId, String title, List<QuizQ> from, int n) {
    final qs = QuizBank.pick(store, from, n);
    if (qs.isEmpty) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => QuizScreen(bank: b, scoreId: scoreId, title: title, pool: from, questions: qs),
    ));
  }

  /// امتحان من كل الدروس اللي ذاكرها (ولو مش عارفين ذاكر إيه، من كل الدروس).
  void _mixed(QuizBank b, {required bool importantOnly}) {
    final s = store.subject(widget.subjectId);
    final done = [for (final l in b.lessons) if (b.studied(store, s, l) == true) l];
    final lessons = done.isEmpty ? b.lessons : done;
    final qs = [
      for (final l in lessons)
        for (final q in l.questions)
          if (!importantOnly || q.important) q,
    ];
    _start(b, '${s.id}:${importantOnly ? 'imp' : 'mix'}', importantOnly ? 'الأسئلة المهمة' : 'امتحان سريع', qs,
        importantOnly ? 10 : 5);
  }

  Future<void> _openLesson(QuizBank b, QuizLesson l, bool? studied) async {
    final s = store.subject(widget.subjectId);
    final page = b.lessonRange(s, l)?.$1;
    final important = [for (final q in l.questions) if (q.important) q];
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.title,
                  textDirection: _dir(s.id), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.4)),
              if (studied == false) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: _warnBg, borderRadius: BorderRadius.circular(12)),
                  child: const Row(
                    children: [
                      Icon(Icons.info_outline, color: _warnInk),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text('لسه ما خلصتش مذاكرة الدرس ده. تقدر تمتحن عادي.',
                            style: TextStyle(color: _warnInk, fontWeight: FontWeight.w600, height: 1.5)),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: s.c),
                onPressed: () => Navigator.pop(c, '5'),
                child: const Text('امتحان 5 أسئلة'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: () => Navigator.pop(c, '10'), child: const Text('امتحان 10 أسئلة')),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.pop(c, 'imp'),
                child: Text('المهم بس (${important.length} أسئلة)'),
              ),
              if (l.wordQuestions.isNotEmpty) ...[
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => Navigator.pop(c, 'words'),
                  child: Text(s.id == 'ar' ? 'كلمات الدرس: معاني ومضاد وجمع' : 'كلمات الدرس (Vocabulary)'),
                ),
              ],
              const SizedBox(height: 8),
              if (store.lessonsDone.containsKey(l.id))
                TextButton.icon(
                  onPressed: () => Navigator.pop(c, 'undone'),
                  icon: const Icon(Icons.undo, size: 18),
                  label: const Text('لأ، لسه ما خلصتش الدرس ده'),
                )
              else if (studied != true)
                TextButton.icon(
                  onPressed: () => Navigator.pop(c, 'done'),
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: const Text('أنا خلصت الدرس ده'),
                ),
              if (page != null) ...[
                const SizedBox(height: 4),
                TextButton(onPressed: () => Navigator.pop(c, 'book'), child: Text('افتح شرح الدرس (صفحة $page)')),
              ],
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    switch (choice) {
      case '5':
        _start(b, l.id, l.title, l.questions, 5);
      case '10':
        _start(b, l.id, l.title, l.questions, 10);
      case 'imp':
        _start(b, l.id, l.title, important, important.length);
      case 'words':
        _start(b, '${l.id}:v', 'كلمات: ${l.title}', l.wordQuestions, 10);
      case 'done':
        await store.markLesson(s, b, l, true);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(page == null
                    ? 'اتعلّم إن الدرس خلص.'
                    : 'اتعلّم إن الدرس خلص، وصفحاته مش هتيجي في جلسات المذاكرة الجديدة.')));
      case 'undone':
        await store.markLesson(s, b, l, false);
      case 'book':
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => BookScreen(subject: s, page: page!)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = store.subject(widget.subjectId);
    final b = bank;
    return Scaffold(
      appBar: AppBar(title: Text('امتحانات ${s.name}')),
      body: b == null
          ? Center(
              child: error == null
                  ? const CircularProgressIndicator()
                  : Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('مقدرتش أفتح الأسئلة: $error', textAlign: TextAlign.center),
                    ),
            )
          : ListenableBuilder(
              listenable: store,
              builder: (context, _) {
                final anyDone = b.lessons.any((l) => b.studied(store, s, l) == true);
                return Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        children: [
                          for (var i = 0; i < b.lessons.length; i++) ...[
                            if (i == 0 || b.lessons[i].unit != b.lessons[i - 1].unit)
                              Padding(
                                padding: EdgeInsets.only(top: i == 0 ? 0 : 10, bottom: 8),
                                child: Text(b.lessons[i].unit,
                                    textDirection: _dir(s.id),
                                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: s.c)),
                              ),
                            _lessonTile(b, b.lessons[i], s),
                            const SizedBox(height: 10),
                          ],
                        ],
                      ),
                    ),
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(anyDone ? 'من الدروس اللي ذاكرتها:' : 'من كل الدروس:',
                                style: const TextStyle(color: kMuted, fontSize: 13)),
                            const SizedBox(height: 6),
                            FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: s.c),
                              onPressed: () => _mixed(b, importantOnly: false),
                              child: const Text('امتحان سريع: 5 أسئلة'),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton(
                              onPressed: () => _mixed(b, importantOnly: true),
                              child: const Text('المهم بس: 10 أسئلة أفكارها متكررة'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }

  Widget _lessonTile(QuizBank b, QuizLesson l, Subject s) {
    final last = store.lastQuiz(l.id);
    final studied = b.studied(store, s, l);
    final seen = l.questions.where((q) => store.quizSeen.containsKey(q.key)).length;
    final pr = b.progress(s, l);
    final tags = <Widget>[
      if (studied == true)
        _tag('خلصته ✓', _okBg, _okInk)
      else if (pr != null)
        _tag(pr.$1 == 0 ? 'لسه ما بدأتوش' : 'ذاكرت ${pr.$1} من ${pr.$2} صفحة', _warnBg, _warnInk),
    ];
    if (last != null) {
      final sc = (last['s'] as num).toDouble();
      final n = (last['n'] as num).toInt();
      final good = sc >= n * 0.6;
      tags.add(_tag('آخر درجة ${scoreText(sc)} من $n', good ? _okBg : _noBg, good ? _okInk : _noInk));
    }
    return Box(
      padding: const EdgeInsets.all(14),
      onTap: () => _openLesson(b, l, studied),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.title,
              textDirection: _dir(s.id), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.4)),
          const SizedBox(height: 8),
          if (tags.isNotEmpty) ...[
            Wrap(spacing: 8, runSpacing: 6, children: tags),
            const SizedBox(height: 8),
          ],
          Text('جاوبت $seen من ${l.questions.length} سؤال', style: const TextStyle(fontSize: 12, color: kMuted)),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: l.questions.isEmpty ? 0 : seen / l.questions.length,
              minHeight: 7,
              color: s.c,
              backgroundColor: const Color(0xFFE3E8F0),
            ),
          ),
        ],
      ),
    );
  }
}

Widget _tag(String text, Color bg, Color fg) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
    );

/// شاشة الامتحان نفسها، وفي الآخر النتيجة.
class QuizScreen extends StatefulWidget {
  final QuizBank bank;
  final String scoreId;
  final String title;
  final List<QuizQ> pool; // كل الأسئلة اللي ممكن تتختار (للامتحان الجديد)
  final List<QuizQ> questions;
  const QuizScreen({
    super.key,
    required this.bank,
    required this.scoreId,
    required this.title,
    required this.pool,
    required this.questions,
  });

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  late final Subject s = store.subject(widget.bank.subjectId);
  late final Map<String, dynamic>? previous = store.lastQuiz(widget.scoreId);
  int index = 0;
  final scores = <double>[];
  final wrong = <QuizQ>[];
  final wrongCards = <Flashcard>[];

  // السؤال الحالي
  int? chosen; // الاختيار، أو 1/0 في صح وغلط
  bool revealed = false; // المقالي: ظهرت الإجابة النموذجية
  final checked = <int>{};
  final essay = TextEditingController();
  List<dynamic> ink = [];
  bool saving = false;
  final scroll = ScrollController();

  List<QuizQ> get qs => widget.questions;
  bool get finished => index >= qs.length;
  double get total => scores.fold(0.0, (a, b) => a + b);

  @override
  void initState() {
    super.initState();
    previous; // نقرا الدرجة القديمة قبل ما الجديدة تتسجل
  }

  @override
  void dispose() {
    essay.dispose();
    scroll.dispose();
    super.dispose();
  }

  double _currentScore(QuizQ q) => switch (q.type) {
        'e' => q.points.isEmpty ? 0.0 : checked.length / q.points.length,
        _ => chosen == q.answer ? 1.0 : 0.0,
      };

  Future<void> _next() async {
    if (saving) return;
    saving = true;
    final q = qs[index];
    final sc = _currentScore(q);
    final card = await store.answerQuiz(s.id, q.key, sc, q.cardFront, q.cardBack);
    scores.add(sc);
    if (card != null) {
      wrong.add(q);
      wrongCards.add(card);
    }
    if (index + 1 == qs.length) await store.finishQuiz(widget.scoreId, total, qs.length);
    saving = false;
    if (!mounted) return;
    setState(() {
      index++;
      chosen = null;
      revealed = false;
      checked.clear();
      essay.clear();
      ink = [];
    });
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  Future<void> _exit() async {
    if (finished) {
      Navigator.pop(context);
      return;
    }
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تخرج من الامتحان؟'),
        content: const Text('الامتحان لسه ما خلصش، فالدرجة مش هتتحسب.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('اخرج')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(c, false),
            child: const Text('كمّل الامتحان'),
          ),
        ],
      ),
    );
    if (go == true && mounted) Navigator.pop(context);
  }

  void _openBook(int page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => BookScreen(subject: s, page: page)));

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exit();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(finished ? 'النتيجة' : 'السؤال ${index + 1} من ${qs.length}')),
        body: SafeArea(child: finished ? _result() : _question(qs[index])),
      ),
    );
  }

  Widget _bar() => Row(
        children: [
          for (var i = 0; i < qs.length; i++)
            Expanded(
              child: Container(
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  color: i < scores.length
                      ? (scores[i] > 0.999
                          ? _okLine
                          : scores[i] > 0
                              ? const Color(0xFFEAB308)
                              : _noLine)
                      : i == index
                          ? s.c
                          : kLine,
                ),
              ),
            ),
        ],
      );

  Widget _question(QuizQ q) {
    final dir = _dir(s.id);
    final answered = q.type == 'e' ? revealed : chosen != null;
    final page = widget.bank.bookPage(s, q.page);
    return Column(
      children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 10), child: _bar()),
        Expanded(
          child: ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              Box(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (q.important) ...[
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: _tag('سؤال مهم: فكرته متكررة', _noBg, kDanger),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (q.type == 't') ...[
                      const Text('صح ولا غلط؟', style: TextStyle(color: kMuted, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                    ],
                    Text(q.q,
                        textDirection: dir, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.6)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (q.type == 'm')
                for (var i = 0; i < q.options.length; i++) _option(q, i, q.options[i], dir),
              if (q.type == 't')
                for (final v in const [1, 0]) _option(q, v, v == 1 ? 'صح' : 'غلط', TextDirection.rtl),
              if (q.type == 'e') ..._essay(q, dir),
              if (q.type != 'e' && answered && q.why.isNotEmpty) ...[
                const SizedBox(height: 4),
                Box(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('ليه؟', style: TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(q.why, textDirection: dir, style: const TextStyle(fontSize: 15, height: 1.6)),
                    ],
                  ),
                ),
              ],
              if (q.type != 'e' && answered && chosen != q.answer) ...[
                const SizedBox(height: 10),
                const Text('السؤال ده هيتضاف لبطاقات المراجعة ويرجعلك بكرة.',
                    style: TextStyle(color: kMuted, fontSize: 13)),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (answered && page != null) ...[
                OutlinedButton(onPressed: () => _openBook(page), child: Text('افتح الشرح صفحة $page')),
                const SizedBox(height: 8),
              ],
              if (q.type == 'e' && !revealed)
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: s.c),
                  onPressed: () {
                    FocusScope.of(context).unfocus();
                    setState(() => revealed = true);
                  },
                  child: const Text('وريني الإجابة وصحّح'),
                )
              else
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: s.c),
                  onPressed: answered ? _next : null,
                  child: Text(!answered
                      ? 'اختار إجابة'
                      : q.type == 'e'
                          ? 'كتبت ${checked.length} من ${q.points.length}، كمّل'
                          : index + 1 == qs.length
                              ? 'شوف النتيجة'
                              : 'السؤال الجاي'),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _option(QuizQ q, int value, String text, TextDirection dir) {
    final done = chosen != null;
    final right = done && value == q.answer;
    final bad = done && value == chosen && !right;
    final bg = right ? _okBg : bad ? _noBg : Colors.white;
    final line = right ? _okLine : bad ? _noLine : const Color(0xFFC9D2E1);
    final fg = right ? _okInk : bad ? _noInk : kInk;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: line, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: done ? null : () => setState(() => chosen = value),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              textDirection: dir,
              children: [
                Expanded(
                  child: Text(text,
                      textDirection: dir,
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: fg, height: 1.4)),
                ),
                if (right || bad)
                  Text(right ? 'الصح' : 'إجابتك',
                      textDirection: TextDirection.rtl,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: fg)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _essay(QuizQ q, TextDirection dir) {
    final mine = essay.text.trim();
    if (!revealed) {
      return [
        TextField(
          controller: essay,
          textDirection: dir,
          minLines: 3,
          maxLines: 8,
          decoration: const InputDecoration(hintText: 'اكتب إجابتك هنا'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () async {
            final r = await DrawPadScreen.open(context, 'إجابتك', ink);
            if (r != null && mounted) setState(() => ink = r);
          },
          icon: const Icon(Icons.draw_outlined),
          label: Text(ink.isEmpty ? 'اكتب بالقلم' : 'عدّل اللي كتبته بالقلم'),
        ),
        if (ink.isNotEmpty) ...[const SizedBox(height: 10), InkView(ink)],
      ];
    }
    return [
      if (mine.isNotEmpty || ink.isNotEmpty) ...[
        Box(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('إجابتك', style: TextStyle(color: kPrimary, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              if (mine.isNotEmpty) Text(mine, textDirection: dir, style: const TextStyle(fontSize: 16, height: 1.6)),
              if (ink.isNotEmpty) InkView(ink),
            ],
          ),
        ),
        const SizedBox(height: 10),
      ],
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _okLine, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('الإجابة النموذجية', style: TextStyle(color: _okInk, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(q.model, textDirection: dir, style: const TextStyle(fontSize: 16, height: 1.6)),
          ],
        ),
      ),
      const SizedBox(height: 10),
      Box(
        padding: const EdgeInsets.fromLTRB(8, 14, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Text('علّم على اللي كتبته:', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
            for (var i = 0; i < q.points.length; i++)
              CheckboxListTile(
                value: checked.contains(i),
                activeColor: _okLine,
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                title: Text(q.points[i], textDirection: dir, style: const TextStyle(fontSize: 15, height: 1.4)),
                onChanged: (v) => setState(() => v == true ? checked.add(i) : checked.remove(i)),
              ),
          ],
        ),
      ),
    ];
  }

  Widget _result() {
    final dir = _dir(s.id);
    final p = previous;
    final fresh = QuizBank.pick(store, widget.pool, qs.length);
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            children: [
              Text(widget.title, textDirection: dir, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, height: 1.4)),
              const SizedBox(height: 12),
              Box(
                padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                child: Column(
                  children: [
                    Text('${scoreText(total)} من ${qs.length}',
                        style: TextStyle(fontSize: 42, fontWeight: FontWeight.w800, color: s.c)),
                    Text(
                      p == null
                          ? 'أول امتحان ليك هنا'
                          : 'المرة اللي فاتت كانت ${scoreText((p['s'] as num).toDouble())} من ${p['n']}',
                      style: const TextStyle(color: kMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (wrong.isEmpty)
                const Text('مفيش ولا غلطة. برافو!',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: kGood))
              else ...[
                const Text('محتاج تراجعهم', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                for (final q in wrong) ...[_wrongTile(q, dir), const SizedBox(height: 8)],
                const Text('هيرجعولك بكرة في بطاقات المراجعة.', style: TextStyle(color: kMuted, fontSize: 13)),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: s.c),
                onPressed: fresh.isEmpty
                    ? null
                    : () => Navigator.of(context).pushReplacement(MaterialPageRoute(
                          builder: (_) => QuizScreen(
                            bank: widget.bank,
                            scoreId: widget.scoreId,
                            title: widget.title,
                            pool: widget.pool,
                            questions: fresh,
                          ),
                        )),
                child: const Text('امتحان جديد'),
              ),
              const SizedBox(height: 8),
              if (wrongCards.isNotEmpty)
                OutlinedButton(
                  onPressed: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => ReviewScreen(cards: [...wrongCards]))),
                  child: const Text('راجع غلطاتك دلوقتي'),
                )
              else
                OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('رجوع للدروس')),
            ],
          ),
        ),
      ],
    );
  }

  Widget _wrongTile(QuizQ q, TextDirection dir) {
    final page = widget.bank.bookPage(s, q.page);
    return Box(
      padding: const EdgeInsets.all(14),
      onTap: page == null ? null : () => _openBook(page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(q.q, textDirection: dir, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.5)),
          const SizedBox(height: 4),
          Text(q.answerText, textDirection: dir, style: const TextStyle(color: _okInk, height: 1.5)),
          if (page != null) ...[
            const SizedBox(height: 4),
            Text('افتح الشرح صفحة $page', style: const TextStyle(color: kPrimary, fontSize: 13, fontWeight: FontWeight.w700)),
          ],
        ],
      ),
    );
  }
}
