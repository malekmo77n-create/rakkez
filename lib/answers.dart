import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'models.dart';
import 'quiz.dart';

/// مكان إجابة صفحة: من صفحة لصفحة في ملف الإجابات، وبداية شرح الدرس في كتاب الشرح.
class AnswerSpot {
  final int? from;
  final int? to;
  final int? explain;
  /// اسم الدرس اللي الشرح هيفتح عليه. null = امتحان على أكتر من درس.
  final String? lesson;
  /// الملف اللي في خانة الإجابات مش ملف الإجابات الجاهز (كتاب شرح مثلًا).
  final bool wrongFile;
  const AnswerSpot({this.from, this.to, this.explain, this.lesson, this.wrongFile = false});
}

/// بيربط كل صفحة في ملفات الأسئلة الجاهزة بصفحة إجابتها.
/// لو الملف المرفوع مختلف (عدد صفحاته غير المتوقع) بنرجّع فاضي بدل ما نفتح صفحة غلط.
class AnswerMap {
  static Map<String, dynamic>? _data;

  static Future<AnswerSpot> find(Subject s, int page) async {
    _data ??= jsonDecode(await rootBundle.loadString('assets/answers/map.json')) as Map<String, dynamic>;
    final m = _data![s.id] as Map<String, dynamic>?;
    if (m == null) return const AnswerSpot();
    final q = m['q'] as List;
    if (s.qPageCount != q.length || page < 1 || page > q.length) return const AnswerSpot();
    final r = q[page - 1] as List;
    final bank = QuizBank.cached(s.id);
    final (explain, lesson) = _explain(s, bank, m, page);
    final same = s.aPageCount == m['pages'];
    return AnswerSpot(
      from: same ? r[0] as int : null,
      to: same ? r[1] as int : null,
      explain: explain,
      lesson: lesson,
      wrongFile: !same,
    );
  }

  /// في الملخص: `s` فيها الصفحة نفسها، و1 (الفهرس) لو الامتحان على أكتر من درس.
  /// في كتاب الشرح الأصلي: `e` فيها أول صفحة في الدرس.
  static (int?, String?) _explain(Subject s, QuizBank? bank, Map<String, dynamic> m, int page) {
    if (bank == null) return (null, null);
    final at = (m['s'] as List)[page - 1] as int;
    final title = at == 1 ? null : bank.lessons[(at - 2) ~/ QuizBank.summaryLessonPages].title;
    if (bank.isSummary(s)) return (at, title);
    return (bank.bookPage(s, (m['e'] as List)[page - 1] as int), title);
  }
}
