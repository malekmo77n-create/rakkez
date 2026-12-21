import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_tesseract_ocr/flutter_tesseract_ocr.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart' as px;
import 'package:syncfusion_flutter_pdf/pdf.dart' as sf;

/// بيقرا صفحة من الكتاب بصوت عالي.
/// لو الصفحة فيها كلام مكتوب بياخده على طول، ولو صورة متصورة
/// بيقرا الصورة بـ OCR (عربي وإنجليزي) من غير نت، وبيحفظ النتيجة عشان المرة الجاية.
class PageReader {
  final String path;
  final String cacheKey;
  final void Function(bool speaking) onState;
  final ValueNotifier<bool> loading = ValueNotifier(false);
  final FlutterTts _tts = FlutterTts();
  sf.PdfDocument? _doc;
  bool _stopped = false;

  PageReader(this.path, this.cacheKey, this.onState);

  int _letters(String t) => t.replaceAll(RegExp(r'\s'), '').length;

  Future<String> _embeddedText(int page) async {
    try {
      _doc ??= sf.PdfDocument(inputBytes: await File(path).readAsBytes());
      final i = page - 1;
      if (i < 0 || i >= _doc!.pages.count) return '';
      return sf.PdfTextExtractor(_doc!).extractText(startPageIndex: i, endPageIndex: i).trim();
    } catch (_) {
      return '';
    }
  }

  Future<File> _cacheFile(int page) async {
    final dir = await getApplicationDocumentsDirectory();
    final d = Directory('${dir.path}/ocr');
    if (!d.existsSync()) d.createSync(recursive: true);
    return File('${d.path}/${cacheKey}_$page.txt');
  }

  Future<String> _ocrText(int page) async {
    final cache = await _cacheFile(page);
    if (cache.existsSync()) return cache.readAsStringSync();

    // نحوّل الصفحة لصورة بجودة عالية
    final doc = await px.PdfDocument.openFile(path);
    String text = '';
    try {
      final p = await doc.getPage(page);
      final img = await p.render(
        width: p.width * 2.5,
        height: p.height * 2.5,
        format: px.PdfPageImageFormat.png,
        backgroundColor: '#FFFFFF',
      );
      await p.close();
      if (img == null) return '';
      final tmp = await getTemporaryDirectory();
      final imgFile = File('${tmp.path}/ocr_page.png');
      await imgFile.writeAsBytes(img.bytes);
      text = await FlutterTesseractOcr.extractText(
        imgFile.path,
        language: 'ara+eng',
        args: {'psm': '3', 'preserve_interword_spaces': '1'},
      );
    } finally {
      await doc.close();
    }
    text = text.trim();
    if (_letters(text) >= 3) await cache.writeAsString(text);
    return text;
  }

  Future<String> pageText(int page) async {
    final embedded = await _embeddedText(page);
    if (_letters(embedded) >= 20) return embedded;
    return _ocrText(page);
  }

  /// بيرجع رسالة خطأ لو مقدرش يقرا، أو null لو قرا.
  Future<String?> speak(int page, double rate) async {
    String text;
    loading.value = true;
    try {
      text = await pageText(page);
    } catch (e) {
      return 'مقدرتش أقرا الصفحة: $e';
    } finally {
      loading.value = false;
    }
    if (_letters(text) < 3) return 'مش لاقي كلام في الصفحة دي.';

    final arabic = RegExp(r'[\u0600-\u06FF]').allMatches(text).length >
        RegExp(r'[A-Za-z]').allMatches(text).length;
    final lang = arabic ? 'ar' : 'en-US';
    try {
      final ok = await _tts.isLanguageAvailable(lang);
      if (ok == false && arabic) {
        return 'الموبايل مفيهوش صوت عربي. نزّله من: الإعدادات ← تحويل النص إلى كلام ← محرك Google ← اللغة العربية.';
      }
      await _tts.setLanguage(lang);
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
    return null;
  }

  List<String> _split(String text) {
    const maxLen = 3000;
    final parts = <String>[];
    var rest = text;
    while (rest.length > maxLen) {
      var cut = rest.lastIndexOf(RegExp(r'[.!?؟\n]'), maxLen);
      if (cut < maxLen ~/ 2) cut = maxLen;
      final piece = rest.substring(0, cut + 1 > rest.length ? rest.length : cut + 1);
      parts.add(piece);
      rest = rest.substring(piece.length);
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
    loading.dispose();
  }
}
