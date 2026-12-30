import 'package:flutter/material.dart';
import 'package:folio_mobile_ui/common/liquid_glass/ios_liquid_glass_widgets.dart';
import 'package:flutter/services.dart';
import 'package:folio/models/custom_timetable.dart';
import 'package:folio/models/settings.dart';
import 'package:folio_kreta_api/models/week.dart';
import 'package:folio_kreta_api/providers/timetable_provider.dart';
import 'package:folio_mobile_ui/common/bottom_sheet_menu/rounded_bottom_sheet.dart';
import 'package:provider/provider.dart';
import 'custom_timetable_editor_screen.i18n.dart';

class CustomTimetableEditorScreen extends StatefulWidget {
  const CustomTimetableEditorScreen({super.key});

  @override
  State<CustomTimetableEditorScreen> createState() =>
      _CustomTimetableEditorScreenState();
}

class _CustomTimetableEditorScreenState
    extends State<CustomTimetableEditorScreen>
    with SingleTickerProviderStateMixin {
  late TabController _dayTabController;
  late Map<int, List<CustomTimetableEntry>> _daysMap;

  List<String> get _dayShortNames => List.generate(
      7, (i) => CustomTimetableLocalization('d_short_${i + 1}').i18n);
  List<String> get _dayFullNames => List.generate(
      7, (i) => CustomTimetableLocalization('d_full_${i + 1}').i18n);

  @override
  void initState() {
    super.initState();
    final initialWeekday = DateTime.now().weekday.clamp(1, 7);
    _dayTabController = TabController(
      length: 7,
      vsync: this,
      initialIndex: initialWeekday - 1,
    );
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final loaded = settings.customTimetable.days;
    _daysMap = {
      for (int wd = 1; wd <= 7; wd++)
        wd: List<CustomTimetableEntry>.from(loaded[wd] ?? const []),
    };
  }

  @override
  void dispose() {
    _dayTabController.dispose();
    super.dispose();
  }

  Future<void> _persist() async {
    final data = CustomTimetableData(days: _daysMap);
    await Provider.of<SettingsProvider>(context, listen: false).update(
      customTimetableJson: data.toJsonString(),
    );
  }

  void _importFromKretaCurrentWeek() {
    final ttProvider = Provider.of<TimetableProvider>(context, listen: false);
    final lessons = ttProvider.getWeek(Week.current()) ?? const [];
    if (lessons.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('no_kreta_to_import'.i18n),
        ),
      );
      return;
    }

    final imported = <int, List<CustomTimetableEntry>>{
      for (int wd = 1; wd <= 7; wd++) wd: [],
    };

    for (final l in lessons) {
      if (l.isEmpty || l.subject.name.trim().isEmpty) continue;
      final wd = l.date.weekday.clamp(1, 7);
      imported[wd]!.add(
        CustomTimetableEntry(
          id: 'imp_${wd}_${imported[wd]!.length}_${DateTime.now().microsecondsSinceEpoch}',
          isBreak: false,
          lessonIndex: l.lessonIndex,
          title: l.subject.renamedTo ?? l.subject.name,
          teacherName: l.teacher.renamedTo ?? l.teacher.name,
          room: l.room,
          description: l.description,
          startHour: l.start.hour,
          startMinute: l.start.minute,
          endHour: l.end.hour,
          endMinute: l.end.minute,
        ),
      );
    }

    // Also generate breaks between consecutive lessons
    for (int wd = 1; wd <= 7; wd++) {
      final dayLessons = imported[wd]!
        ..sort((a, b) => a.startTotalMinutes.compareTo(b.startTotalMinutes));
      final withBreaks = <CustomTimetableEntry>[];
      for (int i = 0; i < dayLessons.length; i++) {
        withBreaks.add(dayLessons[i]);
        if (i + 1 < dayLessons.length) {
          final cur = dayLessons[i];
          final nxt = dayLessons[i + 1];
          if (nxt.startTotalMinutes > cur.endTotalMinutes) {
            withBreaks.add(
              CustomTimetableEntry(
                id: 'imp_brk_${wd}_$i',
                isBreak: true,
                lessonIndex: '',
                title: 'break_default'.i18n,
                startHour: cur.endHour,
                startMinute: cur.endMinute,
                endHour: nxt.startHour,
                endMinute: nxt.startMinute,
              ),
            );
          }
        }
      }
      imported[wd] = withBreaks;
    }

    setState(() => _daysMap = imported);
    _persist();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('import_success'.i18n),
      ),
    );
  }

  void _clearDay(int weekday) {
    setState(() => _daysMap[weekday] = []);
    _persist();
  }

  Future<void> _openEntryEditor({
    required int weekday,
    required bool isBreak,
    CustomTimetableEntry? existing,
  }) async {
    final dayList = _daysMap[weekday] ?? const [];
    int defaultStartH = 8;
    int defaultStartM = 0;
    int defaultEndH = isBreak ? 8 : 8;
    int defaultEndM = isBreak ? 15 : 45;
    int nextLessonNum =
        dayList.where((e) => !e.isBreak).length + 1;

    if (existing == null && dayList.isNotEmpty) {
      final sorted = List<CustomTimetableEntry>.from(dayList)
        ..sort((a, b) => a.startTotalMinutes.compareTo(b.startTotalMinutes));
      final last = sorted.last;
      final startTotal = last.endTotalMinutes;
      final duration = isBreak ? 10 : 45;
      final endTotal = (startTotal + duration).clamp(0, 23 * 60 + 59);
      defaultStartH = startTotal ~/ 60;
      defaultStartM = startTotal % 60;
      defaultEndH = endTotal ~/ 60;
      defaultEndM = endTotal % 60;
    }

    final edited = await showRoundedModalBottomSheet<CustomTimetableEntry>(
      context,
      showHandle: true,
      child: _EntryFormSheet(
        isBreak: existing?.isBreak ?? isBreak,
        initial: existing ??
            CustomTimetableEntry(
              id: DateTime.now().microsecondsSinceEpoch.toString(),
              isBreak: isBreak,
              lessonIndex: isBreak ? '' : nextLessonNum.toString(),
              title: isBreak ? 'Szünet' : '',
              startHour: defaultStartH,
              startMinute: defaultStartM,
              endHour: defaultEndH,
              endMinute: defaultEndM,
            ),
      ),
    );

    if (edited != null) {
      setState(() {
        final list = List<CustomTimetableEntry>.from(_daysMap[weekday] ?? []);
        final idx = list.indexWhere((e) => e.id == edited.id);
        if (idx >= 0) {
          list[idx] = edited;
        } else {
          list.add(edited);
        }
        list.sort((a, b) => a.startTotalMinutes.compareTo(b.startTotalMinutes));
        _daysMap[weekday] = list;
      });
      await _persist();
    }
  }

  void _deleteEntry(int weekday, String id) {
    HapticFeedback.lightImpact();
    setState(() {
      _daysMap[weekday] =
          (_daysMap[weekday] ?? []).where((e) => e.id != id).toList();
    });
    _persist();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bool useGlass = isIosLiquidGlassEnabled(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          // ── Unified Material You Rounded Top Header ────────────────────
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20.0, 12.0, 16.0, 4.0),
                    child: Row(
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
                                    .withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(12.0),
                              ),
                              child: Icon(
                                Icons.arrow_back_ios_new_rounded,
                                size: 18.0,
                                color: cs.onPrimaryContainer,
                              ),
                            ),
                          ),
                        const SizedBox(width: 12.0),
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  "title".i18n,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 24.0,
                                    fontWeight: FontWeight.w800,
                                    color: cs.onPrimaryContainer,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8.0),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8.0, vertical: 3.0),
                                decoration: BoxDecoration(
                                  color: cs.tertiaryContainer,
                                  borderRadius: BorderRadius.circular(8.0),
                                ),
                                child: Text(
                                  "BETA",
                                  style: TextStyle(
                                    fontSize: 11.0,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                    color: cs.onTertiaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Consumer<SettingsProvider>(
                          builder: (context, liveSettings, _) =>
                              AdaptiveLiquidGlassSwitch(
                            value: liveSettings.customTimetableEnabled,
                            onChanged: (v) async {
                              HapticFeedback.lightImpact();
                              await liveSettings.update(
                                  customTimetableEnabled: v);
                            },
                          ),
                        ),
                        if (useGlass) ...[
                          const SizedBox(width: 8.0),
                          IosLiquidGlassMenuButton<String>(
                            value: '',
                            iconOnlySfSymbol: 'ellipsis',
                            isCircle: true,
                            height: 38.0,
                            foregroundColor: cs.onPrimaryContainer,
                            options: [
                              (
                                value: 'import',
                                label: 'menu_import'.i18n,
                                sfSymbol: 'square.and.arrow.down',
                              ),
                              (
                                value: 'clear_day',
                                label: 'menu_clear_day'.i18n,
                                sfSymbol: 'trash',
                              ),
                            ],
                            onChanged: (val) {
                              if (val == 'import') {
                                _importFromKretaCurrentWeek();
                              } else if (val == 'clear_day') {
                                _clearDay(_dayTabController.index + 1);
                              }
                            },
                          ),
                        ] else
                          PopupMenuButton<String>(
                            icon: Icon(
                              Icons.more_vert_rounded,
                              color: cs.onPrimaryContainer,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16.0),
                            ),
                            onSelected: (val) {
                              if (val == 'import') {
                                _importFromKretaCurrentWeek();
                              } else if (val == 'clear_day') {
                                _clearDay(_dayTabController.index + 1);
                              }
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: 'import',
                                child: Row(
                                  children: [
                                    const Icon(Icons.download_rounded,
                                        size: 19.0),
                                    const SizedBox(width: 10.0),
                                    Expanded(
                                      child: Text('menu_import'.i18n),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuItem(
                                value: 'clear_day',
                                child: Row(
                                  children: [
                                    const Icon(Icons.delete_sweep_rounded,
                                        size: 19.0),
                                    const SizedBox(width: 10.0),
                                    Expanded(
                                      child: Text('menu_clear_day'.i18n),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  if (useGlass)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14.0, 6.0, 14.0, 14.0),
                      child: AnimatedBuilder(
                        animation:
                            _dayTabController.animation ?? _dayTabController,
                        builder: (context, _) {
                          final int activeIdx = (_dayTabController
                                      .animation?.value ??
                                  _dayTabController.index.toDouble())
                              .round()
                              .clamp(0, 6);
                          return IosLiquidGlassSegmentedControl(
                            labels: _dayShortNames,
                            selectedIndex: activeIdx,
                            height: 36.0,
                            foregroundColor: cs.onPrimaryContainer,
                            onChanged: (idx) {
                              if (_dayTabController.index != idx) {
                                _dayTabController.animateTo(idx);
                              }
                            },
                          );
                        },
                      ),
                    )
                  else
                    TabBar(
                      controller: _dayTabController,
                      dividerColor: Colors.transparent,
                      labelColor: cs.secondary,
                      unselectedLabelColor:
                          cs.onPrimaryContainer.withValues(alpha: 0.65),
                      labelStyle: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                      unselectedLabelStyle: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13.0,
                      ),
                      indicatorSize: TabBarIndicatorSize.tab,
                      indicatorPadding: const EdgeInsets.symmetric(
                          horizontal: 3.0, vertical: 6.0),
                      indicator: BoxDecoration(
                        color: cs.secondary.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14.0),
                      ),
                      overlayColor:
                          WidgetStateProperty.all(Colors.transparent),
                      splashFactory: NoSplash.splashFactory,
                      padding:
                          const EdgeInsets.fromLTRB(10.0, 4.0, 10.0, 12.0),
                      tabs: _dayShortNames.map((d) => Tab(text: d)).toList(),
                    ),
                ],
              ),
            ),
          ),

          // ── Important BETA Scope Warning Banner ────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 4.0),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14.0, vertical: 11.0),
              decoration: BoxDecoration(
                color: cs.tertiaryContainer.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(18.0),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 20.0,
                    color: cs.onTertiaryContainer,
                  ),
                  const SizedBox(width: 10.0),
                  Expanded(
                    child: Text(
                      "warning_banner".i18n,
                      style: TextStyle(
                        fontSize: 12.2,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                        color: cs.onTertiaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Day Entries List ───────────────────────────────────────────
          Expanded(
            child: TabBarView(
              controller: _dayTabController,
              physics: const BouncingScrollPhysics(),
              children: List.generate(7, (tabIdx) {
                final weekday = tabIdx + 1;
                final entries = List<CustomTimetableEntry>.from(
                    _daysMap[weekday] ?? const [])
                  ..sort((a, b) =>
                      a.startTotalMinutes.compareTo(b.startTotalMinutes));

                return Column(
                  children: [
                    Expanded(
                      child: entries.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(32.0),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.edit_calendar_rounded,
                                      size: 48.0,
                                      color: cs.onSurfaceVariant
                                          .withValues(alpha: 0.4),
                                    ),
                                    const SizedBox(height: 12.0),
                                    Text(
                                      CustomTimetableLocalization(
                                              "empty_day_title".i18n)
                                          .fill([_dayFullNames[tabIdx]]),
                                      style: TextStyle(
                                        fontSize: 16.0,
                                        fontWeight: FontWeight.w700,
                                        color: cs.onSurface,
                                      ),
                                    ),
                                    const SizedBox(height: 6.0),
                                    Text(
                                      "empty_day_sub".i18n,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 13.0,
                                        color: cs.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(
                                  16.0, 8.0, 16.0, 16.0),
                              physics: const BouncingScrollPhysics(),
                              itemCount: entries.length,
                              itemBuilder: (context, idx) {
                                final item = entries[idx];
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8.0),
                                  child: GestureDetector(
                                    onTap: () => _openEntryEditor(
                                      weekday: weekday,
                                      isBreak: item.isBreak,
                                      existing: item,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14.0, vertical: 12.0),
                                      decoration: BoxDecoration(
                                        color: item.isBreak
                                            ? cs.secondaryContainer
                                                .withValues(alpha: 0.45)
                                            : cs.surfaceContainerHigh,
                                        borderRadius: BorderRadius.circular(
                                            item.isBreak ? 16.0 : 20.0),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 40.0,
                                            height: 40.0,
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: item.isBreak
                                                  ? cs.tertiary
                                                      .withValues(alpha: 0.16)
                                                  : cs.primary
                                                      .withValues(alpha: 0.14),
                                              borderRadius:
                                                  BorderRadius.circular(12.0),
                                            ),
                                            child: item.isBreak
                                                ? Icon(
                                                    Icons.local_cafe_rounded,
                                                    size: 19.0,
                                                    color: cs.tertiary,
                                                  )
                                                : Text(
                                                    "${item.lessonIndex}.",
                                                    style: TextStyle(
                                                      fontSize: 15.0,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: cs.primary,
                                                    ),
                                                  ),
                                          ),
                                          const SizedBox(width: 12.0),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  item.title.isEmpty
                                                      ? (item.isBreak
                                                          ? 'break_default'.i18n
                                                          : 'unnamed_lesson'
                                                              .i18n)
                                                      : item.title,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 15.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: cs.onSurface,
                                                  ),
                                                ),
                                                const SizedBox(height: 2.0),
                                                Text(
                                                  [
                                                    item.formattedTimeRange,
                                                    if (item.room.isNotEmpty)
                                                      item.room,
                                                    if (!item.isBreak &&
                                                        item.teacherName
                                                            .isNotEmpty)
                                                      item.teacherName,
                                                    if (item
                                                        .description.isNotEmpty)
                                                      item.description,
                                                  ].join(' • '),
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w500,
                                                    color: cs.onSurfaceVariant,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (useGlass)
                                            IosLiquidGlassButton(
                                              sfSymbol: 'trash',
                                              isCircle: true,
                                              height: 36.0,
                                              iconSize: 14.5,
                                              foregroundColor: cs.error,
                                              tintColor: cs.error,
                                              onTap: () => _deleteEntry(
                                                  weekday, item.id),
                                            )
                                          else
                                            IconButton(
                                              icon: Icon(
                                                Icons.delete_outline_rounded,
                                                size: 20.0,
                                                color: cs.error,
                                              ),
                                              onPressed: () => _deleteEntry(
                                                  weekday, item.id),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),

                    // ── Bottom Action Bar: Add Class / Add Break ─────────
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding:
                            const EdgeInsets.fromLTRB(16.0, 6.0, 16.0, 14.0),
                        child: useGlass
                            ? LayoutBuilder(
                                builder: (context, constraints) {
                                  final double avail =
                                      (constraints.maxWidth - 10.0)
                                          .clamp(120.0, 900.0);
                                  final double leftW = avail * 0.58;
                                  final double rightW = avail - leftW;
                                  return Row(
                                    children: [
                                      IosLiquidGlassButton(
                                        label: "add_lesson_btn".i18n,
                                        sfSymbol: 'plus',
                                        isProminent: true,
                                        width: leftW,
                                        height: 48.0,
                                        fontSize: 14.5,
                                        onTap: () => _openEntryEditor(
                                          weekday: weekday,
                                          isBreak: false,
                                        ),
                                      ),
                                      const SizedBox(width: 10.0),
                                      IosLiquidGlassButton(
                                        label: "add_break_btn".i18n,
                                        sfSymbol: 'cup.and.saucer.fill',
                                        width: rightW,
                                        height: 48.0,
                                        fontSize: 14.5,
                                        onTap: () => _openEntryEditor(
                                          weekday: weekday,
                                          isBreak: true,
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              )
                            : Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: FilledButton.icon(
                                      onPressed: () => _openEntryEditor(
                                        weekday: weekday,
                                        isBreak: false,
                                      ),
                                      style: FilledButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 14.0),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(18.0),
                                        ),
                                      ),
                                      icon: const Icon(Icons.add_rounded,
                                          size: 20.0),
                                      label: Text(
                                        "add_lesson_btn".i18n,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10.0),
                                  Expanded(
                                    flex: 2,
                                    child: FilledButton.tonalIcon(
                                      onPressed: () => _openEntryEditor(
                                        weekday: weekday,
                                        isBreak: true,
                                      ),
                                      style: FilledButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 14.0),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(18.0),
                                        ),
                                      ),
                                      icon: const Icon(Icons.local_cafe_rounded,
                                          size: 18.0),
                                      label: Text(
                                        "add_break_btn".i18n,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _EntryFormSheet extends StatefulWidget {
  const _EntryFormSheet({
    required this.isBreak,
    required this.initial,
  });

  final bool isBreak;
  final CustomTimetableEntry initial;

  @override
  State<_EntryFormSheet> createState() => _EntryFormSheetState();
}

class _EntryFormSheetState extends State<_EntryFormSheet> {
  late bool _isBreak;
  late TextEditingController _titleCtrl;
  late TextEditingController _indexCtrl;
  late TextEditingController _teacherCtrl;
  late TextEditingController _roomCtrl;
  late TextEditingController _descCtrl;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;

  @override
  void initState() {
    super.initState();
    _isBreak = widget.isBreak;
    _titleCtrl = TextEditingController(text: widget.initial.title);
    _indexCtrl = TextEditingController(text: widget.initial.lessonIndex);
    _teacherCtrl = TextEditingController(text: widget.initial.teacherName);
    _roomCtrl = TextEditingController(text: widget.initial.room);
    _descCtrl = TextEditingController(text: widget.initial.description);
    _startTime = TimeOfDay(
        hour: widget.initial.startHour, minute: widget.initial.startMinute);
    _endTime = TimeOfDay(
        hour: widget.initial.endHour, minute: widget.initial.endMinute);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _indexCtrl.dispose();
    _teacherCtrl.dispose();
    _roomCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  String _fmt(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10.0),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, size: 20.0),
          filled: true,
          fillColor: cs.surfaceContainerHigh,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16.0),
            borderSide: BorderSide.none,
          ),
          isDense: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bool sheetGlass = isIosLiquidGlassEnabled(context);

    void submitForm() {
      final title = _titleCtrl.text.trim().isEmpty
          ? (_isBreak ? 'break_default'.i18n : 'lesson_default'.i18n)
          : _titleCtrl.text.trim();
      Navigator.of(context).pop(
        widget.initial.copyWith(
          isBreak: _isBreak,
          lessonIndex: _isBreak ? '' : _indexCtrl.text.trim(),
          title: title,
          teacherName: _isBreak ? '' : _teacherCtrl.text.trim(),
          room: _roomCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          startHour: _startTime.hour,
          startMinute: _startTime.minute,
          endHour: _endTime.hour,
          endMinute: _endTime.minute,
        ),
      );
    }

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20.0,
        8.0,
        20.0,
        MediaQuery.of(context).viewInsets.bottom + 24.0,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Type switcher (Tanóra / Szünet)
          if (sheetGlass)
            IosLiquidGlassSegmentedControl(
              labels: ["lesson_default".i18n, "break_default".i18n],
              selectedIndex: _isBreak ? 1 : 0,
              height: 38.0,
              onChanged: (idx) {
                setState(() {
                  if (idx == 0) {
                    _isBreak = false;
                    if (_titleCtrl.text == 'Szünet' ||
                        _titleCtrl.text == 'break_default'.i18n) {
                      _titleCtrl.text = '';
                    }
                  } else {
                    _isBreak = true;
                    if (_titleCtrl.text.trim().isEmpty) {
                      _titleCtrl.text = 'break_default'.i18n;
                    }
                  }
                });
              },
            )
          else
            Container(
              padding: const EdgeInsets.all(4.0),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(16.0),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _isBreak = false;
                        if (_titleCtrl.text == 'Szünet' ||
                            _titleCtrl.text == 'break_default'.i18n) {
                          _titleCtrl.text = '';
                        }
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10.0),
                        decoration: BoxDecoration(
                          color: !_isBreak
                              ? cs.secondaryContainer
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12.0),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          "lesson_default".i18n,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: !_isBreak
                                ? cs.onSecondaryContainer
                                : cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _isBreak = true;
                        if (_titleCtrl.text.trim().isEmpty) {
                          _titleCtrl.text = 'break_default'.i18n;
                        }
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10.0),
                        decoration: BoxDecoration(
                          color: _isBreak
                              ? cs.secondaryContainer
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12.0),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          "break_default".i18n,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: _isBreak
                                ? cs.onSecondaryContainer
                                : cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 14.0),

          // Start & End time pickers
          if (sheetGlass)
            LayoutBuilder(
              builder: (context, constraints) {
                final double halfW =
                    ((constraints.maxWidth - 10.0) / 2.0).clamp(80.0, 420.0);
                return Row(
                  children: [
                    IosLiquidGlassButton(
                      label: '${"start_label".i18n}: ${_fmt(_startTime)}',
                      sfSymbol: 'clock',
                      isCapsule: false,
                      cornerRadius: 16.0,
                      width: halfW,
                      height: 46.0,
                      fontSize: 13.5,
                      onTap: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: _startTime,
                        );
                        if (picked != null) setState(() => _startTime = picked);
                      },
                    ),
                    const SizedBox(width: 10.0),
                    IosLiquidGlassButton(
                      label: '${"end_label".i18n}: ${_fmt(_endTime)}',
                      sfSymbol: 'clock.badge.checkmark',
                      isCapsule: false,
                      cornerRadius: 16.0,
                      width: halfW,
                      height: 46.0,
                      fontSize: 13.5,
                      onTap: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: _endTime,
                        );
                        if (picked != null) setState(() => _endTime = picked);
                      },
                    ),
                  ],
                );
              },
            )
          else
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: _startTime,
                      );
                      if (picked != null) setState(() => _startTime = picked);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14.0, vertical: 12.0),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(16.0),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.schedule_rounded,
                              size: 19.0, color: cs.primary),
                          const SizedBox(width: 8.0),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("start_label".i18n,
                                  style: TextStyle(
                                      fontSize: 11.0,
                                      color: cs.onSurfaceVariant)),
                              Text(_fmt(_startTime),
                                  style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10.0),
                Expanded(
                  child: GestureDetector(
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: _endTime,
                      );
                      if (picked != null) setState(() => _endTime = picked);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14.0, vertical: 12.0),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(16.0),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.schedule_send_rounded,
                              size: 19.0, color: cs.primary),
                          const SizedBox(width: 8.0),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("end_label".i18n,
                                  style: TextStyle(
                                      fontSize: 11.0,
                                      color: cs.onSurfaceVariant)),
                              Text(_fmt(_endTime),
                                  style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 12.0),

          if (!_isBreak)
            Row(
              children: [
                SizedBox(
                  width: 96.0,
                  child: _field(
                    controller: _indexCtrl,
                    label: "field_lesson_num".i18n,
                    icon: Icons.tag_rounded,
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 10.0),
                Expanded(
                  child: _field(
                    controller: _titleCtrl,
                    label: "field_subject".i18n,
                    icon: Icons.book_rounded,
                  ),
                ),
              ],
            )
          else
            _field(
              controller: _titleCtrl,
              label: "field_break_name".i18n,
              icon: Icons.local_cafe_rounded,
            ),

          if (!_isBreak)
            _field(
              controller: _teacherCtrl,
              label: "field_teacher".i18n,
              icon: Icons.person_rounded,
            ),

          _field(
            controller: _roomCtrl,
            label:
                _isBreak ? "field_location".i18n : "field_room".i18n,
            icon: Icons.meeting_room_rounded,
          ),

          _field(
            controller: _descCtrl,
            label: "field_desc".i18n,
            icon: Icons.notes_rounded,
          ),

          const SizedBox(height: 6.0),
          if (sheetGlass)
            LayoutBuilder(
              builder: (context, constraints) => IosLiquidGlassButton(
                label: "save".i18n,
                sfSymbol: 'checkmark',
                isProminent: true,
                width: constraints.maxWidth,
                height: 48.0,
                fontSize: 15.5,
                onTap: submitForm,
              ),
            )
          else
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: submitForm,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14.0),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16.0),
                  ),
                ),
                child: Text(
                  "save".i18n,
                  style: const TextStyle(
                      fontSize: 15.5, fontWeight: FontWeight.w700),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
