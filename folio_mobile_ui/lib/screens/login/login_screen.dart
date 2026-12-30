/*
    Folio, the unofficial client for e-Kréta
    Copyright (C) 2025  Folio team

    This program is free software: you can redistribute it and/or modify
    it under the terms of the GNU Affero General Public License as
    published by the Free Software Foundation, either version 3 of the
    License, or (at your option) any later version.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
    GNU Affero General Public License for more details.

    You should have received a copy of the GNU Affero General Public License
    along with this program.  If not, see <https://www.gnu.org/licenses/>.
*/

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:folio/api/client.dart';
import 'package:folio/api/login.dart';
import 'package:folio/api/providers/user_provider.dart';
import 'package:folio/models/user.dart';
import 'package:folio/theme/colors/colors.dart';
import 'package:folio_kreta_api/models/school.dart';
import 'package:folio_mobile_ui/common/custom_snack_bar.dart';
import 'package:folio_mobile_ui/common/liquid_glass/ios_liquid_glass_widgets.dart';
import 'package:folio_mobile_ui/common/system_chrome.dart';
import 'package:folio_mobile_ui/common/widgets/app_logo.dart';
import 'package:folio_mobile_ui/screens/login/kreten_login.dart';
import 'package:folio_mobile_ui/screens/settings/privacy_view.dart';
import 'package:folio_mobile_ui/screens/settings/settings_screen.dart';
import 'package:provider/provider.dart';

import 'login_screen.i18n.dart';

class _LoginSheetResult {
  final String code;
  final String? idpApplication;
  final String? idpRememberBrowser;
  _LoginSheetResult(
      {required this.code, this.idpApplication, this.idpRememberBrowser});
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.back = false});

  final bool back;

  @override
  LoginScreenState createState() => LoginScreenState();
}

class LoginScreenState extends State<LoginScreen> {
  static const int _kVirtualPageCount = 10000;
  static const int _kInitialVirtualPage = 4000;

  LoginState _loginState = LoginState.normal;
  bool showBack = false;
  int _demoTapCount = 0;
  int _activeSlide = 0;
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    showBack = widget.back;
    _pageController = PageController(initialPage: _kInitialVirtualPage);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final brightness = Theme.of(context).brightness;
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness:
          brightness == Brightness.light ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Theme.of(context).colorScheme.surface,
      systemNavigationBarIconBrightness:
          brightness == Brightness.light ? Brightness.dark : Brightness.light,
    ));
  }

  void _enterDemoMode() {
    HapticFeedback.mediumImpact();
    _demoTapCount = 0;
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final demoUser = User.demo();
    userProvider.addUser(demoUser);
    userProvider.setUser(demoUser.id);
    setSystemChrome(context);
    Navigator.of(context).pushReplacementNamed('login_to_navigation');
  }

  Widget _buildDecorLayer({
    required String assetPath,
    required Color tintColor,
    required double rotationDeg,
    required double scale,
    required Offset offset,
  }) {
    return IgnorePointer(
      child: Transform.translate(
        offset: offset,
        child: Transform.rotate(
          angle: rotationDeg * (math.pi / 180.0),
          child: Transform.scale(
            scale: scale,
            child: ColorFiltered(
              colorFilter: ColorFilter.mode(tintColor, BlendMode.srcIn),
              child: Image.asset(
                assetPath,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSlide(BuildContext context, int slideIdx) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final Color blobTint =
        cs.primary.withValues(alpha: isDark ? 0.24 : 0.28);

    final List<(String, String)> copy = <(String, String)>[
      ('firka_title_1'.i18n, 'firka_sub_1'.i18n),
      ('firka_title_2'.i18n, 'firka_sub_2'.i18n),
      ('firka_title_3'.i18n, 'firka_sub_3'.i18n),
      ('firka_title_4'.i18n, 'firka_sub_4'.i18n),
    ];
    final (String title, String subtitle) = copy[slideIdx % 4];

    Widget visualStage;
    switch (slideIdx % 4) {
      case 0:
        visualStage = Stack(
          alignment: Alignment.topCenter,
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: _buildDecorLayer(
                assetPath:
                    'assets/images/welcome_carousel/slide1_background.webp',
                tintColor: blobTint,
                rotationDeg: 180.0,
                scale: 1.5,
                offset: const Offset(0, 150),
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 10.0),
              child: _PergamenWelcomePhonePreview(variant: 0),
            ),
          ],
        );
        break;
      case 1:
        visualStage = Stack(
          alignment: Alignment.topCenter,
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: _buildDecorLayer(
                assetPath:
                    'assets/images/welcome_carousel/slide2_background.webp',
                tintColor: blobTint,
                rotationDeg: 180.0,
                scale: 1.55,
                offset: const Offset(10, 160),
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 10.0),
              child: _PergamenWelcomePhonePreview(variant: 1),
            ),
          ],
        );
        break;
      case 2:
        visualStage = Stack(
          alignment: Alignment.topCenter,
          clipBehavior: Clip.none,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 10.0),
              child: _PergamenWelcomePhonePreview(variant: 2),
            ),
            Positioned.fill(
              child: _buildDecorLayer(
                assetPath:
                    'assets/images/welcome_carousel/slide3_foreground.webp',
                tintColor: cs.primary.withValues(alpha: isDark ? 0.30 : 0.34),
                rotationDeg: 180.0,
                scale: 0.82,
                offset: const Offset(0, 34),
              ),
            ),
          ],
        );
        break;
      case 3:
      default:
        visualStage = Stack(
          alignment: Alignment.topCenter,
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: _buildDecorLayer(
                assetPath:
                    'assets/images/welcome_carousel/slide4_background.webp',
                tintColor: blobTint,
                rotationDeg: 180.0,
                scale: 1.35,
                offset: const Offset(-5, 80),
              ),
            ),
            const Positioned.fill(
              child: _FloatingCardsSlide(),
            ),
          ],
        );
        break;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24.0, 12.0, 24.0, 10.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 27.0,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(height: 8.0),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.38,
                  fontWeight: FontWeight.w500,
                  color: cs.onSurface.withValues(alpha: 0.68),
                ),
              ),
            ],
          ),
        ),
        Expanded(child: visualStage),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final bool useGlass = isIosLiquidGlassEnabled(context);
    final Color bg = cs.surface;

    return Scaffold(
      backgroundColor: bg,
      body: Stack(
        children: [
          // Main column: Top Branding Bar + Full-height 4-Slide Carousel
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
                  child: Row(
                    children: [
                      if (showBack) ...[
                        if (useGlass)
                          IosLiquidGlassButton(
                            sfSymbol: 'chevron.left',
                            isCircle: true,
                            height: 36.0,
                            iconSize: 15.0,
                            onTap: () => Navigator.of(context).maybePop(),
                          )
                        else
                          IconButton(
                            onPressed: () => Navigator.of(context).maybePop(),
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Icons.arrow_back_ios_new_rounded,
                              size: 18.0,
                              color: cs.onSurface,
                            ),
                          ),
                        const SizedBox(width: 8.0),
                      ],
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onLongPress: _enterDemoMode,
                        onTap: () {
                          _demoTapCount++;
                          if (_demoTapCount >= 10) {
                            _enterDemoMode();
                          }
                        },
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10.0),
                              child: AppLogo(size: 32.0),
                            ),
                            const SizedBox(width: 10.0),
                            Text(
                              'Pergamen',
                              style: TextStyle(
                                fontSize: 19.0,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                color: cs.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      if (useGlass)
                        IosLiquidGlassButton(
                          sfSymbol: 'gearshape.fill',
                          isCircle: true,
                          height: 38.0,
                          iconSize: 16.5,
                          onTap: () {
                            Navigator.of(context).push(
                              CupertinoPageRoute(
                                builder: (_) => const SettingsScreen(),
                              ),
                            );
                          },
                        )
                      else
                        Material(
                          color: cs.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12.0),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12.0),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              Navigator.of(context).push(
                                CupertinoPageRoute(
                                  builder: (_) => const SettingsScreen(),
                                ),
                              );
                            },
                            child: SizedBox(
                              width: 38.0,
                              height: 38.0,
                              child: Icon(
                                Icons.settings_rounded,
                                size: 20.0,
                                color: cs.primary,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    physics: const BouncingScrollPhysics(),
                    itemCount: _kVirtualPageCount,
                    onPageChanged: (page) {
                      final next = page % 4;
                      if (next != _activeSlide) {
                        setState(() => _activeSlide = next);
                      }
                    },
                    itemBuilder: (context, index) =>
                        _buildSlide(context, index % 4),
                  ),
                ),
              ],
            ),
          ),

          // Firka bottom vertical fade overlay
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 220.0,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      bg.withAlpha(0),
                      bg,
                    ],
                    stops: const [0.0, 0.45],
                  ),
                ),
              ),
            ),
          ),

          // Bottom CTA + Carousel Indicator + Privacy Policy
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24.0, 0.0, 24.0, 14.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_loginState == LoginState.failed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10.0),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14.0, vertical: 9.0),
                          decoration: BoxDecoration(
                            color: cs.errorContainer,
                            borderRadius: BorderRadius.circular(12.0),
                          ),
                          child: Text(
                            "error".i18n,
                            style: tt.bodySmall!.copyWith(
                              color: cs.onErrorContainer,
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),

                    // Page indicator pills
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List<Widget>.generate(4, (i) {
                        final bool active = i == _activeSlide;
                        return GestureDetector(
                          onTap: () {
                            final current = _pageController.hasClients
                                ? (_pageController.page?.round() ??
                                    _kInitialVirtualPage)
                                : _kInitialVirtualPage;
                            final delta = i - (current % 4);
                            _pageController.animateToPage(
                              current + delta,
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeOutCubic,
                            );
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            margin: const EdgeInsets.symmetric(horizontal: 3.5),
                            width: active ? 22.0 : 7.0,
                            height: 7.0,
                            decoration: BoxDecoration(
                              color: active
                                  ? cs.primary
                                  : cs.onSurface.withValues(alpha: 0.20),
                              borderRadius: BorderRadius.circular(4.0),
                            ),
                          ),
                        );
                      }),
                    ),

                    const SizedBox(height: 14.0),

                    if (useGlass && _loginState != LoginState.inProgress)
                      IosLiquidGlassButton(
                        label: 'login_w_kreta_acc'.i18n,
                        sfSymbol: 'arrow.right.circle.fill',
                        isProminent: true,
                        width: (MediaQuery.sizeOf(context).width - 48.0)
                            .clamp(180.0, 560.0),
                        height: 50.0,
                        fontSize: 16.0,
                        iconSize: 17.5,
                        onTap: _openLoginSheet,
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        height: 50.0,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: cs.primary,
                            foregroundColor: cs.onPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14.0),
                            ),
                            elevation: 0,
                          ),
                          onPressed: _loginState == LoginState.inProgress
                              ? null
                              : _openLoginSheet,
                          child: _loginState == LoginState.inProgress
                              ? SizedBox(
                                  width: 22.0,
                                  height: 22.0,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: cs.onPrimary,
                                  ),
                                )
                              : Text(
                                  'login_w_kreta_acc'.i18n,
                                  style: const TextStyle(
                                    fontSize: 16.0,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),

                    const SizedBox(height: 12.0),

                    RichText(
                      textAlign: TextAlign.center,
                      text: TextSpan(
                        style: tt.bodySmall!.copyWith(
                          fontSize: 12.0,
                          color: cs.onSurface.withValues(alpha: 0.48),
                          fontWeight: FontWeight.w500,
                        ),
                        children: [
                          TextSpan(text: 'privacy_prefix'.i18n),
                          TextSpan(
                            text: 'privacy'.i18n,
                            style: TextStyle(
                              color: cs.onSurface.withValues(alpha: 0.78),
                              fontWeight: FontWeight.w700,
                              decoration: TextDecoration.underline,
                            ),
                            recognizer: TapGestureRecognizer()
                              ..onTap = () => PrivacyView.show(context),
                          ),
                          TextSpan(text: 'privacy_suffix'.i18n),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openLoginSheet() async {
    // Step 1 — school selection
    final school = await showModalBottomSheet<School>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => AnimatedPadding(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
        ),
        child: DraggableScrollableSheet(
          initialChildSize: 0.65,
          minChildSize: 0.4,
          maxChildSize: 0.92,
          expand: false,
          builder: (_, scrollController) =>
              _SchoolSheet(scrollController: scrollController),
        ),
      ),
    );

    if (school == null || !mounted) return;

    // Step 2 — credentials
    final result = await showModalBottomSheet<_LoginSheetResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => AnimatedPadding(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
        ),
        child: _CredentialsSheet(
          school: school,
          onLogin: (result) => Navigator.of(sheetContext).pop(result),
          onDemoMode: () {
            Navigator.of(sheetContext).pop();
            final userProvider =
                Provider.of<UserProvider>(context, listen: false);
            final demoUser = User.demo();
            userProvider.addUser(demoUser);
            userProvider.setUser(demoUser.id);
            setSystemChrome(context);
            Navigator.of(context).pushReplacementNamed('login_to_navigation');
          },
        ),
      ),
    );

    if (result != null && mounted) {
      _processLogin(result);
    }
  }

  void _processLogin(_LoginSheetResult result) {
    setState(() => _loginState = LoginState.inProgress);
    newLoginAPI(
      code: result.code,
      idpApplication: result.idpApplication,
      idpRememberBrowser: result.idpRememberBrowser,
      context: context,
      onLogin: (user) {
        ScaffoldMessenger.of(context).showSnackBar(CustomSnackBar(
          context: context,
          brightness: Brightness.light,
          content: Text("welcome".i18n.fill([user.name]),
              overflow: TextOverflow.ellipsis),
        ));
      },
      onSuccess: () {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        setSystemChrome(context);
        Navigator.of(context).pushReplacementNamed("login_to_navigation");
      },
    ).then((res) {
      if (mounted) {
        setState(() => _loginState = res ?? LoginState.failed);
      }
    });
  }
}

// ---------------------------------------------------------------------------
// Firka-Style Scaled Live-Themed Pergamen Phone Preview (Slides 1, 2, 3)
// ---------------------------------------------------------------------------

class _PergamenWelcomePhonePreview extends StatelessWidget {
  const _PergamenWelcomePhonePreview({required this.variant});

  /// 0 = Home, 1 = Grades, 2 = Timetable
  final int variant;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double maxW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final double scale = ((maxW - 76.0) / 390.0).clamp(0.56, 0.78);
        final double frameW = 390.0 * scale;
        final double frameH = 740.0 * scale;

        return SizedBox(
          width: frameW,
          height: frameH,
          child: FittedBox(
            fit: BoxFit.contain,
            alignment: Alignment.topCenter,
            child: IgnorePointer(
              child: Container(
                width: 390.0,
                height: 740.0,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: cs.surface,
                  borderRadius: BorderRadius.circular(38.0),
                  border: Border.all(
                    color: cs.outlineVariant
                        .withValues(alpha: isDark ? 0.42 : 0.65),
                    width: 2.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black
                          .withValues(alpha: isDark ? 0.42 : 0.14),
                      blurRadius: 34.0,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Simulated phone header + status bar
                    Container(
                      padding: const EdgeInsets.fromLTRB(22.0, 14.0, 22.0, 16.0),
                      decoration: BoxDecoration(
                        color: cs.primaryContainer,
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(28.0),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                '8:12',
                                style: TextStyle(
                                  fontSize: 13.0,
                                  fontWeight: FontWeight.w700,
                                  color: cs.onPrimaryContainer,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                width: 76.0,
                                height: 19.0,
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(
                                      alpha: isDark ? 0.62 : 0.80),
                                  borderRadius: BorderRadius.circular(12.0),
                                ),
                              ),
                              const Spacer(),
                              Icon(Icons.wifi_rounded,
                                  size: 15.0, color: cs.onPrimaryContainer),
                              const SizedBox(width: 5.0),
                              Icon(Icons.battery_full_rounded,
                                  size: 16.0, color: cs.onPrimaryContainer),
                            ],
                          ),
                          const SizedBox(height: 14.0),
                          if (variant == 0) ...[
                            Text(
                              'Jó reggelt!',
                              style: TextStyle(
                                fontSize: 25.0,
                                fontWeight: FontWeight.w800,
                                color: cs.onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(height: 10.0),
                            Row(
                              children: [
                                _pill(cs, 'Összes', active: true),
                                const SizedBox(width: 6.0),
                                _pill(cs, 'Jegyek'),
                                const SizedBox(width: 6.0),
                                _pill(cs, 'Számonkérés'),
                                const SizedBox(width: 6.0),
                                _pill(cs, 'Üzenetek'),
                              ],
                            ),
                          ] else if (variant == 1) ...[
                            Row(
                              children: [
                                Text(
                                  'Jegyek',
                                  style: TextStyle(
                                    fontSize: 25.0,
                                    fontWeight: FontWeight.w800,
                                    color: cs.onPrimaryContainer,
                                  ),
                                ),
                                const Spacer(),
                                _pill(cs, 'Félév • 4.78', active: true),
                              ],
                            ),
                          ] else ...[
                            Row(
                              children: [
                                Text(
                                  'Órarend',
                                  style: TextStyle(
                                    fontSize: 25.0,
                                    fontWeight: FontWeight.w800,
                                    color: cs.onPrimaryContainer,
                                  ),
                                ),
                                const Spacer(),
                                _pill(cs, '‹ 16. hét ›', active: true),
                              ],
                            ),
                            const SizedBox(height: 10.0),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _dayTab(cs, 'H', '14'),
                                _dayTab(cs, 'K', '15', active: true),
                                _dayTab(cs, 'Sze', '16'),
                                _dayTab(cs, 'Cs', '17'),
                                _dayTab(cs, 'P', '18'),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),

                    Expanded(
                      child: Padding(
                        padding:
                            const EdgeInsets.fromLTRB(16.0, 14.0, 16.0, 8.0),
                        child: variant == 0
                            ? _buildHomeBody(cs)
                            : (variant == 1
                                ? _buildGradesBody(cs)
                                : _buildTimetableBody(cs)),
                      ),
                    ),

                    // Simulated bottom navbar
                    Padding(
                      padding:
                          const EdgeInsets.fromLTRB(18.0, 4.0, 18.0, 16.0),
                      child: Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 54.0,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8.0, vertical: 6.0),
                              decoration: BoxDecoration(
                                color: cs.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(28.0),
                              ),
                              child: Row(
                                children: [
                                  _navItem(cs, Icons.today_rounded, 'Kezdőlap',
                                      variant == 0),
                                  _navItem(cs, Icons.school_rounded, 'Jegyek',
                                      variant == 1),
                                  _navItem(cs, Icons.calendar_month_rounded,
                                      'Órarend', variant == 2),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10.0),
                          Container(
                            width: 50.0,
                            height: 50.0,
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHigh,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.more_horiz_rounded,
                                color: cs.onSurface),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _pill(ColorScheme cs, String text, {bool active = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11.0, vertical: 5.0),
      decoration: BoxDecoration(
        color: active
            ? cs.primary.withValues(alpha: 0.22)
            : cs.onPrimaryContainer.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14.0),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: active ? FontWeight.w800 : FontWeight.w600,
          color: active
              ? cs.primary
              : cs.onPrimaryContainer.withValues(alpha: 0.78),
        ),
      ),
    );
  }

  Widget _dayTab(ColorScheme cs, String day, String numStr,
      {bool active = false}) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3.0),
        padding: const EdgeInsets.symmetric(vertical: 6.0),
        decoration: BoxDecoration(
          color: active
              ? cs.primary.withValues(alpha: 0.22)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14.0),
        ),
        child: Column(
          children: [
            Text(
              day,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: active
                    ? cs.primary
                    : cs.onPrimaryContainer.withValues(alpha: 0.72),
              ),
            ),
            Text(
              numStr,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: active
                    ? cs.primary
                    : cs.onPrimaryContainer.withValues(alpha: 0.56),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _navItem(
      ColorScheme cs, IconData icon, String label, bool selected) {
    return Expanded(
      child: Container(
        decoration: BoxDecoration(
          color: selected
              ? cs.primary.withValues(alpha: 0.16)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(22.0),
        ),
        alignment: Alignment.center,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 19.0,
              color: selected
                  ? cs.primary
                  : cs.onSurface.withValues(alpha: 0.58),
            ),
            const SizedBox(height: 1.5),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.0,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected
                    ? cs.primary
                    : cs.onSurface.withValues(alpha: 0.58),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeBody(ColorScheme cs) {
    return Column(
      children: [
        // Live lesson / break banner
        Container(
          padding: const EdgeInsets.all(14.0),
          decoration: BoxDecoration(
            color: cs.secondaryContainer,
            borderRadius: BorderRadius.circular(20.0),
          ),
          child: Row(
            children: [
              Container(
                width: 42.0,
                height: 42.0,
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(13.0),
                ),
                alignment: Alignment.center,
                child: Icon(Icons.bolt_rounded, color: cs.primary, size: 22.0),
              ),
              const SizedBox(width: 12.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Következő • Matematika',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: cs.onSecondaryContainer,
                      ),
                    ),
                    const SizedBox(height: 2.0),
                    Text(
                      '204-es terem • 09:00 – 09:45',
                      style: TextStyle(
                        fontSize: 12.0,
                        color: cs.onSecondaryContainer.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '12p',
                style: TextStyle(
                  fontSize: 15.0,
                  fontWeight: FontWeight.w800,
                  color: cs.primary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10.0),
        _feedCard(cs,
            badge: '5',
            badgeColor: const Color(0xFF22C55E),
            title: 'Történelem • Témazáró',
            sub: 'Jeles (100%) • Ma 08:40'),
        const SizedBox(height: 8.0),
        _feedCard(cs,
            badge: '5',
            badgeColor: const Color(0xFF22C55E),
            title: 'Informatika • Projektmunka',
            sub: 'Jeles (200%) • Tegnap'),
        const SizedBox(height: 8.0),
        _feedCard(cs,
            icon: Icons.campaign_rounded,
            title: 'Tavaszi szünet tájékoztató',
            sub: 'Igazgatóság • Faliújság'),
        const SizedBox(height: 8.0),
        _feedCard(cs,
            icon: Icons.assignment_rounded,
            title: 'Angol nyelv • Szódolgozat',
            sub: 'Csütörtök • 3. óra'),
      ],
    );
  }

  Widget _buildGradesBody(ColorScheme cs) {
    return Column(
      children: [
        Container(
          height: 144.0,
          padding: const EdgeInsets.all(15.0),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(22.0),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '4.78',
                    style: TextStyle(
                      fontSize: 30.0,
                      fontWeight: FontWeight.w900,
                      color: cs.primary,
                    ),
                  ),
                  const SizedBox(width: 10.0),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8.0, vertical: 3.0),
                    decoration: BoxDecoration(
                      color: const Color(0xFF22C55E).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10.0),
                    ),
                    child: const Text(
                      '+0.24 ↑',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF22C55E),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8.0),
              Expanded(
                child: SizedBox(
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _WelcomeSparklinePainter(color: cs.primary),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10.0),
        _subjectRow(cs, Icons.functions_rounded, 'Matematika', '4.85',
            const ['5', '5', '4', '5']),
        const SizedBox(height: 8.0),
        _subjectRow(cs, Icons.public_rounded, 'Történelem', '5.00',
            const ['5', '5', '5']),
        const SizedBox(height: 8.0),
        _subjectRow(cs, Icons.terminal_rounded, 'Informatika', '5.00',
            const ['5', '5', '5', '5']),
        const SizedBox(height: 8.0),
        _subjectRow(cs, Icons.translate_rounded, 'Angol nyelv', '4.60',
            const ['4', '5', '5']),
      ],
    );
  }

  Widget _buildTimetableBody(ColorScheme cs) {
    return Column(
      children: [
        _lessonCard(cs, '1.', 'Matematika', '08:00 – 08:45 • 204'),
        const SizedBox(height: 8.0),
        _lessonCard(cs, '2.', 'Magyar irodalom', '08:55 – 09:40 • 112',
            active: true),
        const SizedBox(height: 8.0),
        Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 14.0, vertical: 7.0),
          decoration: BoxDecoration(
            color: cs.secondaryContainer.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(14.0),
          ),
          child: Row(
            children: [
              Icon(Icons.local_cafe_rounded, size: 15.0, color: cs.primary),
              const SizedBox(width: 8.0),
              Text(
                'Nagyszünet • 20 perc',
                style: TextStyle(
                  fontSize: 12.0,
                  fontWeight: FontWeight.w700,
                  color: cs.onSecondaryContainer,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8.0),
        _lessonCard(cs, '3.', 'Angol nyelv', '10:00 – 10:45 • Nyelvi 2'),
        const SizedBox(height: 8.0),
        _lessonCard(cs, '4.', 'Informatika', '10:55 – 11:40 • Labor 1'),
        const SizedBox(height: 8.0),
        _lessonCard(cs, '5.', 'Történelem', '11:50 – 12:35 • 305'),
      ],
    );
  }

  Widget _feedCard(
    ColorScheme cs, {
    String? badge,
    Color? badgeColor,
    IconData? icon,
    required String title,
    required String sub,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13.0, vertical: 11.0),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(18.0),
      ),
      child: Row(
        children: [
          Container(
            width: 38.0,
            height: 38.0,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: (badgeColor ?? cs.primary).withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12.0),
            ),
            child: badge != null
                ? Text(
                    badge,
                    style: TextStyle(
                      fontSize: 17.0,
                      fontWeight: FontWeight.w900,
                      color: badgeColor ?? cs.primary,
                    ),
                  )
                : Icon(icon, size: 19.0, color: cs.primary),
          ),
          const SizedBox(width: 12.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.8,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 2.0),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.8,
                    color: cs.onSurface.withValues(alpha: 0.60),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _subjectRow(ColorScheme cs, IconData icon, String name, String avg,
      List<String> grades) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13.0, vertical: 11.0),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(18.0),
      ),
      child: Row(
        children: [
          Icon(icon, size: 19.0, color: cs.primary),
          const SizedBox(width: 10.0),
          Expanded(
            child: Text(
              name,
              style: TextStyle(
                fontSize: 13.8,
                fontWeight: FontWeight.w700,
                color: cs.onSurface,
              ),
            ),
          ),
          ...grades.map(
            (g) => Container(
              margin: const EdgeInsets.only(right: 4.0),
              width: 22.0,
              height: 22.0,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: cs.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(7.0),
              ),
              child: Text(
                g,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: cs.primary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6.0),
          Text(
            avg,
            style: TextStyle(
              fontSize: 14.0,
              fontWeight: FontWeight.w900,
              color: cs.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _lessonCard(ColorScheme cs, String idx, String subject, String meta,
      {bool active = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13.0, vertical: 11.0),
      decoration: BoxDecoration(
        color: active
            ? cs.primary.withValues(alpha: 0.16)
            : cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(18.0),
        border: active
            ? Border.all(color: cs.primary.withValues(alpha: 0.45), width: 1.4)
            : null,
      ),
      child: Row(
        children: [
          Container(
            width: 34.0,
            height: 34.0,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: active ? 0.24 : 0.12),
              borderRadius: BorderRadius.circular(10.0),
            ),
            child: Text(
              idx,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: cs.primary,
              ),
            ),
          ),
          const SizedBox(width: 11.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  subject,
                  style: TextStyle(
                    fontSize: 14.0,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                  ),
                ),
                Text(
                  meta,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: cs.onSurface.withValues(alpha: 0.62),
                  ),
                ),
              ],
            ),
          ),
          if (active)
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
              decoration: BoxDecoration(
                color: cs.primary,
                borderRadius: BorderRadius.circular(9.0),
              ),
              child: Text(
                'ÉLŐ',
                style: TextStyle(
                  fontSize: 10.0,
                  fontWeight: FontWeight.w800,
                  color: cs.onPrimary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _WelcomeSparklinePainter extends CustomPainter {
  const _WelcomeSparklinePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    const pts = <double>[4.35, 4.42, 4.38, 4.55, 4.61, 4.58, 4.71, 4.78];
    final List<Offset> coords = [];
    for (int i = 0; i < pts.length; i++) {
      final double x = (i / (pts.length - 1)) * size.width;
      final double norm = (pts[i] - 4.2) / 0.7;
      final double y = size.height - norm * (size.height - 10.0) - 5.0;
      coords.add(Offset(x, y));
    }
    final Path line = Path()..moveTo(coords.first.dx, coords.first.dy);
    for (int i = 0; i < coords.length - 1; i++) {
      final p0 = coords[i];
      final p1 = coords[i + 1];
      final mid = (p0.dx + p1.dx) / 2.0;
      line.cubicTo(mid, p0.dy, mid, p1.dy, p1.dx, p1.dy);
    }
    final Path fill = Path.from(line)
      ..lineTo(coords.last.dx, size.height)
      ..lineTo(coords.first.dx, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.30),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(coords.last, 4.0, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _WelcomeSparklinePainter oldDelegate) =>
      oldDelegate.color != color;
}

// ---------------------------------------------------------------------------
// Firka Slide 4: 60/120Hz Accelerometer + Elastic Collision Floating SVG Cards
// ---------------------------------------------------------------------------

class _FloatingCardBody {
  _FloatingCardBody({
    required this.index,
    required this.baseWidth,
    required this.baseHeight,
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
  });

  final int index;
  final double baseWidth;
  final double baseHeight;
  double scale = 1.0;
  double x;
  double y;
  double vx;
  double vy;
  double angle = 0.0;
  bool dragging = false;

  double get w => baseWidth * scale;
  double get h => baseHeight * scale;
}

class _FloatingCardsSlide extends StatefulWidget {
  const _FloatingCardsSlide();

  @override
  State<_FloatingCardsSlide> createState() => _FloatingCardsSlideState();
}

class _FloatingCardsSlideState extends State<_FloatingCardsSlide>
    with SingleTickerProviderStateMixin {
  static const EventChannel _accelChannel =
      EventChannel('app.pergamen.students/accelerometer');

  static const List<(String, double, double)> _cardSpecs =
      <(String, double, double)>[
    ('assets/images/welcome_carousel/card1.svg', 215.0, 48.0),
    ('assets/images/welcome_carousel/card2.svg', 108.0, 48.0),
    ('assets/images/welcome_carousel/card3.svg', 198.0, 48.0),
    ('assets/images/welcome_carousel/card4.svg', 108.0, 48.0),
    ('assets/images/welcome_carousel/card5.svg', 145.0, 48.0),
    ('assets/images/welcome_carousel/card6.svg', 270.0, 48.0),
    ('assets/images/welcome_carousel/card7.svg', 189.0, 48.0),
  ];

  static List<String>? _cachedRawSvgs;

  List<String>? _rawSvgs;
  String? _lastPaletteKey;
  List<String> _themedSvgs = const <String>[];

  final List<_FloatingCardBody> _bodies = <_FloatingCardBody>[];
  Size _playSize = Size.zero;

  Ticker? _ticker;
  Duration? _lastTick;
  StreamSubscription<dynamic>? _accelSub;

  double _gravityX = 0.0;
  double _gravityY = 0.88;
  int _lastHapticMs = 0;

  @override
  void initState() {
    super.initState();
    _loadSvgs();
    _startSensors();
    _ticker = createTicker(_onTick)..start();
  }

  Future<void> _loadSvgs() async {
    if (_cachedRawSvgs != null) {
      _rawSvgs = _cachedRawSvgs;
      return;
    }
    final loaded = <String>[];
    for (final spec in _cardSpecs) {
      try {
        loaded.add(await rootBundle.loadString(spec.$1));
      } catch (_) {
        loaded.add('');
      }
    }
    _cachedRawSvgs = loaded;
    if (mounted) {
      setState(() {
        _rawSvgs = loaded;
        _lastPaletteKey = null;
      });
    }
  }

  void _startSensors() {
    try {
      _accelSub = _accelChannel.receiveBroadcastStream().listen(
        (dynamic event) {
          if (event is List && event.length >= 2) {
            final double ex = (event[0] as num).toDouble();
            final double ey = (event[1] as num).toDouble();
            _gravityX = (-ex / 9.81).clamp(-1.5, 1.5);
            _gravityY = (ey / 9.81).clamp(-1.5, 1.5);
          }
        },
        onError: (_) {},
      );
    } catch (_) {}
  }

  @override
  void dispose() {
    _accelSub?.cancel();
    _ticker?.dispose();
    super.dispose();
  }

  static String _toHex(Color c) {
    final int rgb = c.toARGB32() & 0xFFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  void _ensureThemedSvgs(ColorScheme cs, bool isDark) {
    final raw = _rawSvgs;
    if (raw == null) return;
    final Color cardFill = Color.alphaBlend(
      cs.primary.withValues(alpha: isDark ? 0.18 : 0.15),
      isDark ? cs.surfaceContainerHigh : cs.surface,
    );
    final String fillHex = _toHex(cardFill);
    final String accentHex = _toHex(cs.primary);
    final String textHex = _toHex(cs.onSurface);
    final String key = '$fillHex|$accentHex|$textHex';
    if (_lastPaletteKey == key && _themedSvgs.length == raw.length) return;
    _lastPaletteKey = key;
    _themedSvgs = raw.map((svg) {
      if (svg.isEmpty) return '';
      return svg
          .replaceAll('#F3FBDE', fillHex)
          .replaceAll('#f3fbde', fillHex)
          .replaceAll('#A7DC22', accentHex)
          .replaceAll('#a7dc22', accentHex)
          .replaceAll('#394C0A', textHex)
          .replaceAll('#394c0a', textHex);
    }).toList();
  }

  void _initBodiesIfNeeded(Size playSize) {
    if (playSize.width <= 40 || playSize.height <= 80) return;
    final double cardScale =
        ((playSize.width - 36.0) / 286.0).clamp(0.76, 1.0);
    if (_bodies.isEmpty) {
      final rnd = math.Random(42);
      for (int i = 0; i < _cardSpecs.length; i++) {
        final spec = _cardSpecs[i];
        final double w = spec.$2 * cardScale;
        final double h = spec.$3 * cardScale;
        final double xFrac = (i % 2 == 0) ? 0.12 : 0.42;
        final double startX =
            (playSize.width * xFrac).clamp(14.0, playSize.width - w - 14.0);
        final double startY =
            (16.0 + i * (h + 7.0)).clamp(10.0, playSize.height - h - 12.0);
        final body = _FloatingCardBody(
          index: i,
          baseWidth: spec.$2,
          baseHeight: spec.$3,
          x: startX,
          y: startY,
          vx: (rnd.nextDouble() - 0.5) * 3.2,
          vy: (rnd.nextDouble() - 0.5) * 1.8,
        )..scale = cardScale;
        _bodies.add(body);
      }
    } else {
      for (final b in _bodies) {
        b.scale = cardScale;
        b.x = b.x.clamp(12.0, math.max(12.0, playSize.width - b.w - 12.0));
        b.y = b.y.clamp(8.0, math.max(8.0, playSize.height - b.h - 8.0));
      }
    }
    _playSize = playSize;
  }

  void _onTick(Duration elapsed) {
    if (!mounted || _bodies.isEmpty || _playSize == Size.zero) return;
    final double dt = _lastTick == null
        ? (1.0 / 60.0)
        : ((elapsed - _lastTick!).inMicroseconds / 1000000.0)
            .clamp(0.001, 0.05);
    _lastTick = elapsed;
    final double dtScale = dt * 60.0;

    const double gravityAccel = 1.9;
    const double wallDamping = 0.34;
    const double restitution = 0.28;
    const double gap = 4.0;
    final double friction = math.pow(0.878, dtScale).toDouble();

    final double minX = 12.0;
    final double maxW = _playSize.width - 12.0;
    final double minY = 6.0;
    final double maxH = _playSize.height - 6.0;

    double maxImpact = 0.0;

    for (final b in _bodies) {
      if (b.dragging) continue;
      b.vx = (b.vx + _gravityX * gravityAccel * dtScale) * friction;
      b.vy = (b.vy + _gravityY * gravityAccel * dtScale) * friction;
      b.x += b.vx * dtScale;
      b.y += b.vy * dtScale;

      if (b.x < minX) {
        maxImpact = math.max(maxImpact, b.vx.abs());
        b.x = minX;
        b.vx = b.vx.abs() * wallDamping;
      } else if (b.x + b.w > maxW) {
        maxImpact = math.max(maxImpact, b.vx.abs());
        b.x = math.max(minX, maxW - b.w);
        b.vx = -b.vx.abs() * wallDamping;
      }

      if (b.y < minY) {
        maxImpact = math.max(maxImpact, b.vy.abs());
        b.y = minY;
        b.vy = b.vy.abs() * wallDamping;
      } else if (b.y + b.h > maxH) {
        maxImpact = math.max(maxImpact, b.vy.abs());
        b.y = math.max(minY, maxH - b.h);
        b.vy = -b.vy.abs() * wallDamping;
      }
    }

    // 5-iteration pairwise AABB elastic impulse & positional separation
    for (int iter = 0; iter < 5; iter++) {
      for (int i = 0; i < _bodies.length; i++) {
        final a = _bodies[i];
        final double axCenter = a.x + a.w * 0.5;
        final double ayCenter = a.y + a.h * 0.5;
        for (int j = i + 1; j < _bodies.length; j++) {
          final b = _bodies[j];
          final double bxCenter = b.x + b.w * 0.5;
          final double byCenter = b.y + b.h * 0.5;

          final double dx = bxCenter - axCenter;
          final double dy = byCenter - ayCenter;
          final double overlapX = (a.w + b.w) * 0.5 + gap - dx.abs();
          if (overlapX <= 0) continue;
          final double overlapY = (a.h + b.h) * 0.5 + gap - dy.abs();
          if (overlapY <= 0) continue;

          if (overlapX < overlapY) {
            final double sign = dx >= 0 ? 1.0 : -1.0;
            if (a.dragging && !b.dragging) {
              b.x += sign * overlapX;
            } else if (b.dragging && !a.dragging) {
              a.x -= sign * overlapX;
            } else {
              final double half = overlapX * 0.5;
              a.x -= sign * half;
              b.x += sign * half;
            }
            if (iter == 0) {
              final double relVx = (b.vx - a.vx) * sign;
              if (relVx < 0) {
                final double imp = -(1.0 + restitution) * relVx * 0.5;
                maxImpact = math.max(maxImpact, relVx.abs());
                if (!a.dragging) a.vx -= sign * imp;
                if (!b.dragging) b.vx += sign * imp;
              }
            }
          } else {
            final double sign = dy >= 0 ? 1.0 : -1.0;
            if (a.dragging && !b.dragging) {
              b.y += sign * overlapY;
            } else if (b.dragging && !a.dragging) {
              a.y -= sign * overlapY;
            } else {
              final double half = overlapY * 0.5;
              a.y -= sign * half;
              b.y += sign * half;
            }
            if (iter == 0) {
              final double relVy = (b.vy - a.vy) * sign;
              if (relVy < 0) {
                final double imp = -(1.0 + restitution) * relVy * 0.5;
                maxImpact = math.max(maxImpact, relVy.abs());
                if (!a.dragging) a.vy -= sign * imp;
                if (!b.dragging) b.vy += sign * imp;
              }
            }
          }

          if (!a.dragging) {
            a.x = a.x.clamp(minX, math.max(minX, maxW - a.w));
            a.y = a.y.clamp(minY, math.max(minY, maxH - a.h));
          }
          if (!b.dragging) {
            b.x = b.x.clamp(minX, math.max(minX, maxW - b.w));
            b.y = b.y.clamp(minY, math.max(minY, maxH - b.h));
          }
        }
      }
    }

    final double lerpT = (0.20 * dtScale).clamp(0.0, 1.0);
    for (final b in _bodies) {
      final double targetAngle =
          ((b.vx * 0.024) - (b.vy * 0.006)).clamp(-0.22, 0.22);
      b.angle += (targetAngle - b.angle) * lerpT;
    }

    final int nowMs = elapsed.inMilliseconds;
    if (maxImpact > 4.2 && nowMs - _lastHapticMs > 70) {
      _lastHapticMs = nowMs;
      HapticFeedback.selectionClick();
    }

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    _ensureThemedSvgs(cs, isDark);

    return LayoutBuilder(
      builder: (context, constraints) {
        final double playH =
            (constraints.maxHeight - 196.0).clamp(160.0, constraints.maxHeight);
        final Size nextSize = Size(constraints.maxWidth, playH);
        if ((nextSize.width - _playSize.width).abs() > 1.0 ||
            (nextSize.height - _playSize.height).abs() > 1.0 ||
            _bodies.isEmpty) {
          _initBodiesIfNeeded(nextSize);
        }

        if (_themedSvgs.isEmpty) {
          return const SizedBox.expand();
        }

        return Stack(
          clipBehavior: Clip.none,
          children: _bodies.map((b) {
            final String svgData =
                b.index < _themedSvgs.length ? _themedSvgs[b.index] : '';
            if (svgData.isEmpty) return const SizedBox.shrink();

            return Positioned(
              left: b.x,
              top: b.y,
              width: b.w,
              height: b.h,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.lightImpact();
                  final rnd = math.Random();
                  b.vy = -10.5;
                  b.vx += (rnd.nextDouble() - 0.5) * 8.0;
                },
                onPanStart: (_) {
                  HapticFeedback.selectionClick();
                  b.dragging = true;
                  b.vx = 0;
                  b.vy = 0;
                },
                onPanUpdate: (details) {
                  b.x = (b.x + details.delta.dx).clamp(
                      8.0, math.max(8.0, _playSize.width - b.w - 8.0));
                  b.y = (b.y + details.delta.dy).clamp(
                      4.0, math.max(4.0, _playSize.height - b.h - 4.0));
                  b.vx = details.delta.dx * 0.85;
                  b.vy = details.delta.dy * 0.85;
                },
                onPanEnd: (details) {
                  b.dragging = false;
                  final Offset v = details.velocity.pixelsPerSecond;
                  b.vx = (v.dx / 65.0).clamp(-22.0, 22.0);
                  b.vy = (v.dy / 65.0).clamp(-22.0, 22.0);
                },
                onPanCancel: () {
                  b.dragging = false;
                },
                child: Transform.rotate(
                  angle: b.angle,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12.0 * b.scale),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black
                              .withValues(alpha: isDark ? 0.28 : 0.08),
                          blurRadius: 12.0,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: SvgPicture.string(
                      svgData,
                      width: b.w,
                      height: b.h,
                      fit: BoxFit.fill,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// School selection sheet
// ---------------------------------------------------------------------------

class _SchoolSheet extends StatefulWidget {
  const _SchoolSheet({required this.scrollController});
  final ScrollController scrollController;

  @override
  State<_SchoolSheet> createState() => _SchoolSheetState();
}

class _SchoolSheetState extends State<_SchoolSheet> {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  List<School> _results = [];
  bool _searching = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearch);
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _searchFocus.requestFocus());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onSearch() {
    final q = _searchController.text.trim();
    if (q.length < 3) {
      _debounce?.cancel();
      setState(() {
        _results = [];
        _searching = false;
      });
      return;
    }
    _debounce?.cancel();
    setState(() => _searching = true);
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      final res = await FilcAPI.searchSchoolsFromKreta(q);
      if (!mounted) return;
      setState(() {
        _results = res ?? [];
        _searching = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final q = _searchController.text.trim();

    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28.0)),
      ),
      child: Column(
        children: [
          // Handle
          const SizedBox(height: 12.0),
          Container(
            width: 32.0,
            height: 4.0,
            decoration: BoxDecoration(
              color: cs.onSurface.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(2.0),
            ),
          ),
          const SizedBox(height: 20.0),

          // Title
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'select_school'.i18n,
                style: tt.titleLarge!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: cs.onSurface,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16.0),

          // Search field
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocus,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'school_search_hint'.i18n,
                hintStyle: TextStyle(
                  color: cs.onSurface.withValues(alpha: 0.35),
                  fontSize: 14.0,
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: cs.onSurface.withValues(alpha: 0.4),
                  size: 20.0,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.close_rounded,
                            size: 18.0,
                            color: cs.onSurface.withValues(alpha: 0.4)),
                        onPressed: () => _searchController.clear(),
                      )
                    : null,
                filled: true,
                fillColor: cs.surfaceContainerHigh,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14.0),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14.0),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14.0),
                  borderSide:
                      BorderSide(color: cs.primary, width: 1.5),
                ),
                contentPadding: const EdgeInsets.symmetric(
                    vertical: 12.0, horizontal: 16.0),
              ),
              style: TextStyle(
                fontSize: 14.0,
                color: cs.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 8.0),

          // Results
          Expanded(
            child: _searching
                ? Center(
                    child: CircularProgressIndicator(
                      color: cs.primary,
                      strokeWidth: 2.5,
                    ),
                  )
                : _results.isEmpty
                    ? Center(
                        child: Text(
                          q.length < 3
                              ? 'school_type_hint'.i18n
                              : 'school_no_results'.i18n,
                          style: tt.bodyMedium!.copyWith(
                            color: cs.onSurface.withValues(alpha: 0.4),
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: widget.scrollController,
                        padding: const EdgeInsets.only(bottom: 24.0),
                        itemCount: _results.length,
                        itemBuilder: (context, i) {
                          final school = _results[i];
                          return InkWell(
                            onTap: () => Navigator.of(context).pop(school),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 24.0, vertical: 14.0),
                              child: Row(
                                children: [
                                  Container(
                                    width: 36.0,
                                    height: 36.0,
                                    decoration: BoxDecoration(
                                      color: cs.primaryContainer
                                          .withValues(alpha: 0.6),
                                      borderRadius:
                                          BorderRadius.circular(10.0),
                                    ),
                                    child: Icon(
                                      Icons.school_rounded,
                                      size: 18.0,
                                      color: cs.onPrimaryContainer,
                                    ),
                                  ),
                                  const SizedBox(width: 14.0),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          school.name,
                                          style: tt.bodyMedium!.copyWith(
                                            fontWeight: FontWeight.w500,
                                            color: cs.onSurface,
                                          ),
                                        ),
                                        if (school.city.isNotEmpty)
                                          Text(
                                            school.city,
                                            style: tt.bodySmall!.copyWith(
                                              color: cs.onSurface
                                                  .withValues(alpha: 0.45),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 20.0,
                                    color:
                                        cs.onSurface.withValues(alpha: 0.25),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Credentials sheet (username + password, AutofillGroup for Proton Pass)
// ---------------------------------------------------------------------------

class _CredentialsSheet extends StatefulWidget {
  const _CredentialsSheet({
    required this.school,
    required this.onLogin,
    this.onDemoMode,
  });

  final School school;
  final void Function(_LoginSheetResult) onLogin;
  final VoidCallback? onDemoMode;

  @override
  State<_CredentialsSheet> createState() => _CredentialsSheetState();
}

class _CredentialsSheetState extends State<_CredentialsSheet> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _usernameFocus = FocusNode();
  final _passwordFocus = FocusNode();
  bool _obscurePassword = true;
  bool _isLoading = false;
  LoginState _sheetError = LoginState.normal;

  // 2FA state
  bool _showTwoFactor = false;
  int _twoFactorAttempt = 0;
  Completer<String?>? _twoFactorCompleter;
  final List<TextEditingController> _otpControllers =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocusNodes =
      List.generate(6, (_) => FocusNode());

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _usernameFocus.dispose();
    _passwordFocus.dispose();
    for (final c in _otpControllers) {
      c.dispose();
    }
    for (final f in _otpFocusNodes) {
      f.dispose();
    }
    _twoFactorCompleter?.complete(null);
    super.dispose();
  }

  void _onSubmit() {
    if (_usernameController.text.trim().isEmpty ||
        _passwordController.text.isEmpty) {
      setState(() => _sheetError = LoginState.missingFields);
      return;
    }
    TextInput.finishAutofillContext();
    setState(() {
      _isLoading = true;
      _sheetError = LoginState.normal;
    });
  }

  Future<String?> _onTwoFactorRequired() async {
    if (!mounted) return null;
    _twoFactorAttempt++;
    _twoFactorCompleter = Completer<String?>();
    for (final c in _otpControllers) {
      c.clear();
    }
    setState(() => _showTwoFactor = true);
    final result = await _twoFactorCompleter!.future;
    if (mounted) setState(() => _showTwoFactor = false);
    return result;
  }

  void _submitTwoFactor() {
    final code = _otpControllers.map((c) => c.text).join();
    if (code.length == 6 &&
        _twoFactorCompleter != null &&
        !_twoFactorCompleter!.isCompleted) {
      _twoFactorCompleter!.complete(code);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final bottomPad = MediaQuery.of(context).padding.bottom;

    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28.0)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          const SizedBox(height: 12.0),
          Container(
            width: 32.0,
            height: 4.0,
            decoration: BoxDecoration(
              color: cs.onSurface.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(2.0),
            ),
          ),
          const SizedBox(height: 24.0),

          if (_isLoading)
            _buildLoading(cs, tt, bottomPad)
          else
            _buildForm(cs, tt, bottomPad),
        ],
      ),
    );
  }

  Widget _buildLoading(ColorScheme cs, TextTheme tt, double bottomPad) {
    return Stack(
      children: [
        Positioned(
          left: 0,
          top: 0,
          width: 1,
          height: 1,
          child: KretaBgLoginWidget(
            instituteCode: widget.school.instituteCode,
            username: _usernameController.text.trim(),
            password: _passwordController.text,
            rememberbrowserCookie: null,
            onLogin: (code, app, rem) {
              if (!mounted) return;
              widget.onLogin(_LoginSheetResult(
                code: code,
                idpApplication: app,
                idpRememberBrowser: rem,
              ));
            },
            onError: (state) {
              if (!mounted) return;
              setState(() {
                _isLoading = false;
                _sheetError = state;
              });
            },
            onTwoFactorRequired: _onTwoFactorRequired,
          ),
        ),
        if (_showTwoFactor)
          _buildTwoFactor(cs, tt, bottomPad)
        else
          SizedBox(
            height: 220.0 + bottomPad,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 44.0,
                    height: 44.0,
                    child: CircularProgressIndicator(
                        color: cs.primary, strokeWidth: 3.0),
                  ),
                  const SizedBox(height: 20.0),
                  Text(
                    'Bejelentkezés folyamatban',
                    style: tt.titleSmall!.copyWith(
                        fontWeight: FontWeight.w600, color: cs.onSurface),
                  ),
                  const SizedBox(height: 4.0),
                  Text(
                    'Kérjük, várj...',
                    style: tt.bodySmall!
                        .copyWith(color: cs.onSurface.withValues(alpha: 0.45)),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildTwoFactor(ColorScheme cs, TextTheme tt, double bottomPad) {
    final isRetry = _twoFactorAttempt > 1;
    return Padding(
      padding: EdgeInsets.fromLTRB(24.0, 0, 24.0, bottomPad + 16.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Kétlépéses azonosítás',
            style: tt.titleLarge!.copyWith(
              fontWeight: FontWeight.w700,
              color: cs.onSurface,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 8.0),
          Text(
            'Add meg a hitelesítő alkalmazásban megjelenő 6 jegyű kódot.',
            style: tt.bodyMedium!.copyWith(
              color: cs.onSurface.withValues(alpha: 0.55),
            ),
          ),
          if (isRetry) ...[
            const SizedBox(height: 12.0),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                  horizontal: 14.0, vertical: 10.0),
              decoration: BoxDecoration(
                color: cs.errorContainer,
                borderRadius: BorderRadius.circular(12.0),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline_rounded,
                      size: 15.0, color: cs.onErrorContainer),
                  const SizedBox(width: 8.0),
                  Expanded(
                    child: Text(
                      'Hibás kód. Kérjük, próbáld újra.',
                      style: tt.bodySmall!.copyWith(
                        color: cs.onErrorContainer,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24.0),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ...[0, 1, 2].map((i) => _buildOtpBox(i, cs, tt)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6.0),
                child: Text(
                  '—',
                  style: TextStyle(
                    color: cs.onSurface.withValues(alpha: 0.3),
                    fontSize: 18,
                  ),
                ),
              ),
              ...[3, 4, 5].map((i) => _buildOtpBox(i, cs, tt)),
            ],
          ),
          const SizedBox(height: 24.0),
          SizedBox(
            width: double.infinity,
            height: 52.0,
            child: FilledButton(
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16.0),
                ),
                elevation: 0,
              ),
              onPressed: _submitTwoFactor,
              child: const Text(
                'Megerősítés',
                style:
                    TextStyle(fontSize: 15.0, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _handleOtpPaste(String digits) {
    final clean = digits.replaceAll(RegExp(r'[^0-9]'), '');
    for (int i = 0; i < 6 && i < clean.length; i++) {
      _otpControllers[i].text = clean[i];
    }
    if (clean.length >= 6) {
      _otpFocusNodes[5].unfocus();
      setState(() {});
      _submitTwoFactor();
    } else {
      final next = clean.length.clamp(0, 5);
      _otpFocusNodes[next].requestFocus();
      setState(() {});
    }
  }

  Widget _buildOtpBox(int index, ColorScheme cs, TextTheme tt) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4.0),
      child: SizedBox(
        width: 42.0,
        child: TextField(
          controller: _otpControllers[index],
          focusNode: _otpFocusNodes[index],
          textAlign: TextAlign.center,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            _OtpPasteFormatter(_handleOtpPaste),
          ],
          onChanged: (value) {
            if (value.isNotEmpty) {
              if (index < 5) {
                _otpFocusNodes[index + 1].requestFocus();
              } else {
                _otpFocusNodes[index].unfocus();
              }
              if (_otpControllers.every((c) => c.text.isNotEmpty)) {
                _submitTwoFactor();
              }
            } else if (index > 0) {
              _otpFocusNodes[index - 1].requestFocus();
            }
          },
          style: tt.titleLarge!.copyWith(
            fontWeight: FontWeight.w700,
            color: cs.onSurface,
          ),
          cursorColor: cs.primary,
          decoration: InputDecoration(
            isDense: true,
            contentPadding:
                const EdgeInsets.symmetric(vertical: 14.0),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12.0),
              borderSide: BorderSide(
                color: cs.onSurface.withValues(alpha: 0.2),
                width: 1.5,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12.0),
              borderSide: BorderSide(color: cs.primary, width: 2.0),
            ),
            filled: true,
            fillColor: cs.surfaceContainerHigh,
          ),
        ),
      ),
    );
  }

  Widget _buildForm(ColorScheme cs, TextTheme tt, double bottomPad) {
    final hasError = _sheetError == LoginState.missingFields ||
        _sheetError == LoginState.invalidGrant ||
        _sheetError == LoginState.failed;

    return Padding(
      padding: EdgeInsets.fromLTRB(24.0, 0, 24.0, bottomPad + 16.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title
          Text(
            'login_w_kreta_acc'.i18n,
            style: tt.titleLarge!.copyWith(
              fontWeight: FontWeight.w700,
              color: cs.onSurface,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 8.0),

          // School chip
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 10.0, vertical: 5.0),
            decoration: BoxDecoration(
              color: cs.primaryContainer.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(20.0),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.school_rounded,
                    size: 13.0, color: cs.onPrimaryContainer),
                const SizedBox(width: 5.0),
                Flexible(
                  child: Text(
                    widget.school.name,
                    overflow: TextOverflow.ellipsis,
                    style: tt.labelSmall!.copyWith(
                      color: cs.onPrimaryContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20.0),

          // Error banner
          if (hasError) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                  horizontal: 14.0, vertical: 10.0),
              decoration: BoxDecoration(
                color: cs.errorContainer,
                borderRadius: BorderRadius.circular(12.0),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline_rounded,
                      size: 15.0, color: cs.onErrorContainer),
                  const SizedBox(width: 8.0),
                  Expanded(
                    child: Text(
                      _sheetError == LoginState.missingFields
                          ? "missing_fields".i18n
                          : _sheetError == LoginState.invalidGrant
                              ? "invalid_grant".i18n
                              : "error".i18n,
                      style: tt.bodySmall!.copyWith(
                        color: cs.onErrorContainer,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16.0),
          ],

          // Both fields wrapped in AutofillGroup so Proton Pass / password
          // managers can fill username AND password in a single tap.
          AutofillGroup(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _FieldLabel('username'.i18n),
                _buildTextField(
                  controller: _usernameController,
                  focusNode: _usernameFocus,
                  autofillHints: const [AutofillHints.username],
                  textInputAction: TextInputAction.next,
                  onEditingComplete: () =>
                      _passwordFocus.requestFocus(),
                  cs: cs,
                ),
                const SizedBox(height: 12.0),
                _FieldLabel('password'.i18n),
                _buildTextField(
                  controller: _passwordController,
                  focusNode: _passwordFocus,
                  autofillHints: const [AutofillHints.password],
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  onEditingComplete: _onSubmit,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                      size: 18.0,
                      color: AppColors.of(context)
                          .text
                          .withValues(alpha: 0.6),
                    ),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                  cs: cs,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20.0),

          // Login button
          SizedBox(
            width: double.infinity,
            height: 52.0,
            child: FilledButton(
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16.0),
                ),
                elevation: 0,
              ),
              onPressed: _onSubmit,
              child: Text(
                'login'.i18n,
                style: const TextStyle(
                    fontSize: 15.0, fontWeight: FontWeight.w600),
              ),
            ),
          ),

          if (widget.onDemoMode != null) ...[
            const SizedBox(height: 6.0),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: cs.onSurface.withValues(alpha: 0.45),
                ),
                onPressed: widget.onDemoMode,
                child: Text('demo_login'.i18n),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required List<String> autofillHints,
    required TextInputAction textInputAction,
    required VoidCallback onEditingComplete,
    required ColorScheme cs,
    bool obscureText = false,
    Widget? suffixIcon,
  }) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      autofillHints: autofillHints,
      textInputAction: textInputAction,
      onEditingComplete: onEditingComplete,
      obscureText: obscureText,
      cursorColor: cs.primary,
      style: TextStyle(
        fontSize: 14.0,
        fontWeight: FontWeight.w500,
        color: cs.onSurface.withValues(alpha: 0.85),
      ),
      decoration: InputDecoration(
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
        suffixIcon: suffixIcon,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12.0),
          borderSide: BorderSide(
              color: cs.onSurface.withValues(alpha: 0.15), width: 1.0),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12.0),
          borderSide: BorderSide(color: cs.primary, width: 1.5),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0, left: 2.0),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall!.copyWith(
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.5),
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
            ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// OTP paste formatter – distributes pasted multi-digit input across all boxes
// ---------------------------------------------------------------------------

class _OtpPasteFormatter extends TextInputFormatter {
  final void Function(String digits) onPaste;
  _OtpPasteFormatter(this.onPaste);

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.length > 1) {
      Future.microtask(() => onPaste(newValue.text));
      // Clear this box; onPaste will fill all boxes
      return const TextEditingValue();
    }
    // Limit to a single digit
    if (newValue.text.length == 1) {
      return newValue;
    }
    return newValue;
  }
}
