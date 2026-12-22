import 'package:flutter/material.dart';

import '../card_photo.dart';
import '../drawing.dart';
import '../main.dart';
import '../models.dart';
import '../quiz.dart';
import '../theme.dart';
import 'book_screen.dart';
import 'cards_screen.dart';
import 'vocab_screen.dart';

/// بيشيل التشكيل ويوحّد الحروف (أ إ آ → ا، ة → ه، ى → ي) عشان البحث يلاقي الكلمة مهما اتكتبت.
String normalizeAr(String s) {
  var t = s.toLowerCase();
  t = t.replaceAll(RegExp('[\u064B-\u065F\u0670\u0640]'), '');
  t = t.replaceAll(RegExp('[أإآٱ]'), 'ا').replaceAll('ة', 'ه').replaceAll('ى', 'ي').replaceAll('ؤ', 'و').replaceAll('ئ', 'ي');
  return t;
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final ctrl = TextEditingController();
  String q = '';
  final banks = <QuizBank>[]; // عشان البحث يلاقي كلمات الكتاب كمان

  @override
  void initState() {
    super.initState();
    for (final id in const ['ar', 'en']) {
      QuizBank.load(id).then((b) {
        if (mounted) setState(() => banks.add(b));
      }).catchError((_) {});
    }
  }

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  bool _has(String text) => q.isNotEmpty && normalizeAr(text).contains(q);

  @override
  Widget build(BuildContext context) {
    final cards = q.isEmpty ? <Flashcard>[] : store.cards.where((c) => _has(c.front) || _has(c.back)).toList();
    final words = <(Subject, List<String>)>[
      if (q.isNotEmpty)
        for (final s in store.subjects)
          for (final r in s.vocab)
            if (r.any(_has)) (s, r),
      if (q.isNotEmpty)
        for (final b in banks)
          for (final l in b.lessons)
            for (final r in l.wordRows)
              if (r.any(_has)) (store.subject(b.subjectId), r),
    ];
    final notes = <(Subject, int, String)>[
      if (q.isNotEmpty)
        for (final s in store.subjects)
          for (final e in s.notes.entries)
            if (_has(e.value)) (s, e.key, e.value),
    ];

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: ctrl,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: (v) => setState(() => q = normalizeAr(v.trim())),
          decoration: InputDecoration(
            hintText: 'دوّر في البطاقات والملاحظات والكلمات...',
            filled: false,
            border: InputBorder.none,
            suffixIcon: q.isEmpty
                ? null
                : IconButton(
                    tooltip: 'امسح',
                    onPressed: () {
                      ctrl.clear();
                      setState(() => q = '');
                    },
                    icon: const Icon(Icons.close),
                  ),
          ),
        ),
      ),
      body: q.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text('اكتب كلمة، زي «الكثافة» أو «photosynthesis»، وهيطلعلك كل البطاقات والملاحظات اللي فيها.',
                    textAlign: TextAlign.center, style: TextStyle(color: kMuted, height: 1.6)),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                if (cards.isEmpty && notes.isEmpty && words.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Text('مفيش نتايج', textAlign: TextAlign.center, style: TextStyle(color: kMuted)),
                  ),
                if (cards.isNotEmpty) ...[
                  Text('البطاقات (${cards.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  for (final c in cards)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Box(
                        padding: const EdgeInsets.all(14),
                        onTap: () => _showCard(c),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(store.subject(c.subjectId).name,
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: store.subject(c.subjectId).c)),
                            if (c.front.isNotEmpty) Text(c.front, style: const TextStyle(fontWeight: FontWeight.w800)),
                            if (c.back.isNotEmpty)
                              Text(c.back, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kMuted)),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                ],
                if (words.isNotEmpty) ...[
                  Text('الكلمات (${words.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  for (final (s, r) in words)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Box(
                        padding: const EdgeInsets.all(14),
                        onTap: () => Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => VocabScreen(subject: s))),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(s.name, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: s.c)),
                            Text(
                              [
                                for (var i = 0; i < r.length; i++)
                                  if (r[i].isNotEmpty) '${vocabColumns(s).length > i ? vocabColumns(s)[i] : i == 2 ? 'المرادف' : 'المضاد'}: ${r[i]}',
                              ].join('  ·  '),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                ],
                if (notes.isNotEmpty) ...[
                  Text('الملاحظات (${notes.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  for (final (s, page, text) in notes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Box(
                        padding: const EdgeInsets.all(14),
                        onTap: s.pdfPath == null
                            ? null
                            : () => Navigator.of(context)
                                .push(MaterialPageRoute(builder: (_) => BookScreen(subject: s, page: page))),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('${s.name} · صفحة $page',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: s.c)),
                            Text(text),
                          ],
                        ),
                      ),
                    ),
                ],
              ],
            ),
    );
  }

  void _showCard(Flashcard c) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (c.front.isNotEmpty) Text(c.front, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              if (c.frontInk.isNotEmpty) ...[const SizedBox(height: 8), InkView(c.frontInk)],
              if (c.frontImage != null) ...[const SizedBox(height: 8), PhotoView(c.frontImage!)],
              const Divider(height: 24),
              if (c.back.isNotEmpty) Text(c.back, style: const TextStyle(fontSize: 16, height: 1.6)),
              if (c.backInk.isNotEmpty) ...[const SizedBox(height: 8), InkView(c.backInk)],
              if (c.backImage != null) ...[const SizedBox(height: 8), PhotoView(c.backImage!)],
              if (c.grade >= 0 && c.grade < 3)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text('آخر تقييم: ${gradeLabels[c.grade]}',
                      style: TextStyle(color: gradeColors[c.grade], fontWeight: FontWeight.w700)),
                ),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('تمام'))],
      ),
    );
  }
}
