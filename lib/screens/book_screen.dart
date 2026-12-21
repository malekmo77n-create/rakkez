import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

import '../main.dart';
import '../models.dart';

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

  @override
  void initState() {
    super.initState();
    page = widget.subject.qLastPage < 1 ? 1 : widget.subject.qLastPage;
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
      appBar: AppBar(
        title: Text('أسئلة ${widget.subject.name}'),
        actions: [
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
