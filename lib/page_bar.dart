import 'package:flutter/material.dart';

import 'theme.dart';

/// بيسأله عايز يروح صفحة كام. بيرجّع null لو قفل أو كتب رقم مش موجود.
Future<int?> askPage(BuildContext context, int count) async {
  var text = '';
  int? parse() {
    final p = int.tryParse(text.trim());
    return p != null && p >= 1 && (count == 0 || p <= count) ? p : null;
  }

  return showDialog<int>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: const Text('روح لصفحة كام؟'),
        content: TextField(
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(hintText: count > 0 ? 'من 1 لـ $count' : 'رقم الصفحة'),
          onChanged: (v) => set(() => text = v),
          onSubmitted: (_) {
            final p = parse();
            if (p != null) Navigator.pop(c, p);
          },
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          FilledButton(
            onPressed: parse() == null ? null : () => Navigator.pop(c, parse()),
            child: const Text('روح'),
          ),
        ],
      ),
    ),
  );
}

/// شريط الصفحات: هو في صفحة كام، وينط لأي صفحة، ويرجع لمكانه بدوسة.
class PageBar extends StatefulWidget {
  final int page;
  final int count;
  final int? back; // المكان اللي نط منه
  final ValueChanged<int> onJump;
  final VoidCallback onBack;
  final VoidCallback onStay;
  const PageBar({
    super.key,
    required this.page,
    required this.count,
    required this.back,
    required this.onJump,
    required this.onBack,
    required this.onStay,
  });

  @override
  State<PageBar> createState() => _PageBarState();
}

class _PageBarState extends State<PageBar> {
  double? drag; // مكان الشريط وهو لسه بيسحب

  @override
  Widget build(BuildContext context) {
    if (widget.count < 1) return const SizedBox.shrink();
    final shown = drag?.round() ?? widget.page;
    final max = widget.count.toDouble();
    return Material(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.back != null)
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: widget.onBack,
                      icon: const Icon(Icons.undo),
                      label: Text('ارجع لمكاني: صفحة ${widget.back}'),
                    ),
                  ),
                  TextButton(onPressed: widget.onStay, child: const Text('هكمّل من هنا')),
                ],
              ),
            Row(
              children: [
                TextButton(
                  onPressed: () async {
                    final p = await askPage(context, widget.count);
                    if (p != null && mounted) widget.onJump(p);
                  },
                  child: Text('صفحة $shown من ${widget.count}',
                      style: const TextStyle(fontWeight: FontWeight.w800, color: kPrimary)),
                ),
                if (widget.count > 1)
                  Expanded(
                    child: Slider(
                      min: 1,
                      max: max,
                      value: (drag ?? widget.page.toDouble()).clamp(1.0, max),
                      onChanged: (v) => setState(() => drag = v),
                      onChangeEnd: (v) {
                        setState(() => drag = null);
                        widget.onJump(v.round());
                      },
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
