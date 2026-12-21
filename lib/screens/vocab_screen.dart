import 'package:flutter/material.dart';

import '../main.dart';
import '../models.dart';
import '../theme.dart';

/// جدول الكلمات: عربي (الكلمة، المعنى، المضاد، المفرد/الجمع) أو English (Word، المعنى).
class VocabScreen extends StatefulWidget {
  final Subject subject;
  const VocabScreen({super.key, required this.subject});

  @override
  State<VocabScreen> createState() => _VocabScreenState();
}

class _VocabScreenState extends State<VocabScreen> {
  /// «اختبر نفسك»: يخفي كل الخانات ما عدا الكلمة، ويدوس على الخانة عشان يشوفها.
  bool quiz = false;
  final Set<String> shown = {};

  Subject get s => widget.subject;
  List<String> get cols => vocabColumns(s);

  Future<void> _edit({int? index}) async {
    final row = index == null ? List.filled(cols.length, '') : [...s.vocab[index]];
    while (row.length < cols.length) {
      row.add('');
    }
    final ctrls = [for (var i = 0; i < cols.length; i++) TextEditingController(text: row[i])];
    final res = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(index == null ? 'كلمة جديدة' : 'عدّل الكلمة'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < cols.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(
                    controller: ctrls[i],
                    autofocus: i == 0,
                    maxLength: 30,
                    textDirection: s.id == 'en' && i == 0 ? TextDirection.ltr : null,
                    decoration: InputDecoration(labelText: cols[i], counterText: ''),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          if (index != null)
            TextButton(
              onPressed: () => Navigator.pop(c, 'delete'),
              child: const Text('امسح', style: TextStyle(color: kDanger)),
            ),
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('رجوع')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () {
              if (ctrls.first.text.trim().isEmpty) return;
              Navigator.pop(c, 'save');
            },
            child: const Text('احفظ'),
          ),
        ],
      ),
    );
    if (res == 'save') {
      await store.saveVocabRow(s, index, [for (final c in ctrls) c.text.trim()]);
    } else if (res == 'delete' && index != null) {
      await store.deleteVocabRow(s, index);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(vocabTitle(s)),
        actions: [
          TextButton.icon(
            onPressed: () => setState(() {
              quiz = !quiz;
              shown.clear();
            }),
            icon: Icon(quiz ? Icons.visibility : Icons.quiz_outlined),
            label: Text(quiz ? 'اظهر الكل' : 'اختبر نفسك'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('كلمة جديدة'),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          if (s.vocab.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  s.id == 'en'
                      ? 'اكتب الكلمات الصعبة ومعناها، وتقدر تختبر نفسك بعد كده بزرار «اختبر نفسك».'
                      : 'اكتب الكلمة ومعناها ومضادها ومفردها أو جمعها، وتقدر تختبر نفسك بعد كده بزرار «اختبر نفسك».',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: kMuted, height: 1.6),
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
            children: [
              if (quiz)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text('افتكر الإجابة، وبعدين دوس على الخانة عشان تتأكد.',
                      textAlign: TextAlign.center, style: TextStyle(color: kMuted)),
                ),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Table(
                  border: TableBorder.symmetric(inside: const BorderSide(color: kLine)),
                  columnWidths: {
                    for (var i = 0; i < cols.length; i++) i: const FlexColumnWidth(),
                  },
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  children: [
                    TableRow(
                      decoration: BoxDecoration(color: s.c),
                      children: [
                        for (final h in cols)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                            child: Text(h,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                          ),
                      ],
                    ),
                    for (var r = 0; r < s.vocab.length; r++)
                      TableRow(
                        decoration: BoxDecoration(color: r.isEven ? Colors.white : const Color(0xFFF6F8FB)),
                        children: [
                          for (var c = 0; c < cols.length; c++) _cell(r, c),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text('دوس على أي كلمة عشان تعدّلها أو تمسحها. (${s.vocab.length} كلمة)',
                  textAlign: TextAlign.center, style: const TextStyle(color: kMuted, fontSize: 12)),
            ],
          );
        },
      ),
    );
  }

  Widget _cell(int r, int c) {
    final row = s.vocab[r];
    final text = c < row.length ? row[c] : '';
    final key = '$r-$c';
    final hidden = quiz && c > 0 && !shown.contains(key) && text.isNotEmpty;
    return InkWell(
      onTap: hidden ? () => setState(() => shown.add(key)) : (quiz ? null : () => _edit(index: r)),
      onLongPress: () => _edit(index: r),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
        child: hidden
            ? Container(
                height: 18,
                decoration: BoxDecoration(color: s.c.withAlpha(40), borderRadius: BorderRadius.circular(6)),
              )
            : Text(
                text.isEmpty ? '—' : text,
                textAlign: TextAlign.center,
                textDirection: s.id == 'en' && c == 0 ? TextDirection.ltr : null,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: c == 0 ? FontWeight.w800 : FontWeight.w500,
                  color: text.isEmpty ? kMuted : kInk,
                ),
              ),
      ),
    );
  }
}
