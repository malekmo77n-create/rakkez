import 'dart:convert';
import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rakkez/answers.dart';
import 'package:rakkez/book_pdf.dart';
import 'package:rakkez/models.dart';
import 'package:rakkez/quiz.dart';
import 'package:rakkez/store.dart';

QuizBank bank(String id) {
  final j = jsonDecode(File('assets/quiz/$id.json').readAsStringSync()) as Map<String, dynamic>;
  return QuizBank(id, j['pages'] as int, [
    for (final l in j['lessons'] as List) QuizLesson.fromJson(l as Map<String, dynamic>),
  ]);
}

Subject book(String id, int pages) => Subject(id: id, name: id, color: 0, pdfPath: 'x', pageCount: pages);

void main() {
  const summary = {'sc': 31, 'so': 34, 'ar': 58, 'en': 55};
  final answers = jsonDecode(File('assets/answers/map.json').readAsStringSync()) as Map<String, dynamic>;

  for (final e in summary.entries) {
    test('${e.key}: summary and original book point to the same lesson', () {
      final b = bank(e.key);
      final old = book(e.key, b.pages);
      final now = book(e.key, e.value);
      expect(b.isSummary(now), isTrue);
      expect(b.isSummary(old), isFalse);
      final before = b.bounds(old);
      final after = b.bounds(now);
      expect(before.length, b.lessons.length);
      expect(after.length, b.lessons.length);
      expect(after.first.$2, 2);
      expect(after.last.$3, e.value);
      for (var i = 0; i < b.lessons.length; i++) {
        final l = b.lessons[i];
        final (_, a, z) = after[i];
        expect(b.bookPage(now, l.from), a);
        for (final q in l.questions) {
          expect(b.bookPage(now, q.page), a, reason: '${l.id} p${q.page}');
        }
        // بداية الدرس تفضل بداية، ونهايته تفضل نهاية
        expect(AppStore.samePlace(before, after, before[i].$2), a);
        expect(AppStore.samePlace(before, after, before[i].$3 + 1), z + 1);
      }
      var last = 0;
      for (var p = 1; p <= b.pages + 1; p++) {
        final n = AppStore.samePlace(before, after, p);
        expect(n, greaterThanOrEqualTo(last));
        expect(n, inInclusiveRange(2, e.value + 1));
        last = n;
      }
      // «بص على شرح الدرس»: الملخص والكتاب الأصلي لازم يفتحوا نفس الدرس
      final m = answers[e.key] as Map;
      final sp = m['s'] as List;
      expect(sp.length, (m['q'] as List).length);
      for (var i = 0; i < sp.length; i++) {
        if (sp[i] == 1) continue;
        expect(sp[i], inInclusiveRange(2, e.value));
        final l = b.lessons[((sp[i] as int) - 2) ~/ 3];
        expect((m['e'] as List)[i], l.from, reason: 'question page ${i + 1}');
      }
      for (final p in m['e'] as List) {
        expect(b.bookPage(now, p as int), inInclusiveRange(2, e.value));
      }
    });
  }

  test('moving a plan to the summary keeps his place', () {
    final b = bank('sc');
    final before = b.bounds(book('sc', b.pages));
    final after = b.bounds(book('sc', 31));
    // واقف في أول الدرس الرابع = خلص 3 دروس = صفحة 11 في الملخص
    expect(AppStore.samePlace(before, after, b.lessons[3].from), 11);
  });

  test('solved question files open on the same page, old answer files do not', () {
    for (final e in answers.entries) {
      final n = ((e.value as Map)['q'] as List).length;
      final s = Subject(id: e.key, name: e.key, color: 0)..qPageCount = n;
      s.aPageCount = n;
      expect(AnswerMap.isSolved(s), isTrue);
      s.aPageCount = (e.value as Map)['pages'] as int;
      expect(AnswerMap.isSolved(s), isFalse);
    }
  });

  test('the reader stays on the same line when a page gets its real size', () {
    const before = Rect.fromLTWH(10, 1000, 400, 500);
    const after = Rect.fromLTWH(10, 850, 340, 425);
    expect(keepSpot(1000, before, after), 850);
    expect(keepSpot(1250, before, after), 850 + 212.5);
  });
}
