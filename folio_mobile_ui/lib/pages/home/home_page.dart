// ignore_for_file: dead_code
import 'dart:math';

import 'package:google_fonts/google_fonts.dart';
import 'package:folio/api/providers/live_card_provider.dart';
import 'package:folio/ui/date_widget.dart';
import 'package:folio/theme/colors/colors.dart';
import 'package:folio/utils/format.dart';
import 'package:i18n_extension/i18n_extension.dart';
import 'package:intl/intl.dart';
import 'package:animated_list_plus/animated_list_plus.dart';
import 'package:folio/api/providers/update_provider.dart';
import 'package:folio/api/providers/sync.dart';
import 'package:confetti/confetti.dart';
import 'package:folio/models/school_break.dart';
import 'package:folio/models/settings.dart';
import 'package:folio_kreta_api/providers/absence_provider.dart';
import 'package:folio_kreta_api/providers/event_provider.dart';
import 'package:folio_kreta_api/providers/exam_provider.dart';
import 'package:folio_kreta_api/providers/grade_provider.dart';
import 'package:folio_kreta_api/providers/homework_provider.dart';
import 'package:folio_kreta_api/providers/message_provider.dart';
import 'package:folio_kreta_api/providers/note_provider.dart';
import 'package:folio/api/providers/user_provider.dart';
import 'package:folio/api/providers/status_provider.dart';
import 'package:folio_kreta_api/providers/timetable_provider.dart';
import 'package:folio_mobile_ui/common/empty.dart';
import 'package:folio_mobile_ui/common/widgets/update/update_dialog.dart';
import 'package:folio_mobile_ui/common/widgets/update/update_tile.dart';
import 'package:folio_mobile_ui/pages/home/live_card/live_card.dart';
import 'package:folio_mobile_ui/screens/navigation/navigation_screen.dart';
import 'package:folio_mobile_ui/screens/navigation/top_left_nav_pill.dart';
import 'package:folio_mobile_ui/screens/settings/school_breaks_screen.dart';
import 'package:flutter/material.dart';
import 'package:folio_mobile_ui/common/haptic.dart';
import 'package:folio_mobile_ui/common/liquid_glass/ios_liquid_glass_widgets.dart';
import 'package:provider/provider.dart';
import 'home_page.i18n.dart';
import 'package:folio/ui/filter/widgets.dart';
import 'package:folio/ui/filter/sort.dart';
// import 'package:dropdown_button2/dropdown_button2.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  HomePageState createState() => HomePageState();
}

class HomePageState extends State<HomePage> with TickerProviderStateMixin {
  late TabController _tabController;
  late UserProvider user;
  late SettingsProvider settings;
  late UpdateProvider updateProvider;
  late StatusProvider statusProvider;
  late GradeProvider gradeProvider;
  late TimetableProvider timetableProvider;
  late MessageProvider messageProvider;
  late AbsenceProvider absenceProvider;
  late HomeworkProvider homeworkProvider;
  late ExamProvider examProvider;
  late NoteProvider noteProvider;
  late EventProvider eventProvider;

  late PageController _pageController;
  ConfettiController? _confettiController;
  late LiveCardProvider _liveCard;
  late AnimationController _liveCardAnimation;
  bool? _lastLiveCardShow;

  late String greeting;
  late String firstName;

  late List<String> listOrder;
  static const pageCount = 5;

  @override
  void initState() {
    super.initState();

    _tabController = TabController(length: pageCount, vsync: this);
    _pageController = PageController();
    user = Provider.of<UserProvider>(context, listen: false);
    _liveCard = Provider.of<LiveCardProvider>(context, listen: false);
    _liveCardAnimation = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));

    _liveCardAnimation.animateTo(_liveCard.show ? 1.0 : 0.0,
        duration: Duration.zero);

    listOrder = List.generate(pageCount, (index) => "$index");
  }

  @override
  void dispose() {
    // _filterController.dispose();
    _pageController.dispose();
    _tabController.dispose();
    _confettiController?.dispose();
    _liveCardAnimation.dispose();

    super.dispose();
  }

  void setGreeting() {
    DateTime now = DateTime.now();
    List<String> nameParts = user.displayName?.split(" ") ?? ["?"];
    if (!settings.presentationMode) {
      firstName = nameParts.length > 1 ? nameParts[1] : nameParts[0];
    } else {
      firstName = "János";
    }

    bool customWelcome = false;

    if (now.isBefore(DateTime(now.year, DateTime.august, 31)) &&
        now.isAfter(DateTime(now.year, DateTime.june, 14))) {
      greeting = "goodrest";

      if (NavigationScreen.of(context)?.init("confetti") ?? false) {
        _confettiController =
            ConfettiController(duration: const Duration(seconds: 1));
        Future.delayed(const Duration(seconds: 1))
            .then((value) => mounted ? _confettiController?.play() : null);
      }
    } else if (now.month == user.student?.birth.month &&
        now.day == user.student?.birth.day) {
      greeting = "happybirthday";

      if (NavigationScreen.of(context)?.init("confetti") ?? false) {
        _confettiController =
            ConfettiController(duration: const Duration(seconds: 3));
        Future.delayed(const Duration(seconds: 1))
            .then((value) => mounted ? _confettiController?.play() : null);
      }
    } else if (now.month == DateTime.march && now.day == 28) {
      final age = now.year - 2025;
      greeting = Localization("folioopen".i18n).fill([age]);
      customWelcome = true;

      if (NavigationScreen.of(context)?.init("confetti") ?? false) {
        _confettiController =
            ConfettiController(duration: const Duration(seconds: 3));
        Future.delayed(const Duration(seconds: 1))
            .then((value) => mounted ? _confettiController?.play() : null);
      }
    } else if (now.month == DateTime.december &&
        now.day >= 24 &&
        now.day <= 26) {
      greeting = "merryxmas";
    } else if (now.month == DateTime.january && now.day == 1) {
      greeting = "happynewyear";
    } else if (settings.welcomeMessage.replaceAll(' ', '') != '') {
      greeting = settings.welcomeMessage;
      greeting = localizeFill(
        settings.welcomeMessage,
        [firstName],
      );

      customWelcome = true;
    } else if (now.hour >= 21 || now.hour < 4) {
      greeting = "goodnight";
    } else if (now.hour >= 18) {
      greeting = "goodevening";
    } else if (now.hour >= 12) {
      greeting = "goodafternoon";
    } else {
      greeting = "goodmorning";
    }

    greeting = customWelcome
        ? greeting
        : Localization(greeting.i18n).fill([firstName]);
  }

  @override
  Widget build(BuildContext context) {
    user = Provider.of<UserProvider>(context);
    settings = Provider.of<SettingsProvider>(context);
    statusProvider = Provider.of<StatusProvider>(context, listen: false);
    updateProvider = Provider.of<UpdateProvider>(context);
    _liveCard = Provider.of<LiveCardProvider>(context);
    gradeProvider = Provider.of<GradeProvider>(context);
    timetableProvider = Provider.of<TimetableProvider>(context);
    if (_liveCard.show != _lastLiveCardShow) {
      _lastLiveCardShow = _liveCard.show;
      _liveCardAnimation.animateTo(_liveCard.show ? 1.0 : 0.0);
    }

    final now = DateTime.now();
    final evaluatedBreak = settings.schoolBreaks.evaluateCurrent(
      now: now,
      hasRemainingLessonsBefore: (breakStart) =>
          SchoolBreakNotifierHelper.hasRemainingLessonsBefore(
        now: now,
        breakStartDate: breakStart,
        settings: settings,
        timetableProvider: timetableProvider,
      ),
      upcomingPreviewWindowDays: 10,
    );

    if (evaluatedBreak != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        SchoolBreakNotifierHelper.checkAndSendBreakNotifications(
          settings: settings,
          evaluated: evaluatedBreak,
        );
      });

      if (evaluatedBreak.schoolBreak.celebrate &&
          (evaluatedBreak.phase == ActiveBreakPhase.inBreak ||
              evaluatedBreak.phase ==
                  ActiveBreakPhase.noMoreLessonsBreakStarted)) {
        final confettiKey =
            'break_confetti_${evaluatedBreak.schoolBreak.id}_${now.year}_${now.month}_${now.day}';
        if (NavigationScreen.of(context)?.init(confettiKey) ?? false) {
          _confettiController ??=
              ConfettiController(duration: const Duration(seconds: 2));
          Future.delayed(const Duration(milliseconds: 550), () {
            if (mounted) _confettiController?.play();
          });
        }
      }
    }

    setGreeting();
    final colorScheme = Theme.of(context).colorScheme;
    final String activeFont =
        settings.fontFamily.isNotEmpty ? settings.fontFamily : 'Figtree';

    TextStyle cleanStyle(TextStyle base) {
      try {
        return GoogleFonts.getFont(activeFont, textStyle: base);
      } catch (_) {
        return base;
      }
    }

    final String localeCode = I18n.of(context).locale.languageCode;
    final String formattedDate =
        DateFormat('EEEE, MMM d.', localeCode).format(DateTime.now()).capital();

    return Scaffold(
      body: Stack(
        children: [
          Column(
            children: [
              // ─── Accent Top Header (matches Grades & Timetable) ─────────
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(28.0),
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding:
                            const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 4.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!settings.iosLiquidGlass &&
                                settings.navbarStyle == 'top_left') ...[
                              Row(
                                children: [
                                  const TopLeftNavPill(currentPage: 'home'),
                                  const SizedBox(width: 12.0),
                                  Expanded(
                                    child: Text(
                                      formattedDate,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.end,
                                      style: cleanStyle(
                                        TextStyle(
                                          fontSize: 13.0,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: 0.1,
                                          color: colorScheme.onPrimaryContainer
                                              .withValues(alpha: 0.65),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10.0),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  greeting,
                                  maxLines: 1,
                                  textAlign: TextAlign.start,
                                  style: cleanStyle(
                                    TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 23.0,
                                      letterSpacing: -0.4,
                                      height: 1.15,
                                      color: colorScheme.onPrimaryContainer,
                                    ),
                                  ),
                                ),
                              ),
                            ] else ...[
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  greeting,
                                  maxLines: 1,
                                  textAlign: TextAlign.start,
                                  style: cleanStyle(
                                    TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 28.0,
                                      letterSpacing: -0.5,
                                      height: 1.15,
                                      color: colorScheme.onPrimaryContainer,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2.0),
                              Text(
                                formattedDate,
                                textAlign: TextAlign.start,
                                style: cleanStyle(
                                  TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.1,
                                    color: colorScheme.onPrimaryContainer
                                        .withValues(alpha: 0.65),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      _HomeCategoryBar(
                        tabController: _tabController,
                        onTap: (i) {
                          performHapticFeedback(settings.vibrate);
                          int selectedPage = _pageController.page!.round();

                          if (i == selectedPage) return;
                          if (_pageController.page?.roundToDouble() !=
                              _pageController.page) {
                            _pageController.animateToPage(i,
                                curve: Curves.easeIn,
                                duration: kTabScrollDuration);
                            return;
                          }

                          setState(() {
                            _pageController.jumpToPage(i);
                            String currentList = listOrder[selectedPage];
                            listOrder[selectedPage] = listOrder[i];
                            listOrder[i] = currentList;
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),

              // ─── Scrollable LiveCard & Feed ─────────────────────────────
              Expanded(
                child: NestedScrollView(
                  physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics()),
                  headerSliverBuilder: (context, _) => [
                    if (evaluatedBreak != null)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding:
                              const EdgeInsets.fromLTRB(24.0, 12.0, 24.0, 2.0),
                          child: _buildSchoolBreakBanner(
                            context,
                            evaluatedBreak,
                            localeCode,
                          ),
                        ),
                      ),
                    AnimatedBuilder(
                      animation: _liveCardAnimation,
                      builder: (context, child) {
                        final animValue =
                            _liveCardAnimation.value.clamp(0.0, 1.0);
                        if (animValue <= 0.001) {
                          return const SliverToBoxAdapter(
                              child: SizedBox.shrink());
                        }
                        return SliverToBoxAdapter(
                          child: ClipRect(
                            child: Align(
                              alignment: Alignment.topCenter,
                              heightFactor: animValue,
                              child: Opacity(
                                opacity: animValue,
                                child: Transform.scale(
                                  scale: 0.94 + (0.06 * animValue),
                                  child: const Padding(
                                    padding: EdgeInsets.fromLTRB(
                                        24.0, 14.0, 24.0, 4.0),
                                    child: LiveCard(),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                  body: NotificationListener<ScrollNotification>(
                    onNotification: (notification) {
                      // from flutter source
                      if (notification is ScrollUpdateNotification &&
                          !_tabController.indexIsChanging) {
                        if ((_pageController.page! - _tabController.index)
                                .abs() >
                            1.0) {
                          _tabController.index = _pageController.page!.floor();
                        }
                        _tabController.offset =
                            (_pageController.page! - _tabController.index)
                                .clamp(-1.0, 1.0);
                      } else if (notification is ScrollEndNotification) {
                        _tabController.index = _pageController.page!.round();
                        if (!_tabController.indexIsChanging) {
                          _tabController.offset =
                              (_pageController.page! - _tabController.index)
                                  .clamp(-1.0, 1.0);
                        }
                      }
                      return false;
                    },
                    child: PageView.custom(
                      controller: _pageController,
                      childrenDelegate: SliverChildBuilderDelegate(
                        (BuildContext context, int index) {
                          return FutureBuilder<List<DateWidget>>(
                            key: ValueKey<String>(listOrder[index]),
                            future: getFilterWidgets(homeFilters[index],
                                context: context),
                            builder: (context, dateWidgets) => dateWidgets
                                        .data !=
                                    null
                                ? Column(
                                    children: [
                                      if (index == 0 &&
                                          updateProvider.available)
                                        Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                              24.0, 8.0, 24.0, 4.0),
                                          child: UpdateTile(
                                            updateProvider.releases.first,
                                            padding: EdgeInsets.zero,
                                            onTap: () => UpdateDialog.show(
                                                context,
                                                updateProvider.releases.first),
                                          ),
                                        ),
                                      Expanded(
                                        child: RefreshIndicator(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .secondary,
                                          onRefresh: () => syncAll(context),
                                          child: ImplicitlyAnimatedList<Widget>(
                                            items: [
                                              if (index == 0)
                                                const SizedBox(
                                                    key: Key("\$premium")),
                                              ...sortDateWidgets(context,
                                                  dateWidgets:
                                                      dateWidgets.data!,
                                                  padding: EdgeInsets.zero),
                                            ],
                                            itemBuilder: filterItemBuilder,
                                            spawnIsolate: false,
                                            areItemsTheSame: (a, b) =>
                                                a.key == b.key,
                                            physics: const BouncingScrollPhysics(
                                                parent:
                                                    AlwaysScrollableScrollPhysics()),
                                            padding: EdgeInsets.only(
                                              top: 8.0,
                                              left: 24.0,
                                              right: 24.0,
                                              bottom: MediaQuery.of(context)
                                                      .padding
                                                      .bottom +
                                                  8.0,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  )
                                : Container(),
                          );
                        },
                        childCount: 5,
                        findChildIndexCallback: (Key key) {
                          final ValueKey<String> valueKey =
                              key as ValueKey<String>;
                          final String data = valueKey.value;
                          return listOrder.indexOf(data);
                        },
                      ),
                      physics: const PageScrollPhysics()
                          .applyTo(const BouncingScrollPhysics()),
                    ),
                  ),
                ),
              ),
            ],
          ),

          // confetti 🎊
          if (_confettiController != null)
            Align(
              alignment: Alignment.topCenter,
              child: ConfettiWidget(
                confettiController: _confettiController!,
                blastDirectionality: BlastDirectionality.explosive,
                emissionFrequency: 0.02,
                numberOfParticles: 120,
                maxBlastForce: 20,
                minBlastForce: 10,
                gravity: 0.3,
                minimumSize: const Size(5, 5),
                maximumSize: const Size(20, 20),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSchoolBreakBanner(
    BuildContext context,
    EvaluatedBreakState state,
    String localeCode,
  ) {
    final cs = Theme.of(context).colorScheme;
    final b = state.schoolBreak;
    final isCelebration = state.phase == ActiveBreakPhase.inBreak ||
        state.phase == ActiveBreakPhase.noMoreLessonsBreakStarted;
    final dateFmt = DateFormat('MMM d.', localeCode);
    final rangeStr = b.isSingleDay
        ? dateFmt.format(b.startDate)
        : '${dateFmt.format(b.startDate)} – ${dateFmt.format(b.endDate)}';

    String title;
    String subtitle;
    if (state.phase == ActiveBreakPhase.inBreak) {
      title = '${b.emoji} ${b.name}';
      subtitle = state.daysLeftInBreak <= 1
          ? SchoolBreakNotifierHelper.tr('last_day_of_break')
          : SchoolBreakNotifierHelper.trFill(
              'home_in_break_sub', [state.daysLeftInBreak.toString()]);
    } else if (state.phase == ActiveBreakPhase.noMoreLessonsBreakStarted) {
      title = SchoolBreakNotifierHelper.trFill(
          'home_no_lessons_title', ['${b.emoji} ${b.name}']);
      subtitle = SchoolBreakNotifierHelper.tr('home_no_lessons_sub');
    } else {
      title = '${b.emoji} ${b.name}';
      subtitle = state.daysUntilStart == 1
          ? '${SchoolBreakNotifierHelper.tr('starts_tomorrow')} ($rangeStr)'
          : SchoolBreakNotifierHelper.trFill('home_upcoming_sub', [
              state.daysUntilStart.toString(),
              rangeStr,
            ]);
    }

    return Material(
      color: isCelebration
          ? cs.secondaryContainer
          : cs.surfaceContainerHighest.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(20.0),
      child: InkWell(
        borderRadius: BorderRadius.circular(20.0),
        onTap: () {
          performHapticFeedback(settings.vibrate);
          Navigator.of(context, rootNavigator: true).push(
            MaterialPageRoute(builder: (_) => const SchoolBreaksScreen()),
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15.0, vertical: 12.0),
          child: Row(
            children: [
              Container(
                width: 40.0,
                height: 40.0,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: (isCelebration ? cs.surface : cs.secondaryContainer)
                      .withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(13.0),
                ),
                child: Text(
                  isCelebration && b.celebrate ? '🎉' : b.emoji,
                  style: const TextStyle(fontSize: 20.0),
                ),
              ),
              const SizedBox(width: 12.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: isCelebration
                            ? cs.onSecondaryContainer
                            : cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2.0),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.0,
                        fontWeight: FontWeight.w500,
                        color: isCelebration
                            ? cs.onSecondaryContainer.withValues(alpha: 0.82)
                            : cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20.0,
                color: isCelebration
                    ? cs.onSecondaryContainer.withValues(alpha: 0.7)
                    : cs.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<Widget> filterViewBuilder(context, int activeData) async {
    final activeFilter = homeFilters[activeData];

    List<Widget> filterWidgets = sortDateWidgets(
      context,
      dateWidgets: await getFilterWidgets(activeFilter, context: context),
      showDivider: true,
    );

    return Padding(
      padding: const EdgeInsets.only(top: 12.0),
      child: RefreshIndicator(
        color: Theme.of(context).colorScheme.secondary,
        onRefresh: () => syncAll(context),
        child: ListView.builder(
          padding: EdgeInsets.zero,
          physics: const BouncingScrollPhysics(),
          itemBuilder: (context, index) {
            if (filterWidgets.isNotEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: filterWidgets[index],
              );
            } else {
              return Empty(subtitle: "empty".i18n);
            }
          },
          itemCount: max(filterWidgets.length, 1),
        ),
      ),
    );
  }
}

class _HomeCategoryBar extends StatelessWidget implements PreferredSizeWidget {
  const _HomeCategoryBar({
    required this.tabController,
    required this.onTap,
  });

  final TabController tabController;
  final void Function(int) onTap;

  @override
  Size get preferredSize => const Size.fromHeight(64.0);

  static const _icons = <IconData>[
    Icons.apps_rounded,
    Icons.star_rounded,
    Icons.assignment_rounded,
    Icons.mail_rounded,
    Icons.event_busy_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    final labels = [
      'All'.i18n,
      'Grades'.i18n,
      'Exams'.i18n,
      'Messages'.i18n,
      'Absences'.i18n,
    ];

    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final String activeFont =
        settings.fontFamily.isNotEmpty ? settings.fontFamily : 'Figtree';

    TextStyle cleanStyle(TextStyle base) {
      try {
        return GoogleFonts.getFont(activeFont, textStyle: base);
      } catch (_) {
        return base;
      }
    }

    return AnimatedBuilder(
      animation: tabController,
      builder: (context, _) {
        final selected = tabController.index;
        if (isIosLiquidGlassEnabled(context)) {
          return Container(
            height: 52.0,
            padding: const EdgeInsets.fromLTRB(16.0, 4.0, 16.0, 10.0),
            alignment: Alignment.center,
            child: IosLiquidGlassSegmentedControl(
              labels: labels,
              selectedIndex: selected,
              height: 36.0,
              onChanged: onTap,
            ),
          );
        }
        final colorScheme = Theme.of(context).colorScheme;

        return Container(
          height: preferredSize.height,
          padding: const EdgeInsets.fromLTRB(12.0, 6.0, 12.0, 12.0),
          child: Row(
            children: List.generate(5, (i) {
              final isSelected = i == selected;
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 4.0, vertical: 4.0),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? colorScheme.secondary.withValues(alpha: 0.15)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(14.0),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _icons[i],
                          size: 19.5,
                          color: isSelected
                              ? colorScheme.secondary
                              : colorScheme.onPrimaryContainer
                                  .withValues(alpha: 0.65),
                        ),
                        const SizedBox(height: 2.5),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2.0),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              labels[i],
                              maxLines: 1,
                              style: cleanStyle(
                                TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  letterSpacing: -0.1,
                                  color: isSelected
                                      ? colorScheme.secondary
                                      : colorScheme.onPrimaryContainer
                                          .withValues(alpha: 0.65),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}
