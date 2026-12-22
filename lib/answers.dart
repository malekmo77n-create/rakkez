import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'models.dart';
import 'quiz.dart';

/// مكان إجابة صفحة: من صفحة لصفحة في ملف الإجابات، وبداية شرح الدرس في كتاب الشرح.
class AnswerSpot {
  final int? from;
  final int? to;
  final int? explain;
  const AnswerSpot({this.from, this.to, this.explain});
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
    final same = s.aPageCount == m['pages'];
    return AnswerSpot(
      from: same ? r[0] as int : null,
      to: same ? r[1] as int : null,
      explain: QuizBank.cached(s.id)?.bookPage(s, (m['e'] as List)[page - 1] as int),
    );
  }
}
