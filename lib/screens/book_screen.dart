import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

import '../main.dart';
import '../models.dart';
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

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: PdfViewPinch(controller: controller),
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
  Set<int> solved = {};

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

  @override
  void dispose() {
    store.setQPage(widget.subject, page);
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _solve(page),
        icon: Icon(solved.contains(page) ? Icons.visibility : Icons.edit),
        label: Text(solved.contains(page) ? 'شوف حلك وعدّله' : 'اكتب حلك'),
      ),
      appBar: AppBar(
        title: Text('أسئلة ${widget.subject.name}'),
        actions: [
          IconButton(
            tooltip: 'الصفحات اللي حليتها',
            onPressed: _showSolved,
            icon: Badge(
              isLabelVisible: solved.isNotEmpty,
              label: Text('${solved.length}'),
              child: const Icon(Icons.fact_check_outlined),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Center(child: Text('صفحة $page', style: const TextStyle(fontWeight: FontWeight.w700))),
          ),
        ],
      ),
      body: Directionality(
        textDirection: TextDirection.ltr,
        child: PdfViewPinch(
          controller: controller,
          onPageChanged: (p) => setState(() => page = p),
        ),
      ),
    );
  }
}
