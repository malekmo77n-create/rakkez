import 'package:flutter/material.dart';

import '../main.dart';
import '../theme.dart';
import 'book_screen.dart';
import 'cards_screen.dart';
import 'mistakes_box.dart';

/// كشكول الصعب: الصفحات الصعبة، والملاحظات، والبطاقات اللي غلط فيها، لكل مادة.
class NotebookScreen extends StatelessWidget {
  final String subjectId;
  const NotebookScreen({super.key, required this.subjectId});

  @override
  Widget build(BuildContext context) {
    final s = store.subject(subjectId);
    return Scaffold(
      appBar: AppBar(title: Text('كشكول ${s.name}')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final hard = s.hardPages.toList()..sort();
          final notes = s.notes.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
          final hardCards = store.cards.where((c) => c.subjectId == s.id && c.lapses > 0).toList()
            ..sort((a, b) => b.lapses.compareTo(a.lapses));

          void openPage(int p) {
            if (s.pdfPath == null) return;
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => BookScreen(subject: s, page: p)));
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              const Text('راجع الحاجات دي كويس قبل الامتحان.', style: TextStyle(color: kMuted, fontSize: 15)),
              const SizedBox(height: 12),
              Box(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.flag, color: kDanger),
                        const SizedBox(width: 8),
                        Text('صفحات صعبة (${hard.length})',
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (hard.isEmpty)
                      const Text('لسه ما علّمتش على صفحات صعبة. وإنت بتذاكر دوس على العلامة اللي تحت.',
                          style: TextStyle(color: kMuted))
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final p in hard)
                            ActionChip(
                              label: Text('صفحة $p'),
                              onPressed: () => openPage(p),
                              backgroundColor: const Color(0xFFFDECEA),
                              side: BorderSide.none,
                            ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Box(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.sticky_note_2, color: Color(0xFFA16207)),
                        const SizedBox(width: 8),
                        Text('ملاحظاتي (${notes.length})',
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (notes.isEmpty)
                      const Text('مفيش ملاحظات لسه.', style: TextStyle(color: kMuted))
                    else
                      for (final n in notes)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(n.value),
                          subtitle: Text('صفحة ${n.key}'),
                          trailing: IconButton(
                            tooltip: 'امسح الملاحظة',
                            icon: const Icon(Icons.delete_outline, color: kMuted),
                            onPressed: () => store.setNote(s, n.key, ''),
                          ),
                          onTap: () => openPage(n.key),
                        ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              MistakesBox(subject: s),
              const SizedBox(height: 12),
              Box(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.style, color: kPrimary),
                        const SizedBox(width: 8),
                        Text('أسئلة غلطت فيها (${hardCards.length})',
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (hardCards.isEmpty)
                      const Text('البطاقات اللي تختار فيها «صعب» هتتجمع هنا.', style: TextStyle(color: kMuted))
                    else ...[
                      for (final c in hardCards.take(20))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(c.front),
                          subtitle: Text(c.back, maxLines: 2, overflow: TextOverflow.ellipsis),
                          trailing: Text('×${c.lapses}', style: const TextStyle(color: kDanger, fontWeight: FontWeight.w700)),
                        ),
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed: () => Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => ReviewScreen(cards: hardCards))),
                        child: const Text('راجع الأسئلة دي'),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
