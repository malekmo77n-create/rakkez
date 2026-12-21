import 'package:flutter/material.dart';

import '../card_photo.dart';
import '../main.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';

/// صور الحصة: صور السبورة أو كشكول المدرس، كل صورة معاها اسم الدرس.
class ClassPhotosScreen extends StatelessWidget {
  final Subject subject;
  const ClassPhotosScreen({super.key, required this.subject});

  Future<void> _add(BuildContext context) async {
    final path = await pickCardPhoto(context);
    if (path == null || !context.mounted) return;
    final last = subject.classPhotos.isNotEmpty ? subject.classPhotos.first['c'] as String? ?? '' : '';
    final ctrl = TextEditingController(text: last);
    final caption = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('الصورة دي من أنهي درس؟'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'مثلًا: الدرس التاني - الكهربية'),
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(c, ctrl.text.trim()),
            child: const Text('احفظ'),
          ),
        ],
      ),
    );
    await store.addClassPhoto(subject, path, caption ?? '');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('صور حصص ${subject.name}')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context),
        icon: const Icon(Icons.add_a_photo),
        label: const Text('صورة جديدة'),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final list = subject.classPhotos;
          if (list.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text('صوّر السبورة أو كشكول المدرس في الحصة، والصورة هتتحفظ هنا ومعاها اسم الدرس.',
                    textAlign: TextAlign.center, style: TextStyle(color: kMuted, height: 1.6)),
              ),
            );
          }
          // نجمع الصور حسب اسم الدرس
          final groups = <String, List<Map<String, dynamic>>>{};
          for (final p in list) {
            final k = (p['c'] as String? ?? '').isEmpty ? 'من غير اسم' : p['c'] as String;
            groups.putIfAbsent(k, () => []).add(p);
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              for (final g in groups.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 8),
                  child: Text(g.key, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: subject.c)),
                ),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.8,
                  children: [
                    for (final p in g.value)
                      Stack(
                        children: [
                          Positioned.fill(child: PhotoView(p['p'] as String, height: 400)),
                          PositionedDirectional(
                            bottom: 0,
                            start: 0,
                            end: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: const BoxDecoration(
                                color: Color(0x99000000),
                                borderRadius: BorderRadius.vertical(bottom: Radius.circular(10)),
                              ),
                              child: Text(
                                dateLabel(DateTime.tryParse(p['d'] as String? ?? '') ?? DateTime.now()),
                                style: const TextStyle(color: Colors.white, fontSize: 12),
                              ),
                            ),
                          ),
                          PositionedDirectional(
                            top: 4,
                            end: 4,
                            child: IconButton.filledTonal(
                              tooltip: 'امسح الصورة',
                              onPressed: () async {
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (c) => AlertDialog(
                                    title: const Text('تمسح الصورة دي؟'),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لأ')),
                                      TextButton(
                                          onPressed: () => Navigator.pop(c, true),
                                          child: const Text('امسح', style: TextStyle(color: kDanger))),
                                    ],
                                  ),
                                );
                                if (ok == true) await store.deleteClassPhoto(subject, p);
                              },
                              icon: const Icon(Icons.delete_outline, size: 18),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
