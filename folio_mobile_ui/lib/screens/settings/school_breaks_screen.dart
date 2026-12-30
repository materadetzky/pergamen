import 'dart:convert';
import 'dart:math';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:folio/models/school_break.dart';
import 'package:folio/models/settings.dart';
import 'package:folio/services/local_notification_service.dart';
import 'package:folio_kreta_api/models/week.dart';
import 'package:folio_kreta_api/providers/timetable_provider.dart';
import 'package:folio_mobile_ui/common/bottom_sheet_menu/rounded_bottom_sheet.dart';
import 'package:folio_mobile_ui/common/liquid_glass/ios_liquid_glass_widgets.dart';
import 'package:i18n_extension/i18n_extension.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'school_breaks_screen.i18n.dart';

/// Shared helper to check whether the user has any remaining lessons between
/// [now] and [breakStartDate] (respecting both KRÉTA timetable and BETA custom timetable),
/// and to dispatch one-time reminder / break-started local push notifications.
class SchoolBreakNotifierHelper {
  static String tr(String key) => SchoolBreaksLocalization(key).i18n;

  static String trFill(String key, List<Object> params) =>
      SchoolBreaksLocalization(SchoolBreaksLocalization(key).i18n).fill(params);

  static bool hasRemainingLessonsBefore({
    required DateTime now,
    required DateTime breakStartDate,
    required SettingsProvider settings,
    required TimetableProvider timetableProvider,
  }) {
    final today = DateTime(now.year, now.month, now.day);
    final target =
        DateTime(breakStartDate.year, breakStartDate.month, breakStartDate.day);
    if (!target.isAfter(today)) return false;

    // Check custom timetable if enabled
    if (settings.customTimetableEnabled) {
      final custom = settings.customTimetable;
      DateTime cursor = today;
      int guard = 0;
      while (cursor.isBefore(target) && guard < 7) {
        final entries = custom
            .entriesForWeekday(cursor.weekday)
            .where((e) => !e.isBreak)
            .toList();
        for (final e in entries) {
          final lessonEnd = DateTime(
            cursor.year,
            cursor.month,
            cursor.day,
            e.endHour,
            e.endMinute,
          );
          if (lessonEnd.isAfter(now)) {
            return true;
          }
        }
        cursor = cursor.add(const Duration(days: 1));
        guard++;
      }
      return false;
    }

    // Check KRÉTA lessons loaded for current week (and next week if cached)
    final currentWeekLessons =
        timetableProvider.getWeek(Week.current()) ?? const [];
    final nextWeekLessons = timetableProvider.getWeek(
          Week.fromDate(now.add(const Duration(days: 7))),
        ) ??
        const [];
    final allLessons = [...currentWeekLessons, ...nextWeekLessons];

    // If no timetable is loaded at all on a weekday morning, be conservative
    // unless it's already weekend or afternoon (>= 15:00)
    if (allLessons.isEmpty) {
      DateTime cursor = today;
      while (cursor.isBefore(target)) {
        final isWeekend = cursor.weekday == DateTime.saturday ||
            cursor.weekday == DateTime.sunday;
        if (!isWeekend) {
          if (cursor == today && now.hour >= 15) {
            // Today's school hours passed
          } else {
            return true;
          }
        }
        cursor = cursor.add(const Duration(days: 1));
      }
      return false;
    }

    for (final l in allLessons) {
      if (l.isEmpty ||
          l.status?.name == "Elmaradt" ||
          l.subject.name.trim().isEmpty) {
        continue;
      }
      final lessonDay = DateTime(l.date.year, l.date.month, l.date.day);
      if (!lessonDay.isBefore(today) && lessonDay.isBefore(target)) {
        if (l.end.isAfter(now)) {
          return true;
        }
      }
    }
    return false;
  }

  static Future<void> checkAndSendBreakNotifications({
    required SettingsProvider settings,
    required EvaluatedBreakState? evaluated,
  }) async {
    if (evaluated == null || !settings.notificationsEnabled) return;

    Map<String, dynamic> notified = {};
    try {
      final decoded = jsonDecode(settings.schoolBreaksNotifiedJson);
      if (decoded is Map) {
        notified = Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}

    final b = evaluated.schoolBreak;
    final startStamp =
        '${b.startDate.year}-${b.startDate.month}-${b.startDate.day}';

    if (evaluated.phase == ActiveBreakPhase.inBreak ||
        evaluated.phase == ActiveBreakPhase.noMoreLessonsBreakStarted) {
      final key = 'started_${b.id}_$startStamp';
      if (notified[key] != true) {
        notified[key] = true;
        await settings.update(schoolBreaksNotifiedJson: jsonEncode(notified));
        await LocalNotificationService.show(
          id: 8800 + (b.id.hashCode.abs() % 500),
          channel: 'lessons',
          title: trFill('notif_started_title', ['${b.emoji} ${b.name}']),
          body: tr('notif_started_body'),
        );
      }
    } else if (evaluated.phase == ActiveBreakPhase.upcoming &&
        b.reminderDaysBefore > 0 &&
        evaluated.daysUntilStart <= b.reminderDaysBefore &&
        evaluated.daysUntilStart > 0) {
      final key = 'rem_${b.id}_${startStamp}_${evaluated.daysUntilStart}';
      if (notified[key] != true) {
        notified[key] = true;
        await settings.update(schoolBreaksNotifiedJson: jsonEncode(notified));
        await LocalNotificationService.show(
          id: 8300 + (b.id.hashCode.abs() % 500),
          channel: 'lessons',
          title: trFill('notif_upcoming_title', ['${b.emoji} ${b.name}']),
          body: trFill('notif_upcoming_body', [
            evaluated.daysUntilStart.toString(),
            b.name,
          ]),
        );
      }
    }
  }
}

class SchoolBreaksScreen extends StatefulWidget {
  const SchoolBreaksScreen({super.key});

  @override
  State<SchoolBreaksScreen> createState() => _SchoolBreaksScreenState();
}

class _SchoolBreaksScreenState extends State<SchoolBreaksScreen> {
  late ConfettiController _confettiController;

  static const List<String> _emojis = [
    '❄️',
    '🌸',
    '🍂',
    '☀️',
    '🎉',
    '⛷️',
    '🎄',
    '🏖️',
    '🛌',
    '🎈',
  ];

  @override
  void initState() {
    super.initState();
    _confettiController =
        ConfettiController(duration: const Duration(seconds: 2));
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  String _t(String key) => SchoolBreaksLocalization(key).i18n;

  String _formatDateRange(BuildContext context, SchoolBreak b) {
    final lang = I18n.of(context).locale.languageCode;
    final sameYear = b.startDate.year == b.endDate.year;
    final fmtStart = DateFormat(sameYear ? 'MMM d.' : 'yyyy. MMM d.', lang);
    final fmtEnd = DateFormat('MMM d.', lang);
    if (b.isSingleDay) {
      return DateFormat('yyyy. MMM d.', lang).format(b.startDate);
    }
    return '${fmtStart.format(b.startDate)} – ${fmtEnd.format(b.endDate)}';
  }

  List<({String name, String emoji, DateTime start, DateTime end, bool single})>
      _buildPresets() {
    final now = DateTime.now();
    final y = now.year;

    DateTime winterStart = DateTime(y, 12, 18);
    DateTime winterEnd = DateTime(y + 1, 1, 5);
    if (now.month == 1 && now.day <= 10) {
      winterStart = DateTime(y - 1, 12, 18);
      winterEnd = DateTime(y, 1, 5);
    }

    final springYear = now.month > 4 ? y + 1 : y;
    final autumnYear = now.month > 11 ? y + 1 : y;
    final summerYear = now.month > 8 ? y + 1 : y;
    final skiYear = now.month > 2 ? y + 1 : y;

    return [
      (
        name: _t('preset_winter'),
        emoji: '❄️',
        start: winterStart,
        end: winterEnd,
        single: false,
      ),
      (
        name: _t('preset_autumn'),
        emoji: '🍂',
        start: DateTime(autumnYear, 10, 23),
        end: DateTime(autumnYear, 11, 2),
        single: false,
      ),
      (
        name: _t('preset_spring'),
        emoji: '🌸',
        start: DateTime(springYear, 4, 2),
        end: DateTime(springYear, 4, 12),
        single: false,
      ),
      (
        name: _t('preset_ski'),
        emoji: '⛷️',
        start: DateTime(skiYear, 2, 14),
        end: DateTime(skiYear, 2, 22),
        single: false,
      ),
      (
        name: _t('preset_summer'),
        emoji: '☀️',
        start: DateTime(summerYear, 6, 15),
        end: DateTime(summerYear, 8, 31),
        single: false,
      ),
      (
        name: _t('preset_day_off'),
        emoji: '🎉',
        start: now.add(const Duration(days: 1)),
        end: now.add(const Duration(days: 1)),
        single: true,
      ),
    ];
  }

  Future<void> _saveList(
      SettingsProvider settings, List<SchoolBreak> updated) async {
    updated.sort((a, b) => a.startDate.compareTo(b.startDate));
    final data = SchoolBreaksData(items: updated);
    await settings.update(schoolBreaksJson: data.toJsonString());
  }

  Future<void> _openEditorSheet(
    BuildContext context,
    SettingsProvider settings, {
    SchoolBreak? existing,
    String? presetName,
    String? presetEmoji,
    DateTime? presetStart,
    DateTime? presetEnd,
    bool presetSingleDay = false,
  }) async {
    final now = DateTime.now();
    final nameCtrl =
        TextEditingController(text: existing?.name ?? presetName ?? '');
    String emoji = existing?.emoji ?? presetEmoji ?? '❄️';
    bool isSingleDay =
        existing != null ? existing.isSingleDay : presetSingleDay;
    DateTime startDate = existing?.startDate ??
        presetStart ??
        DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    DateTime endDate = existing?.endDate ??
        presetEnd ??
        (isSingleDay ? startDate : startDate.add(const Duration(days: 7)));
    int reminderDays = existing?.reminderDaysBefore ?? 3;
    bool celebrate = existing?.celebrate ?? true;

    final reminderOptions = <int, String>{
      0: _t('rem_0'),
      1: _t('rem_1'),
      2: _t('rem_2'),
      3: _t('rem_3'),
      5: _t('rem_5'),
      7: _t('rem_7'),
      14: _t('rem_14'),
    };

    await showRoundedModalBottomSheet(
      context,
      rootNavigator: true,
      child: StatefulBuilder(
        builder: (ctx, setSheetState) {
          final cs = Theme.of(ctx).colorScheme;
          final bool sheetGlass = isIosLiquidGlassEnabled(ctx);
          final lang = I18n.of(context).locale.languageCode;
          final dateLabel = isSingleDay
              ? DateFormat('yyyy. MMM d.', lang).format(startDate)
              : '${DateFormat('yyyy. MMM d.', lang).format(startDate)} – ${DateFormat('yyyy. MMM d.', lang).format(endDate)}';

          Future<void> saveEntry() async {
            final trimmed = nameCtrl.text.trim();
            final finalName = trimmed.isEmpty
                ? (isSingleDay ? _t('preset_day_off') : _t('preset_winter'))
                : trimmed;
            final entry = SchoolBreak(
              id: existing?.id ??
                  'brk_${DateTime.now().microsecondsSinceEpoch}',
              name: finalName,
              startDate: startDate,
              endDate: isSingleDay ? startDate : endDate,
              reminderDaysBefore: reminderDays,
              celebrate: celebrate,
              emoji: emoji,
            );
            final list = List<SchoolBreak>.from(settings.schoolBreaks.items);
            final idx = list.indexWhere((e) => e.id == entry.id);
            if (idx >= 0) {
              list[idx] = entry;
            } else {
              list.add(entry);
            }
            await _saveList(settings, list);
            if (ctx.mounted) Navigator.of(ctx).pop();
          }

          Future<void> deleteEntry() async {
            if (existing == null) return;
            final list = List<SchoolBreak>.from(settings.schoolBreaks.items)
              ..removeWhere((e) => e.id == existing.id);
            await _saveList(settings, list);
            if (ctx.mounted) Navigator.of(ctx).pop();
          }

          return Padding(
            padding: EdgeInsets.only(
              left: 20.0,
              right: 20.0,
              top: 8.0,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20.0,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    existing != null ? _t('edit_break') : _t('new_break'),
                    style: TextStyle(
                      fontSize: 19.0,
                      fontWeight: FontWeight.w800,
                      color: cs.onSurface,
                    ),
                  ),
                  const SizedBox(height: 14.0),

                  // Emoji selector
                  SizedBox(
                    height: 42.0,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _emojis.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8.0),
                      itemBuilder: (_, idx) {
                        final e = _emojis[idx];
                        final selected = e == emoji;
                        if (sheetGlass) {
                          return IosLiquidGlassButton(
                            label: e,
                            width: 42.0,
                            height: 42.0,
                            isCircle: false,
                            isCapsule: false,
                            cornerRadius: 13.0,
                            isProminent: selected,
                            fontSize: 19.0,
                            onTap: () => setSheetState(() => emoji = e),
                          );
                        }
                        return GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setSheetState(() => emoji = e);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            width: 42.0,
                            height: 42.0,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: selected
                                  ? cs.secondaryContainer
                                  : cs.surfaceContainerHighest
                                      .withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(13.0),
                            ),
                            child: Text(
                              e,
                              style: const TextStyle(fontSize: 20.0),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 14.0),

                  // Name input
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: _t('field_name'),
                      filled: true,
                      fillColor:
                          cs.surfaceContainerHighest.withValues(alpha: 0.45),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16.0),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10.0),

                  // Single-day toggle
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6.0, vertical: 6.0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _t('is_single_day'),
                            style: const TextStyle(
                                fontSize: 14.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                        AdaptiveLiquidGlassSwitch(
                          value: isSingleDay,
                          onChanged: (v) {
                            setSheetState(() {
                              isSingleDay = v;
                              if (v) endDate = startDate;
                            });
                          },
                        ),
                      ],
                    ),
                  ),

                  // Date / Date Range Picker button
                  InkWell(
                    borderRadius: BorderRadius.circular(16.0),
                    onTap: () async {
                      if (isSingleDay) {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: startDate,
                          firstDate: DateTime(now.year - 1, 1, 1),
                          lastDate: DateTime(now.year + 5, 12, 31),
                        );
                        if (picked != null) {
                          setSheetState(() {
                            startDate = picked;
                            endDate = picked;
                          });
                        }
                      } else {
                        final pickedRange = await showDateRangePicker(
                          context: ctx,
                          initialDateRange: DateTimeRange(
                            start: startDate,
                            end: endDate.isBefore(startDate)
                                ? startDate
                                : endDate,
                          ),
                          firstDate: DateTime(now.year - 1, 1, 1),
                          lastDate: DateTime(now.year + 5, 12, 31),
                        );
                        if (pickedRange != null) {
                          setSheetState(() {
                            startDate = pickedRange.start;
                            endDate = pickedRange.end;
                          });
                        }
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14.0, vertical: 13.0),
                      decoration: BoxDecoration(
                        color:
                            cs.surfaceContainerHighest.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(16.0),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.date_range_rounded,
                              size: 20.0, color: cs.secondary),
                          const SizedBox(width: 12.0),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isSingleDay
                                      ? _t('field_single_date')
                                      : _t('field_dates'),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 2.0),
                                Text(
                                  dateLabel,
                                  style: TextStyle(
                                    fontSize: 15.0,
                                    fontWeight: FontWeight.w700,
                                    color: cs.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.edit_calendar_rounded,
                              size: 18.0, color: cs.onSurfaceVariant),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12.0),

                  // Reminder dropdown
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14.0, vertical: 6.0),
                    decoration: BoxDecoration(
                      color:
                          cs.surfaceContainerHighest.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(16.0),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.notifications_active_outlined,
                            size: 20.0, color: cs.secondary),
                        const SizedBox(width: 12.0),
                        Expanded(
                          child: Text(
                            _t('field_reminder'),
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        DropdownButtonHideUnderline(
                          child: AdaptiveLiquidGlassDropdown<int>(
                            value: reminderOptions.containsKey(reminderDays)
                                ? reminderDays
                                : 3,
                            borderRadius: BorderRadius.circular(14.0),
                            items: reminderOptions.entries
                                .map((e) => DropdownMenuItem<int>(
                                      value: e.key,
                                      child: Text(e.value),
                                    ))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setSheetState(() => reminderDays = v);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8.0),

                  // Celebrate switch
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6.0, vertical: 6.0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _t('field_celebrate'),
                                style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 2.0),
                              Text(
                                _t('field_celebrate_sub'),
                                style: TextStyle(
                                    fontSize: 12.0,
                                    color: cs.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8.0),
                        AdaptiveLiquidGlassSwitch(
                          value: celebrate,
                          onChanged: (v) =>
                              setSheetState(() => celebrate = v),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14.0),

                  // Actions
                  Row(
                    children: [
                      if (existing != null) ...[
                        if (sheetGlass)
                          IosLiquidGlassButton(
                            label: _t('delete'),
                            sfSymbol: 'trash',
                            height: 40.0,
                            foregroundColor: cs.error,
                            tintColor: cs.error,
                            onTap: deleteEntry,
                          )
                        else
                          TextButton.icon(
                            onPressed: deleteEntry,
                            icon: Icon(Icons.delete_outline_rounded,
                                color: cs.error, size: 19.0),
                            label: Text(_t('delete'),
                                style: TextStyle(color: cs.error)),
                          ),
                      ],
                      const Spacer(),
                      if (sheetGlass) ...[
                        IosLiquidGlassButton(
                          label: _t('cancel'),
                          height: 40.0,
                          onTap: () => Navigator.of(ctx).pop(),
                        ),
                        const SizedBox(width: 8.0),
                        IosLiquidGlassButton(
                          label: _t('save'),
                          sfSymbol: 'checkmark',
                          isProminent: true,
                          height: 40.0,
                          onTap: saveEntry,
                        ),
                      ] else ...[
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: Text(_t('cancel')),
                        ),
                        const SizedBox(width: 8.0),
                        FilledButton.icon(
                          onPressed: saveEntry,
                          icon: const Icon(Icons.check_rounded, size: 18.0),
                          label: Text(_t('save')),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final ttProvider = Provider.of<TimetableProvider>(context);
    final cs = Theme.of(context).colorScheme;
    final breaksData = settings.schoolBreaks;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final presets = _buildPresets();

    final evaluated = breaksData.evaluateCurrent(
      now: now,
      hasRemainingLessonsBefore: (start) =>
          SchoolBreakNotifierHelper.hasRemainingLessonsBefore(
        now: now,
        breakStartDate: start,
        settings: settings,
        timetableProvider: ttProvider,
      ),
      upcomingPreviewWindowDays: 365,
    );

    final bool useGlass = isIosLiquidGlassEnabled(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      floatingActionButton: useGlass
          ? IosLiquidGlassButton(
              label: _t('add_break'),
              sfSymbol: 'plus',
              isProminent: true,
              height: 48.0,
              fontSize: 15.0,
              iconSize: 16.5,
              onTap: () => _openEditorSheet(context, settings),
            )
          : FloatingActionButton.extended(
              onPressed: () {
                HapticFeedback.lightImpact();
                _openEditorSheet(context, settings);
              },
              icon: const Icon(Icons.add_rounded),
              label: Text(_t('add_break')),
            ),
      body: Stack(
        children: [
          Column(
            children: [
              // ── Unified Material You Rounded Top Header ──────────────────
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(28.0),
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 18.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (useGlass)
                              IosLiquidGlassButton(
                                sfSymbol: 'chevron.left',
                                isCircle: true,
                                height: 38.0,
                                iconSize: 15.5,
                                foregroundColor: cs.onPrimaryContainer,
                                onTap: () => Navigator.of(context).maybePop(),
                              )
                            else
                              GestureDetector(
                                onTap: () => Navigator.of(context).maybePop(),
                                child: Container(
                                  padding: const EdgeInsets.all(8.0),
                                  decoration: BoxDecoration(
                                    color: cs.onPrimaryContainer
                                        .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(12.0),
                                  ),
                                  child: Icon(
                                    Icons.arrow_back_ios_new_rounded,
                                    size: 18.0,
                                    color: cs.onPrimaryContainer,
                                  ),
                                ),
                              ),
                            const SizedBox(width: 14.0),
                            Expanded(
                              child: Text(
                                _t('title'),
                                style: TextStyle(
                                  fontSize: 22.0,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                  color: cs.onPrimaryContainer,
                                ),
                              ),
                            ),
                            if (useGlass)
                              IosLiquidGlassButton(
                                sfSymbol: 'sparkles',
                                isCircle: true,
                                height: 38.0,
                                iconSize: 16.0,
                                foregroundColor: cs.onPrimaryContainer,
                                onTap: () {
                                  HapticFeedback.mediumImpact();
                                  _confettiController.play();
                                },
                              )
                            else
                              IconButton(
                                tooltip: _t('test_celebration'),
                                onPressed: () {
                                  HapticFeedback.mediumImpact();
                                  _confettiController.play();
                                },
                                icon: Icon(
                                  Icons.celebration_rounded,
                                  color: cs.onPrimaryContainer,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8.0),
                        Text(
                          _t('subtitle'),
                          style: TextStyle(
                            fontSize: 13.0,
                            height: 1.35,
                            color:
                                cs.onPrimaryContainer.withValues(alpha: 0.78),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              Expanded(
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(18.0, 16.0, 18.0, 96.0),
                  children: [
                    // Active / Next Highlight Banner if any
                    if (evaluated != null &&
                        (evaluated.phase == ActiveBreakPhase.inBreak ||
                            evaluated.phase ==
                                ActiveBreakPhase.noMoreLessonsBreakStarted)) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 16.0),
                        padding: const EdgeInsets.all(16.0),
                        decoration: BoxDecoration(
                          color: cs.secondaryContainer,
                          borderRadius: BorderRadius.circular(22.0),
                        ),
                        child: Row(
                          children: [
                            Text(
                              evaluated.schoolBreak.emoji,
                              style: const TextStyle(fontSize: 32.0),
                            ),
                            const SizedBox(width: 14.0),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    evaluated.phase == ActiveBreakPhase.inBreak
                                        ? '${_t('active_now')} • ${evaluated.schoolBreak.name}'
                                        : SchoolBreakNotifierHelper.trFill(
                                            'no_more_lessons',
                                            [evaluated.schoolBreak.name]),
                                    style: TextStyle(
                                      fontSize: 15.0,
                                      fontWeight: FontWeight.w800,
                                      color: cs.onSecondaryContainer,
                                    ),
                                  ),
                                  const SizedBox(height: 3.0),
                                  Text(
                                    evaluated.daysLeftInBreak <= 1
                                        ? _t('last_day_of_break')
                                        : SchoolBreakNotifierHelper.trFill(
                                            'days_left_in_break',
                                            [
                                              evaluated.daysLeftInBreak
                                                  .toString()
                                            ]),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: cs.onSecondaryContainer
                                          .withValues(alpha: 0.8),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Quick Templates Row
                    Padding(
                      padding: const EdgeInsets.only(left: 4.0, bottom: 8.0),
                      child: Text(
                        _t('presets_label'),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Wrap(
                      spacing: 8.0,
                      runSpacing: 8.0,
                      children: presets.map((p) {
                        void openPreset() {
                          _openEditorSheet(
                            context,
                            settings,
                            presetName: p.name,
                            presetEmoji: p.emoji,
                            presetStart: p.start,
                            presetEnd: p.end,
                            presetSingleDay: p.single,
                          );
                        }

                        if (useGlass) {
                          return IosLiquidGlassButton(
                            label: '${p.emoji} ${p.name}',
                            height: 36.0,
                            fontSize: 13.5,
                            onTap: openPreset,
                          );
                        }

                        return ActionChip(
                          avatar: Text(p.emoji,
                              style: const TextStyle(fontSize: 15.0)),
                          label: Text(
                            p.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          backgroundColor: cs.surfaceContainerHighest
                              .withValues(alpha: 0.55),
                          side: BorderSide.none,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14.0),
                          ),
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            openPreset();
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20.0),

                    if (breaksData.items.isEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 22.0, vertical: 32.0),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHighest
                              .withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(24.0),
                        ),
                        child: Column(
                          children: [
                            Icon(Icons.beach_access_rounded,
                                size: 42.0, color: cs.secondary),
                            const SizedBox(height: 12.0),
                            Text(
                              _t('empty_title'),
                              style: TextStyle(
                                fontSize: 17.0,
                                fontWeight: FontWeight.w700,
                                color: cs.onSurface,
                              ),
                            ),
                            const SizedBox(height: 6.0),
                            Text(
                              _t('empty_desc'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.0,
                                height: 1.4,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      ...breaksData.items.map((b) {
                        final inBreak = b.containsDate(today);
                        final isEnded = b.endDate.isBefore(today);
                        final daysUntil = b.daysUntilStart(now);

                        String statusBadge;
                        if (inBreak) {
                          statusBadge = _t('active_now');
                        } else if (isEnded) {
                          statusBadge = _t('ended');
                        } else if (daysUntil == 1) {
                          statusBadge = _t('starts_tomorrow');
                        } else {
                          statusBadge = SchoolBreakNotifierHelper.trFill(
                              'starts_in_days', [daysUntil.toString()]);
                        }

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10.0),
                          child: Material(
                            color: inBreak
                                ? cs.secondaryContainer.withValues(alpha: 0.65)
                                : cs.surfaceContainerHighest
                                    .withValues(alpha: isEnded ? 0.25 : 0.48),
                            borderRadius: BorderRadius.circular(20.0),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20.0),
                              onTap: () => _openEditorSheet(
                                context,
                                settings,
                                existing: b,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(15.0),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 46.0,
                                      height: 46.0,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: cs.surface.withValues(alpha: 0.7),
                                        borderRadius:
                                            BorderRadius.circular(14.0),
                                      ),
                                      child: Text(
                                        b.emoji,
                                        style: const TextStyle(fontSize: 23.0),
                                      ),
                                    ),
                                    const SizedBox(width: 14.0),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  b.name,
                                                  style: TextStyle(
                                                    fontSize: 16.0,
                                                    fontWeight: FontWeight.w700,
                                                    color: cs.onSurface,
                                                  ),
                                                ),
                                              ),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8.0,
                                                        vertical: 3.0),
                                                decoration: BoxDecoration(
                                                  color: inBreak
                                                      ? cs.secondary
                                                          .withValues(alpha: 0.2)
                                                      : cs.surface.withValues(
                                                          alpha: 0.6),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          10.0),
                                                ),
                                                child: Text(
                                                  b.isSingleDay
                                                      ? _t('single_day_label')
                                                      : SchoolBreakNotifierHelper
                                                          .trFill('days_count', [
                                                          b.totalDays.toString()
                                                        ]),
                                                  style: TextStyle(
                                                    fontSize: 11.0,
                                                    fontWeight: FontWeight.w700,
                                                    color: cs.onSurfaceVariant,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 3.0),
                                          Text(
                                            _formatDateRange(context, b),
                                            style: TextStyle(
                                              fontSize: 13.0,
                                              fontWeight: FontWeight.w600,
                                              color: cs.onSurfaceVariant,
                                            ),
                                          ),
                                          const SizedBox(height: 4.0),
                                          Text(
                                            '$statusBadge • ${b.reminderDaysBefore == 0 ? _t('reminder_off') : SchoolBreakNotifierHelper.trFill('reminder_days', [b.reminderDaysBefore.toString()])}',
                                            style: TextStyle(
                                              fontSize: 11.8,
                                              fontWeight: inBreak
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                              color: inBreak
                                                  ? cs.secondary
                                                  : cs.onSurfaceVariant
                                                      .withValues(alpha: 0.8),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 6.0),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confettiController,
              blastDirection: pi / 2,
              blastDirectionality: BlastDirectionality.explosive,
              emissionFrequency: 0.06,
              numberOfParticles: 24,
              gravity: 0.22,
            ),
          ),
        ],
      ),
    );
  }
}
