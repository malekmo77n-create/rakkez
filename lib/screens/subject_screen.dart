import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';

import '../answers.dart';
import '../main.dart';
import '../models.dart';
import '../quiz.dart';
import '../store.dart';
import '../theme.dart';
import 'book_screen.dart';
import 'cards_screen.dart';
import 'class_photos_screen.dart';
import 'exam_night_screen.dart';
import 'formulas_screen.dart';
import 'notebook_screen.dart';
import 'quiz_screen.dart';
import 'vocab_screen.dart';

class SubjectScreen extends StatefulWidget {
  final String subjectId;
  const SubjectScreen({super.key, required this.subjectId});

  @override
  State<SubjectScreen> createState() => _SubjectScreenState();
}

class _SubjectScreenState extends State<SubjectScreen> {
  late Subject s = store.subject(widget.subjectId);
  late final fromCtrl = TextEditingController(text: s.fromPage > 0 ? '${s.fromPage}' : '');
  late final toCtrl = TextEditingController(text: s.toPage > 0 ? '${s.toPage}' : '');
  int durationChoice = 1; // 0 أسبوع، 1 أسبوعين، 2 تاريخ
  DateTime? customDate;
  bool loading = false;

  @override
  void initState() {
    super.initState();
    if (s.targetDate != null) {
      final days = dateOnly(s.targetDate!).difference(dateOnly(DateTime.now())).inDays;
      if (days == 6) {
        durationChoice = 0;
      } else if (days == 13) {
        durationChoice = 1;
      } else {
        durationChoice = 2;
        customDate = s.targetDate;
      }
    }
  }

  @override
  void dispose() {
    fromCtrl.dispose();
    toCtrl.dispose();
    super.dispose();
  }

  DateTime get target {
    final today = dateOnly(DateTime.now());
    if (durationChoice == 0) return today.add(const Duration(days: 6));
    if (durationChoice == 1) return today.add(const Duration(days: 13));
    return customDate ?? today.add(const Duration(days: 13));
  }

  int get from => int.tryParse(fromCtrl.text) ?? 0;
  int get to => int.tryParse(toCtrl.text) ?? 0;

  static const _pdfChannel = MethodChannel('rakkez/pdf');

  Future<void> _pickQBook() => _pickBook(questions: true);
  Future<void> _pickABook() => _pickBook(answers: true);

  Future<void> _pickBook({bool questions = false, bool answers = false}) async {
    final dir = await getApplicationDocumentsDirectory();
    final books = Directory('${dir.path}/books');
    if (!books.existsSync()) books.createSync(recursive: true);
    final dest = '${books.path}/${s.id}${questions ? '_q' : answers ? '_a' : ''}_${DateTime.now().millisecondsSinceEpoch}.pdf';

    Map<String, dynamic>? res;
    try {
      // بيفتح قايمة تطبيقات الملفات (My Files وغيره) ويختار منها الكتاب.
      res = await _pdfChannel.invokeMapMethod<String, dynamic>('pickPdf', {'dest': dest});
    } catch (e) {
      _error('مقدرتش أفتح اختيار الملفات: $e');
      return;
    }
    if (res == null) return; // رجع من غير ما يختار
    final name = (res['name'] as String?) ?? 'الكتاب.pdf';
    setState(() => loading = true);
    try {
      final doc = await PdfDocument.openFile(dest);
      final count = doc.pagesCount;
      await doc.close();
      final old = questions ? s.qPdfPath : answers ? s.aPdfPath : s.pdfPath;
      if (questions) {
        await store.setQBook(s, dest, name, count);
      } else if (answers) {
        await store.setABook(s, dest, name, count);
      } else {
        final moved = await store.setBook(s, dest, name, count);
        if (moved && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('عرفت الكتاب الجديد، ونقلت خطتك لنفس الدروس فيه')));
        }
        fromCtrl.text = '${s.fromPage}';
        toCtrl.text = '${s.toPage}';
      }
      if (old != null && old != dest) {
        try {
          File(old).deleteSync();
        } catch (_) {}
      }
    } catch (e) {
      try {
        File(dest).deleteSync();
      } catch (_) {}
      _error('الملف "$name" مش PDF أو بايظ. اختار كتاب بصيغة PDF.');
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _addSkipRange() async {
    final a = TextEditingController();
    final b = TextEditingController();
    final res = await showDialog<(int, int)>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('صفحات أسئلة'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('لو صفحة واحدة، اكتبها في الخانتين.', style: TextStyle(color: kMuted)),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: a,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'من صفحة'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: b,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'لصفحة'),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('رجوع')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () {
              final x = int.tryParse(a.text);
              final y = int.tryParse(b.text) ?? x;
              if (x == null || y == null || x < 1 || y < x) return;
              Navigator.pop(c, (x, y));
            },
            child: const Text('ضيف'),
          ),
        ],
      ),
    );
    if (res == null) return;
    final next = {...s.skipPages};
    for (var p = res.$1; p <= res.$2; p++) {
      next.add(p);
    }
    await store.setSkipPages(s, next);
    if (mounted) setState(() {});
  }

  Future<void> _startCatchUp({int? from, int? to}) async {
    final a = TextEditingController(text: from != null ? '$from' : '');
    final b = TextEditingController(text: to != null ? '$to' : '');
    var days = 14;
    final hours = <int>{21};
    const hourOptions = [9, 11, 13, 15, 17, 19, 20, 21, 22];
    final res = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: const Text('وضع اللحاق'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('الصفحات المتأخرة', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: a,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'من صفحة'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: b,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'لصفحة'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text('عايز تخلصهم في قد إيه؟', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final d in [7, 10, 14])
                      ChoiceChip(
                        label: Text(d == 7 ? 'أسبوع' : d == 14 ? 'أسبوعين' : '10 أيام'),
                        selected: days == d,
                        onSelected: (_) => setD(() => days = d),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text('مواعيد جلسات اللحاق كل يوم', style: TextStyle(fontWeight: FontWeight.w700)),
                const Text('اختار مواعيد بره جدولك العادي', style: TextStyle(fontSize: 12, color: kMuted)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final h in hourOptions)
                      FilterChip(
                        label: Text(hourLabel(h)),
                        selected: hours.contains(h),
                        onSelected: (v) => setD(() => v ? hours.add(h) : hours.remove(h)),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('رجوع')),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => Navigator.pop(c, true),
              child: const Text('ابدأ'),
            ),
          ],
        ),
      ),
    );
    if (res != true || !mounted) return;
    final x = int.tryParse(a.text);
    final y = int.tryParse(b.text);
    final maxPage = s.pageCount > 0 ? s.pageCount : 5000;
    if (x == null || y == null || x < 1 || y < x || y > maxPage) {
      _error('اكتب أرقام صفحات صح (من 1 لـ $maxPage)');
      return;
    }
    if (hours.isEmpty) {
      _error('اختار ميعاد واحد على الأقل');
      return;
    }
    final n = await store.startCatchUp(s, x, y, days, (hours.toList()..sort()));
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('اتعملت $n جلسة لحاق، ${s.catchPps} صفحات في كل جلسة. هتلاقيهم في الجدول.'),
    ));
  }

  void _error(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 6)));
  }

  Future<void> _pickDate({required bool exam}) async {
    final now = DateTime.now();
    var initial = exam ? (s.examDate ?? now.add(const Duration(days: 30))) : (customDate ?? now.add(const Duration(days: 20)));
    if (initial.isBefore(now)) initial = now.add(const Duration(days: 1));
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (d == null) return;
    if (exam) {
      await store.setExamDate(s, d);
    } else {
      customDate = d;
      durationChoice = 2;
    }
    setState(() {});
  }

  Future<void> _save() async {
    final max = s.pageCount > 0 ? s.pageCount : 2000;
    if (from < 1 || to < from || to > max) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('اكتب أرقام صفحات صح (من 1 لـ $max)')),
      );
      return;
    }
    await store.updatePlan(s, from, to, target);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتحفظت الخطة، والصفحات اتوزعت على جلساتك')));
  }

  @override
  Widget build(BuildContext context) {
    final perWeek = store.sessionsPerWeek(s.id);
    final pages = (from > 0 && to >= from) ? s.countStudy(from, to) : 0;
    final sessions = store.totalSessionsUntilTarget(s, perWeek: perWeek, target: target);
    final perSession = sessions > 0 && pages > 0 ? store.paceFor(s, from, to, sessions) : 0;
    final needed = perSession > 0 ? store.sessionsNeeded(s, from, to, perSession) : 0;
    const priorities = ['قليل', 'عادي', 'تركيز عالي'];

    return Scaffold(
      appBar: AppBar(
        title: Text(s.name),
        actions: [
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Chip(
              label: Text(priorities[s.priority]),
              labelStyle: TextStyle(color: s.c, fontWeight: FontWeight.w700),
              backgroundColor: s.c.withAlpha(25),
              side: BorderSide.none,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Box(
              padding: const EdgeInsets.all(14),
              child: s.pdfPath == null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Icon(Icons.upload_file, size: 40, color: s.c),
                        const SizedBox(height: 8),
                        const Text('ارفع كتاب المادة PDF', textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        const Text('هيتحفظ على الموبايل ويفتح من غير نت', textAlign: TextAlign.center,
                            style: TextStyle(color: kMuted)),
                        const SizedBox(height: 12),
                        FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: s.c),
                          onPressed: loading ? null : _pickBook,
                          child: Text(loading ? 'بيتحمل…' : 'اختار الملف'),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Container(
                          width: 52,
                          height: 64,
                          decoration: BoxDecoration(color: s.c, borderRadius: BorderRadius.circular(8)),
                          child: const Icon(Icons.menu_book, color: Colors.white),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.pdfName ?? 'الكتاب', maxLines: 1, overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                              Text('${s.pageCount} صفحة · محفوظ على الموبايل',
                                  style: const TextStyle(fontSize: 13, color: kMuted)),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'افتح الكتاب',
                          onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => BookScreen(subject: s, page: s.currentPage > 0 ? s.currentPage : 1),
                          )),
                          icon: const Icon(Icons.open_in_new),
                        ),
                        TextButton(onPressed: loading ? null : _pickBook, child: const Text('تغيير')),
                      ],
                    ),
            ),
            const SizedBox(height: 12),
            Box(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 54,
                    decoration: BoxDecoration(
                      color: s.c.withAlpha(30),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(Icons.assignment_outlined, color: s.c),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('كتاب الأسئلة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        Text(
                          s.qPdfPath == null
                              ? 'ارفع ملف الأسئلة عشان يحل منه بعد كل جلسة'
                              : '${s.qPageCount} صفحة · وقفت عند صفحة ${s.qLastPage}',
                          style: const TextStyle(fontSize: 13, color: kMuted),
                        ),
                      ],
                    ),
                  ),
                  if (s.qPdfPath != null)
                    IconButton(
                      tooltip: 'افتح كتاب الأسئلة',
                      onPressed: () async {
                        await Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => QuestionsBookScreen(subject: s)));
                        if (mounted) setState(() {});
                      },
                      icon: const Icon(Icons.open_in_new),
                    ),
                  TextButton(
                    onPressed: loading ? null : _pickQBook,
                    child: Text(s.qPdfPath == null ? 'ارفع' : 'تغيير'),
                  ),
                ],
              ),
            ),
            if (s.qPdfPath != null) ...[
              const SizedBox(height: 12),
              Box(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 54,
                      decoration: BoxDecoration(color: s.c.withAlpha(30), borderRadius: BorderRadius.circular(8)),
                      child: Icon(Icons.key_outlined, color: s.c),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('ملف الإجابات', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          Text(
                            s.aPdfPath == null
                                ? 'ارفع «أسئلة بالحل» عشان زرار «مش عارف أحله» يوريه الحل'
                                : AnswerMap.isSolved(s)
                                    ? 'جاهز · نفس صفحات الأسئلة بالحل'
                                    : 'جاهز · بيفتح على إجابة الصفحة اللي واقف فيها',
                            style: const TextStyle(fontSize: 13, color: kMuted),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: loading ? null : _pickABook,
                      child: Text(s.aPdfPath == null ? 'ارفع' : 'تغيير'),
                    ),
                  ],
                ),
              ),
            ],
            if (quizSubjects.contains(s.id)) ...[
              const SizedBox(height: 12),
              Box(
                color: s.c,
                onTap: () =>
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => QuizLessonsScreen(subjectId: s.id))),
                child: const Row(
                  children: [
                    Icon(Icons.fact_check_outlined, color: Colors.white, size: 30),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('امتحانات الدروس',
                              style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                          Text('أسئلة جاهزة على كل درس، والتصحيح فورًا',
                              style: TextStyle(color: Colors.white, fontSize: 13)),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_left, color: Colors.white),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Box(
              onTap: () => _pickDate(exam: true),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  const Icon(Icons.event, color: Color(0xFFC2410C)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('امتحان ${s.name}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        Text(
                          s.examDate == null
                              ? 'حدد ميعاده، والتطبيق هيزود وقت المادة قبله بأسبوعين'
                              : '${dateLabel(s.examDate!)} · فاضل ${dateOnly(s.examDate!).difference(dateOnly(DateTime.now())).inDays} يوم',
                          style: const TextStyle(fontSize: 13, color: kMuted),
                        ),
                      ],
                    ),
                  ),
                  if (s.examDate != null)
                    IconButton(
                      tooltip: 'امسح الميعاد',
                      onPressed: () async {
                        await store.setExamDate(s, null);
                        setState(() {});
                      },
                      icon: const Icon(Icons.close, size: 20),
                    )
                  else
                    const Text('حدد', style: TextStyle(color: kPrimary, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Box(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('عايز تخلص إيه؟', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _num(fromCtrl, 'من صفحة')),
                      const SizedBox(width: 10),
                      Expanded(child: _num(toCtrl, 'لصفحة')),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text('في قد إيه؟', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: kMuted)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      _choice(0, 'أسبوع'),
                      _choice(1, 'أسبوعين'),
                      ChoiceChip(
                        label: Text(durationChoice == 2 && customDate != null
                            ? 'لحد ${customDate!.day}/${customDate!.month}'
                            : 'لحد تاريخ'),
                        selected: durationChoice == 2,
                        onSelected: (_) => _pickDate(exam: false),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(color: s.c.withAlpha(25), borderRadius: BorderRadius.circular(12)),
                    child: Row(
                      children: [
                        _stat('$pages', 'صفحة'),
                        _stat('$sessions', 'جلسة'),
                        _stat('$perSession', 'صفحات للجلسة'),
                      ],
                    ),
                  ),
                  if (perWeek > 0 && needed > sessions)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                          'كل جلسة بتقف عند نهاية الدرس، فمحتاج حوالي $needed جلسة وعندك $sessions. زوّد المدة، أو كمّل بجلسات زيادة.',
                          style: const TextStyle(fontSize: 13, color: kDanger, height: 1.5)),
                    ),
                  if (perWeek == 0)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text('المادة دي مالهاش جلسات في جدول الأسبوع ده. فعّلها من إعداد الأسبوع.',
                          style: TextStyle(fontSize: 13, color: kDanger)),
                    ),
                  const SizedBox(height: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: s.c),
                    onPressed: _save,
                    child: const Text('احفظ الخطة'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Box(
              color: s.hasCatchUp ? const Color(0xFFFFF4D6) : Colors.white,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.fast_forward_rounded, color: Color(0xFF8A5A00)),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text('وضع اللحاق', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      ),
                      if (s.hasCatchUp)
                        TextButton(
                          onPressed: () async {
                            await store.stopCatchUp(s);
                            setState(() {});
                          },
                          child: const Text('إيقاف', style: TextStyle(color: kDanger)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  if (s.hasCatchUp) ...[
                    Text(
                      'متأخر من صفحة ${s.catchFrom} لـ ${s.catchTo} · فاضل ${s.catchRemaining} من ${s.catchTotal} صفحة',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: s.catchTotal == 0 ? 0 : 1 - s.catchRemaining / s.catchTotal,
                        minHeight: 8,
                        color: const Color(0xFFC2410C),
                        backgroundColor: const Color(0xFFF1E2C4),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      store.catchSessionsLeft(s) > 0
                          ? 'فاضل ${store.catchSessionsLeft(s)} جلسة لحاق · ${s.catchPps} صفحات في الجلسة'
                          : 'جلسات اللحاق خلصت والصفحات لسه ما خلصتش. ابدأ لحاق جديد للباقي.',
                      style: const TextStyle(fontSize: 13, color: kMuted),
                    ),
                    if (store.catchSessionsLeft(s) == 0) ...[
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: () => _startCatchUp(from: s.catchCurrent, to: s.catchTo),
                        child: const Text('كمّل الباقي'),
                      ),
                    ],
                  ] else ...[
                    Text(
                      s.catchTo > 0 && s.catchCurrent > s.catchTo
                          ? 'خلصت المتأخر كله! لو اتأخرت تاني ابدأ لحاق جديد.'
                          : 'لو فيه دروس فاتتك، حدد صفحاتها والتطبيق يعملها جلسات إضافية في مواعيد تختارها، من غير ما يأثر على جدولك العادي.',
                      style: const TextStyle(fontSize: 13, color: kMuted, height: 1.5),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFFC2410C)),
                      onPressed: () => _startCatchUp(),
                      child: const Text('ابدأ وضع اللحاق'),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            Box(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.quiz, color: kPrimary),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text('صفحات الأسئلة والتمارين',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      ),
                      TextButton.icon(
                        onPressed: _addSkipRange,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('ضيف'),
                      ),
                    ],
                  ),
                  const Text('الصفحات دي مش هتدخل في جلسات المذاكرة ولا المراجعة.',
                      style: TextStyle(fontSize: 13, color: kMuted)),
                  const SizedBox(height: 8),
                  if (s.skipRanges.isEmpty)
                    const Text('مفيش لسه. ضيفها هنا، أو علّم عليها وإنت بتذاكر بزرار «أسئلة».',
                        style: TextStyle(fontSize: 13, color: kMuted))
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final r in s.skipRanges)
                          InputChip(
                            label: Text(r.$1 == r.$2 ? 'صفحة ${r.$1}' : 'صفحة ${r.$1} لـ ${r.$2}'),
                            onDeleted: () async {
                              final next = {...s.skipPages}..removeWhere((p) => p >= r.$1 && p <= r.$2);
                              await store.setSkipPages(s, next);
                              setState(() {});
                            },
                            backgroundColor: const Color(0xFFE6ECFB),
                            side: BorderSide.none,
                          ),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Box(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(Icons.functions, color: s.c),
                    title: Text(formulasTitle(s), style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(s.formulas.isEmpty
                        ? 'اكتبها أو اكتبها بخط إيدك'
                        : '${s.formulas.length} ${formulaItem(s)}'),
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () async {
                      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => FormulasScreen(subject: s)));
                      if (mounted) setState(() {});
                    },
                  ),
                  if (vocabColumns(s).isNotEmpty) ...[
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(Icons.translate, color: s.c),
                      title: Text(vocabTitle(s), style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('كلمات كل درس جاهزة${s.vocab.isEmpty ? '، وتقدر تضيف كلماتك' : ' · ${s.vocab.length} كلمة من عندك'}'),
                      trailing: const Icon(Icons.chevron_left),
                      onTap: () async {
                        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => VocabScreen(subject: s)));
                        if (mounted) setState(() {});
                      },
                    ),
                  ],
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(Icons.photo_library_outlined, color: s.c),
                    title: const Text('صور الحصص', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(s.classPhotos.isEmpty ? 'صوّر السبورة أو كشكول المدرس' : '${s.classPhotos.length} صورة'),
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () async {
                      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ClassPhotosScreen(subject: s)));
                      if (mounted) setState(() {});
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(Icons.nightlight_round, color: s.c),
                    title: const Text('مراجعة ليلة الامتحان', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: const Text('الصعب بس: القوانين، والبطاقات الحمرا، والغلطات'),
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () =>
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExamNightScreen(subject: s))),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Box(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => NotebookScreen(subjectId: s.id))),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  const Icon(Icons.flag, color: kDanger),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                        'كشكول الصعب (${s.hardPages.length} صفحة · ${s.notes.length} ملاحظة)',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  ),
                  const Icon(Icons.chevron_left),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Box(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReviewScreen(subjectId: s.id))),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  const Icon(Icons.style, color: kPrimary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('راجع بطاقات ${s.name} (${store.dueCards(s.id).length} مستنية)',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  ),
                  const Icon(Icons.chevron_left),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _num(TextEditingController c, String label) => TextField(
        controller: c,
        keyboardType: TextInputType.number,
        onChanged: (_) => setState(() {}),
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        decoration: InputDecoration(labelText: label),
      );

  Widget _choice(int v, String label) => ChoiceChip(
        label: Text(label),
        selected: durationChoice == v,
        onSelected: (_) => setState(() => durationChoice = v),
      );

  Widget _stat(String n, String label) => Expanded(
        child: Column(
          children: [
            Text(n, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: s.c)),
            Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kMuted)),
          ],
        ),
      );
}
