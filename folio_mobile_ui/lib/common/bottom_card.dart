import 'dart:ui' show ImageFilter;

import 'package:folio/theme/colors/colors.dart';
import 'package:flutter/material.dart';
import 'package:folio_mobile_ui/common/liquid_glass/ios_liquid_glass_widgets.dart';

class BottomCard extends StatelessWidget {
  const BottomCard({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final bool useGlass = isIosLiquidGlassEnabled(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final double bottomInset = MediaQuery.of(context).padding.bottom;
    final Color baseBg = Theme.of(context).scaffoldBackgroundColor;

    final Widget innerChild = child != null
        ? MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: child!,
          )
        : const SizedBox.shrink();

    final Widget content = Padding(
      padding:
          EdgeInsets.only(bottom: bottomInset > 0 ? bottomInset * 0.45 : 8.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 42.0,
            height: 4.0,
            margin: const EdgeInsets.only(top: 12.0, bottom: 4.0),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(45.0),
              color: AppColors.of(context).text.withValues(alpha: 0.16),
            ),
          ),
          innerChild,
        ],
      ),
    );

    final Widget closeBtn = Positioned(
      top: 12.0,
      right: 14.0,
      child: useGlass
          ? IosLiquidGlassButton(
              sfSymbol: 'xmark',
              isCircle: true,
              height: 32.0,
              iconSize: 13.0,
              onTap: () => Navigator.of(context).maybePop(),
            )
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).maybePop(),
              child: Container(
                width: 32.0,
                height: 32.0,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.of(context).text.withValues(alpha: 0.10),
                ),
                child: Icon(
                  Icons.close_rounded,
                  size: 17.0,
                  color: AppColors.of(context).text.withValues(alpha: 0.75),
                ),
              ),
            ),
    );

    const BorderRadius radius = BorderRadius.vertical(
      top: Radius.circular(28.0),
    );

    if (useGlass) {
      return ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 28.0, sigmaY: 28.0),
          child: Container(
            decoration: BoxDecoration(
              color: baseBg.withValues(alpha: isDark ? 0.84 : 0.88),
              borderRadius: radius,
              border: Border(
                top: BorderSide(
                  color: Colors.white.withValues(alpha: isDark ? 0.24 : 0.80),
                  width: 1.0,
                ),
              ),
            ),
            child: Stack(
              children: [
                content,
                closeBtn,
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: baseBg,
        borderRadius: radius,
      ),
      child: Stack(
        children: [
          content,
          closeBtn,
        ],
      ),
    );
  }
}

Future<void> showBottomCard({
  required BuildContext context,
  Widget? child,
  bool rootNavigator = true,
}) async =>
    await showModalBottomSheet(
        backgroundColor: const Color(0x00000000),
        useRootNavigator: rootNavigator,
        elevation: 0,
        isDismissible: true,
        isScrollControlled: true,
        context: context,
        builder: (context) => BottomCard(child: child));
