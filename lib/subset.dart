import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import 'package:path_provider/path_provider.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart' as sf;

/// بيعمل ملف PDF مؤقت فيه صفحات الجلسة بس، عشان الطالب يشوف المطلوب منه وبس.
/// بيرجع مسار الملف، أو null لو حصلت مشكلة (ساعتها بنفتح الكتاب كله).
Future<String?> buildSubsetPdf(String path, List<int> pages) async {
  if (pages.isEmpty) return null;
  try {
    final tmp = await getTemporaryDirectory();
    final name = path.split('/').last.replaceAll('.pdf', '');
    final out = '${tmp.path}/subset_${name}_${pages.first}_${pages.last}_${pages.length}.pdf';
    if (File(out).existsSync()) return out;
    final ok = await Isolate.run(() => _buildSync(path, pages, out));
    return ok ? out : null;
  } catch (_) {
    return null;
  }
}

bool _buildSync(String path, List<int> pages, String out) {
  final src = sf.PdfDocument(inputBytes: File(path).readAsBytesSync());
  final dst = sf.PdfDocument();
  try {
    dst.pageSettings.margins.all = 0;
    var added = 0;
    for (final p in pages) {
      if (p < 1 || p > src.pages.count) continue;
      final sp = src.pages[p - 1];
      final size = sp.size;
      final section = dst.sections!.add();
      section.pageSettings.size = size;
      section.pageSettings.margins.all = 0;
      final np = section.pages.add();
      np.graphics.drawPdfTemplate(sp.createTemplate(), Offset.zero, Size(size.width, size.height));
      added++;
    }
    if (added == 0) return false;
    File(out).writeAsBytesSync(dst.saveSync());
    return true;
  } finally {
    dst.dispose();
    src.dispose();
  }
}
