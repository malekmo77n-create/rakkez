import 'package:flutter/material.dart';

import '../dnd.dart';
import '../main.dart';
import '../theme.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const _rates = [0.3, 0.45, 0.6];
  static const _rateLabels = ['بطيء', 'عادي', 'سريع'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          var rateIndex = 1;
          for (int i = 0; i < _rates.length; i++) {
            if ((store.ttsRate - _rates[i]).abs() < 0.01) rateIndex = i;
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              Box(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SwitchListTile(
                      value: store.ttsEnabled,
                      onChanged: store.setTts,
                      secondary: const Icon(Icons.record_voice_over),
                      title: const Text('قراية الصفحة بصوت عالي', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('بيظهر زرار سماعة في شاشة المذاكرة. بيشتغل مع الكتب اللي فيها كلام مكتوب، مش صور.'),
                    ),
                    if (store.ttsEnabled)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text('سرعة القراية', style: TextStyle(color: kMuted, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 6),
                            SegmentedButton<int>(
                              showSelectedIcon: false,
                              segments: [
                                for (int i = 0; i < 3; i++) ButtonSegment(value: i, label: Text(_rateLabels[i])),
                              ],
                              selected: {rateIndex},
                              onSelectionChanged: (v) => store.setTtsRate(_rates[v.first]),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Box(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: SwitchListTile(
                  value: store.dndEnabled,
                  onChanged: (v) async {
                    await store.setDnd(v);
                    if (!v || await Dnd.allowed()) return;
                    if (!context.mounted) return;
                    final go = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: const Text('محتاجين إذن'),
                        content: const Text(
                            'عشان التطبيق يشغّل «عدم الإزعاج» لوحده، لازم تسمحله مرة واحدة.\n\nهفتحلك الإعدادات: دوّر على «ركّز» وشغّل المفتاح اللي جنبه، وبعدين ارجع.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('بعدين')),
                          FilledButton(
                            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                            onPressed: () => Navigator.pop(c, true),
                            child: const Text('افتح الإعدادات'),
                          ),
                        ],
                      ),
                    );
                    if (go == true) await Dnd.openSettings();
                  },
                  secondary: const Icon(Icons.do_not_disturb_on_outlined),
                  title: const Text('عدم الإزعاج وقت المذاكرة', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text(
                      'أول ما الجلسة تبدأ الموبايل يسكت (الرسايل والمكالمات)، والمنبه بس اللي يرن. ولما الجلسة تخلص يرجع زي ما كان.'),
                ),
              ),
              const SizedBox(height: 12),
              Box(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: SwitchListTile(
                  value: store.notifSound,
                  onChanged: store.setNotifSound,
                  secondary: const Icon(Icons.notifications_active),
                  title: const Text('صوت الإشعارات', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('لو قفلته، إشعار وقت المذاكرة هيوصل من غير صوت ولا اهتزاز.'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
