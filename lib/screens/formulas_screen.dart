import 'package:flutter/material.dart';

import '../drawing.dart';
import '../main.dart';
import '../models.dart';
import '../theme.dart';

/// صفحة القوانين: القوانين والمعادلات المهمة للمادة، كلام أو رسم، يراجعها في دقيقتين.
class FormulasScreen extends StatelessWidget {
  final Subject subject;
  const FormulasScreen({super.key, required this.subject});

  Future<void> _add(BuildContext context) async {
    final ctrl = TextEditingController();
    List<dynamic> ink = [];
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: const Text('قانون جديد'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: ctrl,
                  autofocus: true,
                  minLines: 1,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'القانون أو اسمه'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final r = await DrawPadScreen.open(c, 'ارسم القانون', ink);
                    if (r != null) setD(() => ink = r);
                  },
                  icon: const Icon(Icons.draw_outlined),
                  label: Text(ink.isEmpty ? 'اكتبه بخط إيدك' : 'عدّل الرسمة'),
                ),
                if (ink.isNotEmpty) ...[const SizedBox(height: 8), InkView(ink)],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('رجوع')),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () {
                if (ctrl.text.trim().isEmpty && ink.isEmpty) return;
                Navigator.pop(c, true);
              },
              child: const Text('احفظ'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) await store.addFormula(subject, ctrl.text.trim(), ink);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('قوانين ${subject.name}')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context),
        icon: const Icon(Icons.add),
        label: const Text('قانون جديد'),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final list = subject.formulas;
          if (list.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'اكتب هنا القوانين والمعادلات المهمة (زي قوانين الكهربا)، أو ارسمها بخط إيدك. هتراجعها كلها في دقيقتين قبل الامتحان.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: kMuted, height: 1.6),
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              for (var i = 0; i < list.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Box(
                    padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 13,
                          backgroundColor: subject.c.withAlpha(30),
                          child: Text('${i + 1}',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: subject.c)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if ((list[i]['t'] as String? ?? '').isNotEmpty)
                                Text(list[i]['t'] as String,
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.5)),
                              if ((list[i]['ink'] as List? ?? []).isNotEmpty) ...[
                                const SizedBox(height: 6),
                                InkView(list[i]['ink'] as List),
                              ],
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'امسح',
                          onPressed: () => store.deleteFormula(subject, list[i]),
                          icon: const Icon(Icons.delete_outline, color: kMuted),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
