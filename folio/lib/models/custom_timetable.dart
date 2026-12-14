import 'dart:convert';

import 'package:folio_kreta_api/models/category.dart';
import 'package:folio_kreta_api/models/lesson.dart';
import 'package:folio_kreta_api/models/subject.dart';
import 'package:folio_kreta_api/models/teacher.dart';

class CustomTimetableEntry {
  final String id;
  final bool isBreak;
  final String lessonIndex;
  final String title; // Subject name (if lesson) or Break name (if break)
  final String teacherName;
  final String room;
  final String description;
  final int startHour;
  final int startMinute;
  final int endHour;
  final int endMinute;

  const CustomTimetableEntry({
    required this.id,
    this.isBreak = false,
    this.lessonIndex = '1',
    required this.title,
    this.teacherName = '',
    this.room = '',
    this.description = '',
    required this.startHour,
    required this.startMinute,
    required this.endHour,
    required this.endMinute,
  });

  int get startTotalMinutes => startHour * 60 + startMinute;
  int get endTotalMinutes => endHour * 60 + endMinute;

  String get formattedTimeRange {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(startHour)}:${two(startMinute)} - ${two(endHour)}:${two(endMinute)}';
  }

  CustomTimetableEntry copyWith({
    String? id,
    bool? isBreak,
    String? lessonIndex,
    String? title,
    String? teacherName,
    String? room,
    String? description,
    int? startHour,
    int? startMinute,
    int? endHour,
    int? endMinute,
  }) {
    return CustomTimetableEntry(
      id: id ?? this.id,
      isBreak: isBreak ?? this.isBreak,
      lessonIndex: lessonIndex ?? this.lessonIndex,
      title: title ?? this.title,
      teacherName: teacherName ?? this.teacherName,
      room: room ?? this.room,
      description: description ?? this.description,
      startHour: startHour ?? this.startHour,
      startMinute: startMinute ?? this.startMinute,
      endHour: endHour ?? this.endHour,
      endMinute: endMinute ?? this.endMinute,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'isBreak': isBreak,
        'lessonIndex': lessonIndex,
        'title': title,
        'teacherName': teacherName,
        'room': room,
        'description': description,
        'startHour': startHour,
        'startMinute': startMinute,
        'endHour': endHour,
        'endMinute': endMinute,
      };

  factory CustomTimetableEntry.fromJson(Map<String, dynamic> json) {
    return CustomTimetableEntry(
      id: json['id']?.toString() ?? DateTime.now().microsecondsSinceEpoch.toString(),
      isBreak: json['isBreak'] == true,
      lessonIndex: json['lessonIndex']?.toString() ?? '1',
      title: json['title']?.toString() ?? '',
      teacherName: json['teacherName']?.toString() ?? '',
      room: json['room']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      startHour: (json['startHour'] as num?)?.toInt() ?? 8,
      startMinute: (json['startMinute'] as num?)?.toInt() ?? 0,
      endHour: (json['endHour'] as num?)?.toInt() ?? 8,
      endMinute: (json['endMinute'] as num?)?.toInt() ?? 45,
    );
  }

  /// Converts a manual entry into a [Lesson] object for rendering in Timetable views ONLY.
  /// Break entries carry `status?.name == "CustomBreak"` so TimetablePage renders them as Break cards.
  Lesson toLessonForDate(DateTime dayDate) {
    final cleanDay = DateTime(dayDate.year, dayDate.month, dayDate.day);
    final startDt = DateTime(
      cleanDay.year,
      cleanDay.month,
      cleanDay.day,
      startHour.clamp(0, 23),
      startMinute.clamp(0, 59),
    );
    final endDt = DateTime(
      cleanDay.year,
      cleanDay.month,
      cleanDay.day,
      endHour.clamp(0, 23),
      endMinute.clamp(0, 59),
    );

    return Lesson(
      id: 'custom_${cleanDay.year}_${cleanDay.month}_${cleanDay.day}_$id',
      status: isBreak
          ? Category(id: 'custom_break', name: 'CustomBreak', description: 'Szünet')
          : Category(id: 'custom_lesson', name: 'Megtartott', description: 'Egyéni óra'),
      date: cleanDay,
      subject: GradeSubject(
        id: isBreak ? 'custom_break_$id' : 'custom_sub_${title.toLowerCase()}',
        category: Category(id: 'custom', description: title, name: title),
        name: title,
      ),
      lessonIndex: isBreak ? '' : (lessonIndex.trim().isEmpty ? '+' : lessonIndex.trim()),
      teacher: Teacher.fromString(teacherName),
      homeworkEnabled: false,
      start: startDt,
      end: endDt,
      homeworkId: '',
      exam: '',
      description: description,
      room: room,
      groupName: '',
      name: title,
      online: false,
      isEmpty: false,
      isSeen: true,
    );
  }
}

class CustomTimetableData {
  /// Keys are weekday integers 1 (Monday) through 7 (Sunday).
  final Map<int, List<CustomTimetableEntry>> days;

  const CustomTimetableData({required this.days});

  factory CustomTimetableData.empty() => const CustomTimetableData(days: {});

  factory CustomTimetableData.fromJsonString(String raw) {
    if (raw.trim().isEmpty) return CustomTimetableData.empty();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return CustomTimetableData.empty();
      final result = <int, List<CustomTimetableEntry>>{};
      decoded.forEach((key, value) {
        final weekday = int.tryParse(key.toString());
        if (weekday != null && weekday >= 1 && weekday <= 7 && value is List) {
          final entries = value
              .whereType<Map>()
              .map((m) => CustomTimetableEntry.fromJson(Map<String, dynamic>.from(m)))
              .toList()
            ..sort((a, b) => a.startTotalMinutes.compareTo(b.startTotalMinutes));
          if (entries.isNotEmpty) {
            result[weekday] = entries;
          }
        }
      });
      return CustomTimetableData(days: result);
    } catch (_) {
      return CustomTimetableData.empty();
    }
  }

  String toJsonString() {
    final map = <String, dynamic>{};
    days.forEach((weekday, list) {
      if (list.isNotEmpty) {
        final sorted = List<CustomTimetableEntry>.from(list)
          ..sort((a, b) => a.startTotalMinutes.compareTo(b.startTotalMinutes));
        map[weekday.toString()] = sorted.map((e) => e.toJson()).toList();
      }
    });
    return jsonEncode(map);
  }

  List<CustomTimetableEntry> entriesForWeekday(int weekday) {
    final list = List<CustomTimetableEntry>.from(days[weekday] ?? const []);
    list.sort((a, b) => a.startTotalMinutes.compareTo(b.startTotalMinutes));
    return list;
  }

  bool get isEmpty => days.values.every((list) => list.isEmpty);

  /// Builds `List<List<Lesson>>` for a given week Monday start date.
  List<List<Lesson>> buildWeekDays(DateTime weekStart) {
    final monday = DateTime(weekStart.year, weekStart.month, weekStart.day);
    final result = <List<Lesson>>[];
    for (int wd = 1; wd <= 7; wd++) {
      final entries = entriesForWeekday(wd);
      if (entries.isEmpty) continue;
      final dayDate = monday.add(Duration(days: wd - 1));
      result.add(entries.map((e) => e.toLessonForDate(dayDate)).toList());
    }
    return result;
  }
}
