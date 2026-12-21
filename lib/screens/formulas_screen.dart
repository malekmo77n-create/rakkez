import 'package:flutter/material.dart';

import '../drawing.dart';
import '../main.dart';
import '../models.dart';
import '../theme.dart';

/// صفحة القوانين: القوانين والمعادلات المهمة للمادة، كلام أو رسم، يراجعها في دقيقتين.
class FormulasScreen extends StatelessWidget {
  final Subject subject;
  const FormulasScreen({super.key, required this.subject});

  Future<void> _add(BuildContext context, {Map<String, dynamic>? existing}) async {
    final item = formulaItem(subject);
    final ctrl = TextEditingController(text: existing?['t'] as String? ?? '');
    List<dynamic> ink = [...(existing?['ink'] as List? ?? [])];
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: Text(existing == null ? '$item جديدة'.replaceAll('قانون جديدة', 'قانون جديد') : 'عدّل ال$item'),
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
                  decoration: InputDecoration(labelText: 'ال$item'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final r = await DrawPadScreen.open(c, 'اكتب ال$item بخط إيدك', ink);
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
    if (ok != true) return;
    if (existing == null) {
      await store.addFormula(subject, ctrl.text.trim(), ink);
    } else {
      await store.updateFormula(subject, existing, ctrl.text.trim(), ink);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${formulasTitle(subject)} · ${subject.name}')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context),
        icon: const Icon(Icons.add),
        label: Text(formulaItem(subject) == 'قانون' ? 'قانون جديد' : '${formulaItem(subject)} جديدة'),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final list = subject.formulas;
          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'اكتب هنا ${formulasTitle(subject)} اللي محتاج تفتكرها، أو اكتبها بخط إيدك. هتراجعها كلها في دقيقتين قبل الامتحان.\nودوس على أي واحدة عشان تعدّلها.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: kMuted, height: 1.6),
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
                    onTap: () => _add(context, existing: list[i]),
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
