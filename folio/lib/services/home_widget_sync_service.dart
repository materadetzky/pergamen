import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:folio/models/settings.dart';
import 'package:folio_kreta_api/models/absence.dart';
import 'package:folio_kreta_api/models/category.dart';
import 'package:folio_kreta_api/models/exam.dart';
import 'package:folio_kreta_api/models/grade.dart';
import 'package:folio_kreta_api/models/lesson.dart';
import 'package:folio_kreta_api/models/message.dart';
import 'package:folio_kreta_api/models/subject.dart';
import 'package:folio_kreta_api/models/week.dart';
import 'package:folio_kreta_api/providers/absence_provider.dart';
import 'package:folio_kreta_api/providers/exam_provider.dart';
import 'package:folio_kreta_api/providers/grade_provider.dart';
import 'package:folio_kreta_api/providers/message_provider.dart';
import 'package:folio_kreta_api/providers/note_provider.dart';
import 'package:folio_kreta_api/providers/timetable_provider.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

/// Serializes live KRÉTA data and user widget preferences to native iOS
/// WidgetKit (`group.app.pergamen.students`) and Android `AppWidgetManager`.
class HomeWidgetSyncService {
  static const MethodChannel _channel =
      MethodChannel('app.pergamen.students/home_widget');

  static String _colorToHex(Color c) {
    final int argb = c.toARGB32();
    final String rgb = (argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
    return '#${rgb.toUpperCase()}';
  }

  static String _subjectDisplayName(
      GradeSubject subject, SettingsProvider settings) {
    if (settings.renamedSubjectsEnabled &&
        subject.isRenamed &&
        (subject.renamedTo?.trim().isNotEmpty ?? false)) {
      return subject.renamedTo!.trim();
    }
    final raw = subject.name.trim();
    if (raw.isEmpty) return '—';
    return raw[0].toUpperCase() + raw.substring(1);
  }

  static String _gradeColorHex(int val, SettingsProvider settings) {
    if (val >= 1 && val <= 5 && settings.gradeColors.length >= 5) {
      return _colorToHex(settings.gradeColors[val - 1]);
    }
    return '#60A5FA';
  }

  static double _weightedAvg(Iterable<Grade> grades) {
    double sum = 0;
    double weights = 0;
    for (final g in grades) {
      final v = g.value.value;
      if (v < 1 || v > 5) continue;
      final double w = (g.value.weight > 0 ? g.value.weight : 100) / 100.0;
      sum += v * w;
      weights += w;
    }
    return weights > 0 ? sum / weights : 0.0;
  }

  static String _weekdayName(int weekday, String lang) {
    const hu = [
      '',
      'Hétfő',
      'Kedd',
      'Szerda',
      'Csütörtök',
      'Péntek',
      'Szombat',
      'Vasárnap'
    ];
    const en = [
      '',
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday'
    ];
    const de = [
      '',
      'Montag',
      'Dienstag',
      'Mittwoch',
      'Donnerstag',
      'Freitag',
      'Samstag',
      'Sonntag'
    ];
    final idx = weekday.clamp(1, 7);
    if (lang.startsWith('en')) return en[idx];
    if (lang.startsWith('de')) return de[idx];
    return hu[idx];
  }

  static Map<String, String> _localizedLabels(String lang) {
    if (lang.startsWith('en')) {
      return {
        'avg_grades': 'Grade Averages',
        'avg_grades_graph': 'Average Trend',
        'subject_grades': 'Subject Grades',
        'subject_grades_graph': 'Subject Graph',
        'upcoming_tests': 'Upcoming Tests',
        'timetable': 'Timetable',
        'recent_messages': 'Messages',
        'recent_absences': 'Absences & Misses',
        'next_lessons': 'Next Lessons',
        'no_data': 'No data yet',
        'no_lessons': 'No classes scheduled',
        'no_tests': 'No upcoming tests',
        'class_avg': 'Class avg',
        'absences_short': 'Absences',
        'delays_short': 'Delays',
        'misses_short': 'Misses',
        'equip_miss': 'Equipment miss',
        'hw_miss': 'Homework miss',
        'excused': 'Excused',
        'unexcused': 'Unexcused',
        'pending': 'Pending',
        'cancelled': 'Cancelled',
      };
    }
    if (lang.startsWith('de')) {
      return {
        'avg_grades': 'Durchschnitte',
        'avg_grades_graph': 'Schnitt-Verlauf',
        'subject_grades': 'Fachnoten',
        'subject_grades_graph': 'Fach-Grafik',
        'upcoming_tests': 'Nächste Prüfungen',
        'timetable': 'Stundenplan',
        'recent_messages': 'Nachrichten',
        'recent_absences': 'Fehlen & Mängel',
        'next_lessons': 'Nächste Stunden',
        'no_data': 'Keine Daten',
        'no_lessons': 'Kein Unterricht',
        'no_tests': 'Keine Prüfungen',
        'class_avg': 'Klassenschnitt',
        'absences_short': 'Fehlen',
        'delays_short': 'Versp.',
        'misses_short': 'Mängel',
        'equip_miss': 'Ausrüstung fehlt',
        'hw_miss': 'Hausaufgabe fehlt',
        'excused': 'Entschuldigt',
        'unexcused': 'Unentschuldigt',
        'pending': 'Offen',
        'cancelled': 'Entfällt',
      };
    }
    return {
      'avg_grades': 'Átlagok',
      'avg_grades_graph': 'Átlag grafikon',
      'subject_grades': 'Tantárgy jegyei',
      'subject_grades_graph': 'Tantárgy grafikon',
      'upcoming_tests': 'Közelgő számonkérések',
      'timetable': 'Órarend',
      'recent_messages': 'Legutóbbi üzenetek',
      'recent_absences': 'Hiányzások & felszerelés',
      'next_lessons': 'Következő órák',
      'no_data': 'Még nincs adat',
      'no_lessons': 'Nincs tanóra',
      'no_tests': 'Nincs közelgő számonkérés',
      'class_avg': 'Osztályátlag',
      'absences_short': 'Hiányzás',
      'delays_short': 'Késés',
      'misses_short': 'Hiány',
      'equip_miss': 'Felszereléshiány',
      'hw_miss': 'Házi hiány',
      'excused': 'Igazolt',
      'unexcused': 'Igazolatlan',
      'pending': 'Igazolandó',
      'cancelled': 'Elmarad',
    };
  }

  /// Builds the full structured widget payload map from live providers.
  static Map<String, dynamic> buildPayloadMap(
    BuildContext context, {
    String? overrideMode,
    String? overrideSubjectId,
    String? overrideTimetableDay,
  }) {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final gradeProvider = Provider.of<GradeProvider>(context, listen: false);
    final timetableProvider =
        Provider.of<TimetableProvider>(context, listen: false);
    final examProvider = Provider.of<ExamProvider>(context, listen: false);
    final messageProvider =
        Provider.of<MessageProvider>(context, listen: false);
    final noteProvider = Provider.of<NoteProvider>(context, listen: false);
    final absenceProvider =
        Provider.of<AbsenceProvider>(context, listen: false);

    final theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final String accentHex = _colorToHex(theme.colorScheme.primary);
    final String lang = settings.language;
    final Map<String, String> t = _localizedLabels(lang);
    final DateFormat shortDateFmt = DateFormat('MMM d.');
    final DateFormat timeFmt = DateFormat('HH:mm');
    final DateTime now = DateTime.now();

    // ── 1 & 2. Average Grades & Average Trend Graph ───────────────────────
    final List<Grade> midYearGrades = gradeProvider.grades
        .where((g) =>
            (g.type == GradeType.midYear || g.type == GradeType.unknown) &&
            g.value.value >= 1 &&
            g.value.value <= 5)
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    final double overallAvg = _weightedAvg(midYearGrades);
    double classAvgSum = 0;
    int classAvgCount = 0;
    for (final ga in gradeProvider.groupAverages) {
      if (ga.average > 0) {
        classAvgSum += ga.average;
        classAvgCount++;
      }
    }
    final double classAvg =
        classAvgCount > 0 ? classAvgSum / classAvgCount : 0.0;

    final Map<String, List<Grade>> bySubjectId = {};
    final Map<String, GradeSubject> subjectMeta = {};
    for (final g in midYearGrades) {
      final key = g.subject.id.isNotEmpty ? g.subject.id : g.subject.name;
      bySubjectId.putIfAbsent(key, () => []).add(g);
      subjectMeta[key] = g.subject;
    }

    final List<Map<String, dynamic>> subjectAvgList = [];
    bySubjectId.forEach((key, list) {
      final subj = subjectMeta[key]!;
      final avg = _weightedAvg(list);
      if (avg > 0) {
        subjectAvgList.add({
          'id': key,
          'name': _subjectDisplayName(subj, settings),
          'avg': double.parse(avg.toStringAsFixed(2)),
          'colorHex': _gradeColorHex(avg.round().clamp(1, 5), settings),
        });
      }
    });
    subjectAvgList
        .sort((a, b) => (b['avg'] as double).compareTo(a['avg'] as double));

    // Cumulative average points (up to 16 evenly sampled points for crisp graphs)
    final List<double> cumulativePoints = [];
    double runSum = 0;
    double runW = 0;
    for (final g in midYearGrades) {
      final double w = (g.value.weight > 0 ? g.value.weight : 100) / 100.0;
      runSum += g.value.value * w;
      runW += w;
      if (runW > 0) {
        cumulativePoints.add(double.parse((runSum / runW).toStringAsFixed(2)));
      }
    }
    final List<double> sampledAvgPoints = _downsample(cumulativePoints, 16);

    // ── 3 & 4. Selected Subject Recent Grades & Graph ─────────────────────
    String targetSubjKey = overrideSubjectId ?? settings.widgetSubjectId;
    if (targetSubjKey.isEmpty || !bySubjectId.containsKey(targetSubjKey)) {
      // Also allow matching by display name
      final matchKey = bySubjectId.keys.cast<String?>().firstWhere(
            (k) =>
                k != null &&
                subjectMeta[k] != null &&
                (_subjectDisplayName(subjectMeta[k]!, settings) ==
                        targetSubjKey ||
                    subjectMeta[k]!.name == targetSubjKey),
            orElse: () => null,
          );
      targetSubjKey =
          matchKey ?? (bySubjectId.keys.isNotEmpty ? bySubjectId.keys.first : '');
    }

    final List<Grade> selectedSubjGradesChron = targetSubjKey.isNotEmpty
        ? List<Grade>.from(bySubjectId[targetSubjKey] ?? const [])
        : <Grade>[];
    selectedSubjGradesChron.sort((a, b) => a.date.compareTo(b.date));
    final List<Grade> selectedSubjRecent =
        selectedSubjGradesChron.reversed.take(8).toList();
    final String selectedSubjName =
        (targetSubjKey.isNotEmpty && subjectMeta[targetSubjKey] != null)
            ? _subjectDisplayName(subjectMeta[targetSubjKey]!, settings)
            : t['subject_grades']!;
    final double selectedSubjAvg = _weightedAvg(selectedSubjGradesChron);
    final List<double> selectedSubjGraphPoints = _downsample(
      selectedSubjGradesChron
          .map((g) => g.value.value.toDouble())
          .toList(),
      14,
    );

    // ── 5. Upcoming Tests ─────────────────────────────────────────────────
    final DateTime todayFloor = DateTime(now.year, now.month, now.day);
    final List<Exam> allExams = List<Exam>.from(examProvider.exams);
    List<Exam> upcomingExams = allExams
        .where((e) => !e.writeDate.isBefore(todayFloor))
        .toList()
      ..sort((a, b) => a.writeDate.compareTo(b.writeDate));
    if (upcomingExams.isEmpty && allExams.isNotEmpty) {
      upcomingExams = List<Exam>.from(allExams)
        ..sort((a, b) => b.writeDate.compareTo(a.writeDate));
    }

    final List<Map<String, dynamic>> testsPayload =
        upcomingExams.take(7).map((e) {
      final desc = e.description.isNotEmpty
          ? e.description
          : (e.mode?.description ?? '');
      return {
        'subject': _subjectDisplayName(e.subject, settings),
        'title': desc.isEmpty ? _weekdayName(e.writeDate.weekday, lang) : desc,
        'date': shortDateFmt.format(e.writeDate),
        'day': _weekdayName(e.writeDate.weekday, lang),
      };
    }).toList();

    // ── 6. Timetable (Preferred Day or Dynamically Next Lessons) ──────────
    final String dayPref = overrideTimetableDay ?? settings.widgetTimetableDay;
    List<Lesson> weekLessons = [];
    if (settings.customTimetableEnabled && !settings.customTimetable.isEmpty) {
      final DateTime monday =
          todayFloor.subtract(Duration(days: now.weekday - 1));
      for (final dayList in settings.customTimetable.buildWeekDays(monday)) {
        weekLessons.addAll(dayList.where((l) => l.name.isNotEmpty));
      }
    } else {
      weekLessons =
          List<Lesson>.from(timetableProvider.getWeek(Week.current()) ?? const []);
    }
    weekLessons = weekLessons.where((l) => !l.isEmpty).toList()
      ..sort((a, b) => a.start.compareTo(b.start));

    String timetableTitle = t['next_lessons']!;
    List<Lesson> chosenLessons = [];

    if (dayPref != 'dynamic') {
      final int targetWd = int.tryParse(dayPref) ?? 1;
      timetableTitle = _weekdayName(targetWd, lang);
      chosenLessons =
          weekLessons.where((l) => l.start.weekday == targetWd).toList();
    } else {
      // Dynamic: show remaining/current lessons today; if finished or weekend, roll to next school day
      final List<Lesson> todayRemaining = weekLessons
          .where((l) =>
              l.start.year == now.year &&
              l.start.month == now.month &&
              l.start.day == now.day &&
              l.end.isAfter(now))
          .toList();
      if (todayRemaining.isNotEmpty) {
        timetableTitle =
            '${t['next_lessons']} • ${_weekdayName(now.weekday, lang)}';
        chosenLessons = todayRemaining;
      } else {
        final List<Lesson> futureThisWeek =
            weekLessons.where((l) => l.start.isAfter(now)).toList();
        if (futureThisWeek.isNotEmpty) {
          final int nextWd = futureThisWeek.first.start.weekday;
          timetableTitle = _weekdayName(nextWd, lang);
          chosenLessons = futureThisWeek
              .where((l) =>
                  l.start.year == futureThisWeek.first.start.year &&
                  l.start.month == futureThisWeek.first.start.month &&
                  l.start.day == futureThisWeek.first.start.day)
              .toList();
        } else if (weekLessons.isNotEmpty) {
          final int firstWd = weekLessons.first.start.weekday;
          timetableTitle = _weekdayName(firstWd, lang);
          chosenLessons =
              weekLessons.where((l) => l.start.weekday == firstWd).toList();
        }
      }
    }

    final List<Map<String, dynamic>> lessonsPayload =
        chosenLessons.take(8).map((l) {
      final bool isCancelled = l.status?.name == 'Elmaradt';
      final bool isCurrent = !now.isBefore(l.start) && now.isBefore(l.end);
      final String subjName = l.subject.name.isNotEmpty
          ? _subjectDisplayName(l.subject, settings)
          : l.name;
      return {
        'num': l.lessonIndex.isEmpty ? '•' : '${l.lessonIndex}.',
        'subject': subjName,
        'room': l.room,
        'time': '${timeFmt.format(l.start)}–${timeFmt.format(l.end)}',
        'isCurrent': isCurrent,
        'cancelled': isCancelled,
      };
    }).toList();

    // ── 7. Recent Messages & Announcements ────────────────────────────────
    final List<({DateTime date, String sender, String title})> combinedMsgs = [];
    for (final m in messageProvider.messages) {
      if (m.type == MessageType.inbox || m.type == null) {
        combinedMsgs.add((
          date: m.date,
          sender: m.author,
          title: m.subject,
        ));
      }
    }
    for (final n in noteProvider.notes) {
      if (n.type?.name != 'HaziFeladatHiany' &&
          n.type?.name != 'Felszereleshiany') {
        final tName = n.teacher.isRenamed && settings.renamedTeachersEnabled
            ? (n.teacher.renamedTo ?? n.teacher.name)
            : n.teacher.name;
        combinedMsgs.add((
          date: n.date,
          sender: tName,
          title: n.title,
        ));
      }
    }
    combinedMsgs.sort((a, b) => b.date.compareTo(a.date));

    final List<Map<String, dynamic>> messagesPayload =
        combinedMsgs.take(7).map((m) {
      return {
        'sender': m.sender,
        'subject': m.title,
        'date': shortDateFmt.format(m.date),
      };
    }).toList();

    // ── 8. Recent Absences & Misses (Felszereléshiány) ────────────────────
    int absencesCount = 0;
    int delaysMinutes = 0;
    final List<
        ({
          DateTime date,
          String badge,
          String subject,
          String colorHex
        })> absItems = [];

    for (final a in absenceProvider.absences) {
      final subj = _subjectDisplayName(a.subject, settings);
      if (a.delay > 0) {
        delaysMinutes += a.delay;
        absItems.add((
          date: a.date,
          badge: '${a.delay} min',
          subject: subj,
          colorHex: '#F59E0B',
        ));
      } else {
        absencesCount++;
        String stateLabel = t['pending']!;
        String cHex = '#F59E0B';
        if (a.state == Justification.excused) {
          stateLabel = t['excused']!;
          cHex = '#22C55E';
        } else if (a.state == Justification.unexcused) {
          stateLabel = t['unexcused']!;
          cHex = '#EF4444';
        }
        absItems.add((
          date: a.date,
          badge: stateLabel,
          subject: subj,
          colorHex: cHex,
        ));
      }
    }

    int missesCount = 0;
    for (final n in noteProvider.notes) {
      final typeName = n.type?.name ?? '';
      if (typeName == 'Felszereleshiany' || typeName == 'HaziFeladatHiany') {
        missesCount++;
        final bool isEquip = typeName == 'Felszereleshiany';
        absItems.add((
          date: n.date,
          badge: isEquip ? t['equip_miss']! : t['hw_miss']!,
          subject: n.title.isNotEmpty ? n.title : n.content,
          colorHex: '#FB923C',
        ));
      }
    }
    absItems.sort((a, b) => b.date.compareTo(a.date));

    final String mode = overrideMode ?? settings.widgetContentType;
    String headerTitle = t[mode] ?? 'Pergamen';
    if (mode == 'subject_grades' || mode == 'subject_grades_graph') {
      headerTitle = selectedSubjName;
    } else if (mode == 'timetable') {
      headerTitle = timetableTitle;
    }

    return <String, dynamic>{
      'mode': mode,
      'iosLiquidGlass': settings.iosLiquidGlass,
      'isDark': isDark,
      'accentHex': accentHex,
      'updatedAt': timeFmt.format(now),
      'updatedAtEpoch': now.millisecondsSinceEpoch,
      'headerTitle': headerTitle,
      'labels': t,
      'avgGrades': {
        'overall': double.parse(overallAvg.toStringAsFixed(2)),
        'classAvg': double.parse(classAvg.toStringAsFixed(2)),
        'subjects': subjectAvgList.take(8).toList(),
      },
      'avgGraph': {
        'current': double.parse(overallAvg.toStringAsFixed(2)),
        'points': sampledAvgPoints,
      },
      'subjectGrades': {
        'subjectName': selectedSubjName,
        'subjectAvg': double.parse(selectedSubjAvg.toStringAsFixed(2)),
        'grades': selectedSubjRecent
            .map((g) => {
                  'value': g.value.value,
                  'text': '${g.value.value}',
                  'title': g.description.isNotEmpty
                      ? g.description
                      : g.mode.description,
                  'date': shortDateFmt.format(g.date),
                  'colorHex': _gradeColorHex(g.value.value, settings),
                })
            .toList(),
        'graphPoints': selectedSubjGraphPoints,
      },
      'upcomingTests': testsPayload,
      'timetable': {
        'dayTitle': timetableTitle,
        'lessons': lessonsPayload,
      },
      'recentMessages': messagesPayload,
      'recentAbsences': {
        'absencesCount': absencesCount,
        'delaysMinutes': delaysMinutes,
        'missesCount': missesCount,
        'items': absItems
            .take(7)
            .map((item) => {
                  'badge': item.badge,
                  'subject': item.subject,
                  'date': shortDateFmt.format(item.date),
                  'colorHex': item.colorHex,
                })
            .toList(),
      },
    };
  }

  static List<double> _downsample(List<double> src, int maxPoints) {
    if (src.length <= maxPoints) return src;
    final List<double> out = [];
    for (int i = 0; i < maxPoints; i++) {
      final idx = ((i * (src.length - 1)) / (maxPoints - 1)).round();
      out.add(src[idx]);
    }
    return out;
  }

  /// Serializes and pushes the current widget data to native Android & iOS
  /// Home Screen Widgets, triggering immediate OS widget redraws.
  static Future<void> syncFromContext(BuildContext context) async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      final payload = buildPayloadMap(context);
      await _channel.invokeMethod<void>('updateWidgetData', <String, dynamic>{
        'json': jsonEncode(payload),
      });
    } catch (e, st) {
      debugPrint('[HomeWidgetSyncService] syncFromContext error: $e\n$st');
    }
  }
}
