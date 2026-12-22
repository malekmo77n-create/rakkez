import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

import '../answers.dart';
import '../main.dart';
import '../models.dart';
import '../page_bar.dart';
import '../store.dart';
import '../theme.dart';
import 'annotate_screen.dart';

/// عارض الكتاب، بيفتح على صفحة معينة.
class BookView extends StatefulWidget {
  final String path;
  final int page;
  const BookView({super.key, required this.path, required this.page});

  @override
  State<BookView> createState() => _BookViewState();
}

class _BookViewState extends State<BookView> {
  late final PdfControllerPinch controller = PdfControllerPinch(
    document: PdfDocument.openFile(widget.path),
    initialPage: widget.page < 1 ? 1 : widget.page,
  );
  late int page = widget.page < 1 ? 1 : widget.page;
  int count = 0;
  int? back;

  void _goTo(int p) {
    if (p == page) return;
    setState(() {
      back ??= page;
      page = p;
    });
    controller.jumpToPage(p);
  }

  void _goBack() {
    final b = back;
    if (b == null) return;
    setState(() {
      back = null;
      page = b;
    });
    controller.jumpToPage(b);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: PdfViewPinch(
              controller: controller,
              onDocumentLoaded: (d) {
                if (mounted) setState(() => count = d.pagesCount);
              },
              onPageChanged: (p) => setState(() {
                if (p == back && page != back) back = null;
                page = p;
              }),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: PageBar(
            page: page,
            count: count,
            back: back,
            onJump: _goTo,
            onBack: _goBack,
            onStay: () => setState(() => back = null),
          ),
        ),
      ],
    );
  }
}

class BookScreen extends StatelessWidget {
  final Subject subject;
  final int page;
  const BookScreen({super.key, required this.subject, required this.page});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(subject.pdfName ?? subject.name)),
      body: subject.pdfPath == null
          ? const Center(child: Text('مفيش كتاب مرفوع'))
          : BookView(path: subject.pdfPath!, page: page),
    );
  }
}

/// كتاب الأسئلة: بيفتح على آخر صفحة وقف عندها، وبيفتكرها لما يقفل.
class QuestionsBookScreen extends StatefulWidget {
  final Subject subject;
  const QuestionsBookScreen({super.key, required this.subject});

  @override
  State<QuestionsBookScreen> createState() => _QuestionsBookScreenState();
}

class _QuestionsBookScreenState extends State<QuestionsBookScreen> {
  late final PdfControllerPinch controller = PdfControllerPinch(
    document: PdfDocument.openFile(widget.subject.qPdfPath!),
    initialPage: widget.subject.qLastPage < 1 ? 1 : widget.subject.qLastPage,
  );
  int page = 1;
  int? back; // المكان اللي كان بيحل فيه قبل ما ينط يبص على صفحة بعيدة
  Timer? _saveTimer;
  Set<int> solved = {};

  /// بيحفظ مكانه الحقيقي: لو نط يبص بس، المكان المحفوظ يفضل اللي نط منه.
  void _savePlace() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 1), () => store.setQPage(widget.subject, back ?? page));
  }

  void _goTo(int p) {
    if (p == page) return;
    setState(() {
      back ??= page;
      page = p;
    });
    controller.jumpToPage(p);
    _savePlace();
  }

  void _goBack() {
    final b = back;
    if (b == null) return;
    setState(() {
      back = null;
      page = b;
    });
    controller.jumpToPage(b);
    _savePlace();
  }

  void _stay() {
    setState(() => back = null);
    _savePlace();
  }

  @override
  void initState() {
    super.initState();
    page = widget.subject.qLastPage < 1 ? 1 : widget.subject.qLastPage;
    _loadSolved();
  }

  Future<void> _loadSolved() async {
    final m = await Annotations.load(widget.subject.qPdfPath!);
    if (mounted) setState(() => solved = m.entries.where((e) => e.value.isNotEmpty).map((e) => e.key).toSet());
  }

  Future<void> _solve(int p) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => AnnotateScreen(subject: widget.subject, page: p)));
    await _loadSolved();
  }

  Future<void> _showSolved() async {
    final list = solved.toList()..sort();
    final p = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('الصفحات اللي حليتها', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              if (list.isEmpty)
                const Text('لسه ما حليتش على أي صفحة. افتح صفحة ودوس «اكتب حلك».',
                    style: TextStyle(color: kMuted))
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final x in list)
                      ActionChip(label: Text('صفحة $x'), onPressed: () => Navigator.pop(c, x)),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
    if (p != null) _solve(p);
  }

  /// «مش عارف أحله»: بيفتح الإجابة على طول، والشرح والحفظ أزرار جوه صفحة الإجابة.
  Future<void> _help(int p) async {
    final s = widget.subject;
    if (s.aPdfPath == null) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('ملف الإجابات مش مرفوع'),
          content: Text('افتح صفحة ${s.name}، وارفع ملف «إجابات» في خانة «ملف الإجابات». بعدها الزرار ده هيفتحلك الإجابة على طول.'),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('تمام'))],
        ),
      );
      return;
    }
    final spot = await AnswerMap.find(s, p);
    if (!mounted) return;
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => AnswersScreen(subject: s, question: p, spot: spot)));
    if (mounted) setState(() {});
  }

  Future<void> _showStuck() async {
    final s = widget.subject;
    final today = dateOnly(DateTime.now());
    final list = s.stuck.keys.toList()..sort();
    bool due(int p) => today.difference(DateTime.parse(s.stuck[p]!)).inDays >= 2;
    final p = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('صفحات وقفت فيها', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(
                  list.isEmpty
                      ? 'مفيش. لو وقفت في سؤال دوس «مش عارف أحله».'
                      : 'اللي بالأحمر عدّى عليها يومين، جرب تحلها دلوقتي.',
                  style: const TextStyle(color: kMuted)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final x in list)
                    ActionChip(
                      label: Text('صفحة $x'),
                      backgroundColor: due(x) ? const Color(0xFFFDECEA) : null,
                      onPressed: () => Navigator.pop(c, x),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (p != null && mounted) _goTo(p);
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    store.setQPage(widget.subject, back ?? page);
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PageBar(
              page: page,
              count: widget.subject.qPageCount,
              back: back,
              onJump: _goTo,
              onBack: _goBack,
              onStay: _stay,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _solve(page),
                      icon: Icon(solved.contains(page) ? Icons.visibility : Icons.edit),
                      label: Text(solved.contains(page) ? 'شوف حلك' : 'اكتب حلك'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _help(page),
                      icon: const Icon(Icons.help_outline),
                      label: const Text('مش عارف أحله'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      appBar: AppBar(
        title: Text('أسئلة ${widget.subject.name}'),
        actions: [
          IconButton(
            tooltip: 'صفحات وقفت فيها',
            onPressed: _showStuck,
            icon: Badge(
              isLabelVisible: widget.subject.stuck.isNotEmpty,
              label: Text('${widget.subject.stuck.length}'),
              child: const Icon(Icons.help_center_outlined),
            ),
          ),
          IconButton(
            tooltip: 'الصفحات اللي حليتها',
            onPressed: _showSolved,
            icon: Badge(
              isLabelVisible: solved.isNotEmpty,
              label: Text('${solved.length}'),
              child: const Icon(Icons.fact_check_outlined),
            ),
          ),
        ],
      ),
      body: Directionality(
        textDirection: TextDirection.ltr,
        child: PdfViewPinch(
          controller: controller,
          onPageChanged: (p) {
            setState(() {
              if (p == back && page != back) back = null;
              page = p;
            });
            _savePlace();
          },
        ),
      ),
    );
  }
}

/// ملف الإجابات مفتوح على إجابة الصفحة اللي واقف فيها.
class AnswersScreen extends StatefulWidget {
  final Subject subject;
  final int question;
  final AnswerSpot spot;
  const AnswersScreen({super.key, required this.subject, required this.question, required this.spot});

  @override
  State<AnswersScreen> createState() => _AnswersScreenState();
}

class _AnswersScreenState extends State<AnswersScreen> {
  String get _hint {
    final a = widget.spot.from, b = widget.spot.to;
    if (widget.spot.wrongFile) {
      return 'الملف اللي في خانة الإجابات (${widget.subject.aPdfName ?? 'من غير اسم'}) شكله مش ملف الإجابات. غيّره من صفحة المادة.';
    }
    if (a == null) return 'دوّر على رقم صفحتك في الفهرس.';
    if (a == b) return 'الإجابة في الصفحة دي. دوّر على نفس رقم السؤال.';
    return 'الإجابة في الصفحة دي أو اللي بعدها، لحد صفحة $b. دوّر على نفس رقم السؤال.';
  }

  Future<void> _toggleStuck() async {
    final on = !widget.subject.stuck.containsKey(widget.question);
    await store.setStuck(widget.subject, widget.question, on);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(on ? 'اتحفظت. حلها تاني بعد يومين من غير ما تبص.' : 'برافو عليك!')));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.subject;
    final spot = widget.spot;
    final saved = s.stuck.containsKey(widget.question);
    return Scaffold(
      appBar: AppBar(title: Text('إجابات صفحة ${widget.question}')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(
            children: [
              if (s.pdfPath != null && spot.explain != null) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => BookScreen(subject: s, page: spot.explain!))),
                    icon: const Icon(Icons.menu_book_outlined),
                    label: const Text('شرح الدرس'),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _toggleStuck,
                  icon: Icon(saved ? Icons.check_circle_outline : Icons.bookmark_add_outlined),
                  label: Text(saved ? 'عرفت أحلها' : 'أرجعلها بعدين'),
                ),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: spot.wrongFile ? const Color(0xFFFDECEA) : const Color(0xFFFFF4D6),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Text(_hint, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          Expanded(child: BookView(path: s.aPdfPath!, page: spot.from ?? 1)),
        ],
      ),
    );
  }
}
