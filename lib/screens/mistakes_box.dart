import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import 'annotate_screen.dart';

/// كشكول الغلطات: صفحات كتاب الأسئلة اللي علّم فيها بالأحمر «غلط».
class MistakesBox extends StatefulWidget {
  final Subject subject;
  const MistakesBox({super.key, required this.subject});

  @override
  State<MistakesBox> createState() => _MistakesBoxState();
}

class _MistakesBoxState extends State<MistakesBox> {
  List<int>? pages;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final path = widget.subject.qPdfPath;
    final p = path == null ? <int>[] : await Annotations.mistakePages(path);
    if (mounted) setState(() => pages = p);
  }

  @override
  Widget build(BuildContext context) {
    final p = pages;
    return Box(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.close_rounded, color: Color(0xFFDC2626)),
              const SizedBox(width: 8),
              Text('غلطاتي في كتاب الأسئلة${p == null ? '' : ' (${p.length})'}',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 8),
          if (widget.subject.qPdfPath == null)
            const Text('ارفع كتاب الأسئلة من صفحة المادة.', style: TextStyle(color: kMuted))
          else if (p == null)
            const LinearProgressIndicator()
          else if (p.isEmpty)
            const Text('وإنت بتحل، علّم على الإجابة الغلط باللون الأحمر، والصفحة هتتجمع هنا.',
                style: TextStyle(color: kMuted))
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final x in p)
                  ActionChip(
                    label: Text('صفحة $x'),
                    backgroundColor: const Color(0xFFFDECEA),
                    side: BorderSide.none,
                    onPressed: () async {
                      await Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => AnnotateScreen(subject: widget.subject, page: x),
                      ));
                      _load();
                    },
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
