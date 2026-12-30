import 'dart:ui' show ImageFilter;

import 'package:folio/theme/colors/colors.dart';
import 'package:flutter/material.dart';
import 'package:folio_mobile_ui/common/liquid_glass/ios_liquid_glass_widgets.dart';

class RoundedBottomSheet extends StatelessWidget {
  const RoundedBottomSheet({
    super.key,
    this.child,
    this.borderRadius = 28.0,
    this.shrink = true,
    this.showHandle = true,
    this.showCloseButton = true,
    this.backgroundColor,
  });

  final Widget? child;
  final double borderRadius;
  final bool shrink;
  final bool showHandle;
  final bool showCloseButton;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final bool useGlass =
        backgroundColor == null && isIosLiquidGlassEnabled(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final double bottomInset = MediaQuery.of(context).padding.bottom;
    final Color baseBg =
        backgroundColor ?? Theme.of(context).scaffoldBackgroundColor;

    final Widget innerChild = child != null
        ? MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: child!,
          )
        : const SizedBox.shrink();

    final Widget columnBody = Padding(
      padding: EdgeInsets.only(bottom: bottomInset > 0 ? bottomInset * 0.45 : 6.0),
      child: Column(
        mainAxisSize: shrink ? MainAxisSize.min : MainAxisSize.max,
        children: [
          if (showHandle)
            Container(
              width: 42.0,
              height: 4.0,
              margin: const EdgeInsets.only(top: 12.0, bottom: 4.0),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(45.0),
                color: AppColors.of(context).text.withValues(alpha: 0.18),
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

    final BorderRadius sheetRadius = BorderRadius.only(
      topLeft: Radius.circular(borderRadius),
      topRight: Radius.circular(borderRadius),
    );

    if (useGlass) {
      return ClipRRect(
        borderRadius: sheetRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 28.0, sigmaY: 28.0),
          child: Container(
            decoration: BoxDecoration(
              color: baseBg.withValues(alpha: isDark ? 0.84 : 0.88),
              borderRadius: sheetRadius,
              border: Border(
                top: BorderSide(
                  color: Colors.white.withValues(alpha: isDark ? 0.24 : 0.80),
                  width: 1.0,
                ),
              ),
            ),
            child: Stack(
              children: [
                columnBody,
                if (showCloseButton) closeBtn,
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: baseBg,
        borderRadius: sheetRadius,
      ),
      child: Stack(
        children: [
          columnBody,
          if (showCloseButton) closeBtn,
        ],
      ),
    );
  }
}

Future<T?> showRoundedModalBottomSheet<T>(
  BuildContext context, {
  required Widget child,
  bool rootNavigator = true,
  bool showHandle = true,
  Color? backgroundColor,
}) async {
  return await showModalBottomSheet<T>(
    useSafeArea: false,
    context: context,
    backgroundColor: const Color(0x00000000),
    elevation: 0,
    isDismissible: true,
    useRootNavigator: rootNavigator,
    isScrollControlled: true,
    builder: (context) => RoundedBottomSheet(
      backgroundColor: backgroundColor,
      showHandle: showHandle,
      child: child,
    ),
  );
}

PersistentBottomSheetController showRoundedBottomSheet(
  BuildContext context, {
  required Widget child,
}) {
  return showBottomSheet(
    context: context,
    backgroundColor: const Color(0x00000000),
    elevation: 12.0,
    builder: (context) => RoundedBottomSheet(child: child),
  );
}
