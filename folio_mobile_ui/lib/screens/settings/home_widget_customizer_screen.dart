import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:folio/models/settings.dart';
import 'package:folio/services/home_widget_sync_service.dart';
import 'package:folio/theme/colors/colors.dart';
import 'package:folio_kreta_api/models/grade.dart';
import 'package:folio_kreta_api/models/subject.dart';
import 'package:folio_kreta_api/providers/grade_provider.dart';
import 'package:folio_mobile_ui/common/liquid_glass/ios_liquid_glass_widgets.dart';
import 'package:folio_mobile_ui/common/panel/panel_button.dart';
import 'package:folio_mobile_ui/common/splitted_panel/splitted_panel.dart';
import 'package:provider/provider.dart';

class HomeWidgetCustomizerScreen extends StatefulWidget {
  const HomeWidgetCustomizerScreen({super.key});

  @override
  State<HomeWidgetCustomizerScreen> createState() =>
      _HomeWidgetCustomizerScreenState();
}

class _HomeWidgetCustomizerScreenState
    extends State<HomeWidgetCustomizerScreen> {
  // 0 = Small, 1 = Medium, 2 = Large
  int _previewSizeIndex = 1;
  late String _pendingMode;
  late String _pendingSubjectId;
  late String _pendingTimetableDay;
  bool _applying = false;

  @override
  void initState() {
    super.initState();
    final initialSettings =
        Provider.of<SettingsProvider>(context, listen: false);
    _pendingMode = initialSettings.widgetContentType;
    _pendingSubjectId = initialSettings.widgetSubjectId;
    _pendingTimetableDay = initialSettings.widgetTimetableDay;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        HomeWidgetSyncService.syncFromContext(context);
      }
    });
  }

  String _tr(String lang, String key) {
    final bool isEn = lang.startsWith('en');
    final bool isDe = lang.startsWith('de');
    const hu = <String, String>{
      'title': 'Widget testreszabása',
      'preview': 'ÉLŐ ELŐNÉZET',
      'size_small': 'Kicsi',
      'size_medium': 'Közepes',
      'size_large': 'Nagy',
      'what_to_show': 'MIT MUTASSON A WIDGET?',
      'subject_section': 'KIVÁLASZTOTT TANTÁRGY',
      'day_section': 'ÓRAREND NAP BEÁLLÍTÁSA',
      'avg_grades': 'Átlagok',
      'avg_grades_sub': 'Összesített jegyátlag, osztályátlag és tantárgyak',
      'avg_grades_graph': 'Átlagok grafikon',
      'avg_grades_graph_sub': 'Az összesített átlagod alakulása grafikonon',
      'subject_grades': 'Egy tantárgy legutóbbi jegyei',
      'subject_grades_sub': 'A kiválasztott tantárgy legfrissebb jegyei és átlaga',
      'subject_grades_graph': 'Egy tantárgy jegyei – grafikon',
      'subject_grades_graph_sub': 'A kiválasztott tantárgy jegyeinek grafikonja',
      'upcoming_tests': 'Közelgő számonkérések',
      'upcoming_tests_sub': 'Bejelentett dolgozatok és számonkérések',
      'timetable': 'Órarend',
      'timetable_sub': 'Következő órák dinamikusan vagy egy kiválasztott nap',
      'recent_messages': 'Legutóbbi üzenetek',
      'recent_messages_sub': 'Beérkezett üzenetek és faliújság / feljegyzések',
      'recent_absences': 'Hiányzások és felszereléshiányok',
      'recent_absences_sub': 'Hiányzások, késések, házi- és felszereléshiányok',
      'day_dynamic': 'Dinamikus (mindig a következő órák)',
      'day_1': 'Mindig Hétfő',
      'day_2': 'Mindig Kedd',
      'day_3': 'Mindig Szerda',
      'day_4': 'Mindig Csütörtök',
      'day_5': 'Mindig Péntek',
      'apply_btn': 'Alkalmazás',
      'applied_toast': 'Widget sikeresen frissítve!',
      'tip':
          'Válaszd ki a kívánt tartalmat, majd nyomj az Alkalmazás gombra a kezdőképernyő widgetek frissítéséhez.',
    };
    const en = <String, String>{
      'title': 'Customize Widget',
      'preview': 'LIVE PREVIEW',
      'size_small': 'Small',
      'size_medium': 'Medium',
      'size_large': 'Large',
      'what_to_show': 'WHAT SHOULD THE WIDGET SHOW?',
      'subject_section': 'SELECTED SUBJECT',
      'day_section': 'TIMETABLE DAY MODE',
      'avg_grades': 'Average Grades',
      'avg_grades_sub': 'Overall weighted average, class average & subjects',
      'avg_grades_graph': 'Average Grades Graph',
      'avg_grades_graph_sub': 'Visual trend graph of your overall grade average',
      'subject_grades': 'Recent Grades (Selected Subject)',
      'subject_grades_sub': 'Latest grades & average for one chosen subject',
      'subject_grades_graph': 'Selected Subject Grades Graph',
      'subject_grades_graph_sub': 'Visual grade trend chart for one chosen subject',
      'upcoming_tests': 'Upcoming Tests',
      'upcoming_tests_sub': 'Scheduled exams and announced class tests',
      'timetable': 'Timetable',
      'timetable_sub': 'Dynamically next lessons or always a preferred day',
      'recent_messages': 'Recent Messages',
      'recent_messages_sub': 'Latest inbox messages and school announcements',
      'recent_absences': 'Recent Absences & Misses',
      'recent_absences_sub': 'Absences, delays, homework & equipment misses',
      'day_dynamic': 'Dynamic (always next lessons)',
      'day_1': 'Always Monday',
      'day_2': 'Always Tuesday',
      'day_3': 'Always Wednesday',
      'day_4': 'Always Thursday',
      'day_5': 'Always Friday',
      'apply_btn': 'Apply Changes',
      'applied_toast': 'Widget updated!',
      'tip':
          'Select your preferred content and tap Apply Changes to update all Pergamen Home Screen widgets.',
    };
    const de = <String, String>{
      'title': 'Widget anpassen',
      'preview': 'LIVE-VORSCHAU',
      'size_small': 'Klein',
      'size_medium': 'Mittel',
      'size_large': 'Groß',
      'what_to_show': 'WAS SOLL DAS WIDGET ANZEIGEN?',
      'subject_section': 'AUSGEWÄHLTES FACH',
      'day_section': 'STUNDENPLAN-TAG',
      'avg_grades': 'Notendurchschnitt',
      'avg_grades_sub': 'Gesamtschnitt, Klassenschnitt & Fächer',
      'avg_grades_graph': 'Durchschnitt-Grafik',
      'avg_grades_graph_sub': 'Grafischer Verlauf deines Gesamtdurchschnitts',
      'subject_grades': 'Letzte Noten eines Fachs',
      'subject_grades_sub': 'Neueste Noten und Schnitt für ein gewähltes Fach',
      'subject_grades_graph': 'Fachnoten – Grafik',
      'subject_grades_graph_sub': 'Notenverlauf-Grafik für ein gewähltes Fach',
      'upcoming_tests': 'Anstehende Prüfungen',
      'upcoming_tests_sub': 'Angekündigte Tests und Klausuren',
      'timetable': 'Stundenplan',
      'timetable_sub': 'Dynamisch nächste Stunden oder ein fester Wochentag',
      'recent_messages': 'Letzte Nachrichten',
      'recent_messages_sub': 'Neueste Nachrichten und Mitteilungen',
      'recent_absences': 'Fehlzeiten & Mängel',
      'recent_absences_sub': 'Fehlen, Verspätungen & fehlende Ausrüstung',
      'day_dynamic': 'Dynamisch (nächste Stunden)',
      'day_1': 'Immer Montag',
      'day_2': 'Immer Dienstag',
      'day_3': 'Immer Mittwoch',
      'day_4': 'Immer Donnerstag',
      'day_5': 'Immer Freitag',
      'apply_btn': 'Anwenden',
      'applied_toast': 'Widget aktualisiert!',
      'tip':
          'Wähle den gewünschten Inhalt und tippe auf Anwenden, um alle Pergamen-Widgets zu aktualisieren.',
    };
    if (isEn) return en[key] ?? hu[key] ?? key;
    if (isDe) return de[key] ?? hu[key] ?? key;
    return hu[key] ?? key;
  }

  List<({String id, String name})> _availableSubjects(
      GradeProvider gradeProvider, SettingsProvider settings) {
    final Map<String, GradeSubject> map = {};
    for (final g in gradeProvider.grades) {
      if (g.value.value < 1 || g.value.value > 5) continue;
      final id = g.subject.id.isNotEmpty ? g.subject.id : g.subject.name;
      if (id.isNotEmpty) {
        map[id] = g.subject;
      }
    }
    final list = map.entries.map((e) {
      String disp = e.value.name.trim();
      if (settings.renamedSubjectsEnabled &&
          e.value.isRenamed &&
          (e.value.renamedTo?.trim().isNotEmpty ?? false)) {
        disp = e.value.renamedTo!.trim();
      } else if (disp.isNotEmpty) {
        disp = disp[0].toUpperCase() + disp.substring(1);
      }
      return (id: e.key, name: disp);
    }).toList();
    list.sort((a, b) => a.name.compareTo(b.name));
    return list;
  }

  void _stageSelection({
    String? contentType,
    String? subjectId,
    String? timetableDay,
  }) {
    HapticFeedback.selectionClick();
    setState(() {
      if (contentType != null) _pendingMode = contentType;
      if (subjectId != null) _pendingSubjectId = subjectId;
      if (timetableDay != null) _pendingTimetableDay = timetableDay;
    });
  }

  bool _hasPendingChanges(SettingsProvider settings) {
    return _pendingMode != settings.widgetContentType ||
        _pendingSubjectId != settings.widgetSubjectId ||
        _pendingTimetableDay != settings.widgetTimetableDay;
  }

  Future<void> _commitChanges(SettingsProvider settings, String lang) async {
    if (_applying) return;
    setState(() => _applying = true);
    HapticFeedback.mediumImpact();
    try {
      await settings.update(
        widgetContentType: _pendingMode,
        widgetSubjectId: _pendingSubjectId,
        widgetTimetableDay: _pendingTimetableDay,
      );
      if (mounted) {
        await HomeWidgetSyncService.syncFromContext(context);
      }
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 2),
              content: Text(_tr(lang, 'applied_toast')),
            ),
          );
      }
    } finally {
      if (mounted) {
        setState(() => _applying = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final gradeProvider = Provider.of<GradeProvider>(context);
    final colorScheme = Theme.of(context).colorScheme;
    final lang = settings.language;
    final bool useGlass = isIosLiquidGlassEnabled(context);
    final textColor = AppColors.of(context).text;

    final subjects = _availableSubjects(gradeProvider, settings);
    final String activeMode = _pendingMode;
    final bool needsSubject = activeMode == 'subject_grades' ||
        activeMode == 'subject_grades_graph';
    final bool needsDay = activeMode == 'timetable';

    final String resolvedSubjectId =
        subjects.any((s) => s.id == _pendingSubjectId)
            ? _pendingSubjectId
            : (subjects.isNotEmpty ? subjects.first.id : '');

    final bool hasChanges = _hasPendingChanges(settings);

    final payload = HomeWidgetSyncService.buildPayloadMap(
      context,
      overrideMode: activeMode,
      overrideSubjectId: resolvedSubjectId,
      overrideTimetableDay: _pendingTimetableDay,
    );

    final modes = <({String key, IconData icon})>[
      (key: 'timetable', icon: Icons.calendar_today_rounded),
      (key: 'avg_grades', icon: Icons.analytics_rounded),
      (key: 'avg_grades_graph', icon: Icons.show_chart_rounded),
      (key: 'subject_grades', icon: Icons.school_rounded),
      (key: 'subject_grades_graph', icon: Icons.ssid_chart_rounded),
      (key: 'upcoming_tests', icon: Icons.assignment_rounded),
      (key: 'recent_messages', icon: Icons.mark_email_unread_rounded),
      (key: 'recent_absences', icon: Icons.person_off_rounded),
    ];

    final dayOptions = <String>['dynamic', '1', '2', '3', '4', '5'];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          // Header
          Container(
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer,
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(28.0)),
            ),
            child: SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 8.0),
                    child: Row(
                      children: [
                        if (useGlass)
                          IosLiquidGlassButton(
                            sfSymbol: 'chevron.left',
                            isCircle: true,
                            height: 38.0,
                            iconSize: 15.0,
                            foregroundColor: colorScheme.onPrimaryContainer,
                            onTap: () => Navigator.of(context).maybePop(),
                          )
                        else
                          GestureDetector(
                            onTap: () => Navigator.of(context).maybePop(),
                            child: Container(
                              padding: const EdgeInsets.all(8.0),
                              decoration: BoxDecoration(
                                color: colorScheme.onPrimaryContainer
                                    .withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(12.0),
                              ),
                              child: Icon(
                                Icons.arrow_back_ios_new_rounded,
                                size: 18.0,
                                color: colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                        const SizedBox(width: 12.0),
                        Expanded(
                          child: Text(
                            _tr(lang, 'title'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 24.0,
                              fontWeight: FontWeight.w800,
                              color: colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16.0, 4.0, 16.0, 14.0),
                    child: useGlass
                        ? IosLiquidGlassSegmentedControl(
                            labels: [
                              _tr(lang, 'size_small'),
                              _tr(lang, 'size_medium'),
                              _tr(lang, 'size_large'),
                            ],
                            selectedIndex: _previewSizeIndex,
                            height: 36.0,
                            onChanged: (idx) =>
                                setState(() => _previewSizeIndex = idx),
                          )
                        : Container(
                            height: 40.0,
                            padding: const EdgeInsets.all(4.0),
                            decoration: BoxDecoration(
                              color: colorScheme.onPrimaryContainer
                                  .withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(18.0),
                            ),
                            child: Row(
                              children: List.generate(3, (idx) {
                                final labels = [
                                  _tr(lang, 'size_small'),
                                  _tr(lang, 'size_medium'),
                                  _tr(lang, 'size_large'),
                                ];
                                final bool active = _previewSizeIndex == idx;
                                return Expanded(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      setState(() => _previewSizeIndex = idx);
                                    },
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 180),
                                      curve: Curves.easeOutCubic,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: active
                                            ? colorScheme.secondary
                                                .withValues(alpha: 0.20)
                                            : Colors.transparent,
                                        borderRadius:
                                            BorderRadius.circular(14.0),
                                      ),
                                      child: Text(
                                        labels[idx],
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: active
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: active
                                              ? colorScheme.secondary
                                              : colorScheme.onPrimaryContainer
                                                  .withValues(alpha: 0.68),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(vertical: 14.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionLabel(context, _tr(lang, 'preview')),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20.0, vertical: 4.0),
                      child: _WidgetLivePreviewCard(
                        payload: payload,
                        sizeIndex: _previewSizeIndex,
                        useGlass: useGlass,
                      ),
                    ),
                  ),

                  const SizedBox(height: 14.0),

                  if (needsSubject && subjects.isNotEmpty) ...[
                    _sectionLabel(context, _tr(lang, 'subject_section')),
                    SplittedPanel(
                      padding: const EdgeInsets.only(
                          bottom: 12.0, left: 20.0, right: 20.0),
                      cardPadding: const EdgeInsets.all(4.0),
                      children: [
                        PanelButton(
                          leading: Icon(Icons.book_rounded,
                              size: 22.0, color: textColor.withValues(alpha: 0.85)),
                          title: Text(
                            subjects
                                .firstWhere((s) => s.id == resolvedSubjectId,
                                    orElse: () => subjects.first)
                                .name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: textColor),
                          ),
                          trailing: DropdownButtonHideUnderline(
                            child: AdaptiveLiquidGlassDropdown<String>(
                              value: resolvedSubjectId,
                              isDense: true,
                              borderRadius: BorderRadius.circular(16.0),
                              dropdownColor: colorScheme.surface,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: colorScheme.primary,
                              ),
                              items: subjects
                                  .map((s) => DropdownMenuItem<String>(
                                        value: s.id,
                                        child: Text(s.name),
                                      ))
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  _stageSelection(subjectId: val);
                                }
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],

                  if (needsDay) ...[
                    _sectionLabel(context, _tr(lang, 'day_section')),
                    SplittedPanel(
                      padding: const EdgeInsets.only(
                          bottom: 12.0, left: 20.0, right: 20.0),
                      cardPadding: const EdgeInsets.all(4.0),
                      children: dayOptions.map((d) {
                        final selected = _pendingTimetableDay == d;
                        return PanelButton(
                          onPressed: () => _stageSelection(timetableDay: d),
                          leading: Icon(
                            d == 'dynamic'
                                ? Icons.bolt_rounded
                                : Icons.event_rounded,
                            size: 21.0,
                            color: selected
                                ? colorScheme.primary
                                : textColor.withValues(alpha: 0.65),
                          ),
                          title: Text(
                            _tr(lang, 'day_$d'),
                            style: TextStyle(
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                              color: selected ? colorScheme.primary : textColor,
                            ),
                          ),
                          trailing: selected
                              ? Icon(CupertinoIcons.checkmark_alt_circle_fill,
                                  color: colorScheme.primary, size: 21.0)
                              : null,
                        );
                      }).toList(),
                    ),
                  ],

                  _sectionLabel(context, _tr(lang, 'what_to_show')),
                  SplittedPanel(
                    padding: const EdgeInsets.only(
                        bottom: 12.0, left: 20.0, right: 20.0),
                    cardPadding: const EdgeInsets.all(4.0),
                    children: modes.map((m) {
                      final bool selected = activeMode == m.key;
                      return PanelButton(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14.0, vertical: 4.0),
                        onPressed: () => _stageSelection(
                          contentType: m.key,
                          subjectId: (m.key == 'subject_grades' ||
                                      m.key == 'subject_grades_graph') &&
                                  _pendingSubjectId.isEmpty &&
                                  subjects.isNotEmpty
                              ? subjects.first.id
                              : null,
                        ),
                        leading: Icon(
                          m.icon,
                          size: 22.0,
                          color: selected
                              ? colorScheme.primary
                              : textColor.withValues(alpha: 0.75),
                        ),
                        title: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _tr(lang, m.key),
                              style: TextStyle(
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color:
                                    selected ? colorScheme.primary : textColor,
                              ),
                            ),
                            const SizedBox(height: 2.0),
                            Text(
                              _tr(lang, '${m.key}_sub'),
                              style: TextStyle(
                                fontSize: 11.8,
                                fontWeight: FontWeight.w400,
                                color: textColor.withValues(alpha: 0.62),
                              ),
                            ),
                          ],
                        ),
                        trailing: selected
                            ? Icon(CupertinoIcons.checkmark_alt_circle_fill,
                                color: colorScheme.primary, size: 22.0)
                            : null,
                      );
                    }).toList(),
                  ),

                  Padding(
                    padding: EdgeInsets.fromLTRB(
                        28.0, 4.0, 28.0, hasChanges ? 104.0 : 24.0),
                    child: Text(
                      _tr(lang, 'tip'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.0,
                        color: textColor.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: IgnorePointer(
        ignoring: !hasChanges,
        child: AnimatedSlide(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          offset: hasChanges ? Offset.zero : const Offset(0, 1.8),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: hasChanges ? 1.0 : 0.0,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: useGlass
                  ? IosLiquidGlassButton(
                      label: _tr(lang, 'apply_btn'),
                      sfSymbol: 'checkmark',
                      isProminent: true,
                      width: (MediaQuery.sizeOf(context).width - 40.0)
                          .clamp(160.0, 520.0),
                      height: 52.0,
                      fontSize: 16.0,
                      iconSize: 17.0,
                      onTap: _applying
                          ? null
                          : () => _commitChanges(settings, lang),
                    )
                  : SizedBox(
                      width: (MediaQuery.sizeOf(context).width - 40.0)
                          .clamp(160.0, 520.0),
                      height: 52.0,
                      child: FilledButton.icon(
                        onPressed: _applying
                            ? null
                            : () => _commitChanges(settings, lang),
                        style: FilledButton.styleFrom(
                          elevation: 4.0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(26.0),
                          ),
                        ),
                        icon: const Icon(Icons.check_rounded, size: 20.0),
                        label: Text(
                          _tr(lang, 'apply_btn'),
                          style: const TextStyle(
                            fontSize: 16.0,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28.0, 6.0, 28.0, 8.0),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.0,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.85),
        ),
      ),
    );
  }
}

class _WidgetLivePreviewCard extends StatelessWidget {
  const _WidgetLivePreviewCard({
    required this.payload,
    required this.sizeIndex,
    required this.useGlass,
  });

  final Map<String, dynamic> payload;
  final int sizeIndex; // 0 = small, 1 = medium, 2 = large
  final bool useGlass;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final double width = sizeIndex == 0 ? 168.0 : 334.0;
    final double height = sizeIndex == 2 ? 324.0 : 164.0;
    final int maxRows = sizeIndex == 0 ? 2 : (sizeIndex == 1 ? 3 : 6);

    final String mode = (payload['mode'] as String?) ?? 'timetable';
    final String header = (payload['headerTitle'] as String?) ?? 'Pergamen';
    final Map labels = (payload['labels'] as Map?) ?? const {};

    Widget body;
    switch (mode) {
      case 'avg_grades':
        final avgMap = (payload['avgGrades'] as Map?) ?? const {};
        final double overall = ((avgMap['overall'] as num?) ?? 0).toDouble();
        final double classAvg = ((avgMap['classAvg'] as num?) ?? 0).toDouble();
        final List subjects = (avgMap['subjects'] as List?) ?? const [];
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  overall > 0 ? overall.toStringAsFixed(2) : '—',
                  style: TextStyle(
                    fontSize: sizeIndex == 0 ? 30.0 : 34.0,
                    fontWeight: FontWeight.w800,
                    height: 1.0,
                    color: colorScheme.primary,
                  ),
                ),
                if (classAvg > 0 && sizeIndex > 0) ...[
                  const SizedBox(width: 10.0),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3.0),
                    child: Text(
                      '${labels['class_avg'] ?? 'Class'}: ${classAvg.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 12.0,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8.0),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: subjects.take(sizeIndex == 0 ? 1 : maxRows).map((s) {
                  final m = s as Map;
                  return Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${m['name']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12.0, fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        ((m['avg'] as num?) ?? 0).toDouble().toStringAsFixed(2),
                        style: TextStyle(
                          fontSize: 12.0,
                          fontWeight: FontWeight.w800,
                          color: colorScheme.primary,
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ],
        );
        break;

      case 'avg_grades_graph':
      case 'subject_grades_graph':
        final bool isSubj = mode == 'subject_grades_graph';
        final Map src = isSubj
            ? ((payload['subjectGrades'] as Map?) ?? const {})
            : ((payload['avgGraph'] as Map?) ?? const {});
        final double val = ((src[isSubj ? 'subjectAvg' : 'current'] as num?) ?? 0)
            .toDouble();
        final List<double> pts =
            ((src[isSubj ? 'graphPoints' : 'points'] as List?) ?? const [])
                .map((e) => (e as num).toDouble())
                .toList();
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              val > 0 ? val.toStringAsFixed(2) : '—',
              style: TextStyle(
                fontSize: 26.0,
                fontWeight: FontWeight.w800,
                height: 1.05,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 6.0),
            Expanded(
              child: SizedBox(
                width: double.infinity,
                child: CustomPaint(
                  painter: _PreviewSparklinePainter(
                    points: pts,
                    color: colorScheme.primary,
                  ),
                ),
              ),
            ),
          ],
        );
        break;

      case 'subject_grades':
        final Map sg = (payload['subjectGrades'] as Map?) ?? const {};
        final List grades = (sg['grades'] as List?) ?? const [];
        body = _buildRowsList(
          context,
          emptyText: '${labels['no_data'] ?? '—'}',
          rows: grades.take(maxRows).map((g) {
            final m = g as Map;
            return (
              badge: '${m['text']}',
              title: '${m['title']}'.isEmpty ? '${sg['subjectName']}' : '${m['title']}',
              trailing: '${m['date']}',
            );
          }).toList(),
        );
        break;

      case 'upcoming_tests':
        final List tests = (payload['upcomingTests'] as List?) ?? const [];
        body = _buildRowsList(
          context,
          emptyText: '${labels['no_tests'] ?? '—'}',
          rows: tests.take(maxRows).map((e) {
            final m = e as Map;
            return (
              badge: '${m['date']}',
              title: '${m['subject']}',
              trailing: sizeIndex == 0 ? '' : '${m['title']}',
            );
          }).toList(),
        );
        break;

      case 'recent_messages':
        final List msgs = (payload['recentMessages'] as List?) ?? const [];
        body = _buildRowsList(
          context,
          emptyText: '${labels['no_data'] ?? '—'}',
          rows: msgs.take(maxRows).map((e) {
            final m = e as Map;
            return (
              badge: '✉',
              title: '${m['subject']}',
              trailing: sizeIndex == 0 ? '' : '${m['date']}',
            );
          }).toList(),
        );
        break;

      case 'recent_absences':
        final Map abs = (payload['recentAbsences'] as Map?) ?? const {};
        final List items = (abs['items'] as List?) ?? const [];
        body = _buildRowsList(
          context,
          emptyText: '${labels['no_data'] ?? '—'}',
          rows: items.take(maxRows).map((e) {
            final m = e as Map;
            return (
              badge: '${m['badge']}',
              title: '${m['subject']}',
              trailing: sizeIndex == 0 ? '' : '${m['date']}',
            );
          }).toList(),
        );
        break;

      case 'timetable':
      default:
        final Map tt = (payload['timetable'] as Map?) ?? const {};
        final List lessons = (tt['lessons'] as List?) ?? const [];
        body = _buildRowsList(
          context,
          emptyText: '${labels['no_lessons'] ?? '—'}',
          rows: lessons.take(maxRows).map((e) {
            final m = e as Map;
            return (
              badge: '${m['num']}',
              title: '${m['subject']}',
              trailing: sizeIndex == 0 ? '${m['room']}' : '${m['time']}  ${m['room']}',
            );
          }).toList(),
        );
        break;
    }

    final Widget inner = Padding(
      padding: const EdgeInsets.all(14.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded,
                  size: 13.5, color: colorScheme.primary),
              const SizedBox(width: 5.0),
              Expanded(
                child: Text(
                  header.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: colorScheme.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8.0),
          Expanded(child: body),
        ],
      ),
    );

    if (useGlass) {
      return AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        width: width,
        height: height,
        child: IosLiquidGlassContainer(
          cornerRadius: 26.0,
          tintColor: colorScheme.primary,
          child: inner,
        ),
      );
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(26.0),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: isDark ? 0.25 : 0.16),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.08),
            blurRadius: 20.0,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: inner,
    );
  }

  Widget _buildRowsList(
    BuildContext context, {
    required String emptyText,
    required List<({String badge, String title, String trailing})> rows,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    if (rows.isEmpty) {
      return Center(
        child: Text(
          emptyText,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.0,
            color: colorScheme.onSurface.withValues(alpha: 0.5),
          ),
        ),
      );
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: rows.map((r) {
        return Row(
          children: [
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
              decoration: BoxDecoration(
                color: colorScheme.primary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(7.0),
              ),
              child: Text(
                r.badge,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(width: 7.0),
            Expanded(
              child: Text(
                r.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.2,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (r.trailing.isNotEmpty) ...[
              const SizedBox(width: 6.0),
              Flexible(
                flex: 0,
                child: Text(
                  r.trailing,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: colorScheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ),
            ],
          ],
        );
      }).toList(),
    );
  }
}

class _PreviewSparklinePainter extends CustomPainter {
  const _PreviewSparklinePainter({
    required this.points,
    required this.color,
  });

  final List<double> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final pts = points.isEmpty ? <double>[4.0, 4.3, 4.5] : points;
    if (pts.length == 1) {
      final y = size.height * 0.5;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = color
          ..strokeWidth = 2.6,
      );
      return;
    }

    final double minV = (pts.reduce(math.min) - 0.25).clamp(1.0, 4.8);
    final double maxV = (pts.reduce(math.max) + 0.25).clamp(minV + 0.3, 5.1);

    final List<Offset> coords = [];
    for (int i = 0; i < pts.length; i++) {
      final double x = (i / (pts.length - 1)) * size.width;
      final double norm = ((pts[i] - minV) / (maxV - minV)).clamp(0.0, 1.0);
      final double y = size.height - norm * (size.height - 10.0) - 5.0;
      coords.add(Offset(x, y));
    }

    final Path linePath = Path()..moveTo(coords.first.dx, coords.first.dy);
    for (int i = 0; i < coords.length - 1; i++) {
      final p0 = coords[i];
      final p1 = coords[i + 1];
      final midX = (p0.dx + p1.dx) / 2.0;
      linePath.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    final Path fillPath = Path.from(linePath)
      ..lineTo(coords.last.dx, size.height)
      ..lineTo(coords.first.dx, size.height)
      ..close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.32),
            color.withValues(alpha: 0.02),
          ],
        ).createShader(Offset.zero & size),
    );

    canvas.drawPath(
      linePath,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawCircle(coords.last, 4.0, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _PreviewSparklinePainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.color != color;
}
