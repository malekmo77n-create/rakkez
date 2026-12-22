import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart' show rootBundle;

import 'models.dart';
import 'store.dart';

/// المواد اللي ليها أسئلة جاهزة جوه التطبيق.
const quizSubjects = {'so', 'sc', 'en', 'ar'};

/// سؤال واحد. type: m اختيار، t صح وغلط، e سؤال مقالي (بم تفسر).
class QuizQ {
  final String lessonId;
  final String type;
  final String q;
  final bool important; // فكرته متكررة في الكتاب
  final int page; // صفحة الشرح
  final List<String> options;
  final int answer; // رقم الاختيار الصح، أو 1/0 في صح وغلط
  final String why;
  final String model; // الإجابة النموذجية للمقالي
  final int row; // أسئلة الكلمات: رقم الكلمة في جدول الدرس
  final List<String> points; // النقط اللي بيتصحح عليها المقالي

  QuizQ.fromJson(this.lessonId, Map<String, dynamic> j)
      : type = j['t'] as String,
        q = j['q'] as String,
        important = j['k'] == 1,
        page = j['p'] as int,
        options = (j['o'] as List? ?? []).map((e) => '$e').toList(),
        answer = j['a'] as int? ?? 0,
        row = j['r'] as int? ?? -1,
        why = j['w'] as String? ?? '',
        model = j['m'] as String? ?? '',
        points = (j['s'] as List? ?? []).map((e) => '$e').toList();

  /// مفتاح ثابت للسؤال (عشان نفتكر جاوبه قبل كده ولا لأ).
  late final String key = '$lessonId:${_hash(q)}';

  /// الإجابة الصح كنص واحد (للبطاقات والنتيجة).
  String get answerText => switch (type) {
        'm' => options[answer],
        't' => answer == 1 ? 'صح' : 'غلط',
        _ => model,
      };

  String get cardFront => type == 't' ? 'صح ولا غلط؟\n$q' : q;
  String get cardBack => why.isEmpty ? answerText : '$answerText\n$why';

  static String _hash(String s) {
    var h = 5381;
    for (final c in s.codeUnits) {
      h = ((h * 33) ^ c) & 0x7fffffff;
    }
    return h.toRadixString(36);
  }
}

class QuizLesson {
  final String id;
  final String unit;
  final String title;
  final int from;
  final int to;
  final List<QuizQ> questions;
  final List<List<String>> words; // كلمات الدرس الجاهزة (نفس أعمدة جدول الكلمات)
  final List<QuizQ> wordQuestions; // أسئلة المعاني والمضاد

  /// الكلمات من غير عناوين الأقسام (العنوان أول خانة فيه #).
  List<List<String>> get wordRows => [for (final r in words) if (r.first != '#') r];

  /// مفتاح الكلمة لما يختارها لليلة الامتحان.
  String wordKey(List<String> row) => '$id|${row.first}';

  QuizLesson.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        unit = j['unit'] as String,
        title = j['title'] as String,
        from = j['from'] as int,
        to = j['to'] as int,
        questions = [
          for (final q in j['q'] as List) QuizQ.fromJson(j['id'] as String, q as Map<String, dynamic>),
        ],
        words = [
          for (final r in j['v'] as List? ?? []) [for (final c in r as List) '$c'],
        ],
        wordQuestions = [
          for (final q in j['vq'] as List? ?? []) QuizQ.fromJson(j['id'] as String, q as Map<String, dynamic>),
        ];
}

class QuizBank {
  final String subjectId;
  final int pages; // عدد صفحات ملف الشرح اللي الأسئلة متظبطة عليه
  final List<QuizLesson> lessons;
  QuizBank(this.subjectId, this.pages, this.lessons);

  static final _cache = <String, QuizBank>{};

  static Future<QuizBank> load(String subjectId) async {
    final old = _cache[subjectId];
    if (old != null) return old;
    final j = jsonDecode(await rootBundle.loadString('assets/quiz/$subjectId.json')) as Map<String, dynamic>;
    return _cache[subjectId] = QuizBank(subjectId, j['pages'] as int, [
      for (final l in j['lessons'] as List) QuizLesson.fromJson(l as Map<String, dynamic>),
    ]);
  }

  List<QuizQ> get allWordQuestions => [for (final l in lessons) ...l.wordQuestions];
  int get wordCount => lessons.fold(0, (n, l) => n + l.wordRows.length);

  static QuizBank? cached(String subjectId) => _cache[subjectId];

  /// بنحمّل كل الأسئلة وقت فتح التطبيق، عشان الجدول يعرف كل درس بينتهي فين.
  static Future<void> loadAll() async {
    for (final id in quizSubjects) {
      try {
        await load(id);
      } catch (_) {}
    }
  }

  /// حدود الدروس بأرقام صفحات الكتاب المرفوع: (الدرس، أول صفحة، آخر صفحة).
  List<(QuizLesson, int, int)> bounds(Subject s) => [
        for (final l in lessons)
          if (lessonRange(s, l) case (final a, final b)) (l, a, b),
      ];

  /// «ملخص الشرح»: غلاف وبعده كل درس في 3 صفحات بنفس ترتيب دروس الأسئلة.
  static const summaryLessonPages = 3;
  int get summaryPages => 1 + summaryLessonPages * lessons.length;
  bool isSummary(Subject s) => s.pdfPath != null && s.pageCount == summaryPages;

  /// الفرق بين أرقام صفحات الأسئلة والكتاب المرفوع.
  /// null = الكتاب المرفوع مش هو ملف الشرح، فمش هنقول أرقام صفحات غلط.
  int? _offset(Subject s) {
    if (s.pdfPath == null || s.pageCount == 0) return null;
    final d = pages - s.pageCount;
    if (d == 0) return 0;
    // كتاب العربي: أول 23 صفحة مراجعة وفهرس، وممكن تكون اتشالت من الأول
    if (s.id == 'ar' && d > 0 && d <= 23) return d;
    return null;
  }

  /// أول وآخر صفحة للدرس في الكتاب المرفوع، أو null لو مش معروف.
  (int, int)? lessonRange(Subject s, QuizLesson l) {
    if (isSummary(s)) {
      final first = 2 + summaryLessonPages * lessons.indexOf(l);
      return (first, first + summaryLessonPages - 1);
    }
    final a = bookPage(s, l.from);
    final b = bookPage(s, l.to);
    return a == null || b == null ? null : (a, b);
  }

  /// رقم صفحة الشرح في الكتاب المرفوع، أو null لو مش معروف.
  /// في الملخص بنرجّع أول صفحة في الدرس اللي الصفحة دي منه.
  int? bookPage(Subject s, int page) {
    if (isSummary(s)) {
      var i = lessons.lastIndexWhere((l) => l.from <= page);
      if (i < 0) i = 0;
      return 2 + summaryLessonPages * i;
    }
    final o = _offset(s);
    if (o == null) return null;
    final p = page - o;
    return p >= 1 && p <= s.pageCount ? p : null;
  }

  /// كام صفحة خلصها من الدرس: (اللي خلصه، كل صفحات الدرس).
  /// null = مش عارفين (مفيش خطة، أو الدرس قبل أول صفحة في خطته).
  (int, int)? progress(Subject s, QuizLesson l) {
    if (!s.hasPlan) return null;
    final r = lessonRange(s, l);
    if (r == null) return null;
    final (a, b) = r;
    var read = 0;
    var total = 0;
    var known = false;
    for (final p in s.studyPagesIn(a, b)) {
      total++;
      final late = s.catchTo > 0 && p >= s.catchFrom && p <= s.catchTo;
      if (late) {
        known = true;
        if (p < s.catchCurrent) read++;
      } else if (p < s.fromPage) {
        read++; // قبل بداية خطته، فبنعتبره عدّاها
      } else {
        known = true;
        if (p < s.currentPage) read++;
      }
    }
    return known && total > 0 ? (read, total) : null;
  }

  /// الدرس خلص بس لو كل صفحاته خلصت. null = مش عارفين.
  bool? studied(AppStore store, Subject s, QuizLesson l) {
    if (store.lessonsDone.containsKey(l.id)) return true; // علّم عليه بنفسه إنه خلص
    final p = progress(s, l);
    return p == null ? null : p.$1 == p.$2;
  }

  /// يختار أسئلة الامتحان: اللي ما شافهاش الأول، وبعدها اللي غلط فيها، وبعدها الأقدم.
  /// ومنوّعة: أغلبها اختيار، ومعاها صح وغلط ومقالي.
  static List<QuizQ> pick(AppStore store, List<QuizQ> from, int n) {
    final rnd = Random();
    double rank(QuizQ q) {
      final r = store.quizSeen[q.key];
      if (r == null) return rnd.nextDouble();
      if (r[0] < 100) return 1 + rnd.nextDouble();
      return 2 + r[1] / 100000.0; // الأقدم الأول
    }

    final ranked = [for (final q in from) (rank(q), q)]..sort((a, b) => a.$1.compareTo(b.$1));
    final left = [for (final r in ranked) r.$2];
    final out = <QuizQ>[];
    void take(String type, int count) {
      for (var i = 0; i < count; i++) {
        final k = left.indexWhere((q) => q.type == type);
        if (k < 0) return;
        out.add(left.removeAt(k));
      }
    }

    final small = max(1, n ~/ 5);
    take('m', n - 2 * small);
    take('t', small);
    take('e', small);
    while (out.length < n && left.isNotEmpty) {
      out.add(left.removeAt(0));
    }
    const order = {'m': 0, 't': 1, 'e': 2};
    out.sort((a, b) => order[a.type]!.compareTo(order[b.type]!));
    return out;
  }
}

/// 3.0 تبقى 3، و3.5 تفضل 3.5
String scoreText(double v) {
  final r = (v * 10).round() / 10;
  return r == r.roundToDouble() ? '${r.round()}' : '$r';
}
