import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'screens/annotate_screen.dart' show Stroke;
import 'theme.dart';

/// مقاس لوحة الرسم في البطاقات (عرض ÷ طول).
const inkAspect = 4 / 3;

List<Stroke> inkFromJson(List<dynamic> raw) {
  try {
    return raw.map((e) => Stroke.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  } catch (_) {
    return [];
  }
}

List<dynamic> inkToJson(List<Stroke> s) => s.map((e) => e.toJson()).toList();

class InkPainter extends CustomPainter {
  final List<Stroke> strokes;
  final List<Offset>? current;
  final int currentColor;
  InkPainter(this.strokes, {this.current, this.currentColor = 0xFF0F1B2D});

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
    if (c != null && c.isNotEmpty) _draw(canvas, size, c, currentColor, 0.006);
  }

  @override
  bool shouldRepaint(covariant InkPainter old) => true;
}

/// عرض رسمة محفوظة (للبطاقات).
class InkView extends StatelessWidget {
  final List<dynamic> ink;
  const InkView(this.ink, {super.key});

  @override
  Widget build(BuildContext context) {
    final strokes = inkFromJson(ink);
    return AspectRatio(
      aspectRatio: inkAspect,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: kLine),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: CustomPaint(painter: InkPainter(strokes)),
        ),
      ),
    );
  }
}

/// شاشة رسم: معادلات أو دايرة كهربية أو أي رسمة. بترجع الخطوط لما يدوس «تم».
class DrawPadScreen extends StatefulWidget {
  final String title;
  final List<dynamic> initial;
  const DrawPadScreen({super.key, required this.title, this.initial = const []});

  static Future<List<dynamic>?> open(BuildContext context, String title, List<dynamic> initial) {
    return Navigator.of(context).push<List<dynamic>>(
      MaterialPageRoute(builder: (_) => DrawPadScreen(title: title, initial: initial)),
    );
  }

  @override
  State<DrawPadScreen> createState() => _DrawPadScreenState();
}

class _DrawPadScreenState extends State<DrawPadScreen> {
  static const colors = [0xFF0F1B2D, 0xFF1D4ED8, 0xFFDC2626, 0xFF15803D];

  late final List<Stroke> strokes = inkFromJson(widget.initial);
  List<Offset>? current;
  int color = colors.first;
  bool eraser = false;
  bool _erasing = false;
  int? _pointer;
  bool _penSeen = false;
  final Set<int> _touches = {};

  bool _penButton(PointerEvent e) =>
      e.kind == PointerDeviceKind.invertedStylus ||
      (e.kind == PointerDeviceKind.stylus && (e.buttons & (kPrimaryStylusButton | kSecondaryStylusButton)) != 0);

  bool _isPen(PointerEvent e) => e.kind == PointerDeviceKind.stylus || e.kind == PointerDeviceKind.invertedStylus;

  void _eraseAt(Offset n) {
    final before = strokes.length;
    strokes.removeWhere((s) => s.pts.any((q) => (q - n).distance < 0.035));
    if (strokes.length != before) setState(() {});
  }

  void _commit() {
    final c = current;
    if (c != null && c.length >= 2) strokes.add(Stroke(color, 0.006, c));
    setState(() => current = null);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'تراجع',
            onPressed: strokes.isEmpty ? null : () => setState(() => strokes.removeLast()),
            icon: const Icon(Icons.undo),
          ),
          IconButton(
            tooltip: 'امسح الكل',
            onPressed: strokes.isEmpty ? null : () => setState(() => strokes.clear()),
            icon: const Icon(Icons.delete_outline),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, inkToJson(strokes)),
            child: const Text('تم', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: AspectRatio(
              aspectRatio: inkAspect,
              child: LayoutBuilder(
                builder: (context, cons) {
                  Offset norm(Offset p) => Offset(
                        (p.dx / cons.maxWidth).clamp(0.0, 1.0),
                        (p.dy / cons.maxHeight).clamp(0.0, 1.0),
                      );
                  return Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: kLine),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Listener(
                        behavior: HitTestBehavior.opaque,
                        onPointerDown: (e) {
                          final pen = _isPen(e);
                          if (pen) _penSeen = true;
                          if (!pen) {
                            _touches.add(e.pointer);
                            // كف الإيد أو صباع تاني: ما يرسمش
                            if (_penSeen || _touches.length > 1 || _pointer != null) {
                              if (_touches.length > 1 && _pointer != null && !_isPenPointer) {
                                _pointer = null;
                                setState(() => current = null);
                              }
                              return;
                            }
                          }
                          _pointer = e.pointer;
                          _isPenPointer = pen;
                          _erasing = eraser || _penButton(e);
                          if (_erasing) {
                            _eraseAt(norm(e.localPosition));
                          } else {
                            setState(() => current = [norm(e.localPosition)]);
                          }
                        },
                        onPointerMove: (e) {
                          if (e.pointer != _pointer) return;
                          if (!_erasing && _penButton(e)) {
                            _commit();
                            _erasing = true;
                          } else if (_erasing && !eraser && _isPen(e) && !_penButton(e)) {
                            _erasing = false;
                            current = [];
                          }
                          final n = norm(e.localPosition);
                          if (_erasing) {
                            _eraseAt(n);
                          } else {
                            setState(() => (current ??= []).add(n));
                          }
                        },
                        onPointerUp: (e) {
                          _touches.remove(e.pointer);
                          if (e.pointer != _pointer) return;
                          _pointer = null;
                          if (!_erasing) _commit();
                          _erasing = false;
                        },
                        onPointerCancel: (e) {
                          _touches.remove(e.pointer);
                          if (e.pointer != _pointer) return;
                          _pointer = null;
                          setState(() => current = null);
                        },
                        child: CustomPaint(
                          painter: InkPainter(strokes, current: current, currentColor: color),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          height: 64,
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              IconButton(
                tooltip: 'أستيكة',
                color: eraser ? kDanger : kMuted,
                onPressed: () => setState(() => eraser = !eraser),
                icon: const Icon(Icons.auto_fix_normal),
              ),
              const Spacer(),
              for (final c in colors)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => setState(() {
                      color = c;
                      eraser = false;
                    }),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: Color(c),
                        shape: BoxShape.circle,
                        border: Border.all(color: color == c && !eraser ? kPrimary : Colors.white, width: 3),
                        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 2)],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  bool _isPenPointer = false;
}
