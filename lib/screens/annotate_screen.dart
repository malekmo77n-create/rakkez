import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';

import '../models.dart';
import '../theme.dart';

/// خط مرسوم على الصفحة. النقط محفوظة كنسبة من عرض وطول الصفحة (من 0 لـ 1).
class Stroke {
  final int color;
  final double width;
  final List<Offset> pts;
  Stroke(this.color, this.width, this.pts);

  Map<String, dynamic> toJson() => {
        'c': color,
        'w': width,
        'p': [for (final o in pts) ...[double.parse(o.dx.toStringAsFixed(4)), double.parse(o.dy.toStringAsFixed(4))]],
      };

  factory Stroke.fromJson(Map<String, dynamic> j) {
    final p = (j['p'] as List).map((e) => (e as num).toDouble()).toList();
    return Stroke(j['c'], (j['w'] as num).toDouble(), [for (var i = 0; i + 1 < p.length; i += 2) Offset(p[i], p[i + 1])]);
  }
}

/// حفظ الحلول: ملف لكل كتاب أسئلة، فيه الخطوط بتاعة كل صفحة.
class Annotations {
  static Future<File> _file(String pdfPath) async {
    final dir = await getApplicationDocumentsDirectory();
    final d = Directory('${dir.path}/answers');
    if (!d.existsSync()) d.createSync(recursive: true);
    return File('${d.path}/${pdfPath.split('/').last}.json');
  }

  static Future<Map<int, List<Stroke>>> load(String pdfPath) async {
    try {
      final f = await _file(pdfPath);
      if (!f.existsSync()) return {};
      final j = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      return j.map((k, v) => MapEntry(int.parse(k), (v as List).map((e) => Stroke.fromJson(e)).toList()));
    } catch (_) {
      return {};
    }
  }

  static Future<void> save(String pdfPath, Map<int, List<Stroke>> data) async {
    final f = await _file(pdfPath);
    final clean = {for (final e in data.entries) if (e.value.isNotEmpty) '${e.key}': e.value.map((s) => s.toJson()).toList()};
    await f.writeAsString(jsonEncode(clean));
  }
}

/// شاشة الحل: بيكتب بإيده على صفحة الأسئلة، والحل بيتحفظ.
class AnnotateScreen extends StatefulWidget {
  final Subject subject;
  final int page;
  const AnnotateScreen({super.key, required this.subject, required this.page});

  @override
  State<AnnotateScreen> createState() => _AnnotateScreenState();
}

class _AnnotateScreenState extends State<AnnotateScreen> {
  static const colors = [
    (0xFF1D4ED8, 'إجابتي'),
    (0xFF15803D, 'الصح'),
    (0xFFDC2626, 'غلط'),
  ];

  late int page = widget.page;
  Map<int, List<Stroke>> data = {};
  PdfDocument? doc;
  Uint8List? image;
  double aspect = 0.7;
  bool pen = true;
  int color = colors.first.$1;
  bool eraser = false;
  List<Offset>? current;
  bool dirty = false;

  String get path => widget.subject.qPdfPath!;
  int get pageCount => widget.subject.qPageCount;
  List<Stroke> get strokes => data.putIfAbsent(page, () => []);

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    data = await Annotations.load(path);
    try {
      doc = await PdfDocument.openFile(path);
    } catch (_) {
      if (mounted) setState(() => error = 'مقدرتش أفتح كتاب الأسئلة');
      return;
    }
    await _render();
  }

  String? error;

  Future<void> _render() async {
    final d = doc;
    if (d == null) return;
    setState(() {
      image = null;
      error = null;
    });
    try {
      final p = await d.getPage(page);
      final scale = (2200 / p.width).clamp(1.0, 3.0);
      final img = await p.render(
        width: p.width * scale,
        height: p.height * scale,
        format: PdfPageImageFormat.jpeg,
        backgroundColor: '#FFFFFF',
        quality: 90,
      );
      final a = p.width / p.height;
      await p.close();
      if (!mounted) return;
      setState(() {
        image = img?.bytes;
        aspect = a;
        if (img == null) error = 'مقدرتش أعرض الصفحة دي';
      });
    } catch (e) {
      if (mounted) setState(() => error = 'مقدرتش أعرض الصفحة دي');
    }
  }

  Future<void> _save() async {
    if (!dirty) return;
    dirty = false;
    await Annotations.save(path, data);
  }

  @override
  void dispose() {
    _save();
    doc?.close();
    super.dispose();
  }

  Future<void> _go(int p) async {
    if (p < 1 || (pageCount > 0 && p > pageCount)) return;
    await _save();
    setState(() => page = p);
    await _render();
  }

  void _eraseAt(Offset n) {
    const r = 0.03;
    final before = strokes.length;
    strokes.removeWhere((s) => s.pts.any((q) => (q - n).distance < r));
    if (strokes.length != before) {
      dirty = true;
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final has = (data[page] ?? []).isNotEmpty;
    return Scaffold(
      backgroundColor: const Color(0xFFE9EDF3),
      appBar: AppBar(
        title: Text('حل صفحة $page'),
        actions: [
          IconButton(
            tooltip: 'تراجع',
            onPressed: strokes.isEmpty
                ? null
                : () => setState(() {
                      strokes.removeLast();
                      dirty = true;
                    }),
            icon: const Icon(Icons.undo),
          ),
          IconButton(
            tooltip: 'امسح الحل كله',
            onPressed: !has
                ? null
                : () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: const Text('تمسح الحل اللي على الصفحة دي؟'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لأ')),
                          TextButton(
                            onPressed: () => Navigator.pop(c, true),
                            child: const Text('امسح', style: TextStyle(color: kDanger)),
                          ),
                        ],
                      ),
                    );
                    if (ok == true) {
                      setState(() {
                        strokes.clear();
                        dirty = true;
                      });
                    }
                  },
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: image == null
          ? Center(child: error != null ? Text(error!, style: const TextStyle(color: kMuted)) : const CircularProgressIndicator())
          : InteractiveViewer(
              panEnabled: !pen,
              scaleEnabled: !pen,
              minScale: 1,
              maxScale: 5,
              child: Center(
                child: AspectRatio(
                  aspectRatio: aspect,
                  child: LayoutBuilder(
                    builder: (context, cons) {
                      final size = Size(cons.maxWidth, cons.maxHeight);
                      Offset norm(Offset o) => Offset(o.dx / size.width, o.dy / size.height);
                      return GestureDetector(
                        onPanStart: !pen
                            ? null
                            : (d) {
                                if (eraser) {
                                  _eraseAt(norm(d.localPosition));
                                } else {
                                  setState(() => current = [norm(d.localPosition)]);
                                }
                              },
                        onPanUpdate: !pen
                            ? null
                            : (d) {
                                if (eraser) {
                                  _eraseAt(norm(d.localPosition));
                                } else {
                                  setState(() => current?.add(norm(d.localPosition)));
                                }
                              },
                        onPanEnd: !pen
                            ? null
                            : (_) {
                                final c = current;
                                if (c != null && c.isNotEmpty) {
                                  strokes.add(Stroke(color, 0.0035, c));
                                  dirty = true;
                                }
                                setState(() => current = null);
                                _save();
                              },
                        child: Stack(
                          children: [
                            Positioned.fill(child: Image.memory(image!, fit: BoxFit.fill, gaplessPlayback: true)),
                            Positioned.fill(
                              child: CustomPaint(
                                painter: _StrokePainter(strokes, current, color),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
      bottomNavigationBar: SafeArea(
        child: Container(
          height: 68,
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          child: Row(
            children: [
              IconButton(
                tooltip: 'الصفحة اللي قبلها',
                onPressed: page > 1 ? () => _go(page - 1) : null,
                icon: const Icon(Icons.chevron_right),
              ),
              IconButton(
                tooltip: 'الصفحة اللي بعدها',
                onPressed: pageCount == 0 || page < pageCount ? () => _go(page + 1) : null,
                icon: const Icon(Icons.chevron_left),
              ),
              const SizedBox(width: 12),
              IconButton(
                tooltip: pen ? 'تحريك وتكبير' : 'قلم',
                onPressed: () => setState(() => pen = !pen),
                icon: Icon(pen ? Icons.pan_tool_outlined : Icons.edit),
              ),
              IconButton(
                tooltip: 'أستيكة',
                isSelected: eraser,
                color: eraser ? kDanger : null,
                onPressed: () => setState(() {
                  eraser = !eraser;
                  pen = true;
                }),
                icon: const Icon(Icons.auto_fix_normal),
              ),
              const Spacer(),
              for (final (c, label) in colors)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => setState(() {
                      color = c;
                      eraser = false;
                      pen = true;
                    }),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: Color(c),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: color == c && !eraser ? kInk : Colors.transparent,
                              width: 3,
                            ),
                          ),
                        ),
                        Text(label, style: const TextStyle(fontSize: 10, color: kMuted)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StrokePainter extends CustomPainter {
  final List<Stroke> strokes;
  final List<Offset>? current;
  final int color;
  _StrokePainter(this.strokes, this.current, this.color);

  void _draw(Canvas canvas, Size size, List<Offset> pts, int c, double w) {
    final paint = Paint()
      ..color = Color(c)
      ..strokeWidth = w * size.width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    if (pts.length == 1) {
      canvas.drawCircle(Offset(pts.first.dx * size.width, pts.first.dy * size.height), paint.strokeWidth / 2,
          paint..style = PaintingStyle.fill);
      return;
    }
    final path = Path()..moveTo(pts.first.dx * size.width, pts.first.dy * size.height);
    for (final p in pts.skip(1)) {
      path.lineTo(p.dx * size.width, p.dy * size.height);
    }
    canvas.drawPath(path, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in strokes) {
      _draw(canvas, size, s.pts, s.color, s.width);
    }
    final c = current;
    if (c != null && c.isNotEmpty) _draw(canvas, size, c, color, 0.0035);
  }

  @override
  bool shouldRepaint(covariant _StrokePainter old) => true;
}
