import 'dart:io';

import 'package:flutter/material.dart';

import '../card_photo.dart';
import '../drawing.dart';
import '../main.dart';
import '../models.dart';
import '../theme.dart';
import 'search_screen.dart';

/// ألوان التقييم: صعب أحمر، متوسط أصفر، سهل أخضر.
const gradeColors = [Color(0xFFDC2626), Color(0xFFEAB308), Color(0xFF16A34A)];
const gradeLabels = ['صعب', 'متوسط', 'سهل'];

class CardsScreen extends StatefulWidget {
  const CardsScreen({super.key});

  @override
  State<CardsScreen> createState() => _CardsScreenState();
}

class _CardsScreenState extends State<CardsScreen> {
  final Set<String> open = {};

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('بطاقات المراجعة'),
        actions: [
          IconButton(
            tooltip: 'دوّر في البطاقات',
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SearchScreen())),
            icon: const Icon(Icons.search),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => addCardDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('بطاقة جديدة'),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final due = store.dueCards();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              Box(
                color: kInk,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('${due.length} بطاقة مستنياك النهارده',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
                    const SizedBox(height: 4),
                    const Text('البطاقة الصعبة بترجعلك بدري، والسهلة بعد مدة أطول.',
                        style: TextStyle(color: Color(0xFFD7DEEA))),
                    const SizedBox(height: 12),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: kInk),
                      onPressed: store.cards.isEmpty ? null : () => startCardReview(context),
                      child: const Text('ابدأ المراجعة'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Row(
                children: [
                  _Legend(0),
                  SizedBox(width: 12),
                  _Legend(1),
                  SizedBox(width: 12),
                  _Legend(2),
                ],
              ),
              const SizedBox(height: 4),
              for (final s in store.subjects) ...[
                if (store.cards.any((c) => c.subjectId == s.id)) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6, top: 10),
                    child: Text(s.name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: s.c)),
                  ),
                  for (final c in store.cards.where((c) => c.subjectId == s.id))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _CardTile(
                        card: c,
                        expanded: open.contains(c.id),
                        onTap: () => setState(() => open.contains(c.id) ? open.remove(c.id) : open.add(c.id)),
                      ),
                    ),
                ],
              ],
              if (store.cards.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('لسه مفيش بطاقات. بعد كل جلسة التطبيق هيطلب منك تكتب سؤالين.',
                      textAlign: TextAlign.center, style: TextStyle(color: kMuted)),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final int g;
  const _Legend(this.g);

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(radius: 5, backgroundColor: gradeColors[g]),
          const SizedBox(width: 4),
          Text(gradeLabels[g], style: const TextStyle(fontSize: 12, color: kMuted)),
        ],
      );
}

/// بطاقة في القايمة: السؤال وتحته الإجابة. لو دوست عليها الإجابة بتظهر كاملة.
class _CardTile extends StatelessWidget {
  final Flashcard card;
  final bool expanded;
  final VoidCallback onTap;
  const _CardTile({required this.card, required this.expanded, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final g = card.grade;
    final bar = g >= 0 && g < 3 ? gradeColors[g] : kLine;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(border: BorderDirectional(start: BorderSide(color: bar, width: 6))),
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (card.front.isNotEmpty)
                      Text(card.front, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    if (card.frontInk.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      expanded
                          ? InkView(card.frontInk)
                          : SizedBox(
                              height: 90,
                              child: Align(alignment: AlignmentDirectional.centerStart, child: InkView(card.frontInk)),
                            ),
                    ],
                    if (card.frontImage != null) ...[
                      const SizedBox(height: 6),
                      PhotoView(card.frontImage!, height: expanded ? null : 110),
                    ],
                    const Divider(height: 16),
                    if (card.back.isNotEmpty)
                      Text(
                        card.back,
                        maxLines: expanded ? null : 2,
                        overflow: expanded ? TextOverflow.visible : TextOverflow.ellipsis,
                        style: const TextStyle(color: kInk, fontSize: 14, height: 1.5),
                      ),
                    if (card.backInk.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      if (expanded)
                        InkView(card.backInk)
                      else
                        const Text('فيها رسمة، دوس عشان تشوفها', style: TextStyle(color: kMuted, fontSize: 12)),
                    ],
                    if (card.backImage != null) ...[
                      const SizedBox(height: 6),
                      if (expanded)
                        PhotoView(card.backImage!)
                      else
                        const Text('فيها صورة، دوس عشان تشوفها', style: TextStyle(color: kMuted, fontSize: 12)),
                    ],
                    if (card.back.isEmpty && card.backInk.isEmpty && card.backImage == null)
                      const Text('الإجابة في الصورة اللي فوق', style: TextStyle(color: kMuted, fontSize: 12)),
                    if (!expanded && card.back.length > 80)
                      const Text('دوس عشان تشوف الإجابة كاملة', style: TextStyle(color: kPrimary, fontSize: 12)),
                    if (g >= 0 && g < 3)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: gradeColors[g].withAlpha(30),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(gradeLabels[g],
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: gradeColors[g])),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'امسح البطاقة',
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: const Text('تمسح البطاقة دي؟'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لأ')),
                        TextButton(
                            onPressed: () => Navigator.pop(c, true),
                            child: const Text('امسح', style: TextStyle(color: kDanger))),
                      ],
                    ),
                  );
                  if (ok == true) store.deleteCard(card);
                },
                icon: const Icon(Icons.delete_outline, color: kMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// إضافة بطاقة: كلام أو رسمة (معادلات، دوائر كهربية...) للسؤال والإجابة.
/// بيرجع true لو البطاقة اتضافت.
Future<bool> addCardDialog(
  BuildContext context, {
  String? subjectId,
  String title = 'بطاقة جديدة',
  String cancelLabel = 'رجوع',
}) async {
  final q = TextEditingController();
  final a = TextEditingController();
  var sid = subjectId ?? store.subjects.first.id;
  List<dynamic> qInk = [];
  List<dynamic> aInk = [];
  String? qImg;
  String? aImg;
  final added = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setD) {
        Widget field(TextEditingController ctrl, String label, List<dynamic> ink, void Function(List<dynamic>) setInk,
            String? img, void Function(String?) setImg) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: ctrl,
                      decoration: InputDecoration(labelText: label),
                      maxLines: 4,
                      minLines: 1,
                    ),
                  ),
                  IconButton(
                    tooltip: 'ارسم',
                    onPressed: () async {
                      final r = await DrawPadScreen.open(c, label, ink);
                      if (r != null) setD(() => setInk(r));
                    },
                    icon: Icon(ink.isEmpty ? Icons.draw_outlined : Icons.draw, color: kPrimary),
                  ),
                  IconButton(
                    tooltip: 'صورة',
                    onPressed: () async {
                      final r = await pickCardPhoto(c);
                      if (r != null) setD(() => setImg(r));
                    },
                    icon: Icon(img == null ? Icons.add_a_photo_outlined : Icons.photo, color: kPrimary),
                  ),
                ],
              ),
              if (img != null) ...[
                const SizedBox(height: 6),
                Stack(
                  children: [
                    PhotoView(img, height: 110),
                    PositionedDirectional(
                      top: 4,
                      end: 4,
                      child: IconButton.filledTonal(
                        tooltip: 'شيل الصورة',
                        onPressed: () {
                          try {
                            File(img).deleteSync();
                          } catch (_) {}
                          setD(() => setImg(null));
                        },
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ),
                  ],
                ),
              ],
              if (ink.isNotEmpty) ...[
                const SizedBox(height: 6),
                SizedBox(
                  height: 90,
                  child: Align(alignment: AlignmentDirectional.centerStart, child: InkView(ink)),
                ),
              ],
            ],
          );
        }

        return AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (subjectId == null) ...[
                  DropdownButtonFormField<String>(
                    value: sid,
                    decoration: const InputDecoration(labelText: 'المادة'),
                    items: [for (final s in store.subjects) DropdownMenuItem(value: s.id, child: Text(s.name))],
                    onChanged: (v) => setD(() => sid = v ?? sid),
                  ),
                  const SizedBox(height: 8),
                ],
                const Text('اكتب، أو ارسم بالقلم، أو حط صورة. لو الصورة فيها السؤال والإجابة مع بعض، سيب الإجابة فاضية.',
                    style: TextStyle(fontSize: 12, color: kMuted)),
                const SizedBox(height: 6),
                field(q, 'السؤال', qInk, (r) => qInk = r, qImg, (r) => qImg = r),
                const SizedBox(height: 10),
                field(a, 'الإجابة', aInk, (r) => aInk = r, aImg, (r) => aImg = r),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(cancelLabel)),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () async {
                final hasQ = q.text.trim().isNotEmpty || qInk.isNotEmpty || qImg != null;
                final hasA = a.text.trim().isNotEmpty || aInk.isNotEmpty || aImg != null;
                // صورة فيها السؤال والإجابة مع بعض = بطاقة كاملة
                if (!hasQ || (!hasA && qImg == null)) return;
                await store.addCard(sid, q.text.trim(), a.text.trim(),
                    frontInk: qInk, backInk: aInk, frontImage: qImg, backImage: aImg);
                if (c.mounted) Navigator.pop(c, true);
              },
              child: const Text('ضيف'),
            ),
          ],
        );
      },
    ),
  );
  return added ?? false;
}

/// مراجعة البطاقات: يختار مادة أو أكتر (أو كل المواد) وبعدين يبدأ.
Future<void> startCardReview(BuildContext context) async {
  final withCards = store.subjects.where((s) => store.cards.any((c) => c.subjectId == s.id)).toList();
  if (withCards.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('لسه مفيش بطاقات')));
    return;
  }
  final sel = <String>{for (final s in withCards) if (store.cardsFor({s.id}).isNotEmpty) s.id};
  var onlyDue = true;
  final picked = await showModalBottomSheet<List<Flashcard>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (c) => StatefulBuilder(
      builder: (c, setD) {
        final list = store.cardsFor(sel, onlyDue: onlyDue);
        final all = sel.length == withCards.length;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('هتراجع إيه النهارده؟', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                const Text('اختار مادة أو أكتر', style: TextStyle(color: kMuted)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilterChip(
                      label: const Text('كل المواد'),
                      selected: all,
                      onSelected: (v) => setD(() {
                        sel.clear();
                        if (v) sel.addAll(withCards.map((s) => s.id));
                      }),
                    ),
                    for (final s in withCards)
                      FilterChip(
                        avatar: CircleAvatar(radius: 5, backgroundColor: s.c),
                        label: Text('${s.name} (${store.cardsFor({s.id}, onlyDue: onlyDue).length})'),
                        selected: sel.contains(s.id),
                        onSelected: (v) => setD(() => v ? sel.add(s.id) : sel.remove(s.id)),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: onlyDue,
                  onChanged: (v) => setD(() => onlyDue = v),
                  title: const Text('البطاقات اللي عليها الدور بس'),
                  subtitle: const Text('لو قفلته هتراجع كل بطاقات المواد اللي اخترتها'),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: list.isEmpty ? null : () => Navigator.pop(c, list),
                  child: Text(list.isEmpty ? 'مفيش بطاقات عليها الدور' : 'ابدأ (${list.length} بطاقة)'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  if (picked == null || !context.mounted) return;
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReviewScreen(cards: picked)));
}

class ReviewScreen extends StatefulWidget {
  final String? subjectId;
  final List<Flashcard>? cards;
  const ReviewScreen({super.key, this.subjectId, this.cards});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  late final List<Flashcard> queue = [...(widget.cards ?? store.dueCards(widget.subjectId))]..shuffle();
  int index = 0;
  bool showAnswer = false;
  // إجابته هو قبل ما يشوف الصح
  final answerCtrl = TextEditingController();
  List<dynamic> myInk = [];

  @override
  void dispose() {
    answerCtrl.dispose();
    super.dispose();
  }

  Future<void> _grade(int g) async {
    await store.reviewCard(queue[index], g);
    setState(() {
      index++;
      showAnswer = false;
      answerCtrl.clear();
      myInk = [];
    });
  }

  @override
  Widget build(BuildContext context) {
    final done = index >= queue.length;
    return Scaffold(
      appBar: AppBar(title: Text(done ? 'المراجعة' : 'بطاقة ${index + 1} من ${queue.length}')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: done
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.celebration, size: 64, color: kPrimary),
                      const SizedBox(height: 12),
                      Text(queue.isEmpty ? 'مفيش بطاقات مستنياك دلوقتي' : 'خلصت المراجعة! برافو',
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 16),
                      FilledButton(onPressed: () => Navigator.pop(context), child: const Text('رجوع')),
                    ],
                  ),
                )
              : _card(queue[index]),
        ),
      ),
    );
  }

  Widget _card(Flashcard c) {
    final subj = store.subject(c.subjectId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Box(
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(subj.name, textAlign: TextAlign.center, style: TextStyle(color: subj.c, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  if (c.front.isNotEmpty)
                    Text(c.front,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.5)),
                  if (c.frontInk.isNotEmpty) ...[const SizedBox(height: 8), InkView(c.frontInk)],
                  if (c.frontImage != null) ...[const SizedBox(height: 8), PhotoView(c.frontImage!)],
                  if (!showAnswer) ...[
                    const SizedBox(height: 20),
                    TextField(
                      controller: answerCtrl,
                      minLines: 1,
                      maxLines: 5,
                      decoration: InputDecoration(
                        labelText: 'اكتب إجابتك (اختياري)',
                        suffixIcon: IconButton(
                          tooltip: 'ارسم إجابتك',
                          onPressed: () async {
                            final r = await DrawPadScreen.open(context, 'إجابتك', myInk);
                            if (r != null) setState(() => myInk = r);
                          },
                          icon: Icon(myInk.isEmpty ? Icons.draw_outlined : Icons.draw, color: kPrimary),
                        ),
                      ),
                    ),
                    if (myInk.isNotEmpty) ...[const SizedBox(height: 8), InkView(myInk)],
                  ],
                  if (showAnswer && (answerCtrl.text.trim().isNotEmpty || myInk.isNotEmpty)) ...[
                    const Divider(height: 32),
                    const Text('إجابتك', style: TextStyle(color: kPrimary, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    if (answerCtrl.text.trim().isNotEmpty)
                      Text(answerCtrl.text.trim(), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, height: 1.6)),
                    if (myInk.isNotEmpty) ...[const SizedBox(height: 8), InkView(myInk)],
                  ],
                  if (showAnswer) ...[
                    const Divider(height: 40),
                    const Text('الإجابة الصح', style: TextStyle(color: Color(0xFF16A34A), fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    if (c.back.isNotEmpty)
                      Text(c.back, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, height: 1.6)),
                    if (c.backInk.isNotEmpty) ...[const SizedBox(height: 8), InkView(c.backInk)],
                    if (c.backImage != null) ...[const SizedBox(height: 8), PhotoView(c.backImage!)],
                  ] else ...[
                    const SizedBox(height: 16),
                    const Text('جاوب بالكتابة أو الرسم، وبعدين قارن إجابتك بالصح', textAlign: TextAlign.center, style: TextStyle(color: kMuted)),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (!showAnswer)
          FilledButton(onPressed: () => setState(() => showAnswer = true), child: const Text('اظهر الإجابة'))
        else ...[
          const Text('قارن: إجابتك كانت صح ولا غلط؟', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Row(
            children: [
              for (int g = 0; g < 3; g++) ...[
                if (g > 0) const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: gradeColors[g],
                      foregroundColor: g == 1 ? kInk : Colors.white,
                    ),
                    onPressed: () => _grade(g),
                    child: Text(const ['غلط · صعب', 'نص نص · متوسط', 'صح · سهل'][g], textAlign: TextAlign.center),
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}
