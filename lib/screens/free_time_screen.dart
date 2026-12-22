import 'package:flutter/material.dart';

import '../backup_actions.dart';
import '../main.dart';
import '../store.dart';
import '../theme.dart';
import 'priorities_screen.dart';

class FreeTimeScreen extends StatefulWidget {
  const FreeTimeScreen({super.key});

  @override
  State<FreeTimeScreen> createState() => _FreeTimeScreenState();
}

class _FreeTimeScreenState extends State<FreeTimeScreen> {
  late Set<String> sel = {...store.freeSlots};

  void _toggle(String k) => setState(() => sel.contains(k) ? sel.remove(k) : sel.add(k));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: Navigator.of(context).canPop(),
        title: const Text('إعداد الأسبوع'),
        bottom: const PreferredSize(preferredSize: Size.fromHeight(10), child: StepsBar(step: 1)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          children: [
            const Text('إمتى إنت فاضي؟', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text(
              'المس الخانات اللي تقدر تذاكر فيها. كل خانة ساعتين، وهتتحفظ للأسابيع الجاية.',
              style: TextStyle(fontSize: 15, color: kMuted, height: 1.5),
            ),
            const SizedBox(height: 16),
            Box(
              padding: const EdgeInsets.all(10),
              child: Column(
                children: [
                  Row(
                    children: [
                      const SizedBox(width: 44),
                      for (final d in dayShort)
                        Expanded(
                          child: Text(d,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: kMuted)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  for (final h in slotHours)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 44,
                            child: Text(hourLabel(h),
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kMuted)),
                          ),
                          for (int d = 0; d < 7; d++) Expanded(child: _cell('$d-$h', '${dayNames[d]} ${hourLabel(h)}')),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Box(
              color: const Color(0xFFE6ECFB),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  const Icon(Icons.schedule, color: kPrimary),
                  const SizedBox(width: 10),
                  Text('عندك ${sel.length * 2} ساعة فاضية الأسبوع ده',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF1A3FA8))),
                ],
              ),
            ),
            if (!store.setupDone) ...[
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () => restoreBackup(context),
                icon: const Icon(Icons.settings_backup_restore),
                label: const Text('معايا نسخة احتياطية، رجّعها'),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: FilledButton(
            onPressed: sel.isEmpty
                ? null
                : () async {
                    await store.setFreeSlots(sel);
                    if (!context.mounted) return;
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PrioritiesScreen()));
                  },
            child: const Text('التالي'),
          ),
        ),
      ),
    );
  }

  Widget _cell(String key, String label) {
    final on = sel.contains(key);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2.5),
      child: Semantics(
        button: true,
        selected: on,
        label: label,
        child: GestureDetector(
          onTap: () => _toggle(key),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            height: 44,
            decoration: BoxDecoration(
              color: on ? kPrimary : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: on ? kPrimary : const Color(0xFFC9D2E1), width: 1.5),
            ),
          ),
        ),
      ),
    );
  }
}

class StepsBar extends StatelessWidget {
  final int step;
  const StepsBar({super.key, required this.step});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          for (int i = 1; i <= 2; i++)
            Expanded(
              child: Container(
                height: 6,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: i <= step ? kPrimary : kLine,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
