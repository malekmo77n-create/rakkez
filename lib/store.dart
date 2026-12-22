import 'dart:io';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'notifications.dart';
import 'quiz.dart';

/// أيام الأسبوع بالترتيب المصري: السبت أولًا.
const dayNames = ['السبت', 'الأحد', 'الاتنين', 'التلات', 'الأربع', 'الخميس', 'الجمعة'];
const dayShort = ['سبت', 'أحد', 'اتنين', 'تلات', 'أربع', 'خميس', 'جمعة'];

/// بداية كل خانة فراغ (كل خانة ساعتين = جلستين).
const slotHours = [10, 12, 14, 16, 18, 20];
const sessionMinutes = 40;

int dayIndex(DateTime d) => (d.weekday + 1) % 7; // السبت = 0
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String hourLabel(int h) {
  if (h < 12) return '$h ص';
  if (h == 12) return '12 م';
  return '${h - 12} م';
}

String timeLabel(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  return '$h:$m ${t.hour < 12 ? 'ص' : 'م'}';
}

String dayLabel(DateTime t) {
  final today = dateOnly(DateTime.now());
  final d = dateOnly(t);
  final diff = d.difference(today).inDays;
  if (diff == 0) return 'النهارده';
  if (diff == 1) return 'بكرة';
  if (diff == -1) return 'امبارح';
  return dayNames[dayIndex(t)];
}

String dateLabel(DateTime t) => '${dayNames[dayIndex(t)]} ${t.day}/${t.month}';

class AppStore extends ChangeNotifier {
  List<Subject> subjects = defaultSubjects();
  Set<String> freeSlots = {};
  bool setupDone = false;
  List<Session> sessions = [];
  List<Flashcard> cards = [];
  List<StudyLog> logs = [];
  int points = 0;
  int streak = 0;
  String? lastStudyDay;
  int nextId = 1;
  List<ReviewItem> reviews = [];
  bool ttsEnabled = true;
  double ttsRate = 0.45;
  bool notifSound = true;
  bool dndEnabled = false;
  bool cardReminder = true;
  int cardReminderHour = 20;
  // أسئلة الدروس: آخر نتيجة لكل سؤال [النسبة من 100، رقم اليوم]
  Map<String, List<int>> quizSeen = {};
  // درجات الامتحانات: كل درس (أو امتحان سريع) وآخر درجاته {s: الدرجة، n: من كام، d: التاريخ}
  Map<String, List<Map<String, dynamic>>> quizScores = {};
  // دروس علّم بنفسه إنها خلصت: رقم الدرس ← الصفحة اللي كان واقف عندها قبلها
  Map<String, int> lessonsDone = {};
  // الكلمات اللي اختارها بالنجمة عشان تظهرله ليلة الامتحان، لكل مادة
  Map<String, List<String>> examWords = {};
  bool lessonPace = false; // اتظبط عدد صفحات الجلسة على نهايات الدروس

  /// بعد كام يوم المراجعة ترجع، خطوة بخطوة.
  static const reviewDays = [1, 3, 7, 14];

  static const _key = 'rakkez_state_v1';

  Subject subject(String id) => subjects.firstWhere((s) => s.id == id);
  Session? sessionById(int id) {
    for (final s in sessions) {
      if (s.id == id) return s;
    }
    return null;
  }

  // ---------- الحفظ ----------

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        _apply(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        // لو البيانات بايظة نبدأ من الأول
      }
    }
    _markMissed();
    if (!lessonPace) {
      // أول مرة بعد التحديث: نظبط السرعة عشان الجلسات تقف عند نهاية الدرس ومع كده يلحق ميعاده
      for (final s in subjects) {
        if (s.hasPlan && s.pagesPerSession > 0 && s.remainingPages > 0) {
          s.pagesPerSession =
              paceFor(s, s.currentPage, s.toPage, (s.remainingPages / s.pagesPerSession).ceil());
        }
      }
      lessonPace = true;
    }
    _refreshPages();
  }

  /// يقرا كل البيانات من JSON. بيرمي خطأ لو البيانات بايظة.
  void _apply(Map<String, dynamic> j) {
    subjects = (j['subjects'] as List).map((e) => Subject.fromJson(e)).toList();
    freeSlots = Set<String>.from(j['freeSlots'] ?? []);
    setupDone = j['setupDone'] ?? false;
    sessions = (j['sessions'] as List? ?? []).map((e) => Session.fromJson(e)).toList();
    cards = (j['cards'] as List? ?? []).map((e) => Flashcard.fromJson(e)).toList();
    logs = (j['logs'] as List? ?? []).map((e) => StudyLog.fromJson(e)).toList();
    points = j['points'] ?? 0;
    streak = j['streak'] ?? 0;
    lastStudyDay = j['lastStudyDay'];
    nextId = j['nextId'] ?? 1;
    reviews = (j['reviews'] as List? ?? []).map((e) => ReviewItem.fromJson(e)).toList();
    ttsEnabled = j['ttsEnabled'] ?? true;
    ttsRate = (j['ttsRate'] as num?)?.toDouble() ?? 0.45;
    notifSound = j['notifSound'] ?? true;
    dndEnabled = j['dndEnabled'] ?? false;
    cardReminder = j['cardReminder'] ?? true;
    cardReminderHour = j['cardReminderHour'] ?? 20;
    quizSeen = (j['quizSeen'] as Map? ?? {})
        .map((k, v) => MapEntry('$k', (v as List).map((e) => (e as num).toInt()).toList()));
    quizScores = (j['quizScores'] as Map? ?? {})
        .map((k, v) => MapEntry('$k', (v as List).map((e) => Map<String, dynamic>.from(e as Map)).toList()));
    lessonsDone = (j['lessonsDone'] as Map? ?? {}).map((k, v) => MapEntry('$k', (v as num).toInt()));
    examWords = (j['examWords'] as Map? ?? {})
        .map((k, v) => MapEntry('$k', (v as List).map((e) => '$e').toList()));
    lessonPace = j['lessonPace'] ?? false;
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode({
        'subjects': subjects.map((s) => s.toJson()).toList(),
        'freeSlots': freeSlots.toList(),
        'setupDone': setupDone,
        'sessions': sessions.map((s) => s.toJson()).toList(),
        'cards': cards.map((c) => c.toJson()).toList(),
        'logs': logs.map((l) => l.toJson()).toList(),
        'points': points,
        'streak': streak,
        'lastStudyDay': lastStudyDay,
        'nextId': nextId,
        'reviews': reviews.map((r) => r.toJson()).toList(),
        'ttsEnabled': ttsEnabled,
        'ttsRate': ttsRate,
        'notifSound': notifSound,
        'dndEnabled': dndEnabled,
        'cardReminder': cardReminder,
        'cardReminderHour': cardReminderHour,
        'quizSeen': quizSeen,
        'quizScores': quizScores,
        'lessonsDone': lessonsDone,
        'examWords': examWords,
        'lessonPace': lessonPace,
      }),
    );
  }

  // ---------- النسخة الاحتياطية ----------

  /// كل بيانات التطبيق كنص واحد.
  Future<String> exportState() async {
    await _save();
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_key) ?? '{}';
  }

  /// يتأكد إن بيانات النسخة سليمة قبل ما نلمس أي حاجة.
  static void checkState(String raw) {
    AppStore()._apply(jsonDecode(raw) as Map<String, dynamic>);
  }

  /// يحط بيانات النسخة مكان الحالية.
  Future<void> importState(String raw) async {
    checkState(raw);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, raw);
    await load();
    await _commit();
  }

  /// بعد أي تغيير: نحسب الصفحات من جديد، نحفظ، نحدث الشاشة والإشعارات.
  Future<void> _commit() async {
    _refreshPages();
    notifyListeners();
    await _save();
    await Notif.rescheduleAll(this);
  }

  Future<void> refreshOnResume() async {
    final before = sessions.where((s) => s.status == 'missed').length;
    _markMissed();
    if (sessions.where((s) => s.status == 'missed').length != before) await _commit();
  }

  void _markMissed() {
    final now = DateTime.now();
    for (final s in sessions) {
      if (s.status == 'planned' && s.end.isBefore(now)) s.status = 'missed';
    }
  }

  // ---------- الجدول ----------

  /// كل مواعيد الجلسات الممكنة في الأيام السبعة الجاية حسب أوقات الفراغ.
  List<DateTime> _slotTimes() {
    final now = DateTime.now();
    final today = dateOnly(now);
    final times = <DateTime>[];
    for (int d = 0; d < 7; d++) {
      final day = today.add(Duration(days: d));
      final idx = dayIndex(day);
      for (final h in slotHours) {
        if (!freeSlots.contains('$idx-$h')) continue;
        for (final t in [
          DateTime(day.year, day.month, day.day, h),
          DateTime(day.year, day.month, day.day, h + 1),
        ]) {
          if (t.isAfter(now.add(const Duration(minutes: 2)))) times.add(t);
        }
      }
    }
    return times;
  }

  bool examSoon(Subject s) {
    if (s.examDate == null) return false;
    final days = dateOnly(s.examDate!).difference(dateOnly(DateTime.now())).inDays;
    return days >= 0 && days <= 14;
  }

  double weight(Subject s) => (s.priority + 1) * (examSoon(s) ? 2.0 : 1.0);

  int get plannedThisWeek => sessions.where((s) => s.status == 'planned').length;
  int get freeSessionCount => _slotTimes().length;

  /// يعمل جدول الأيام السبعة الجاية من الأول.
  Future<void> generateWeek() async {
    sessions.removeWhere((s) => s.status == 'planned' && !s.catchUp);
    final times = _slotTimes();
    final act = subjects.where((s) => s.active).toList();
    if (act.isNotEmpty && times.isNotEmpty) {
      final assigned = {for (final s in act) s.id: 0};
      String? lastId;
      for (final t in times) {
        act.sort((a, b) {
          final ra = assigned[a.id]! / weight(a);
          final rb = assigned[b.id]! / weight(b);
          if ((ra - rb).abs() > 1e-9) return ra.compareTo(rb);
          // ما نكررش نفس المادة ورا بعض لو فيه بديل
          if (a.id == lastId) return 1;
          if (b.id == lastId) return -1;
          return weight(b).compareTo(weight(a));
        });
        final s = act.first;
        assigned[s.id] = assigned[s.id]! + 1;
        lastId = s.id;
        sessions.add(Session(id: nextId++, subjectId: s.id, start: t, minutes: sessionMinutes));
      }
      for (final s in act) {
        _computePace(s, assigned[s.id]!);
      }
    }
    setupDone = true;
    await _commit();
  }

  int sessionsPerWeek(String subjectId) =>
      sessions.where((s) => s.subjectId == subjectId && s.status == 'planned' && !s.catchUp).length;

  /// كام جلسة هتبقى للمادة لحد التاريخ المطلوب.
  int totalSessionsUntilTarget(Subject s, {int? perWeek, DateTime? target}) {
    final pw = perWeek ?? sessionsPerWeek(s.id);
    final t = target ?? s.targetDate;
    if (pw == 0) return 0;
    final days = t == null ? 14 : dateOnly(t).difference(dateOnly(DateTime.now())).inDays + 1;
    return max(1, (pw * max(1, days) / 7).floor());
  }

  void _computePace(Subject s, int perWeek) {
    if (!s.hasPlan) {
      s.pagesPerSession = 0;
      return;
    }
    final total = totalSessionsUntilTarget(s, perWeek: perWeek);
    s.pagesPerSession = total == 0 ? 0 : paceFor(s, s.currentPage, s.toPage, total);
  }

  /// آخر صفحة في كل درس (بأرقام الكتاب المرفوع). فاضية لو المادة مالهاش دروس معروفة.
  Set<int> _lessonEnds(Subject s) {
    final b = QuizBank.cached(s.id)?.bounds(s) ?? const [];
    if (b.isEmpty) return const {};
    return {
      for (final x in b) x.$3,
      // المقدمة الطويلة قبل أول درس (زي مراجعة العربي) تتحسب لوحدها
      if (b.first.$2 > 10) b.first.$2 - 1,
    };
  }

  /// لو الصفحة جوه درس علّم إنه خلصه، بيرجع أول صفحة بعده.
  int _afterDone(Subject s, int page) {
    if (lessonsDone.isEmpty) return page;
    var p = page;
    for (final (l, a, b) in QuizBank.cached(s.id)?.bounds(s) ?? const <(QuizLesson, int, int)>[]) {
      if (p >= a && p <= b && lessonsDone.containsKey(l.id)) p = b + 1;
    }
    return p;
  }

  /// كام جلسة محتاجها من start لـ limit لو كل جلسة n صفحة وبتقف عند نهاية الدرس.
  int sessionsNeeded(Subject s, int start, int limit, int n) {
    if (n <= 0) return 0;
    var p = _afterDone(s, start);
    var count = 0;
    while (p <= limit) {
      final part = _take(s, p, n, limit);
      if (part == null) break;
      count++;
      p = _afterDone(s, part.$2 + 1);
    }
    return count;
  }

  /// عدد صفحات الجلسة اللي يخليه يخلص في [total] جلسة، مع الوقوف عند نهاية كل درس.
  /// لو مش ممكن من غير جلسات طويلة أوي، بيرجع أقرب حاجة ليها.
  int paceFor(Subject s, int start, int limit, int total) {
    if (total <= 0) return 0;
    final pages = s.countStudy(start, limit);
    if (pages <= 0) return 0;
    final base = (pages / total).ceil();
    var best = base;
    var bestCount = sessionsNeeded(s, start, limit, base);
    for (var n = base + 1; bestCount > total && n <= base * 2 + 1; n++) {
      final c = sessionsNeeded(s, start, limit, n);
      if (c < bestCount) {
        best = n;
        bestCount = c;
      }
    }
    return best;
  }

  /// يوزع الصفحات الباقية على الجلسات الجاية بالترتيب.
  /// بيتخطى صفحات الأسئلة، وبيرجع (أول صفحة، آخر صفحة) لعدد n صفحة مذاكرة.
  /// وبيقف عند آخر صفحة في الدرس، فالجلسة الواحدة ما بتدخلش على الدرس اللي بعده.
  (int, int)? _take(Subject subj, int start, int n, int limit, {bool byLesson = true}) {
    final ends = byLesson ? _lessonEnds(subj) : const <int>{};
    var q = start;
    while (q <= limit && !subj.isStudyPage(q)) {
      q++;
    }
    if (q > limit) return null;
    final first = q;
    var last = q;
    var got = 0;
    while (q <= limit && got < n) {
      if (subj.isStudyPage(q)) {
        got++;
        last = q;
      }
      if (ends.contains(q)) return (first, last);
      q++;
    }
    // لو فاضل في الدرس صفحة أو اتنين بس، ياخدهم في نفس الجلسة بدل جلسة لوحدهم
    for (var e = q; e <= limit; e++) {
      if (!ends.contains(e)) continue;
      final left = subj.countStudy(last + 1, e);
      if (left > 0 && left <= n ~/ 3) last = e;
      break;
    }
    return (first, last);
  }

  /// يوزع الصفحات الباقية على الجلسات الجاية بالترتيب.
  void _refreshPages() {
    for (final subj in subjects) {
      final planned = sessions
          .where((s) => s.subjectId == subj.id && s.status == 'planned' && !s.catchUp && !s.extra)
          .toList()
        ..sort((a, b) => a.start.compareTo(b.start));

      if (subj.hasPlan && subj.currentPage <= subj.toPage) {
        subj.currentPage = min(_afterDone(subj, subj.currentPage), subj.toPage + 1);
      }
      if (subj.hasCatchUp) {
        subj.catchCurrent = min(_afterDone(subj, subj.catchCurrent), subj.catchTo + 1);
        if (!subj.hasCatchUp) {
          sessions.removeWhere((x) => x.subjectId == subj.id && x.catchUp && x.status == 'planned');
        }
      }
      var p = subj.currentPage;
      // لما الصفحات الجديدة تخلص، الجلسات الباقية بتبقى مراجعة شاملة للي اتذاكر
      final studiedTo = subj.studiedTo;
      final chunk = max(4, subj.pagesPerSession * 2);
      var r = subj.fromPage;
      for (final s in planned) {
        final fresh = subj.hasPlan && subj.pagesPerSession > 0 && p <= subj.toPage
            ? _take(subj, p, subj.pagesPerSession, subj.toPage)
            : null;
        (int, int)? rev;
        if (fresh == null && subj.hasPlan && studiedTo >= subj.fromPage) {
          rev = _take(subj, r, chunk, studiedTo, byLesson: false) ??
              _take(subj, subj.fromPage, chunk, studiedTo, byLesson: false);
        }
        if (fresh != null) {
          s.fromPage = fresh.$1;
          s.toPage = fresh.$2;
          s.review = false;
          p = _afterDone(subj, fresh.$2 + 1);
        } else if (rev != null) {
          s.fromPage = rev.$1;
          s.toPage = rev.$2;
          s.review = true;
          r = rev.$2 + 1;
        } else {
          s.fromPage = 0;
          s.toPage = 0;
          s.review = false;
        }
      }

      // جلسات اللحاق ليها صفحاتها لوحدها
      final catchList = sessions
          .where((s) => s.subjectId == subj.id && s.status == 'planned' && s.catchUp && !s.extra)
          .toList()
        ..sort((a, b) => a.start.compareTo(b.start));
      var c = subj.catchCurrent;
      for (final s in catchList) {
        final part = subj.hasCatchUp && c <= subj.catchTo ? _take(subj, c, subj.catchPps, subj.catchTo) : null;
        if (part != null) {
          s.fromPage = part.$1;
          s.toPage = part.$2;
          c = _afterDone(subj, part.$2 + 1);
        } else {
          s.fromPage = 0;
          s.toPage = 0;
        }
        s.review = false;
      }
    }
  }

  Session? get nextSession {
    final now = DateTime.now();
    final list = sessions.where((s) => s.status == 'planned' && s.end.isAfter(now)).toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    return list.isEmpty ? null : list.first;
  }

  List<DateTime> availableTimes({Session? except}) {
    final taken = sessions
        .where((s) => s.status == 'planned' && s != except)
        .map((s) => s.start.millisecondsSinceEpoch)
        .toSet();
    return _slotTimes().where((t) => !taken.contains(t.millisecondsSinceEpoch)).toList();
  }

  Future<void> setFreeSlots(Set<String> slots) async {
    freeSlots = slots;
    await _save();
    notifyListeners();
  }

  Future<void> setPriority(Subject s, int p) async {
    s.priority = p;
    notifyListeners();
    await _save();
  }

  Future<void> setActive(Subject s, bool v) async {
    s.active = v;
    notifyListeners();
    await _save();
  }

  // ---------- الكتاب والخطة ----------

  /// بيرجّع true لو نقل خطته من الكتاب القديم لنفس الدروس في الكتاب الجديد.
  Future<bool> setBook(Subject s, String path, String name, int pageCount) async {
    final bank = QuizBank.cached(s.id);
    final oldCount = s.pageCount;
    final before = bank?.bounds(s) ?? const <(QuizLesson, int, int)>[];
    s.pdfPath = path;
    s.pdfName = name;
    s.pageCount = pageCount;
    var moved = false;
    if (!s.hasPlan) {
      s.fromPage = bank?.isSummary(s) ?? false ? 2 : 1; // صفحة 1 في الملخص غلاف
      s.toPage = pageCount;
      s.currentPage = s.fromPage;
    } else if (oldCount != pageCount) {
      final after = bank?.bounds(s) ?? const <(QuizLesson, int, int)>[];
      if (before.isNotEmpty && after.isNotEmpty) {
        _movePages(s, (p) => samePlace(before, after, p));
        moved = true;
      } else if (s.toPage > pageCount || s.catchTo > pageCount) {
        // كتاب أقصر ومش عارفين دروسه: على الأقل ما نطلبش صفحات مش موجودة
        _movePages(s, (p) => min(p, pageCount + 1));
      }
      _computePace(s, sessionsPerWeek(s.id));
    }
    await _commit();
    return moved;
  }

  /// نفس المكان من نفس الدرس في الكتاب الجديد (نص الدرس بيبقى نص الدرس).
  static int samePlace(List<(QuizLesson, int, int)> before, List<(QuizLesson, int, int)> after, int page) {
    for (final (l, a, b) in before) {
      if (page > b) continue;
      final i = after.indexWhere((x) => x.$1.id == l.id);
      if (i < 0) continue;
      final (_, na, nb) = after[i];
      if (page <= a) return na;
      return na + (page - a) * (nb - na + 1) ~/ (b - a + 1);
    }
    return after.last.$3 + 1;
  }

  /// ينقل كل أرقام الصفحات المحفوظة للمادة. [at] بتدي الصفحة الجديدة، وممكن تبقى بعد آخر صفحة بواحدة.
  void _movePages(Subject s, int Function(int) at) {
    int last(int from, int to) => max(from, at(to + 1) - 1); // آخر صفحة في المدى
    int page(int p) => min(at(p), s.pageCount);

    final oldLeft = s.catchRemaining;
    final from = page(s.fromPage);
    s.toPage = last(from, s.toPage);
    s.currentPage = max(from, min(at(s.currentPage), s.toPage + 1));
    s.fromPage = from;

    if (s.catchTo > 0) {
      final cf = page(s.catchFrom);
      s.catchTo = last(cf, s.catchTo);
      s.catchCurrent = max(cf, min(at(s.catchCurrent), s.catchTo + 1));
      s.catchFrom = cf;
      if (oldLeft > 0 && s.catchPps > 0) {
        final times = (oldLeft / s.catchPps).ceil();
        s.catchPps = max(1, ((s.catchTo - s.catchCurrent + 1) / times).ceil());
      }
    }

    s.skipPages = {}; // صفحات أسئلة الكتاب القديم مالهاش معنى هنا
    s.hardPages = {for (final p in s.hardPages) page(p)};
    final notes = <int, String>{};
    for (final p in s.notes.keys.toList()..sort()) {
      final n = page(p);
      notes[n] = notes.containsKey(n) ? '${notes[n]}\n${s.notes[p]}' : s.notes[p]!;
    }
    s.notes = notes;

    // المراجعات: لو اتنين بقوا على نفس الصفحات نسيب الأقرب معاد
    final seen = <String>{};
    final mine = reviews.where((r) => r.subjectId == s.id).toList()..sort((a, b) => a.due.compareTo(b.due));
    for (final r in mine) {
      final f = page(r.fromPage);
      r.toPage = min(s.pageCount, last(f, r.toPage));
      r.fromPage = f;
      if (!seen.add('$f-${r.toPage}')) reviews.remove(r);
    }

    final bank = QuizBank.cached(s.id);
    for (final l in bank?.lessons ?? const <QuizLesson>[]) {
      final was = lessonsDone[l.id];
      if (was != null && was > 0) lessonsDone[l.id] = at(was);
    }
    sessions.removeWhere((x) => x.subjectId == s.id && x.status == 'planned' && x.extra);
  }

  Future<void> updatePlan(Subject s, int from, int to, DateTime target) async {
    s.fromPage = from;
    s.toPage = to;
    if (s.currentPage < from || s.currentPage > to + 1) s.currentPage = from;
    s.targetDate = target;
    _computePace(s, sessionsPerWeek(s.id));
    await _commit();
  }

  Future<void> setExamDate(Subject s, DateTime? d) async {
    s.examDate = d;
    await _commit();
  }

  // ---------- كتاب الأسئلة ----------

  Future<void> setQBook(Subject s, String path, String name, int count) async {
    s.qPdfPath = path;
    s.qPdfName = name;
    s.qPageCount = count;
    s.qLastPage = 1;
    s.stuck.clear(); // أرقام الصفحات بتاعة الملف القديم
    notifyListeners();
    await _save();
  }

  Future<void> setABook(Subject s, String path, String name, int count) async {
    s.aPdfPath = path;
    s.aPdfName = name;
    s.aPageCount = count;
    notifyListeners();
    await _save();
  }

  /// بيحفظ صفحة وقف فيها، أو بيشيلها لما يعرف يحلها.
  Future<void> setStuck(Subject s, int page, bool on) async {
    if (on) {
      s.stuck[page] = dateOnly(DateTime.now()).toIso8601String();
    } else {
      s.stuck.remove(page);
    }
    notifyListeners();
    await _save();
  }

  Future<void> setQPage(Subject s, int page) async {
    s.qLastPage = page;
    await _save();
  }

  // ---------- وضع اللحاق ----------

  /// بيعمل جلسات إضافية للصفحات المتأخرة في المواعيد اللي اختارها، لمدة كام يوم.
  Future<int> startCatchUp(Subject s, int from, int to, int days, List<int> hours) async {
    sessions.removeWhere((x) => x.subjectId == s.id && x.catchUp && x.status == 'planned');
    final now = DateTime.now();
    final today = dateOnly(now);
    final times = <DateTime>[];
    for (int d = 0; d < days; d++) {
      final day = today.add(Duration(days: d));
      for (final h in hours) {
        final t = DateTime(day.year, day.month, day.day, h);
        if (t.isAfter(now.add(const Duration(minutes: 2)))) times.add(t);
      }
    }
    s.catchFrom = from;
    s.catchTo = to;
    s.catchCurrent = from;
    s.catchPps = times.isEmpty ? 0 : paceFor(s, from, to, times.length);
    for (final t in times) {
      sessions.add(Session(id: nextId++, subjectId: s.id, start: t, minutes: sessionMinutes, catchUp: true));
    }
    await _commit();
    return times.length;
  }

  Future<void> stopCatchUp(Subject s) async {
    sessions.removeWhere((x) => x.subjectId == s.id && x.catchUp && x.status == 'planned');
    s.catchFrom = 0;
    s.catchTo = 0;
    s.catchCurrent = 0;
    s.catchPps = 0;
    await _commit();
  }

  /// «كمّل مذاكرة»: جلسة صغيرة دلوقتي بالصفحتين اللي بعد كده.
  /// لو كان بيلحق بيكمّل في المتأخر، غير كده بيكمّل في الصفحات الجديدة.
  Future<Session?> makeExtraSession(Subject subj, {required bool catchUp, int count = 2}) async {
    (int, int)? part;
    if (catchUp && subj.hasCatchUp) {
      part = _take(subj, subj.catchCurrent, count, subj.catchTo);
    } else if (subj.hasPlan && subj.currentPage <= subj.toPage) {
      part = _take(subj, subj.currentPage, count, subj.toPage);
      catchUp = false;
    }
    if (part == null) return null;
    final s = Session(
      id: nextId++,
      subjectId: subj.id,
      start: DateTime.now(),
      minutes: 10 * subj.countStudy(part.$1, part.$2),
      catchUp: catchUp,
      extra: true,
      fromPage: part.$1,
      toPage: part.$2,
    );
    sessions.add(s);
    // الجلسات الجاية هتاخد الصفحات اللي بعد كده لما الجلسة دي تخلص
    notifyListeners();
    await _save();
    return s;
  }

  int catchSessionsLeft(Subject s) =>
      sessions.where((x) => x.subjectId == s.id && x.catchUp && x.status == 'planned').length;

  // ---------- الجلسات ----------

  Future<void> completeSession(Session s, {required bool finishedPages, required int minutesStudied}) async {
    final subj = subject(s.subjectId);
    var pages = 0;
    if (finishedPages && s.hasPages && s.catchUp) {
      pages = subj.countStudy(s.fromPage, s.toPage);
      subj.catchCurrent = s.toPage + 1;
      reviews.add(ReviewItem(
        id: '${DateTime.now().microsecondsSinceEpoch}',
        subjectId: s.subjectId,
        fromPage: s.fromPage,
        toPage: s.toPage,
        due: dateOnly(DateTime.now()).add(const Duration(days: 1)),
      ));
      if (subj.catchCurrent > subj.catchTo) {
        // خلص المتأخر! نشيل جلسات اللحاق الباقية
        sessions.removeWhere((x) => x.subjectId == subj.id && x.catchUp && x.status == 'planned');
        points += 50;
      }
    } else if (finishedPages && s.hasPages && !s.review) {
      pages = subj.countStudy(s.fromPage, s.toPage);
      subj.currentPage = s.toPage + 1;
      reviews.add(ReviewItem(
        id: '${DateTime.now().microsecondsSinceEpoch}',
        subjectId: s.subjectId,
        fromPage: s.fromPage,
        toPage: s.toPage,
        due: dateOnly(DateTime.now()).add(const Duration(days: 1)),
      ));
    }
    s.status = 'done';
    logs.add(StudyLog(date: DateTime.now(), subjectId: s.subjectId, minutes: minutesStudied, pages: pages));
    points += 10 + (finishedPages ? 5 : 0);
    _touchStreak();
    await _commit();
  }

  void _touchStreak() {
    final today = dateOnly(DateTime.now());
    final key = today.toIso8601String();
    if (lastStudyDay == key) return;
    final yesterday = today.subtract(const Duration(days: 1)).toIso8601String();
    streak = lastStudyDay == yesterday ? streak + 1 : 1;
    lastStudyDay = key;
  }

  int get currentStreak {
    if (lastStudyDay == null) return 0;
    final last = DateTime.parse(lastStudyDay!);
    final gap = dateOnly(DateTime.now()).difference(last).inDays;
    return gap <= 1 ? streak : 0;
  }

  Future<void> cancelSession(Session s) async {
    s.status = 'cancelled';
    await _commit();
  }

  Future<void> moveSession(Session s, DateTime t) async {
    s.start = t;
    s.status = 'planned';
    await _commit();
  }

  // ---------- المراجعات ----------

  List<ReviewItem> get dueReviews {
    final end = dateOnly(DateTime.now()).add(const Duration(days: 1));
    final list = reviews.where((r) => r.due.isBefore(end)).toList()..sort((a, b) => a.due.compareTo(b.due));
    return list;
  }

  ReviewItem? reviewById(String id) {
    for (final r in reviews) {
      if (r.id == id) return r;
    }
    return null;
  }

  Future<void> completeReview(ReviewItem r, {required bool remembered, required int minutesStudied}) async {
    final today = dateOnly(DateTime.now());
    if (remembered) {
      r.step++;
      if (r.step >= reviewDays.length) {
        reviews.remove(r);
      } else {
        r.due = today.add(Duration(days: reviewDays[r.step]));
      }
    } else {
      r.step = 0;
      r.due = today.add(const Duration(days: 1));
    }
    logs.add(StudyLog(date: DateTime.now(), subjectId: r.subjectId, minutes: minutesStudied, pages: 0));
    points += 5;
    _touchStreak();
    notifyListeners();
    await _save();
  }

  // ---------- أدوات الجلسة ----------

  Future<void> toggleHardPage(Subject s, int page) async {
    if (!s.hardPages.remove(page)) s.hardPages.add(page);
    notifyListeners();
    await _save();
  }

  Future<void> setSkipPages(Subject s, Set<int> pages) async {
    s.skipPages = pages;
    _computePace(s, sessionsPerWeek(s.id));
    await _commit();
  }

  Future<void> toggleSkipPage(Subject s, int page) async {
    if (!s.skipPages.remove(page)) s.skipPages.add(page);
    _computePace(s, sessionsPerWeek(s.id));
    await _commit();
  }

  Future<void> setNote(Subject s, int page, String text) async {
    if (text.trim().isEmpty) {
      s.notes.remove(page);
    } else {
      s.notes[page] = text.trim();
    }
    notifyListeners();
    await _save();
  }

  // ---------- الإعدادات ----------

  Future<void> setTts(bool v) async {
    ttsEnabled = v;
    notifyListeners();
    await _save();
  }

  Future<void> setTtsRate(double v) async {
    ttsRate = v;
    notifyListeners();
    await _save();
  }

  Future<void> setDnd(bool v) async {
    dndEnabled = v;
    notifyListeners();
    await _save();
  }

  Future<void> setCardReminder(bool v, int hour) async {
    cardReminder = v;
    cardReminderHour = hour;
    await _commit();
  }

  // ---------- القوانين وصور الحصة ----------

  Future<void> addFormula(Subject s, String text, List<dynamic> ink) async {
    s.formulas.add({'t': text, 'ink': ink});
    notifyListeners();
    await _save();
  }

  Future<void> updateFormula(Subject s, Map<String, dynamic> f, String text, List<dynamic> ink) async {
    f['t'] = text;
    f['ink'] = ink;
    notifyListeners();
    await _save();
  }

  Future<void> saveVocabRow(Subject s, int? index, List<String> row) async {
    if (index == null) {
      s.vocab.add(row);
    } else {
      s.vocab[index] = row;
    }
    notifyListeners();
    await _save();
  }

  Future<void> deleteVocabRow(Subject s, int index) async {
    s.vocab.removeAt(index);
    notifyListeners();
    await _save();
  }

  Future<void> deleteFormula(Subject s, Map<String, dynamic> f) async {
    s.formulas.remove(f);
    notifyListeners();
    await _save();
  }

  Future<void> addClassPhoto(Subject s, String path, String caption) async {
    s.classPhotos.insert(0, {'p': path, 'c': caption, 'd': DateTime.now().toIso8601String()});
    notifyListeners();
    await _save();
  }

  Future<void> deleteClassPhoto(Subject s, Map<String, dynamic> ph) async {
    s.classPhotos.remove(ph);
    try {
      File(ph['p'] as String).deleteSync();
    } catch (_) {}
    notifyListeners();
    await _save();
  }

  /// البطاقات المستحقة (أو كلها) لمجموعة مواد.
  List<Flashcard> cardsFor(Set<String> subjectIds, {bool onlyDue = true}) {
    final now = DateTime.now();
    return cards
        .where((c) => subjectIds.contains(c.subjectId) && (!onlyDue || !c.due.isAfter(now)))
        .toList();
  }

  /// أحسن وقت للمذاكرة: نسبة الجلسات اللي خلصت في كل ساعة بدأت فيها.
  /// بيرجع [(الساعة، خلص، الكل)] مترتبة من الأحسن، للساعات اللي فيها 3 جلسات على الأقل.
  List<(int, int, int)> hourStats() {
    final done = <int, int>{};
    final all = <int, int>{};
    for (final s in sessions) {
      if (s.extra || s.status == 'planned') continue;
      final h = s.start.hour;
      all[h] = (all[h] ?? 0) + 1;
      if (s.status == 'done') done[h] = (done[h] ?? 0) + 1;
    }
    final out = [
      for (final h in all.keys)
        if (all[h]! >= 3) (h, done[h] ?? 0, all[h]!),
    ];
    out.sort((a, b) => (b.$2 / b.$3).compareTo(a.$2 / a.$3));
    return out;
  }

  Future<void> setNotifSound(bool v) async {
    notifSound = v;
    await _commit();
  }

  // ---------- البطاقات ----------

  Future<void> addCard(String subjectId, String front, String back,
      {List<dynamic>? frontInk, List<dynamic>? backInk, String? frontImage, String? backImage}) async {
    cards.add(Flashcard(
      id: '${DateTime.now().microsecondsSinceEpoch}',
      subjectId: subjectId,
      front: front,
      back: back,
      due: DateTime.now(),
      frontInk: frontInk,
      backInk: backInk,
      frontImage: frontImage,
      backImage: backImage,
    ));
    notifyListeners();
    await _save();
  }

  Future<void> deleteCard(Flashcard c) async {
    cards.remove(c);
    for (final p in [c.frontImage, c.backImage]) {
      if (p == null) continue;
      try {
        File(p).deleteSync();
      } catch (_) {}
    }
    notifyListeners();
    await _save();
  }


  List<Flashcard> dueCards([String? subjectId]) {
    final now = DateTime.now();
    return cards
        .where((c) => !c.due.isAfter(now) && (subjectId == null || c.subjectId == subjectId))
        .toList();
  }

  /// grade: 0 صعب، 1 متوسط، 2 سهل
  Future<void> reviewCard(Flashcard c, int grade) async {
    c.grade = grade;
    if (grade == 0) {
      c.interval = 1;
      c.lapses++;
    } else if (grade == 1) {
      c.interval = max(2, c.interval * 2);
    } else {
      c.interval = max(4, c.interval * 3);
    }
    c.due = dateOnly(DateTime.now()).add(Duration(days: c.interval, hours: 6));
    points += 1;
    notifyListeners();
    await _save();
  }

  // ---------- امتحانات الدروس ----------

  Map<String, dynamic>? lastQuiz(String id) {
    final l = quizScores[id];
    return l == null || l.isEmpty ? null : l.last;
  }

  /// يسجل إجابة سؤال، ولو مش كاملة يضيفه لبطاقات المراجعة بتاعة بكرة.
  /// بيرجع البطاقة لو اتضافت (أو كانت موجودة ورجّعناها).
  Future<Flashcard?> answerQuiz(String subjectId, String key, double score, String front, String back) async {
    quizSeen[key] = [(score * 100).round(), DateTime.now().millisecondsSinceEpoch ~/ 86400000];
    Flashcard? card;
    if (score < 0.999) {
      final tomorrow = dateOnly(DateTime.now()).add(const Duration(days: 1, hours: 6));
      for (final c in cards) {
        if (c.subjectId == subjectId && c.front == front) card = c;
      }
      if (card == null) {
        card = Flashcard(
          id: '${DateTime.now().microsecondsSinceEpoch}',
          subjectId: subjectId,
          front: front,
          back: back,
          due: tomorrow,
        );
        cards.add(card);
      } else if (card.due.isAfter(tomorrow)) {
        card.due = tomorrow;
      }
    }
    notifyListeners();
    await _save();
    return card;
  }

  /// «أنا خلصت الدرس ده»: لدرس أخده في المدرسة أو من كتاب ورق.
  Future<void> markLesson(Subject s, QuizBank b, QuizLesson l, bool done) async {
    if (done) {
      lessonsDone[l.id] = s.currentPage;
    } else {
      final was = lessonsDone.remove(l.id) ?? 0;
      final r = b.lessonRange(s, l);
      // لو التعليم هو اللي عدّاه من الدرس، نرجّعه مكان ما كان
      if (r != null && was >= r.$1 && was <= r.$2 && s.currentPage == r.$2 + 1) s.currentPage = was;
    }
    await _commit();
  }

  bool isExamWord(String subjectId, String key) => examWords[subjectId]?.contains(key) ?? false;

  Future<void> setExamWords(String subjectId, Iterable<String> keys, bool on) async {
    final set = {...?examWords[subjectId]};
    if (on) {
      set.addAll(keys);
    } else {
      set.removeAll(keys.toSet());
    }
    examWords[subjectId] = set.toList();
    notifyListeners();
    await _save();
  }

  Future<void> finishQuiz(String id, double score, int total) async {
    final l = quizScores.putIfAbsent(id, () => []);
    l.add({'s': score, 'n': total, 'd': DateTime.now().toIso8601String()});
    if (l.length > 10) l.removeAt(0);
    points += score.round();
    notifyListeners();
    await _save();
  }

  // ---------- الإحصائيات ----------

  List<StudyLog> get weekLogs {
    final from = dateOnly(DateTime.now()).subtract(const Duration(days: 6));
    return logs.where((l) => !l.date.isBefore(from)).toList();
  }
}
