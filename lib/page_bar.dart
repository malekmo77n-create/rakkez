import 'package:flutter/material.dart';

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
