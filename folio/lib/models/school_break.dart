import 'dart:convert';

class SchoolBreak {
  final String id;
  final String name;
  final DateTime startDate; // Normalized local YYYY-MM-DD
  final DateTime endDate;   // Normalized local YYYY-MM-DD (inclusive)
  final int reminderDaysBefore; // 0 = disabled, 1, 2, 3, 5, 7, 14
  final bool celebrate;
  final String emoji;

  SchoolBreak({
    required this.id,
    required this.name,
    required DateTime startDate,
    required DateTime endDate,
    this.reminderDaysBefore = 3,
    this.celebrate = true,
    this.emoji = '❄️',
  })  : startDate = DateTime(startDate.year, startDate.month, startDate.day),
        endDate = DateTime(endDate.year, endDate.month, endDate.day);

  bool get isSingleDay =>
      startDate.year == endDate.year &&
      startDate.month == endDate.month &&
      startDate.day == endDate.day;

  int get totalDays => endDate.difference(startDate).inDays + 1;

  bool containsDate(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    return !d.isBefore(startDate) && !d.isAfter(endDate);
  }

  /// Days remaining until [startDate] from [now] (0 if today == startDate, negative if already started).
  int daysUntilStart(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return startDate.difference(today).inDays;
  }

  /// Days remaining inside the break including today (1 on the final day of the break).
  int daysRemainingInBreak(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return endDate.difference(today).inDays + 1;
  }

  SchoolBreak copyWith({
    String? id,
    String? name,
    DateTime? startDate,
    DateTime? endDate,
    int? reminderDaysBefore,
    bool? celebrate,
    String? emoji,
  }) {
    return SchoolBreak(
      id: id ?? this.id,
      name: name ?? this.name,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      reminderDaysBefore: reminderDaysBefore ?? this.reminderDaysBefore,
      celebrate: celebrate ?? this.celebrate,
      emoji: emoji ?? this.emoji,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
        'reminderDaysBefore': reminderDaysBefore,
        'celebrate': celebrate,
        'emoji': emoji,
      };

  factory SchoolBreak.fromJson(Map<String, dynamic> json) {
    final start = DateTime.tryParse(json['startDate']?.toString() ?? '') ??
        DateTime.now();
    final end =
        DateTime.tryParse(json['endDate']?.toString() ?? '') ?? start;
    return SchoolBreak(
      id: json['id']?.toString() ??
          'brk_${DateTime.now().microsecondsSinceEpoch}',
      name: json['name']?.toString() ?? '',
      startDate: start,
      endDate: end.isBefore(start) ? start : end,
      reminderDaysBefore: (json['reminderDaysBefore'] as num?)?.toInt() ?? 3,
      celebrate: json['celebrate'] != false,
      emoji: json['emoji']?.toString().isNotEmpty == true
          ? json['emoji'].toString()
          : '🎉',
    );
  }
}

enum ActiveBreakPhase {
  /// Currently inside [startDate..endDate].
  inBreak,

  /// Break officially starts within 1–3 days (e.g. after Friday's last class when break starts Monday or tomorrow),
  /// AND the student has NO MORE lessons left between [now] and [startDate]!
  noMoreLessonsBreakStarted,

  /// Break is upcoming within the reminder / countdown window.
  upcoming,
}

class EvaluatedBreakState {
  final SchoolBreak schoolBreak;
  final ActiveBreakPhase phase;
  final int daysUntilStart;
  final int daysLeftInBreak;

  const EvaluatedBreakState({
    required this.schoolBreak,
    required this.phase,
    required this.daysUntilStart,
    required this.daysLeftInBreak,
  });
}

class SchoolBreaksData {
  final List<SchoolBreak> items;

  const SchoolBreaksData({this.items = const []});

  factory SchoolBreaksData.fromJsonString(String raw) {
    if (raw.trim().isEmpty || raw.trim() == '[]' || raw.trim() == '{}') {
      return const SchoolBreaksData();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final list = decoded
            .whereType<Map>()
            .map((m) => SchoolBreak.fromJson(Map<String, dynamic>.from(m)))
            .toList()
          ..sort((a, b) => a.startDate.compareTo(b.startDate));
        return SchoolBreaksData(items: list);
      }
    } catch (_) {}
    return const SchoolBreaksData();
  }

  String toJsonString() =>
      jsonEncode(items.map((e) => e.toJson()).toList());

  SchoolBreak? breakForDate(DateTime date) {
    for (final b in items) {
      if (b.containsDate(date)) return b;
    }
    return null;
  }

  /// Evaluates the most relevant break right now given [now] and optional
  /// [hasRemainingLessonsBefore] callback which checks whether the student still
  /// has any uncompleted lessons between [now] and [breakStartDate].
  EvaluatedBreakState? evaluateCurrent({
    required DateTime now,
    bool Function(DateTime breakStartDate)? hasRemainingLessonsBefore,
    int upcomingPreviewWindowDays = 14,
  }) {
    if (items.isEmpty) return null;
    final today = DateTime(now.year, now.month, now.day);

    // 1. Check if currently inside a break
    for (final b in items) {
      if (b.containsDate(today)) {
        return EvaluatedBreakState(
          schoolBreak: b,
          phase: ActiveBreakPhase.inBreak,
          daysUntilStart: 0,
          daysLeftInBreak: b.daysRemainingInBreak(now),
        );
      }
    }

    // 2. Find the nearest upcoming break whose startDate > today
    final upcomingList = items
        .where((b) => b.startDate.isAfter(today))
        .toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
    if (upcomingList.isEmpty) return null;

    final nextBreak = upcomingList.first;
    final daysUntil = nextBreak.daysUntilStart(now);

    // 3. Check if the break starts within <= 3 days (e.g. tomorrow, or Monday on a Friday afternoon)
    //    AND the user has NO more lessons between now and startDate!
    if (daysUntil >= 1 &&
        daysUntil <= 3 &&
        hasRemainingLessonsBefore != null &&
        !hasRemainingLessonsBefore(nextBreak.startDate)) {
      return EvaluatedBreakState(
        schoolBreak: nextBreak,
        phase: ActiveBreakPhase.noMoreLessonsBreakStarted,
        daysUntilStart: daysUntil,
        daysLeftInBreak: nextBreak.totalDays,
      );
    }

    // 4. Upcoming reminder / countdown banner if within reminderDaysBefore or preview window
    final window = nextBreak.reminderDaysBefore > upcomingPreviewWindowDays
        ? nextBreak.reminderDaysBefore
        : upcomingPreviewWindowDays;
    if (daysUntil <= window) {
      return EvaluatedBreakState(
        schoolBreak: nextBreak,
        phase: ActiveBreakPhase.upcoming,
        daysUntilStart: daysUntil,
        daysLeftInBreak: nextBreak.totalDays,
      );
    }

    return null;
  }
}
