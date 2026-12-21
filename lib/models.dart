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
  })  : hardPages = hardPages ?? {},
        notes = notes ?? {},
        skipPages = skipPages ?? {};

  bool isStudyPage(int p) => !skipPages.contains(p);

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
      );
}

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

  Session({
    required this.id,
    required this.subjectId,
    required this.start,
    this.minutes = 40,
    this.status = 'planned',
    this.fromPage = 0,
    this.toPage = 0,
    this.review = false,
  });

  DateTime get end => start.add(Duration(minutes: minutes));
  bool get hasPages => fromPage > 0 && toPage >= fromPage;
  String get pagesText {
    if (!hasPages) return 'مذاكرة ومراجعة حرة';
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

  Flashcard({
    required this.id,
    required this.subjectId,
    required this.front,
    required this.back,
    required this.due,
    this.interval = 0,
    this.lapses = 0,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'subjectId': subjectId,
        'front': front,
        'back': back,
        'due': due.toIso8601String(),
        'interval': interval,
        'lapses': lapses,
      };

  factory Flashcard.fromJson(Map<String, dynamic> j) => Flashcard(
        id: j['id'],
        subjectId: j['subjectId'],
        front: j['front'],
        back: j['back'],
        due: DateTime.parse(j['due']),
        interval: j['interval'] ?? 0,
        lapses: j['lapses'] ?? 0,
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
