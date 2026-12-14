import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:folio/api/providers/database_provider.dart';
import 'package:folio/api/providers/status_provider.dart';
import 'package:folio/database/init.dart';
import 'package:folio/models/settings.dart';
import 'package:folio/utils/format.dart';
import 'package:folio_kreta_api/client/api.dart';
import 'package:folio_kreta_api/client/client.dart';
import 'package:folio_kreta_api/models/absence.dart';
import 'package:folio_kreta_api/models/grade.dart';
import 'package:folio_kreta_api/models/lesson.dart';
import 'package:folio_kreta_api/models/message.dart';
import 'package:folio_kreta_api/models/week.dart';
import 'package:path_provider/path_provider.dart';

class LocalNotificationService {
  static const MethodChannel _channel =
      MethodChannel('app.pergamen.students/local_notifications');

  static const String channelGrades = 'pergamen_grades';
  static const String channelAbsences = 'pergamen_absences';
  static const String channelMessages = 'pergamen_messages';
  static const String channelLessons = 'pergamen_lessons';

  static Future<bool> requestPermission() async {
    if (!Platform.isAndroid && !Platform.isIOS) return false;
    try {
      final res = await _channel.invokeMethod<bool>('requestPermission');
      return res == true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> show({
    required int id,
    required String channel,
    required String title,
    required String body,
  }) async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      await _channel.invokeMethod('show', {
        'id': id,
        'channel': channel,
        'title': title,
        'body': body,
      });
    } catch (e) {
      if (kDebugMode) {
        print('[LocalNotificationService] show error: $e');
      }
    }
  }

  static Future<void> sendTestNotification() async {
    await requestPermission();
    await show(
      id: 99991,
      channel: channelGrades,
      title: '📝 Új jegy érkezett! (Teszt)',
      body: 'Matematika — 5 (Jeles) • Az értesítések megfelelően működnek!',
    );
  }

  static Future<File> _stateFile(String userId) async {
    final dir = await getApplicationDocumentsDirectory();
    final safeId = userId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return File('${dir.path}/pergamen_notified_$safeId.json');
  }

  /// Diffs fetched items against previously seen IDs and fires native notifications.
  static Future<void> diffAndNotify({
    required String userId,
    required SettingsProvider settings,
    required List<Grade> grades,
    required List<Absence> absences,
    required List<Message> messages,
    required List<Lesson> lessons,
  }) async {
    if (userId.isEmpty) return;
    try {
      final file = await _stateFile(userId);
      final bool isFirstBaseline = !await file.exists();

      Set<String> seenGrades = {};
      Set<String> seenAbsences = {};
      Set<String> seenMessages = {};
      Set<String> seenLessons = {};

      if (!isFirstBaseline) {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is Map) {
          seenGrades =
              (decoded['grades'] as List? ?? const []).map((e) => e.toString()).toSet();
          seenAbsences =
              (decoded['absences'] as List? ?? const []).map((e) => e.toString()).toSet();
          seenMessages =
              (decoded['messages'] as List? ?? const []).map((e) => e.toString()).toSet();
          seenLessons =
              (decoded['lessons'] as List? ?? const []).map((e) => e.toString()).toSet();
        }
      }

      final currentGrades = grades.where((g) => g.id.isNotEmpty).toList();
      final currentAbsences = absences.where((a) => a.id.isNotEmpty).toList();
      final currentMessages = messages.where((m) => m.id != 0).toList();
      final changedLessons =
          lessons.where((l) => l.id.isNotEmpty && l.isChanged).toList();

      if (!isFirstBaseline && settings.notificationsEnabled) {
        // 1. New Grades
        if (settings.notificationsGradesEnabled) {
          for (final g in currentGrades) {
            if (!seenGrades.contains(g.id)) {
              final subj = g.subject.renamedTo ?? g.subject.name.capital();
              final valText = g.value.value > 0
                  ? '${g.value.value}'
                  : g.value.valueName;
              final desc =
                  g.description.isNotEmpty ? ' • ${g.description}' : '';
              await show(
                id: g.id.hashCode.abs() % 900000 + 10000,
                channel: channelGrades,
                title: '📝 Új jegy: $subj ($valText)',
                body: '${g.value.valueName} (${g.value.weight}%)$desc',
              );
            }
          }
        }

        // 2. New Absences / Delays
        if (settings.notificationsAbsencesEnabled) {
          for (final a in currentAbsences) {
            if (!seenAbsences.contains(a.id)) {
              final subj = a.subject.renamedTo ?? a.subject.name.capital();
              final isDelay = a.delay > 0;
              await show(
                id: a.id.hashCode.abs() % 900000 + 20000,
                channel: channelAbsences,
                title: isDelay
                    ? '⏰ Új késés: $subj (${a.delay} perc)'
                    : '🚫 Új hiányzás: $subj',
                body: a.type?.description ?? 'Új bejegyzés érkezett a KRÉTA-ban.',
              );
            }
          }
        }

        // 3. New Messages
        if (settings.notificationsMessagesEnabled) {
          for (final m in currentMessages) {
            final mid = m.id.toString();
            if (!seenMessages.contains(mid)) {
              await show(
                id: mid.hashCode.abs() % 900000 + 30000,
                channel: channelMessages,
                title: '📩 Új üzenet: ${m.author}',
                body: m.subject,
              );
            }
          }
        }

        // 4. Cancelled / Substituted Lessons
        if (settings.notificationsLessonsEnabled) {
          for (final l in changedLessons) {
            final key =
                '${l.id}_${l.status?.name ?? ''}_${l.substituteTeacher?.name ?? ''}';
            if (!seenLessons.contains(key)) {
              final subj = l.subject.renamedTo ?? l.subject.name.capital();
              final isCancelled = l.status?.name == 'Elmaradt';
              await show(
                id: key.hashCode.abs() % 900000 + 40000,
                channel: channelLessons,
                title: isCancelled
                    ? '❌ Elmaradó óra: ${l.lessonIndex}. $subj'
                    : '🔄 Helyettesítés: ${l.lessonIndex}. $subj',
                body: isCancelled
                    ? '${l.topicOrRoomSummary}'
                    : 'Helyettesítő tanár: ${l.substituteTeacher?.name ?? ''}',
              );
            }
          }
        }
      }

      // Persist updated seen ID sets
      final allGrades = {
        ...seenGrades,
        ...currentGrades.map((g) => g.id),
      };
      final allAbsences = {
        ...seenAbsences,
        ...currentAbsences.map((a) => a.id),
      };
      final allMessages = {
        ...seenMessages,
        ...currentMessages.map((m) => m.id.toString()),
      };
      final allLessons = {
        ...seenLessons,
        ...changedLessons.map((l) =>
            '${l.id}_${l.status?.name ?? ''}_${l.substituteTeacher?.name ?? ''}'),
      };

      await file.writeAsString(jsonEncode({
        'grades': allGrades.toList(),
        'absences': allAbsences.toList(),
        'messages': allMessages.toList(),
        'lessons': allLessons.toList(),
      }));
    } catch (e) {
      if (kDebugMode) {
        print('[LocalNotificationService] diffAndNotify error: $e');
      }
    }
  }

  /// Headless / background check executed by BackgroundFetch every ~15 minutes.
  static Future<void> checkInBackground() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      final database = DatabaseProvider();
      final tmpDb = await initDB(database);
      await tmpDb.close();
      await database.init();

      final settings = await database.query.getSettings(database);
      if (!settings.notificationsEnabled) return;

      final userProvider = await database.query.getUsers(settings);
      final activeUser = userProvider.user;
      if (activeUser == null || userProvider.isDemo) return;

      final statusProvider = StatusProvider();
      final client = KretaClient(
        accessToken: activeUser.accessToken,
        user: userProvider,
        settings: settings,
        database: database,
        status: statusProvider,
      );
      client.userAgent = settings.config.userAgent;

      if (activeUser.accessTokenExpire.isBefore(DateTime.now())) {
        final refreshed = await client.refreshLogin();
        if (refreshed != 'success') return;
      }

      final inst = userProvider.instituteCode;
      if (inst == null || inst.isEmpty) return;

      final week = Week.current();
      final results = await Future.wait<dynamic>([
        client.getAPI(KretaAPI.grades(inst)).catchError((_) => null),
        client.getAPI(KretaAPI.absences(inst)).catchError((_) => null),
        client.getAPI(KretaAPI.messages('beerkezett')).catchError((_) => null),
        client
            .getAPI(KretaAPI.timetable(inst, start: week.start, end: week.end))
            .catchError((_) => null),
      ]);

      final gradesRaw = results[0];
      final absencesRaw = results[1];
      final messagesRaw = results[2];
      final lessonsRaw = results[3];

      final grades = gradesRaw is List
          ? gradesRaw.whereType<Map>().map(Grade.fromJson).toList()
          : <Grade>[];
      final absences = absencesRaw is List
          ? absencesRaw.whereType<Map>().map(Absence.fromJson).toList()
          : <Absence>[];
      final messages = messagesRaw is List
          ? messagesRaw.whereType<Map>().map(Message.fromJson).toList()
          : <Message>[];
      final lessons = lessonsRaw is List
          ? lessonsRaw.whereType<Map>().map(Lesson.fromJson).toList()
          : <Lesson>[];

      await diffAndNotify(
        userId: activeUser.id,
        settings: settings,
        grades: grades,
        absences: absences,
        messages: messages,
        lessons: lessons,
      );
    } catch (e) {
      if (kDebugMode) {
        print('[LocalNotificationService] checkInBackground error: $e');
      }
    }
  }
}

extension _LessonNotifSummary on Lesson {
  String get topicOrRoomSummary {
    if (room.isNotEmpty) return 'Terem: $room';
    if (description.isNotEmpty) return description;
    return 'Az óra elmarad.';
  }
}
