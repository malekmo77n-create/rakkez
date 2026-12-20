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
  });

  Color get c => Color(color);
  bool get hasPlan => toPage > 0 && fromPage > 0 && toPage >= fromPage;
  int get totalPages => hasPlan ? toPage - fromPage + 1 : 0;
  int get remainingPages => hasPlan && currentPage <= toPage ? toPage - currentPage + 1 : 0;
  double get progress {
    if (!hasPlan) return 0;
    return ((currentPage - fromPage) / totalPages).clamp(0.0, 1.0);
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

  Session({
    required this.id,
    required this.subjectId,
    required this.start,
    this.minutes = 40,
    this.status = 'planned',
    this.fromPage = 0,
    this.toPage = 0,
  });

  DateTime get end => start.add(Duration(minutes: minutes));
  bool get hasPages => fromPage > 0 && toPage >= fromPage;
  String get pagesText => hasPages ? 'صفحة $fromPage لـ $toPage' : 'مذاكرة ومراجعة حرة';

  Map<String, dynamic> toJson() => {
        'id': id,
        'subjectId': subjectId,
        'start': start.toIso8601String(),
        'minutes': minutes,
        'status': status,
        'fromPage': fromPage,
        'toPage': toPage,
      };

  factory Session.fromJson(Map<String, dynamic> j) => Session(
        id: j['id'],
        subjectId: j['subjectId'],
        start: DateTime.parse(j['start']),
        minutes: j['minutes'] ?? 40,
        status: j['status'] ?? 'planned',
        fromPage: j['fromPage'] ?? 0,
        toPage: j['toPage'] ?? 0,
      );
}

class Flashcard {
  final String id;
  final String subjectId;
  String front;
  String back;
  DateTime due;
  int interval;

  Flashcard({
    required this.id,
    required this.subjectId,
    required this.front,
    required this.back,
    required this.due,
    this.interval = 0,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'subjectId': subjectId,
        'front': front,
        'back': back,
        'due': due.toIso8601String(),
        'interval': interval,
      };

  factory Flashcard.fromJson(Map<String, dynamic> j) => Flashcard(
        id: j['id'],
        subjectId: j['subjectId'],
        front: j['front'],
        back: j['back'],
        due: DateTime.parse(j['due']),
        interval: j['interval'] ?? 0,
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
