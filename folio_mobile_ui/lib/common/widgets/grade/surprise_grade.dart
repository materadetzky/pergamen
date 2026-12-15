// ignore_for_file: use_build_context_synchronously

import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:animated_background/animated_background.dart' as bg;
import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:folio/api/providers/database_provider.dart';
import 'package:folio/api/providers/user_provider.dart';
import 'package:folio/helpers/subject.dart';
import 'package:folio/models/settings.dart';
import 'package:folio/ui/widgets/grade/grade_tile.dart';
import 'package:folio/utils/format.dart';
import 'package:folio_kreta_api/models/category.dart';
import 'package:folio_kreta_api/models/grade.dart';
import 'package:folio_kreta_api/models/subject.dart';
import 'package:folio_kreta_api/models/teacher.dart';
import 'package:folio_mobile_ui/pages/home/particle.dart';
import 'package:provider/provider.dart';

import 'new_grades.i18n.dart';

class SurpriseGrade extends StatefulWidget {
  const SurpriseGrade(
    this.grade, {
    super.key,
    this.styleOverride,
  });

  final Grade grade;
  final String? styleOverride;

  /// Opens a live preview dialog so users can test any opening effect style from Settings.
  static Future<void> showPreview(BuildContext context, {String? style}) {
    final sampleGrade = Grade(
      id: 'preview_grade',
      date: DateTime.now(),
      value: GradeValue(5, 'Jeles', '5', 200),
      teacher: Teacher.fromString('preview_teacher'.i18n),
      description: 'preview_desc'.i18n,
      type: GradeType.midYear,
      groupId: 'preview',
      subject: GradeSubject(
        id: 'math_preview',
        category: Category(
            id: 'matematika',
            description: 'preview_subject'.i18n,
            name: 'preview_subject'.i18n),
        name: 'preview_subject'.i18n,
      ),
      mode: Category(id: 'irasbeli', description: 'Írásbeli', name: 'Írásbeli'),
      writeDate: DateTime.now(),
      seenDate: DateTime.now(),
      form: 'Mark',
    );

    return showDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierColor: Colors.transparent,
      useSafeArea: false,
      builder: (_) => SurpriseGrade(sampleGrade, styleOverride: style),
    );
  }

  @override
  State<SurpriseGrade> createState() => _SurpriseGradeState();
}

class _SurpriseGradeState extends State<SurpriseGrade>
    with TickerProviderStateMixin {
  late AnimationController _revealAnimFade;
  late AnimationController _revealAnimScale;
  late AnimationController _revealAnimGrade;
  late AnimationController _revealAnimParticle;
  late AnimationController _flipController;
  late ConfettiController _confettiController;

  late SettingsProvider settingsProvider;

  final List<String> defaultRarities = const [
    "common",
    "uncommon",
    "rare",
    "epic",
    "legendary",
  ];
  Map<String, String> rarities = {};

  bool hold = false;
  bool subtitle = false;
  bool _revealed = false;
  late int seed;

  // Scratch card state
  final List<Offset> _scratchPoints = [];
  bool _scratchAutoCleared = false;

  // Slot spin state
  bool _spinning = false;
  int _currentSlotNumber = 1;
  Timer? _slotTimer;

  @override
  void initState() {
    super.initState();

    _revealAnimFade = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 420));
    _revealAnimScale = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 300));
    _revealAnimGrade = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 850));
    _revealAnimParticle = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1800));
    _flipController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 680));
    _confettiController =
        ConfettiController(duration: const Duration(milliseconds: 1400));

    _revealAnimScale.animateTo(0.75, duration: Duration.zero);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _revealAnimFade.animateTo(1.0, curve: Curves.easeOutCubic);
      Future.delayed(const Duration(milliseconds: 160), () {
        if (!mounted) return;
        _revealAnimScale.animateTo(1.0, curve: Curves.easeOutBack).then((_) {
          if (mounted) setState(() => subtitle = true);
        });
      });

      _fetchRarities();
    });

    seed = Random().nextInt(100000000);
  }

  @override
  void dispose() {
    _slotTimer?.cancel();
    _revealAnimFade.dispose();
    _revealAnimScale.dispose();
    _revealAnimGrade.dispose();
    _revealAnimParticle.dispose();
    _flipController.dispose();
    _confettiController.dispose();
    super.dispose();
  }

  Future<void> _fetchRarities() async {
    try {
      final uid = Provider.of<UserProvider>(context, listen: false).id;
      if (uid == null) return;
      rarities = await Provider.of<DatabaseProvider>(context, listen: false)
          .userQuery
          .getGradeRarities(userId: uid);
      if (mounted) setState(() {});
    } catch (_) {}
  }

  String _rarityText() {
    final val = widget.grade.value.value.clamp(1, 5);
    String? rr = rarities[val.toString()];
    if (rr == null || rr.trim().isEmpty) {
      return defaultRarities[val - 1].i18n;
    }
    return rr;
  }

  Future<void> _closeDialog() async {
    await _revealAnimFade.animateBack(0.0,
        duration: const Duration(milliseconds: 220), curve: Curves.easeInCubic);
    if (mounted) Navigator.of(context).pop();
  }

  void _celebrate() {
    HapticFeedback.mediumImpact();
    if (widget.grade.value.value >= 4) {
      _confettiController.play();
    }
    _revealAnimParticle.forward(from: 0.0);
  }

  // Classic backpack / gift box reveal
  Future<void> reveal() async {
    if (_revealed) {
      await _closeDialog();
      return;
    }
    _revealed = true;
    subtitle = false;
    setState(() => hold = false);
    _celebrate();
    if (mounted) {
      _revealAnimGrade.animateTo(1.0, curve: Curves.fastLinearToSlowEaseIn);
    }
  }

  void _triggerFlip() {
    if (_revealed) {
      _closeDialog();
      return;
    }
    setState(() {
      _revealed = true;
      subtitle = false;
    });
    HapticFeedback.lightImpact();
    _flipController.forward().then((_) => _celebrate());
  }

  void _startSlotSpin() {
    if (_spinning) return;
    if (_revealed) {
      _closeDialog();
      return;
    }
    setState(() {
      _spinning = true;
      subtitle = false;
    });

    final target = widget.grade.value.value.clamp(1, 5);
    int ticks = 0;
    const totalTicks = 20;

    void scheduleNext(int delayMs) {
      _slotTimer = Timer(Duration(milliseconds: delayMs), () {
        if (!mounted) return;
        ticks++;
        HapticFeedback.selectionClick();
        if (ticks >= totalTicks) {
          setState(() {
            _currentSlotNumber = target;
            _spinning = false;
            _revealed = true;
          });
          _revealAnimGrade.animateTo(1.0, curve: Curves.easeOutBack);
          _celebrate();
        } else {
          setState(() {
            _currentSlotNumber = (_currentSlotNumber % 5) + 1;
          });
          final nextDelay = 55 + ((ticks * ticks) ~/ 2);
          scheduleNext(nextDelay);
        }
      });
    }

    scheduleNext(55);
  }

  Widget _buildGradeSummaryCard(BuildContext context) {
    final subjName =
        widget.grade.subject.renamedTo ?? widget.grade.subject.name.capital();
    final isItalic = widget.grade.subject.isRenamed &&
        settingsProvider.renamedSubjectsItalics;

    return Container(
      width: 320.0,
      padding: const EdgeInsets.symmetric(horizontal: 22.0, vertical: 18.0),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(24.0),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.grade.description.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4.0),
                    child: Text(
                      widget.grade.description,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 19.0,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                Text(
                  subjName,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontWeight: FontWeight.w700,
                    fontSize: 16.5,
                    fontStyle: isItalic ? FontStyle.italic : null,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3.0),
                Text(
                  "${widget.grade.value.weight}%",
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.65),
                    fontWeight: FontWeight.w600,
                    fontSize: 14.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14.0),
          Icon(
            SubjectIcon.resolveVariant(
                subject: widget.grade.subject, context: context),
            color: Colors.white,
            size: 46.0,
          ),
        ],
      ),
    );
  }

  Widget _buildRevealedBadgeAndRarity(BuildContext context) {
    final gColor = gradeColor(
        context: context, value: widget.grade.value.value.toDouble());
    final rr = _rarityText();
    final shouldPaint = _revealAnimParticle.isAnimating;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          rr,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 38.0,
            fontWeight: FontWeight.w900,
            color: gColor,
            shadows: [
              Shadow(
                color: gColor.withValues(alpha: 0.55),
                blurRadius: 24.0,
              ),
            ],
          ),
        ),
        const SizedBox(height: 22.0),
        CustomPaint(
          painter: PimpPainter(
            particle: Sprinkles(),
            controller: _revealAnimParticle,
            seed: seed + 1,
            shouldPaint: shouldPaint,
          ),
          child: CustomPaint(
            painter: PimpPainter(
              particle: Sprinkles(),
              controller: _revealAnimParticle,
              seed: seed,
              shouldPaint: shouldPaint,
            ),
            child: GradeValueWidget(
              widget.grade.value,
              fill: true,
              contrast: true,
              shadow: true,
              outline: true,
              size: 92.0,
            ),
          ),
        ),
      ],
    );
  }

  // ── 1 & 2: Backpack / Gift Box Style ──────────────────────────────────────
  Widget _buildContainerOpenStyle(BuildContext context, {required bool isGift}) {
    final cs = Theme.of(context).colorScheme;
    final IconData containerIcon =
        isGift ? Icons.card_giftcard_rounded : Icons.backpack_rounded;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (_revealed || isGift) reveal();
      },
      onLongPressDown: (_) => setState(() => hold = true),
      onLongPressEnd: (_) => reveal(),
      onLongPressCancel: reveal,
      child: AnimatedBuilder(
        animation: Listenable.merge([_revealAnimGrade, _revealAnimParticle]),
        builder: (context, _) {
          return Stack(
            alignment: Alignment.center,
            children: [
              if (!_revealed)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedScale(
                      scale: hold ? 1.12 : 1.0,
                      curve: Curves.easeOutBack,
                      duration: const Duration(milliseconds: 200),
                      child: Container(
                        width: 180,
                        height: 180,
                        decoration: BoxDecoration(
                          color: cs.secondary.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          containerIcon,
                          size: 112.0,
                          color: cs.secondary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 28.0),
                    AnimatedOpacity(
                      opacity: subtitle ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 250),
                      child: Text(
                        isGift
                            ? "tap_to_unwrap".i18n
                            : "open_subtitle".i18n,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontWeight: FontWeight.w700,
                          fontSize: 20.0,
                        ),
                      ),
                    ),
                  ],
                ),
              if (_revealed)
                FadeTransition(
                  opacity: _revealAnimGrade,
                  child: ScaleTransition(
                    scale: CurvedAnimation(
                      parent: _revealAnimGrade,
                      curve: Curves.easeOutBack,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildRevealedBadgeAndRarity(context),
                        const SizedBox(height: 28.0),
                        _buildGradeSummaryCard(context),
                        const SizedBox(height: 22.0),
                        Text(
                          "tap_to_close".i18n,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.6),
                            fontSize: 14.0,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  // ── 3: 3D Mystery Card Flip Style ─────────────────────────────────────────
  Widget _buildCardFlipStyle(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final gColor = gradeColor(
        context: context, value: widget.grade.value.value.toDouble());

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _triggerFlip,
      child: AnimatedBuilder(
        animation: Listenable.merge([_flipController, _revealAnimParticle]),
        builder: (context, _) {
          final angle = _flipController.value * pi;
          final bool showFront = angle <= (pi / 2);

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0012)
                  ..rotateY(angle),
                child: showFront
                    ? Container(
                        width: 290.0,
                        height: 390.0,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              cs.primaryContainer,
                              cs.secondaryContainer,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(32.0),
                          boxShadow: [
                            BoxShadow(
                              color: cs.primary.withValues(alpha: 0.35),
                              blurRadius: 32.0,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 96.0,
                              height: 96.0,
                              decoration: BoxDecoration(
                                color: cs.onPrimaryContainer
                                    .withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.question_mark_rounded,
                                size: 54.0,
                                color: cs.onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(height: 20.0),
                            Text(
                              "new_grade_caps".i18n,
                              style: TextStyle(
                                fontSize: 16.0,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.4,
                                color: cs.onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(height: 8.0),
                            Text(
                              "tap_to_flip".i18n,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: cs.onPrimaryContainer
                                    .withValues(alpha: 0.7),
                              ),
                            ),
                          ],
                        ),
                      )
                    : Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()..rotateY(pi),
                        child: Container(
                          width: 320.0,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20.0, vertical: 28.0),
                          decoration: BoxDecoration(
                            color: const Color(0xFF141923),
                            borderRadius: BorderRadius.circular(32.0),
                            boxShadow: [
                              BoxShadow(
                                color: gColor.withValues(alpha: 0.40),
                                blurRadius: 36.0,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildRevealedBadgeAndRarity(context),
                              const SizedBox(height: 24.0),
                              _buildGradeSummaryCard(context),
                            ],
                          ),
                        ),
                      ),
              ),
              if (_revealed) ...[
                const SizedBox(height: 20.0),
                Text(
                  "tap_to_close".i18n,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.65),
                    fontSize: 14.0,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  // ── 4: Interactive Scratch Card Style ─────────────────────────────────────
  Widget _buildScratchStyle(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    void addScratchPoint(Offset localPos) {
      if (_scratchAutoCleared) return;
      setState(() {
        _scratchPoints.add(localPos);
      });
      if (_scratchPoints.length % 8 == 0) {
        HapticFeedback.selectionClick();
      }
      if (_scratchPoints.length >= 55 && !_scratchAutoCleared) {
        setState(() {
          _scratchAutoCleared = true;
          _revealed = true;
        });
        _celebrate();
      }
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(30.0),
          child: SizedBox(
            width: 324.0,
            height: 370.0,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Underlying revealed grade card
                Container(
                  width: 324.0,
                  height: 370.0,
                  padding: const EdgeInsets.all(18.0),
                  color: const Color(0xFF151A24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedBuilder(
                        animation: _revealAnimParticle,
                        builder: (context, _) =>
                            _buildRevealedBadgeAndRarity(context),
                      ),
                      const SizedBox(height: 18.0),
                      _buildGradeSummaryCard(context),
                    ],
                  ),
                ),

                // Scratchable metallic foil overlay
                IgnorePointer(
                  ignoring: _scratchAutoCleared,
                  child: AnimatedOpacity(
                    opacity: _scratchAutoCleared ? 0.0 : 1.0,
                    duration: const Duration(milliseconds: 360),
                    child: GestureDetector(
                      onPanStart: (d) => addScratchPoint(d.localPosition),
                      onPanUpdate: (d) => addScratchPoint(d.localPosition),
                      child: CustomPaint(
                        size: const Size(324.0, 370.0),
                        painter: _ScratchFoilPainter(
                          points: List.of(_scratchPoints),
                          accentColor: cs.primaryContainer,
                          labelColor: cs.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20.0),
        if (!_scratchAutoCleared)
          TextButton.icon(
            onPressed: () {
              setState(() {
                _scratchAutoCleared = true;
                _revealed = true;
              });
              _celebrate();
            },
            icon: const Icon(Icons.auto_fix_high_rounded, color: Colors.white),
            label: Text(
              "instant_reveal".i18n,
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w700),
            ),
          )
        else
          GestureDetector(
            onTap: _closeDialog,
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: Text(
                "tap_here_to_close".i18n,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.75),
                  fontSize: 15.0,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }

  // ── 5: Slot / Roulette Spin Style ─────────────────────────────────────────
  Widget _buildSlotSpinStyle(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final currentColor =
        gradeColor(context: context, value: _currentSlotNumber.toDouble());

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _startSlotSpin,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_revealed) ...[
            AnimatedBuilder(
              animation: _revealAnimParticle,
              builder: (context, _) => _buildRevealedBadgeAndRarity(context),
            ),
            const SizedBox(height: 24.0),
            _buildGradeSummaryCard(context),
            const SizedBox(height: 20.0),
            Text(
              "tap_to_close".i18n,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ] else ...[
            Container(
              width: 170.0,
              height: 190.0,
              decoration: BoxDecoration(
                color: const Color(0xFF161B26),
                borderRadius: BorderRadius.circular(36.0),
                boxShadow: [
                  BoxShadow(
                    color: (_spinning ? currentColor : cs.primary)
                        .withValues(alpha: 0.35),
                    blurRadius: 30.0,
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 70),
                transitionBuilder: (child, anim) => SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, -0.35),
                    end: Offset.zero,
                  ).animate(anim),
                  child: FadeTransition(opacity: anim, child: child),
                ),
                child: Text(
                  _spinning ? '$_currentSlotNumber' : '?',
                  key: ValueKey(_spinning ? _currentSlotNumber : 0),
                  style: TextStyle(
                    fontSize: 92.0,
                    fontWeight: FontWeight.w900,
                    color: _spinning ? currentColor : cs.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 26.0),
            Text(
              _spinning ? "spinning".i18n : "tap_to_spin".i18n,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.88),
                fontSize: 19.0,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── 6: Minimal Material You Glow Reveal ───────────────────────────────────
  Widget _buildMinimalBurstStyle(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (!_revealed) {
          reveal();
        } else {
          _closeDialog();
        }
      },
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 360),
        switchInCurve: Curves.easeOutBack,
        child: !_revealed
            ? Container(
                key: const ValueKey('orb'),
                padding: const EdgeInsets.symmetric(
                    horizontal: 32.0, vertical: 26.0),
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(32.0),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 56.0,
                      color: cs.onPrimaryContainer,
                    ),
                    const SizedBox(height: 14.0),
                    Text(
                      "new_grade_arrived".i18n,
                      style: TextStyle(
                        fontSize: 20.0,
                        fontWeight: FontWeight.w800,
                        color: cs.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 4.0),
                    Text(
                      "touch_to_reveal".i18n,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: cs.onPrimaryContainer.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              )
            : Column(
                key: const ValueKey('revealed'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: _revealAnimParticle,
                    builder: (context, _) =>
                        _buildRevealedBadgeAndRarity(context),
                  ),
                  const SizedBox(height: 24.0),
                  _buildGradeSummaryCard(context),
                  const SizedBox(height: 20.0),
                  Text(
                    "tap_to_close".i18n,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.65),
                      fontSize: 14.0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    settingsProvider = Provider.of<SettingsProvider>(context);
    final activeStyle =
        widget.styleOverride ?? settingsProvider.surpriseGradeStyle;

    Widget content;
    switch (activeStyle) {
      case 'gift_box':
        content = _buildContainerOpenStyle(context, isGift: true);
        break;
      case 'card_flip':
        content = _buildCardFlipStyle(context);
        break;
      case 'scratch':
        content = _buildScratchStyle(context);
        break;
      case 'slot_spin':
        content = _buildSlotSpinStyle(context);
        break;
      case 'minimal_burst':
        content = _buildMinimalBurstStyle(context);
        break;
      case 'backpack':
      default:
        content = _buildContainerOpenStyle(context, isGift: false);
        break;
    }

    return AnimatedBuilder(
      animation: _revealAnimFade,
      builder: (context, child) {
        return FadeTransition(
          opacity: _revealAnimFade,
          child: Material(
            color: Colors.black.withValues(alpha: 0.80),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14.0, sigmaY: 14.0),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  bg.AnimatedBackground(
                    vsync: this,
                    behaviour: bg.RandomParticleBehaviour(
                      options: bg.ParticleOptions(
                        baseColor: Theme.of(context).colorScheme.secondary,
                        spawnMinSpeed: 5.0,
                        spawnMaxSpeed: 10.0,
                        minOpacity: 0.04,
                        maxOpacity: 0.08,
                        spawnMinRadius: 28.0,
                        spawnMaxRadius: 48.0,
                      ),
                    ),
                    child: Center(
                      child: ScaleTransition(
                        scale: _revealAnimScale,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20.0),
                          child: content,
                        ),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.topCenter,
                    child: ConfettiWidget(
                      confettiController: _confettiController,
                      blastDirectionality: BlastDirectionality.explosive,
                      emissionFrequency: 0.04,
                      numberOfParticles: 40,
                      gravity: 0.28,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ScratchFoilPainter extends CustomPainter {
  _ScratchFoilPainter({
    required this.points,
    required this.accentColor,
    required this.labelColor,
  });

  final List<Offset> points;
  final Color accentColor;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.saveLayer(rect, Paint());

    // Draw foil background
    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          accentColor,
          Color.alphaBlend(Colors.white.withValues(alpha: 0.16), accentColor),
          accentColor,
        ],
      ).createShader(rect);
    canvas.drawRect(rect, bgPaint);

    // Draw prompt text on the foil
    final tp = TextPainter(
      text: TextSpan(
        text: '✨ KAPARD LE! ✨\nHúzd végig az ujjad a kártyán',
        style: TextStyle(
          color: labelColor,
          fontSize: 17.0,
          fontWeight: FontWeight.w800,
          height: 1.5,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width - 32.0);

    tp.paint(
      canvas,
      Offset((size.width - tp.width) / 2, (size.height - tp.height) / 2),
    );

    // Erase scratched path using BlendMode.clear
    final erasePaint = Paint()
      ..blendMode = BlendMode.clear
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 44.0
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < points.length; i++) {
      if (i + 1 < points.length &&
          (points[i] - points[i + 1]).distance < 80.0) {
        canvas.drawLine(points[i], points[i + 1], erasePaint);
      } else {
        canvas.drawCircle(
          points[i],
          22.0,
          Paint()..blendMode = BlendMode.clear,
        );
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ScratchFoilPainter oldDelegate) =>
      oldDelegate.points.length != points.length;
}

class PimpPainter extends CustomPainter {
  PimpPainter({
    required this.particle,
    required this.seed,
    required this.controller,
    required this.shouldPaint,
  }) : super(repaint: controller);

  final Particle particle;
  final int seed;
  final AnimationController controller;
  final bool shouldPaint;

  @override
  void paint(Canvas canvas, Size size) {
    if (shouldPaint) {
      canvas.translate(size.width / 2, size.height / 2);
      particle.paint(canvas, size, controller.value, seed);
    }
  }

  @override
  bool shouldRepaint(PimpPainter oldDelegate) => shouldPaint;
}

Color randomColor(int c) {
  c = c % 5;
  if (c == 0) return Colors.red.shade300;
  if (c == 1) return Colors.green.shade300;
  if (c == 2) return Colors.orange.shade300;
  if (c == 3) return Colors.blue.shade300;
  if (c == 4) return Colors.pink.shade300;
  return Colors.black;
}

class Sprinkles extends Particle {
  @override
  void paint(Canvas canvas, Size size, progress, seed) {
    Random random = Random(seed);
    int randomMirrorOffset = random.nextInt(8) + 1;
    CompositeParticle(children: [
      Firework(),
      RectangleMirror.builder(
          numberOfParticles: 6,
          particleBuilder: (n) {
            return AnimatedPositionedParticle(
              begin: const Offset(0.0, -10.0),
              end: const Offset(0.0, -60.0),
              child:
                  FadingRect(width: 5.0, height: 15.0, color: randomColor(n)),
            );
          },
          initialDistance: -pi / randomMirrorOffset),
    ]).paint(canvas, size, progress, seed);
  }
}
