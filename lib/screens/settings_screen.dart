import 'package:flutter/material.dart';

import '../backup_actions.dart';
import '../dnd.dart';
import '../main.dart';
import '../notifications.dart';
import '../store.dart';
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
                      'أول ما الجلسة تبدأ الرسايل والإشعارات تسكت، والمكالمات والمنبه يوصلوا عادي. ولما الجلسة تخلص يرجع زي ما كان.'),
                ),
              ),
              const SizedBox(height: 12),
              Box(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SwitchListTile(
                      value: store.cardReminder,
                      onChanged: (v) => store.setCardReminder(v, store.cardReminderHour),
                      secondary: const Icon(Icons.style_outlined),
                      title: const Text('تذكير البطاقات كل يوم', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('إشعار كل يوم يفكرك تراجع البطاقات، وتختار المواد.'),
                    ),
                    if (store.cardReminder)
                      ListTile(
                        title: const Text('الساعة'),
                        trailing: DropdownButton<int>(
                          value: store.cardReminderHour,
                          underline: const SizedBox(),
                          items: [
                            for (final h in [8, 14, 16, 18, 19, 20, 21, 22])
                              DropdownMenuItem(value: h, child: Text(timeLabel(DateTime(2000, 1, 1, h)))),
                          ],
                          onChanged: (h) {
                            if (h != null) store.setCardReminder(true, h);
                          },
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Box(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: ListTile(
                  leading: const Icon(Icons.notifications_outlined, color: kPrimary),
                  title: const Text('جرّب الإشعارات', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('يبعتلك إشعار دلوقتي وإشعار بعد دقيقة، عشان تتأكد إن مواعيد المذاكرة هتوصلك.'),
                  onTap: () async {
                    final msg = await Notif.test(store);
                    if (!context.mounted) return;
                    showDialog(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: const Text('تجربة الإشعارات'),
                        content: Text('$msg\n\nلو الإشعار اللي بعد دقيقة ما وصلش: من إعدادات الموبايل ← التطبيقات ← ركّز ← البطارية، اختار «غير مقيد».'),
                        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('تمام'))],
                      ),
                    );
                  },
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
              const SizedBox(height: 12),
              Box(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.save_alt, color: kPrimary),
                      title: const Text('احفظ نسخة احتياطية', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('ملف واحد فيه كل حاجة: الجدول والبطاقات والدرجات والحلول والصور والكتب.'),
                      onTap: () => saveBackup(context),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.settings_backup_restore, color: kPrimary),
                      title: const Text('رجّع نسخة احتياطية', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('لو غيّرت الموبايل أو مسحت التطبيق، اختار الملف وكل حاجة ترجع.'),
                      onTap: () => restoreBackup(context),
                    ),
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
