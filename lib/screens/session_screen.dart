import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfx/pdfx.dart';

import '../main.dart';
import '../models.dart';
import '../reader.dart';
import '../subset.dart';
import '../theme.dart';
import 'book_screen.dart';

/// شاشة المذاكرة: مؤقت، الكتاب، أهداف صغيرة، تعليم الصفحات الصعبة، ملاحظات، وقراية بصوت عالي.
/// بتشتغل لجلسة من الجدول (sessionId) أو لمراجعة سريعة (reviewId).
class SessionScreen extends StatefulWidget {
  final int? sessionId;
  final String? reviewId;
  const SessionScreen({super.key, this.sessionId, this.reviewId});

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen> {
  Session? session;
  ReviewItem? reviewItem;
  late Subject subject;
  late int fromPage;
  late int toPage;
  late bool isReview;
  late int secondsLeft;
  int secondsStudied = 0;
  bool paused = false;
  bool finishing = false;
  Timer? timer;

  PdfControllerPinch? pdf;
  /// صفحات الكتاب الحقيقية اللي في ملف الجلسة (لو اتعمل ملف بصفحات الجلسة بس)
  List<int>? subsetPages;
  bool preparing = false;
  PageReader? reader;
  bool speaking = false;

  /// وضع القراية: يخفي كل حاجة حوالين الكتاب. null = تلقائي (بيشتغل لما الموبايل يتقلب بالعرض).
  bool? focusChoice;
  bool? _lastFull;

  static const chunkSize = 2;
  int chunk = 0;

  bool get hasPages => fromPage > 0 && toPage >= fromPage && studyPages.isNotEmpty;
  List<int> get studyPages => fromPage > 0 ? subject.studyPagesIn(fromPage, toPage) : const [];
  int get chunkCount => hasPages ? (studyPages.length / chunkSize).ceil() : 0;
  int get chunkFrom {
    final l = studyPages;
    if (l.isEmpty) return fromPage;
    return l[(chunk * chunkSize).clamp(0, l.length - 1).toInt()];
  }

  int get chunkTo {
    final l = studyPages;
    if (l.isEmpty) return fromPage;
    return l[(chunk * chunkSize + chunkSize - 1).clamp(0, l.length - 1).toInt()];
  }

  @override
  void initState() {
    super.initState();
    if (widget.reviewId != null) {
      reviewItem = store.reviewById(widget.reviewId!);
      final r = reviewItem!;
      subject = store.subject(r.subjectId);
      fromPage = r.fromPage;
      toPage = r.toPage;
      isReview = true;
      secondsLeft = 10 * 60;
    } else {
      session = store.sessionById(widget.sessionId!);
      final s = session!;
      subject = store.subject(s.subjectId);
      fromPage = s.fromPage;
      toPage = s.toPage;
      isReview = s.review;
      secondsLeft = s.minutes * 60;
    }

    final path = subject.pdfPath;
    if (path != null) {
      final start = hasPages ? chunkFrom : (subject.currentPage > 0 ? subject.currentPage : 1);
      if (hasPages) {
        // نفتح صفحات الجلسة بس
        preparing = true;
        final pages = studyPages;
        buildSubsetPdf(path, pages).then((sub) {
          if (!mounted) return;
          setState(() {
            preparing = false;
            if (sub != null) {
              subsetPages = pages;
              pdf = PdfControllerPinch(document: PdfDocument.openFile(sub), initialPage: 1);
            } else {
              pdf = PdfControllerPinch(document: PdfDocument.openFile(path), initialPage: start);
            }
          });
        });
      } else {
        pdf = PdfControllerPinch(document: PdfDocument.openFile(path), initialPage: start);
      }
      reader = PageReader(path, path.split('/').last.replaceAll('.pdf', ''), (v) {
        if (mounted) setState(() => speaking = v);
      });
    }

    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (paused || finishing) return;
      setState(() {
        secondsLeft--;
        secondsStudied++;
      });
      if (secondsLeft <= 0) _finish(timeUp: true);
    });
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    timer?.cancel();
    reader?.dispose();
    pdf?.dispose();
    super.dispose();
  }

  int get currentPage {
    final c = pdf;
    if (c == null) return hasPages ? chunkFrom : 0;
    try {
      final v = c.pageListenable.value;
      final sub = subsetPages;
      if (sub != null) return sub[(v - 1).clamp(0, sub.length - 1).toInt()];
      return v;
    } catch (_) {
      return chunkFrom;
    }
  }

  String get clock {
    final s = secondsLeft < 0 ? 0 : secondsLeft;
    return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  bool get isCatch => session?.catchUp ?? false;

  String get pagesText {
    if (!hasPages) return 'مذاكرة ومراجعة حرة';
    return '${isReview ? 'مراجعة ' : isCatch ? 'لحاق: ' : ''}صفحة $fromPage لـ $toPage';
  }

  void _openQuestions() {
    if (subject.qPdfPath == null) return;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => QuestionsBookScreen(subject: subject)));
  }

  int get minutesStudied {
    final m = (secondsStudied / 60).ceil();
    return m < 1 ? 1 : (m > 600 ? 600 : m);
  }

  void _jump(int page) {
    try {
      final sub = subsetPages;
      if (sub != null) {
        final i = sub.indexOf(page);
        if (i >= 0) pdf?.jumpToPage(i + 1);
      } else {
        pdf?.jumpToPage(page);
      }
    } catch (_) {}
  }

  /// يفتح الكتاب كله على الصفحة الحالية (لو حب يكمل بعد صفحات النهارده).
  void _openFullBook() {
    if (subject.pdfPath == null) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => BookScreen(subject: subject, page: currentPage > 0 ? currentPage : 1),
    ));
  }

  // ---------- الأهداف الصغيرة ----------

  Future<void> _chunkDone() async {
    final a = chunkFrom, b = chunkTo;
    final range = a == b ? 'صفحة $a' : 'صفحة $a و$b';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('غمّض عينك دقيقة'),
        content: Text('قول بصوتك أهم 3 حاجات فهمتها من $range، من غير ما تبص في الكتاب.\n\nفاكرهم؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('محتاج أعيد')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('فاكر كويس'),
          ),
        ],
      ),
    );
    if (ok == null || !mounted) return;
    if (!ok) {
      _jump(a);
      return;
    }
    if (chunk < chunkCount - 1) {
      setState(() => chunk++);
      _jump(chunkFrom);
    } else {
      setState(() => chunk = chunkCount);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('خلصت كل أجزاء الجلسة! دوس «خلصت الجلسة»')),
      );
    }
  }

  // ---------- أدوات الصفحة ----------

  Future<void> _toggleHard() async {
    final p = currentPage;
    if (p < 1) return;
    await store.toggleHardPage(subject, p);
    if (!mounted) return;
    setState(() {});
    final on = subject.hardPages.contains(p);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(on ? 'صفحة $p اتعلّمت إنها صعبة، وهتلاقيها في كشكول الصعب' : 'شيلت علامة صعبة من صفحة $p'),
    ));
  }

  Future<void> _toggleSkip() async {
    final p = currentPage;
    if (p < 1) return;
    await store.toggleSkipPage(subject, p);
    if (!mounted) return;
    setState(() {});
    final on = subject.skipPages.contains(p);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(on
          ? 'صفحة $p بقت صفحة أسئلة، ومش هتدخل في المذاكرة ولا المراجعة'
          : 'صفحة $p رجعت صفحة مذاكرة'),
    ));
  }

  Future<void> _note() async {
    final p = currentPage;
    if (p < 1) return;
    final ctrl = TextEditingController(text: subject.notes[p] ?? '');
    final text = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('ملاحظة على صفحة $p'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 5,
          minLines: 2,
          decoration: const InputDecoration(hintText: 'اكتب اللي عايز تفتكره...'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('رجوع')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(c, ctrl.text),
            child: const Text('احفظ'),
          ),
        ],
      ),
    );
    if (text == null) return;
    await store.setNote(subject, p, text);
    if (mounted) setState(() {});
  }

  Future<void> _speak() async {
    final r = reader;
    if (r == null) return;
    if (speaking) {
      await r.stop();
      return;
    }
    final err = await r.speak(currentPage, store.ttsRate);
    if (err != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err), duration: const Duration(seconds: 6)));
    }
  }

  // ---------- إنهاء الجلسة ----------

  Future<void> _finish({bool timeUp = false}) async {
    if (finishing) return;
    finishing = true;
    await reader?.stop();
    if (!mounted) return;

    if (isReview && reviewItem != null) {
      await _finishReview(timeUp);
      return;
    }

    final q = !hasPages
        ? 'خلصت اللي كنت عايز تذاكره؟'
        : isReview
            ? 'راجعت $pagesText؟'
            : 'خلصت $pagesText؟';
    final done = await showDialog<bool>(
      context: context,
      barrierDismissible: !timeUp,
      builder: (c) => AlertDialog(
        title: Text(timeUp ? 'الوقت خلص! برافو' : 'تخلص الجلسة؟'),
        content: Text(isReview ? q : '$q\nلو لسه، الصفحات اللي فاضلة هتتنقل للجلسة الجاية.'),
        actions: [
          if (!timeUp) TextButton(onPressed: () => Navigator.pop(c), child: const Text('كمّل')),
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لسه')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('أيوه'),
          ),
        ],
      ),
    );
    if (done == null) {
      finishing = false;
      return;
    }
    timer?.cancel();
    await store.completeSession(session!, finishedPages: done, minutesStudied: minutesStudied);
    if (!mounted) return;
    if (!isReview && !(session?.extra ?? false)) await _askCards();
    if (!mounted) return;
    final caughtUp = isCatch && done && subject.catchTo > 0 && subject.catchCurrent > subject.catchTo;
    final pts = done ? (caughtUp ? 65 : 15) : 10;
    final notes = [
      if (caughtUp) 'برافو! خلصت كل الصفحات المتأخرة، وكسبت 50 نقطة زيادة.',
      if (done && hasPages && !isReview) 'الصفحات دي هترجعلك في مراجعة سريعة بكرة.',
    ].join('\n');
    final canMore = done && hasPages && !isReview;
    final hasQ = subject.qPdfPath != null && !isReview;
    // إيه اللي بعد كده؟ more = كمّل صفحتين، solve = حل الأسئلة، null = خلاص
    final next = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        title: Text('برافو! كسبت $pts نقطة'),
        content: Text([
          if (notes.isNotEmpty) notes,
          canMore ? 'لو لسه عندك طاقة تقدر تكمّل صفحتين كمان، أو خد راحة 5 دقايق.' : 'خد راحة 5 دقايق، اشرب مية وحرّك رجلك.',
        ].join('\n\n')),
        actionsOverflowDirection: VerticalDirection.down,
        actionsOverflowButtonSpacing: 4,
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('خلاص كده')),
          if (hasQ) TextButton(onPressed: () => Navigator.pop(c, 'solve'), child: const Text('حل الأسئلة')),
          if (canMore)
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => Navigator.pop(c, 'more'),
              child: const Text('كمّل مذاكرة'),
            ),
        ],
      ),
    );
    if (!mounted) return;
    final nav = Navigator.of(context);
    if (next == 'more') {
      final extra = await store.makeExtraSession(subject, catchUp: isCatch);
      if (!mounted) return;
      if (extra == null) {
        await showDialog(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('مفيش صفحات تانية'),
            content: const Text('خلصت كل الصفحات اللي في خطة المادة دي. برافو!'),
            actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('تمام'))],
          ),
        );
        if (mounted) nav.pop();
        return;
      }
      nav.pushReplacement(MaterialPageRoute(builder: (_) => SessionScreen(sessionId: extra.id)));
      return;
    }
    nav.pop();
    if (next == 'solve') nav.push(MaterialPageRoute(builder: (_) => QuestionsBookScreen(subject: subject)));
  }

  Future<void> _finishReview(bool timeUp) async {
    final remembered = await showDialog<bool>(
      context: context,
      barrierDismissible: !timeUp,
      builder: (c) => AlertDialog(
        title: Text(timeUp ? 'وقت المراجعة خلص' : 'خلصت المراجعة؟'),
        content: Text('فاكر ${reviewItem!.pagesText} كويس؟'),
        actions: [
          if (!timeUp) TextButton(onPressed: () => Navigator.pop(c), child: const Text('كمّل')),
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('نسيت حاجات')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('فاكر كويس'),
          ),
        ],
      ),
    );
    if (remembered == null) {
      finishing = false;
      return;
    }
    timer?.cancel();
    final r = reviewItem!;
    await store.completeReview(r, remembered: remembered, minutesStudied: minutesStudied);
    if (!mounted) return;
    String next;
    if (!remembered) {
      next = 'هترجعلك بكرة تاني.';
    } else if (store.reviewById(r.id) == null) {
      next = 'خلاص اتحفظت! مش هترجعلك تاني.';
    } else {
      final n = DateTime.now();
      final days = DateTime(r.due.year, r.due.month, r.due.day).difference(DateTime(n.year, n.month, n.day)).inDays;
      next = 'هترجعلك بعد $days يوم.';
    }
    await _breakDialog(5, extra: next);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _breakDialog(int pts, {String? extra}) async {
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('خد راحة 5 دقايق'),
        content: Text('كسبت $pts نقطة. قوم اشرب مية وحرّك رجلك شوية.${extra != null && extra.isNotEmpty ? '\n\n$extra' : ''}'),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('تمام'))],
      ),
    );
  }

  Future<void> _askCards() async {
    final q = TextEditingController();
    final a = TextEditingController();
    var added = 0;
    await showDialog(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: Text(added == 0 ? 'اكتب سؤال من اللي ذاكرته' : 'سؤال كمان؟'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('هيتحول لبطاقة مراجعة', style: TextStyle(color: kMuted)),
              const SizedBox(height: 10),
              TextField(controller: q, decoration: const InputDecoration(labelText: 'السؤال'), maxLines: 2, minLines: 1),
              const SizedBox(height: 8),
              TextField(controller: a, decoration: const InputDecoration(labelText: 'الإجابة'), maxLines: 3, minLines: 1),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(added == 0 ? 'بعدين' : 'كفاية كده')),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () async {
                if (q.text.trim().isEmpty || a.text.trim().isEmpty) return;
                await store.addCard(subject.id, q.text.trim(), a.text.trim());
                added++;
                q.clear();
                a.clear();
                if (added >= 2) {
                  if (c.mounted) Navigator.pop(c);
                } else {
                  setD(() {});
                }
              },
              child: const Text('ضيف'),
            ),
          ],
        ),
      ),
    );
  }

  // ---------- الشاشة ----------

  @override
  Widget build(BuildContext context) {
    final c = pdf;
    final page = currentPage;
    final hard = subject.hardPages.contains(page);
    final noted = subject.notes.containsKey(page);
    final landscape = MediaQuery.of(context).orientation == Orientation.landscape;
    final full = focusChoice ?? landscape;
    if (_lastFull != full) {
      _lastFull = full;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        SystemChrome.setEnabledSystemUIMode(full ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge);
      });
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finish();
      },
      child: Scaffold(
        backgroundColor: full ? Colors.white : null,
        appBar: full
            ? null
            : AppBar(
          backgroundColor: subject.c,
          foregroundColor: Colors.white,
          titleTextStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(isReview
                  ? 'مراجعة ${subject.name}'
                  : isCatch
                      ? 'لحاق ${subject.name}'
                      : subject.name),
              Text(pagesText, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            ],
          ),
          actions: [
            if (subject.qPdfPath != null)
              IconButton(
                tooltip: 'كتاب الأسئلة',
                onPressed: _openQuestions,
                icon: const Icon(Icons.assignment_outlined),
              ),
            if (subsetPages != null)
              IconButton(
                tooltip: 'افتح الكتاب كله',
                onPressed: _openFullBook,
                icon: const Icon(Icons.menu_book),
              ),
            if (c != null)
              IconButton(
                tooltip: 'وضع القراية',
                onPressed: () => setState(() => focusChoice = true),
                icon: const Icon(Icons.fullscreen),
              ),
            if (store.ttsEnabled && reader != null)
              ValueListenableBuilder<bool>(
                valueListenable: reader!.loading,
                builder: (context, busy, _) => busy
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                            width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)),
                      )
                    : IconButton(
                        tooltip: speaking ? 'وقّف القراية' : 'اقرالي الصفحة',
                        onPressed: _speak,
                        icon: Icon(speaking ? Icons.stop_circle_outlined : Icons.volume_up),
                      ),
              ),
            Padding(
              padding: const EdgeInsets.only(left: 16, right: 4),
              child: Text(clock,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
            ),
          ],
        ),
        body: Stack(
          children: [
            Column(
          children: [
            if (hasPages && !full) _goalBanner(),
            if (noted && !full) _noteBanner(page),
            Expanded(
              key: const ValueKey('pdf'),
              child: c == null
                  ? (preparing ? _preparing() : _noBook())
                  : Directionality(
                      textDirection: TextDirection.ltr,
                      child: PdfViewPinch(
                        controller: c,
                        onPageChanged: (_) {
                          if (speaking) reader?.stop();
                          setState(() {});
                        },
                      ),
                    ),
            ),
          ],
        ),
            if (full) _focusPill(),
          ],
        ),
        bottomNavigationBar: full
            ? null
            : SafeArea(
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
            child: Row(
              children: [
                if (c != null) ...[
                  _tool(
                    icon: hard ? Icons.flag : Icons.outlined_flag,
                    label: 'صعبة',
                    color: hard ? kDanger : kMuted,
                    onTap: _toggleHard,
                  ),
                  _tool(
                    icon: subject.skipPages.contains(page) ? Icons.quiz : Icons.quiz_outlined,
                    label: 'تخطّي',
                    color: subject.skipPages.contains(page) ? kPrimary : kMuted,
                    onTap: _toggleSkip,
                  ),
                  _tool(
                    icon: noted ? Icons.sticky_note_2 : Icons.sticky_note_2_outlined,
                    label: 'ملاحظة',
                    color: noted ? const Color(0xFFA16207) : kMuted,
                    onTap: _note,
                  ),
                ],
                _tool(
                  icon: paused ? Icons.play_arrow : Icons.pause,
                  label: paused ? 'كمّل' : 'وقفة',
                  color: kMuted,
                  onTap: () => setState(() => paused = !paused),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: subject.c, minimumSize: const Size.fromHeight(48)),
                    onPressed: () => _finish(),
                    child: const Text('خلصت الجلسة'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// شريط صغير شفاف فوق الكتاب في وضع القراية: الوقت، والصوت، والخروج.
  Widget _focusPill() {
    return Positioned(
      top: 8,
      left: 8,
      child: SafeArea(
        child: Material(
          color: const Color(0xB3000000),
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'اخرج من وضع القراية',
                  color: Colors.white,
                  onPressed: () => setState(() => focusChoice = false),
                  icon: const Icon(Icons.fullscreen_exit),
                ),
                if (subsetPages != null)
                  IconButton(
                    tooltip: 'افتح الكتاب كله',
                    color: Colors.white,
                    onPressed: _openFullBook,
                    icon: const Icon(Icons.menu_book),
                  ),
                if (store.ttsEnabled && reader != null)
                  IconButton(
                    tooltip: speaking ? 'وقّف القراية' : 'اقرالي الصفحة',
                    color: Colors.white,
                    onPressed: _speak,
                    icon: Icon(speaking ? Icons.stop_circle_outlined : Icons.volume_up),
                  ),
                IconButton(
                  tooltip: paused ? 'كمّل' : 'وقفة',
                  color: Colors.white,
                  onPressed: () => setState(() => paused = !paused),
                  icon: Icon(paused ? Icons.play_arrow : Icons.pause),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(clock,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          fontFeatures: [FontFeature.tabularFigures()])),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _goalBanner() {
    final allDone = chunk >= chunkCount;
    final range = chunkFrom == chunkTo ? 'صفحة $chunkFrom' : 'صفحة $chunkFrom و$chunkTo';
    return Container(
      width: double.infinity,
      color: subject.c.withAlpha(25),
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: [
          Icon(allDone ? Icons.check_circle : Icons.flag_circle, color: subject.c),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              allDone ? 'خلصت كل الأجزاء، برافو!' : 'الجزء ${chunk + 1} من $chunkCount: اقرا $range وافهمهم',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ),
          if (!allDone) TextButton(onPressed: _chunkDone, child: const Text('خلصت الجزء')),
        ],
      ),
    );
  }

  Widget _noteBanner(int page) => InkWell(
        onTap: _note,
        child: Container(
          width: double.infinity,
          color: const Color(0xFFFFF4D6),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text('ملاحظتك: ${subject.notes[page]}',
              maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
        ),
      );

  Widget _preparing() => const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('بجهزلك صفحات النهارده...', style: TextStyle(color: kMuted)),
          ],
        ),
      );

  Widget _noBook() => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.menu_book, size: 64, color: subject.c),
              const SizedBox(height: 12),
              Text(clock, style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              const Text('ذاكر من كتابك الورق. تقدر ترفع الكتاب PDF من صفحة المادة.',
                  textAlign: TextAlign.center, style: TextStyle(color: kMuted, fontSize: 15)),
            ],
          ),
        ),
      );

  Widget _tool({required IconData icon, required String label, required Color color, required VoidCallback onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: SizedBox(
        width: 58,
        height: 52,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color),
            Text(label, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
