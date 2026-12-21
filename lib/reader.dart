import 'dart:io';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart' as sf;

/// بيقرا صفحة من الكتاب بصوت عالي.
/// بيطلع النص من الـ PDF، فلو الصفحة صورة متصورة مش هيلاقي نص يقراه.
class PageReader {
  final String path;
  final void Function(bool speaking) onState;
  final FlutterTts _tts = FlutterTts();
  sf.PdfDocument? _doc;
  bool _stopped = false;

  PageReader(this.path, this.onState);

  Future<String> pageText(int page) async {
    _doc ??= sf.PdfDocument(inputBytes: await File(path).readAsBytes());
    final i = page - 1;
    if (i < 0 || i >= _doc!.pages.count) return '';
    return sf.PdfTextExtractor(_doc!).extractText(startPageIndex: i, endPageIndex: i).trim();
  }

  /// بيرجع false لو الصفحة مفيهاش نص يتقري.
  Future<bool> speak(int page, double rate) async {
    String text;
    try {
      text = await pageText(page);
    } catch (_) {
      return false;
    }
    if (text.replaceAll(RegExp(r'\s'), '').length < 3) return false;

    final arabic = RegExp(r'[\u0600-\u06FF]').hasMatch(text);
    try {
      await _tts.setLanguage(arabic ? 'ar' : 'en-US');
    } catch (_) {}
    await _tts.setSpeechRate(rate);
    await _tts.awaitSpeakCompletion(true);

    _stopped = false;
    onState(true);
    // أندرويد مش بيقرا أكتر من حوالي 4000 حرف مرة واحدة، فبنقسم النص.
    for (final part in _split(text)) {
      if (_stopped) break;
      await _tts.speak(part);
    }
    onState(false);
    return true;
  }

  List<String> _split(String text) {
    const maxLen = 3000;
    final parts = <String>[];
    var rest = text;
    while (rest.length > maxLen) {
      var cut = rest.lastIndexOf(RegExp(r'[.!?؟\n]'), maxLen);
      if (cut < maxLen ~/ 2) cut = maxLen;
      parts.add(rest.substring(0, cut + (cut < rest.length ? 1 : 0)));
      rest = rest.substring(parts.last.length);
    }
    if (rest.trim().isNotEmpty) parts.add(rest);
    return parts;
  }

  Future<void> stop() async {
    _stopped = true;
    await _tts.stop();
    onState(false);
  }

  void dispose() {
    _stopped = true;
    _tts.stop();
    _doc?.dispose();
  }
}
