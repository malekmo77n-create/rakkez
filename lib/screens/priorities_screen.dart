import 'package:flutter/material.dart';

import '../main.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'free_time_screen.dart';
import 'main_shell.dart';

class PrioritiesScreen extends StatefulWidget {
  const PrioritiesScreen({super.key});

  @override
  State<PrioritiesScreen> createState() => _PrioritiesScreenState();
}

class _PrioritiesScreenState extends State<PrioritiesScreen> {
  static const labels = ['قليل', 'عادي', 'تركيز عالي'];

  Future<void> _pickExam(Subject s) async {
    final now = DateTime.now();
    var initial = s.examDate ?? now.add(const Duration(days: 30));
    if (initial.isBefore(now)) initial = now.add(const Duration(days: 1));
    final d = await showDatePicker(
      context: context,
      helpText: 'ميعاد امتحان ${s.name}',
      initialDate: initial,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (d == null) return;
    await store.setExamDate(s, d);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final active = store.subjects.where((s) => s.active).toList();
    final totalW = active.fold<double>(0, (a, s) => a + store.weight(s));
    final sessions = store.freeSessionCount;

    return Scaffold(
      appBar: AppBar(
        title: const Text('إعداد الأسبوع'),
        bottom: const PreferredSize(preferredSize: Size.fromHeight(10), child: StepsBar(step: 2)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          children: [
            const Text('هتذاكر إيه الأسبوع ده؟', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('اختار المواد، وحدد هتركز على أنهي مادة أكتر، وحط ميعاد امتحان كل مادة.',
                style: TextStyle(fontSize: 15, color: kMuted)),
            const SizedBox(height: 14),
            for (final s in store.subjects)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Box(
                  padding: const EdgeInsets.fromLTRB(14, 6, 8, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(radius: 6, backgroundColor: s.c),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(s.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          ),
                          if (s.active && totalW > 0)
                            Text('${(sessions * store.weight(s) / totalW).round()} جلسة',
                                style: const TextStyle(fontSize: 13, color: kMuted, fontWeight: FontWeight.w600)),
                          Switch(
                            value: s.active,
                            onChanged: (v) async {
                              await store.setActive(s, v);
                              setState(() {});
                            },
                          ),
                        ],
                      ),
                      if (s.active)
                        SegmentedButton<int>(
                          showSelectedIcon: false,
                          segments: [
                            for (int i = 0; i < 3; i++) ButtonSegment(value: i, label: Text(labels[i])),
                          ],
                          selected: {s.priority},
                          onSelectionChanged: (v) async {
                            await store.setPriority(s, v.first);
                            setState(() {});
                          },
                          style: ButtonStyle(
                            backgroundColor: WidgetStateProperty.resolveWith(
                              (st) => st.contains(WidgetState.selected) ? s.c : null,
                            ),
                            foregroundColor: WidgetStateProperty.resolveWith(
                              (st) => st.contains(WidgetState.selected) ? Colors.white : kMuted,
                            ),
                          ),
                        ),
                      if (s.active)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            onPressed: () => _pickExam(s),
                            icon: const Icon(Icons.event, size: 18),
                            label: Text(s.examDate == null
                                ? 'حدد ميعاد الامتحان'
                                : 'الامتحان: ${dateLabel(s.examDate!)}'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: FilledButton(
            onPressed: active.isEmpty
                ? null
                : () async {
                    await store.generateWeek();
                    if (!context.mounted) return;
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const MainShell()),
                      (_) => false,
                    );
                  },
            child: const Text('اعمل جدولي'),
          ),
        ),
      ),
    );
  }
}
