import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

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
