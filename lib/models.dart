import 'package:flutter/material.dart';

class Subject {
  final String id;
  final String name;
  final int color;
  int priority; // 0 = قليل، 1 = عادي، 2 = تركيز عالي
  bool active;
  String? pdfPath;
  String? pdfName;
  int pageCount;
  int fromPage;
  int toPage;
  int currentPage; // أول صفحة لسه ما اتذاكرتش
  int pagesPerSession;
  DateTime? targetDate;
  DateTime? examDate;
  Set<int> hardPages;
  Map<int, String> notes;
  Set<int> skipPages; // صفحات أسئلة وتمارين مش بتدخل في المذاكرة
  // كتاب الأسئلة (ملف منفصل بيتحل منه، مش داخل في الجدول)
  String? qPdfPath;
  String? qPdfName;
  int qPageCount;
  int qLastPage;
  // ملف الإجابات + الصفحات اللي وقف فيها (رقم الصفحة ← اليوم اللي وقف فيه)
  String? aPdfPath;
  String? aPdfName;
  int aPageCount;
  Map<int, String> stuck;
  // وضع اللحاق: صفحات متأخرة ليها جلسات إضافية
  int catchFrom;
  int catchTo;
  int catchCurrent;
  int catchPps;
  // صفحة القوانين: كل عنصر {t: نص، ink: رسمة}
  List<Map<String, dynamic>> formulas;
  // صور الحصة: كل عنصر {p: مسار الصورة، c: اسم الدرس، d: التاريخ}
  List<Map<String, dynamic>> classPhotos;
  // جدول الكلمات (عربي: الكلمة/المعنى/المضاد/المفرد والجمع، English: Word/المعنى)
  List<List<String>> vocab;

  Subject({
    required this.id,
    required this.name,
    required this.color,
    this.priority = 1,
    this.active = true,
    this.pdfPath,
    this.pdfName,
    this.pageCount = 0,
    this.fromPage = 0,
    this.toPage = 0,
    this.currentPage = 0,
    this.pagesPerSession = 0,
    this.targetDate,
    this.examDate,
    Set<int>? hardPages,
    Map<int, String>? notes,
    Set<int>? skipPages,
    this.qPdfPath,
    this.qPdfName,
    this.qPageCount = 0,
    this.qLastPage = 1,
    this.aPdfPath,
    this.aPdfName,
    this.aPageCount = 0,
    Map<int, String>? stuck,
    this.catchFrom = 0,
    this.catchTo = 0,
    this.catchCurrent = 0,
    this.catchPps = 0,
    List<Map<String, dynamic>>? formulas,
    List<Map<String, dynamic>>? classPhotos,
    List<List<String>>? vocab,
  })  : vocab = vocab ?? [],
        stuck = stuck ?? {},
        formulas = formulas ?? [],
        classPhotos = classPhotos ?? [],
        hardPages = hardPages ?? {},
        notes = notes ?? {},
        skipPages = skipPages ?? {};

  bool isStudyPage(int p) => !skipPages.contains(p);

  bool get hasCatchUp => catchTo > 0 && catchCurrent <= catchTo && catchPps > 0;
  int get catchRemaining => hasCatchUp ? countStudy(catchCurrent, catchTo) : 0;
  int get catchTotal => catchTo > 0 ? countStudy(catchFrom, catchTo) : 0;

  /// عدد صفحات المذاكرة (من غير صفحات الأسئلة) من a لـ b.
  int countStudy(int a, int b) {
    var n = 0;
    for (var p = a; p <= b; p++) {
      if (isStudyPage(p)) n++;
    }
    return n;
  }

  /// صفحات المذاكرة بس جوه مدى معين.
  List<int> studyPagesIn(int a, int b) => [for (var p = a; p <= b; p++) if (isStudyPage(p)) p];

  /// صفحات الأسئلة متجمعة في مجموعات متتالية زي 15–19.
  List<(int, int)> get skipRanges {
    final list = skipPages.toList()..sort();
    final out = <(int, int)>[];
    for (final p in list) {
      if (out.isNotEmpty && out.last.$2 == p - 1) {
        out[out.length - 1] = (out.last.$1, p);
      } else {
        out.add((p, p));
      }
    }
    return out;
  }

  /// كام صفحة اتذاكرت لحد دلوقتي (عشان المراجعة).
  int get studiedTo => hasPlan ? (currentPage - 1).clamp(fromPage - 1, toPage) : 0;

  Color get c => Color(color);
  bool get hasPlan => toPage > 0 && fromPage > 0 && toPage >= fromPage;
  int get totalPages => hasPlan ? countStudy(fromPage, toPage) : 0;
  int get remainingPages => hasPlan && currentPage <= toPage ? countStudy(currentPage, toPage) : 0;
  double get progress {
    if (!hasPlan || totalPages == 0) return 0;
    return (1 - remainingPages / totalPages).clamp(0.0, 1.0);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'color': color,
        'priority': priority,
        'active': active,
        'pdfPath': pdfPath,
        'pdfName': pdfName,
        'pageCount': pageCount,
        'fromPage': fromPage,
        'toPage': toPage,
        'currentPage': currentPage,
        'pagesPerSession': pagesPerSession,
        'targetDate': targetDate?.toIso8601String(),
        'examDate': examDate?.toIso8601String(),
        'hardPages': hardPages.toList(),
        'notes': notes.map((k, v) => MapEntry('$k', v)),
        'skipPages': skipPages.toList(),
        'qPdfPath': qPdfPath,
        'qPdfName': qPdfName,
        'qPageCount': qPageCount,
        'qLastPage': qLastPage,
        'aPdfPath': aPdfPath,
        'aPdfName': aPdfName,
        'aPageCount': aPageCount,
        'stuck': stuck.map((k, v) => MapEntry('$k', v)),
        'catchFrom': catchFrom,
        'catchTo': catchTo,
        'catchCurrent': catchCurrent,
        'catchPps': catchPps,
        'formulas': formulas,
        'classPhotos': classPhotos,
        'vocab': vocab,
      };

  factory Subject.fromJson(Map<String, dynamic> j) => Subject(
        id: j['id'],
        name: j['name'],
        color: j['color'],
        priority: j['priority'] ?? 1,
        active: j['active'] ?? true,
        pdfPath: j['pdfPath'],
        pdfName: j['pdfName'],
        pageCount: j['pageCount'] ?? 0,
        fromPage: j['fromPage'] ?? 0,
        toPage: j['toPage'] ?? 0,
        currentPage: j['currentPage'] ?? 0,
        pagesPerSession: j['pagesPerSession'] ?? 0,
        targetDate: j['targetDate'] != null ? DateTime.parse(j['targetDate']) : null,
        examDate: j['examDate'] != null ? DateTime.parse(j['examDate']) : null,
        hardPages: Set<int>.from((j['hardPages'] as List? ?? []).map((e) => e as int)),
        notes: (j['notes'] as Map? ?? {}).map((k, v) => MapEntry(int.parse('$k'), '$v')),
        skipPages: Set<int>.from((j['skipPages'] as List? ?? []).map((e) => e as int)),
        qPdfPath: j['qPdfPath'],
        qPdfName: j['qPdfName'],
        qPageCount: j['qPageCount'] ?? 0,
        qLastPage: j['qLastPage'] ?? 1,
        aPdfPath: j['aPdfPath'],
        aPdfName: j['aPdfName'],
        aPageCount: j['aPageCount'] ?? 0,
        stuck: (j['stuck'] as Map? ?? {}).map((k, v) => MapEntry(int.parse('$k'), '$v')),
        catchFrom: j['catchFrom'] ?? 0,
        catchTo: j['catchTo'] ?? 0,
        catchCurrent: j['catchCurrent'] ?? 0,
        catchPps: j['catchPps'] ?? 0,
        formulas: (j['formulas'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
        classPhotos: (j['classPhotos'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
        vocab: (j['vocab'] as List? ?? []).map((r) => (r as List).map((c) => '$c').toList()).toList(),
      );
}

/// اسم صفحة «القوانين» حسب المادة، واسم العنصر الواحد فيها.
String formulasTitle(Subject s) => switch (s.id) {
      'sc' || 'ma' => 'القوانين',
      'so' => 'التواريخ والمعلومات المهمة',
      'en' => 'القواعد (Grammar)',
      _ => 'القواعد',
    };

String formulaItem(Subject s) => switch (s.id) {
      'sc' || 'ma' => 'قانون',
      'so' => 'معلومة',
      _ => 'قاعدة',
    };

/// أعمدة جدول الكلمات للمادة (فاضي = المادة مالهاش جدول).
List<String> vocabColumns(Subject s) => switch (s.id) {
      'ar' => const ['الكلمة', 'المعنى', 'المضاد', 'المفرد / الجمع'],
      'en' => const ['Word', 'المعنى'],
      _ => const [],
    };

String vocabTitle(Subject s) => s.id == 'en' ? 'الكلمات الصعبة (Vocabulary)' : 'المعاني والمضاد';

List<Subject> defaultSubjects() => [
      Subject(id: 'ar', name: 'عربي', color: 0xFF2E7D5B),
      Subject(id: 'en', name: 'English', color: 0xFF2453D6),
      Subject(id: 'sc', name: 'Science', color: 0xFF7A3FC4),
      Subject(id: 'ma', name: 'Maths', color: 0xFFC2410C),
      Subject(id: 'so', name: 'دراسات اجتماعية', color: 0xFFA16207),
    ];

class Session {
  final int id;
  final String subjectId;
  DateTime start;
  int minutes;
  String status; // planned, done, cancelled, missed
  int fromPage;
  int toPage;
  bool review;
  bool catchUp; // جلسة لحاق إضافية
  bool extra; // «كمّل مذاكرة»: صفحات زيادة بعد ما الجلسة خلصت

  Session({
    required this.id,
    required this.subjectId,
    required this.start,
    this.minutes = 40,
    this.status = 'planned',
    this.fromPage = 0,
    this.toPage = 0,
    this.review = false,
    this.catchUp = false,
    this.extra = false,
  });

  DateTime get end => start.add(Duration(minutes: minutes));
  bool get hasPages => fromPage > 0 && toPage >= fromPage;
  String get pagesText {
    if (!hasPages) return catchUp ? 'لحاق' : 'مذاكرة ومراجعة حرة';
    if (catchUp) return 'لحاق: صفحة $fromPage لـ $toPage';
    return review ? 'مراجعة صفحة $fromPage لـ $toPage' : 'صفحة $fromPage لـ $toPage';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'subjectId': subjectId,
        'start': start.toIso8601String(),
        'minutes': minutes,
        'status': status,
        'fromPage': fromPage,
        'toPage': toPage,
        'review': review,
        'catchUp': catchUp,
        'extra': extra,
      };

  factory Session.fromJson(Map<String, dynamic> j) => Session(
        id: j['id'],
        subjectId: j['subjectId'],
        start: DateTime.parse(j['start']),
        minutes: j['minutes'] ?? 40,
        status: j['status'] ?? 'planned',
        fromPage: j['fromPage'] ?? 0,
        toPage: j['toPage'] ?? 0,
        review: j['review'] ?? false,
        catchUp: j['catchUp'] ?? false,
        extra: j['extra'] ?? false,
      );
}

class Flashcard {
  final String id;
  final String subjectId;
  String front;
  String back;
  DateTime due;
  int interval;
  int lapses;
  int grade; // آخر تقييم: -1 لسه، 0 صعب، 1 متوسط، 2 سهل
  List<dynamic> frontInk; // رسمة السؤال (خطوط محفوظة كـ JSON)
  List<dynamic> backInk; // رسمة الإجابة
  String? frontImage; // صورة السؤال (ممكن تبقى فيها السؤال والإجابة مع بعض)
  String? backImage; // صورة الإجابة

  Flashcard({
    required this.id,
    required this.subjectId,
    required this.front,
    required this.back,
    required this.due,
    this.interval = 0,
    this.lapses = 0,
    this.grade = -1,
    List<dynamic>? frontInk,
    List<dynamic>? backInk,
    this.frontImage,
    this.backImage,
  })  : frontInk = frontInk ?? [],
        backInk = backInk ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'subjectId': subjectId,
        'front': front,
        'back': back,
        'due': due.toIso8601String(),
        'interval': interval,
        'lapses': lapses,
        'grade': grade,
        'frontInk': frontInk,
        'backInk': backInk,
        'frontImage': frontImage,
        'backImage': backImage,
      };

  factory Flashcard.fromJson(Map<String, dynamic> j) => Flashcard(
        id: j['id'],
        subjectId: j['subjectId'],
        front: j['front'],
        back: j['back'],
        due: DateTime.parse(j['due']),
        interval: j['interval'] ?? 0,
        lapses: j['lapses'] ?? 0,
        grade: j['grade'] ?? -1,
        frontInk: j['frontInk'] as List? ?? [],
        backInk: j['backInk'] as List? ?? [],
        frontImage: j['frontImage'],
        backImage: j['backImage'],
      );
}

class StudyLog {
  final DateTime date;
  final String subjectId;
  final int minutes;
  final int pages;

  StudyLog({required this.date, required this.subjectId, required this.minutes, required this.pages});

  Map<String, dynamic> toJson() =>
      {'date': date.toIso8601String(), 'subjectId': subjectId, 'minutes': minutes, 'pages': pages};

  factory StudyLog.fromJson(Map<String, dynamic> j) => StudyLog(
        date: DateTime.parse(j['date']),
        subjectId: j['subjectId'],
        minutes: j['minutes'] ?? 0,
        pages: j['pages'] ?? 0,
      );
}

/// مراجعة سريعة لصفحات اتذاكرت قبل كده، بترجع بعد 1 و3 و7 و14 يوم.
class ReviewItem {
  final String id;
  final String subjectId;
  final int fromPage;
  final int toPage;
  DateTime due;
  int step;

  ReviewItem({
    required this.id,
    required this.subjectId,
    required this.fromPage,
    required this.toPage,
    required this.due,
    this.step = 0,
  });

  String get pagesText => 'صفحة $fromPage لـ $toPage';

  Map<String, dynamic> toJson() => {
        'id': id,
        'subjectId': subjectId,
        'fromPage': fromPage,
        'toPage': toPage,
        'due': due.toIso8601String(),
        'step': step,
      };

  factory ReviewItem.fromJson(Map<String, dynamic> j) => ReviewItem(
        id: j['id'],
        subjectId: j['subjectId'],
        fromPage: j['fromPage'],
        toPage: j['toPage'],
        due: DateTime.parse(j['due']),
        step: j['step'] ?? 0,
      );
}
