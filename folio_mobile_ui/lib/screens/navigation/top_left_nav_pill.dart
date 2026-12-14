import 'package:flutter/material.dart';
import 'package:folio/api/providers/update_provider.dart';
import 'package:folio/api/providers/user_provider.dart';
import 'package:folio/models/settings.dart';
import 'package:folio_mobile_ui/common/haptic.dart';
import 'package:folio_mobile_ui/common/profile_image/profile_image.dart';
import 'package:folio_mobile_ui/common/screens.i18n.dart';
import 'package:folio_mobile_ui/screens/navigation/more_menu.dart';
import 'package:folio_mobile_ui/screens/navigation/navigation_screen.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

String _navTitle(String key) => ScreensLocalization(key).i18n;

/// Material 3 Expressive / Material You split-pill top-left navigation switcher.
class TopLeftNavPill extends StatefulWidget {
  const TopLeftNavPill({
    super.key,
    required this.currentPage,
  });

  final String currentPage;

  @override
  State<TopLeftNavPill> createState() => _TopLeftNavPillState();
}

class _TopLeftNavPillState extends State<TopLeftNavPill> {
  bool _isOpen = false;

  static IconData _iconForPage(String page, {bool active = true}) {
    switch (page) {
      case 'home':
        return active ? Icons.home_rounded : Icons.home_outlined;
      case 'grades':
        return active ? Icons.school_rounded : Icons.school_outlined;
      case 'timetable':
        return active
            ? Icons.calendar_month_rounded
            : Icons.calendar_month_outlined;
      case 'messages':
        return active ? Icons.mail_rounded : Icons.mail_outline_rounded;
      case 'absences':
        return active ? Icons.person_off_rounded : Icons.person_off_outlined;
      case 'notes':
        return active
            ? Icons.sticky_note_2_rounded
            : Icons.sticky_note_2_outlined;
      default:
        return Icons.circle_rounded;
    }
  }

  Future<void> _openDropdown(BuildContext context) async {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final user = Provider.of<UserProvider>(context, listen: false);
    final updateProvider = Provider.of<UpdateProvider>(context, listen: false);
    final navState = NavigationScreen.of(context);
    if (navState == null) return;

    performHapticFeedback(settings.vibrate);

    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return;
    final Rect pillRect = box.localToGlobal(Offset.zero) & box.size;
    final BuildContext navContext = navState.context;

    final List<String> navbarOrder = settings.navbarOrder;
    final nameParts = user.displayName?.split(' ') ?? ['?'];
    final firstName = settings.presentationMode
        ? 'János'
        : (nameParts.length > 1 ? nameParts[1] : nameParts[0]);
    final String activeFont =
        settings.fontFamily.isNotEmpty ? settings.fontFamily : 'Figtree';

    TextStyle cleanStyle(TextStyle base) {
      try {
        return GoogleFonts.getFont(activeFont, textStyle: base);
      } catch (_) {
        return base;
      }
    }

    setState(() => _isOpen = true);

    await showGeneralDialog<void>(
      context: navContext,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Dismiss navigation menu',
      barrierColor: Colors.black.withValues(alpha: 0.14),
      transitionDuration: const Duration(milliseconds: 210),
      pageBuilder: (dialogCtx, anim, secondaryAnim) {
        final colorScheme = Theme.of(dialogCtx).colorScheme;
        final isDark = Theme.of(dialogCtx).brightness == Brightness.dark;
        final screenWidth = MediaQuery.of(dialogCtx).size.width;
        final double menuLeft = pillRect.left.clamp(12.0, screenWidth - 252.0);
        final double menuTop = pillRect.bottom + 8.0;

        return Stack(
          children: [
            Positioned(
              left: menuLeft,
              top: menuTop,
              width: 240.0,
              child: Material(
                color: Colors.transparent,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  decoration: BoxDecoration(
                    color: Color.alphaBlend(
                      colorScheme.primary
                          .withValues(alpha: isDark ? 0.08 : 0.05),
                      colorScheme.surfaceContainerHigh,
                    ),
                    borderRadius: BorderRadius.circular(24.0),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black
                            .withValues(alpha: isDark ? 0.36 : 0.14),
                        blurRadius: 24.0,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ...List.generate(navbarOrder.length, (index) {
                        final page = navbarOrder[index];
                        final bool isSelected = page == widget.currentPage;

                        return Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8.0, vertical: 2.0),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16.0),
                            onTap: () {
                              Navigator.of(dialogCtx).pop();
                              navState.onPageSelected(index);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14.0, vertical: 11.0),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? colorScheme.secondaryContainer
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(16.0),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    _iconForPage(page, active: isSelected),
                                    size: 20.0,
                                    color: isSelected
                                        ? colorScheme.onSecondaryContainer
                                        : colorScheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 12.0),
                                  Expanded(
                                    child: Text(
                                      _navTitle(page),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: cleanStyle(
                                        TextStyle(
                                          fontSize: 15.0,
                                          fontWeight: isSelected
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                          color: isSelected
                                              ? colorScheme.onSecondaryContainer
                                              : colorScheme.onSurface,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (isSelected)
                                    Icon(
                                      Icons.check_rounded,
                                      size: 18.0,
                                      color: colorScheme.onSecondaryContainer,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16.0, vertical: 4.0),
                        child: Divider(
                          height: 1.0,
                          thickness: 1.0,
                          color: colorScheme.outlineVariant
                              .withValues(alpha: 0.35),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8.0, vertical: 2.0),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16.0),
                          onTap: () {
                            Navigator.of(dialogCtx).pop();
                            navState.onPageSelected(navbarOrder.length);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14.0, vertical: 10.0),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16.0),
                            ),
                            child: Row(
                              children: [
                                ProfileImage(
                                  name: firstName,
                                  backgroundColor: colorScheme.tertiary,
                                  badge: updateProvider.available,
                                  role: user.role,
                                  profilePictureString: user.picture,
                                  gradeStreak: (user.gradeStreak ?? 0) > 1,
                                  radius: 11.5,
                                ),
                                const SizedBox(width: 12.0),
                                Expanded(
                                  child: Text(
                                    _navTitle('more'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: cleanStyle(
                                      TextStyle(
                                        fontSize: 15.0,
                                        fontWeight: FontWeight.w600,
                                        color: colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.keyboard_arrow_right_rounded,
                                  size: 19.0,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
      transitionBuilder: (dialogCtx, anim, secondaryAnim, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            alignment: Alignment.topLeft,
            scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    ).whenComplete(() {
      if (mounted) setState(() => _isOpen = false);
    });
  }

  void _openMoreDirectly(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final navState = NavigationScreen.of(context);
    if (navState == null) return;
    performHapticFeedback(settings.vibrate);
    MoreMenu.show(navState.context);
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final updateProvider = Provider.of<UpdateProvider>(context);
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final String activeFont =
        settings.fontFamily.isNotEmpty ? settings.fontFamily : 'Figtree';

    TextStyle cleanStyle(TextStyle base) {
      try {
        return GoogleFonts.getFont(activeFont, textStyle: base);
      } catch (_) {
        return base;
      }
    }

    // Material You split-pill tonal fill inside primaryContainer header
    final Color pillBgColor = Color.alphaBlend(
      colorScheme.primary.withValues(alpha: isDark ? 0.25 : 0.14),
      colorScheme.primaryContainer,
    );
    final Color pillFgColor = colorScheme.onPrimaryContainer;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Left segment: [ Icon  Current Page Title ]
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _openDropdown(context),
          onLongPress: () => _openMoreDirectly(context),
          child: Container(
            height: 46.0,
            padding: const EdgeInsets.only(left: 16.0, right: 16.0),
            decoration: BoxDecoration(
              color: pillBgColor,
              borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(23.0),
                right: Radius.circular(6.0),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _iconForPage(widget.currentPage),
                  size: 20.0,
                  color: pillFgColor,
                ),
                const SizedBox(width: 9.0),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 165.0),
                  child: Text(
                    _navTitle(widget.currentPage),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: cleanStyle(
                      TextStyle(
                        fontSize: 18.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: pillFgColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(width: 3.0),

        // Right segment: [ ⌄ ] split dropdown trigger
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _openDropdown(context),
          onLongPress: () => _openMoreDirectly(context),
          child: Container(
            height: 46.0,
            width: 42.0,
            decoration: BoxDecoration(
              color: pillBgColor,
              borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(6.0),
                right: Radius.circular(23.0),
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedRotation(
                  turns: _isOpen ? 0.5 : 0.0,
                  duration: const Duration(milliseconds: 210),
                  curve: Curves.easeOutCubic,
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 22.0,
                    color: pillFgColor,
                  ),
                ),
                if (updateProvider.available)
                  Positioned(
                    top: 11.0,
                    right: 10.0,
                    child: Container(
                      width: 6.5,
                      height: 6.5,
                      decoration: BoxDecoration(
                        color: colorScheme.tertiary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
