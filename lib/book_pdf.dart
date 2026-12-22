import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

import 'page_bar.dart';
import 'theme.dart';

const _gap = 10.0; // المسافة اللي المكتبة بتسيبها فوق كل صفحة

Rect? pdfPageRect(PdfControllerPinch c, int page) {
  try {
    return c.getPageRect(page);
  } catch (_) {
    return null; // الملف لسه بيفتح
  }
}

/// بيفتح على أول صفحة معينة بالظبط.
/// `jumpToPage` في المكتبة بتروح للصفحة اللي بعدها، وحسابها بيغلط لو مقاسات الصفحات مختلفة.
bool pdfShowPage(PdfControllerPinch c, int page, {double viewHeight = 0, int count = 0}) {
  final rect = pdfPageRect(c, page);
  if (rect == null) return false;
  var y = max(0.0, rect.top - _gap);
  final last = count > 0 ? pdfPageRect(c, count) : null;
  if (last != null) y = min(y, max(0.0, last.bottom + _gap - viewHeight));
  final now = c.value;
  if (now.entry(0, 0) == 1 && now.entry(0, 3) == 0 && (now.entry(1, 3) + y).abs() < 0.5) return true;
  c.value = Matrix4.identity()..setEntry(1, 3, -y);
  return true;
}

/// مكان النقطة (y) بعد ما مقاس الصفحة ومكانها اتغيروا، عشان يفضل واقف عند نفس السطر.
double keepSpot(double y, Rect before, Rect after) =>
    after.top + (y - before.top) / before.height * after.height;

/// عارض كتاب بشريط على الجنب: يسحبه لتحت والصفحات تنزل معاه، ويرجع لمكانه بدوسة.
class BookPdf extends StatefulWidget {
  final String path;
  final int initialPage;

  /// الصفحة اللي قدامه، ومكانه الحقيقي (اللي نط منه لو بيبص بس على صفحة تانية).
  final void Function(int page, int place)? onPage;
  const BookPdf({super.key, required this.path, required this.initialPage, this.onPage});

  @override
  State<BookPdf> createState() => BookPdfState();
}

class BookPdfState extends State<BookPdf> {
  late final PdfControllerPinch controller = PdfControllerPinch(
    document: PdfDocument.openFile(widget.path),
    initialPage: widget.initialPage < 1 ? 1 : widget.initialPage,
  );
  late int page = widget.initialPage < 1 ? 1 : widget.initialPage;
  int count = 0;
  int? back; // المكان اللي نط منه
  Size _view = Size.zero;

  // الصفحات بتاخد مقاسها الحقيقي وهي بتفتح، فالمكان بيتحرك. بنثبّته هنا.
  Timer? _timer;
  int? _hold;
  DateTime _holdUntil = DateTime(0);
  int _anchor = 1;
  Rect? _anchorRect;
  bool _busy = false;

  double? _drag; // مكان الشريط (من 0 لـ 1) وهو بيسحبه

  @override
  void initState() {
    super.initState();
    controller.addListener(_onMove);
    _timer = Timer.periodic(const Duration(milliseconds: 80), (_) => _tick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    controller.removeListener(_onMove);
    controller.dispose();
    super.dispose();
  }

  double get _zoom => controller.value.entry(0, 0);
  double get _top => -controller.value.entry(1, 3) / _zoom;

  /// أقصى نزول ممكن في الكتاب.
  double get _range {
    final last = count > 0 ? pdfPageRect(controller, count) : null;
    return last == null ? 0 : max(0.0, last.bottom + _gap - _view.height / _zoom);
  }

  void _report() => widget.onPage?.call(page, back ?? page);

  void _setTop(double y) {
    final z = _zoom;
    _busy = true;
    controller.value = controller.value.clone()..setEntry(1, 3, -y.clamp(0.0, max(0.0, _range)) * z);
    _busy = false;
  }

  void _place(int p) {
    _busy = true;
    pdfShowPage(controller, p, viewHeight: _view.height, count: count);
    _busy = false;
  }

  void _holdAt(int p) {
    _hold = p;
    _holdUntil = DateTime.now().add(const Duration(milliseconds: 800));
    _place(p);
  }

  void _tick() {
    if (!mounted || count == 0 || pdfPageRect(controller, 1) == null) return;
    final h = _hold;
    if (h != null) {
      _place(h);
      if (DateTime.now().isAfter(_holdUntil)) {
        _hold = null;
        _settle();
      }
      return;
    }
    if (_drag == null) _keep();
  }

  /// لو الصفحة اتغير مقاسها أو مكانها، بيرجّعه لنفس السطر.
  void _keep() {
    final before = _anchorRect;
    final after = pdfPageRect(controller, _anchor);
    if (before == null || after == null || before == after) return;
    final y = keepSpot(_top, before, after);
    _anchorRect = after;
    _setTop(y);
  }

  void _onMove() {
    if (_busy || !mounted || count == 0 || _hold != null) return;
    if (_drag == null) _keep();
    _settle();
  }

  /// بيعرف هو واقف في صفحة كام.
  void _settle() {
    final y = _top + _view.height * 0.35 / _zoom;
    var p = 1;
    Rect? rect;
    for (; p <= count; p++) {
      rect = pdfPageRect(controller, p);
      if (rect == null) return;
      if (rect.bottom + _gap >= y || p == count) break;
    }
    _anchor = p;
    _anchorRect = rect;
    if (p == page) return;
    setState(() {
      page = p;
      if (_drag == null && back == p) back = null;
    });
    _report();
  }

  void goTo(int p) {
    if (p == page || p < 1 || (count > 0 && p > count)) return;
    setState(() {
      back ??= page;
      page = p;
      if (back == p) back = null;
    });
    _holdAt(p);
    _report();
  }

  void _goBack() {
    final b = back;
    if (b == null) return;
    setState(() {
      back = null;
      page = b;
    });
    _holdAt(b);
    _report();
  }

  void _stay() {
    setState(() => back = null);
    _report();
  }

  void _dragStart() {
    _hold = null;
    setState(() {
      back ??= page;
      _drag = _fraction;
    });
  }

  void _dragBy(double dy, double track) {
    final d = _drag;
    if (d == null || track <= 0) return;
    setState(() => _drag = (d + dy / track).clamp(0.0, 1.0));
    _setTop(_drag! * _range);
    _settle();
  }

  void _dragEnd() {
    if (_drag == null) return;
    setState(() {
      _drag = null;
      if (back == page) back = null;
    });
    _settle();
    _report();
  }

  double get _fraction {
    final r = _range;
    return r <= 0 ? 0 : (_top / r).clamp(0.0, 1.0);
  }

  Future<void> _ask() async {
    final p = await askPage(context, count);
    if (p != null && mounted) goTo(p);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        _view = box.biggest;
        return Stack(
          children: [
            Positioned.fill(
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: PdfViewPinch(
                  controller: controller,
                  onInteractionStart: (_) {
                    if (_hold == null) return;
                    _hold = null;
                    _settle();
                  },
                  onDocumentLoaded: (d) {
                    if (!mounted) return;
                    setState(() {
                      count = d.pagesCount;
                      page = page.clamp(1, max(1, count));
                    });
                    _holdAt(page);
                  },
                ),
              ),
            ),
            if (count > 1) _sideBar(box.maxHeight),
            if (back != null && _drag == null) _backBar(),
          ],
        );
      },
    );
  }

  static const _thumb = 64.0;

  Widget _sideBar(double height) {
    final track = max(0.0, height - _thumb - 16);
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => Positioned(
        right: 0,
        top: 8 + (_drag ?? _fraction) * track,
        height: _thumb,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_drag != null)
                Container(
                  margin: const EdgeInsets.only(right: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(color: kPrimary, borderRadius: BorderRadius.circular(14)),
                  child: Text('صفحة $page من $count',
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _ask,
                onVerticalDragStart: (_) => _dragStart(),
                onVerticalDragUpdate: (d) => _dragBy(d.delta.dy, track),
                onVerticalDragEnd: (_) => _dragEnd(),
                onVerticalDragCancel: _dragEnd,
                child: Container(
                  width: 44,
                  height: _thumb,
                  decoration: const BoxDecoration(
                    color: kPrimary,
                    borderRadius: BorderRadius.horizontal(left: Radius.circular(16)),
                    boxShadow: [BoxShadow(color: Color(0x40000000), blurRadius: 6, offset: Offset(0, 2))],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.keyboard_arrow_up, color: Colors.white70, size: 16),
                      Text('$page',
                          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
                      const Icon(Icons.keyboard_arrow_down, color: Colors.white70, size: 16),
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

  Widget _backBar() => Positioned(
        left: 12,
        right: 56,
        bottom: 12,
        child: Material(
          color: Colors.white,
          elevation: 4,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _goBack,
                    icon: const Icon(Icons.undo),
                    label: Text('ارجع لمكاني: $back'),
                  ),
                ),
                TextButton(onPressed: _stay, child: const Text('هكمّل هنا')),
              ],
            ),
          ),
        ),
      );
}

/// صفحة واحدة من ملف «أسئلة بالحل». الصفحة طويلة، فبتتعرض حتت تحت بعض.
class SolvedPage extends StatefulWidget {
  final String path;
  final int page;
  const SolvedPage({super.key, required this.path, required this.page});

  @override
  State<SolvedPage> createState() => _SolvedPageState();
}

class _SolvedPageState extends State<SolvedPage> {
  static const _width = 1240, _strip = 2000;
  final List<Uint8List> _parts = [];
  int _height = 0;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    PdfDocument? doc;
    PdfPage? p;
    try {
      doc = await PdfDocument.openFile(widget.path);
      p = await doc.getPage(widget.page);
      final h = (_width * p.height / p.width).floor();
      if (!mounted) return;
      setState(() => _height = h);
      for (var y = 0; y < h; y += _strip) {
        final img = await p.render(
          width: _width.toDouble(),
          height: h.toDouble(),
          format: PdfPageImageFormat.jpeg,
          backgroundColor: '#FFFFFF',
          cropRect: Rect.fromLTWH(0, y.toDouble(), _width.toDouble(), min(_strip, h - y).toDouble()),
          quality: 88,
        );
        if (!mounted) return;
        if (img == null) throw StateError('render');
        setState(() => _parts.add(img.bytes));
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      try {
        await p?.close();
        await doc?.close();
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_failed && _parts.isEmpty) {
      return const Center(child: Text('مقدرتش أفتح الصفحة. ارفع ملف الحل تاني من صفحة المادة.'));
    }
    if (_height == 0 || _parts.isEmpty) return const Center(child: CircularProgressIndicator());
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final total = w * _height / _width;
        return InteractiveViewer(
          constrained: false,
          minScale: 1,
          maxScale: 5,
          child: SizedBox(
            width: w,
            height: max(total, box.maxHeight),
            child: Column(
              children: [
                for (var i = 0; i < _parts.length; i++)
                  Image.memory(
                    _parts[i],
                    width: w,
                    height: w * min(_strip, _height - i * _strip) / _width,
                    fit: BoxFit.fill,
                    gaplessPlayback: true,
                  ),
                if (_parts.length * _strip < _height && !_failed)
                  const Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()),
              ],
            ),
          ),
        );
      },
    );
  }
}
