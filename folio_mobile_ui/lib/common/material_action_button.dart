import 'package:folio/theme/colors/colors.dart';
import 'package:folio/utils/color.dart';
import 'package:flutter/material.dart';
import 'package:folio_mobile_ui/common/liquid_glass/ios_liquid_glass_widgets.dart';

class MaterialActionButton extends StatelessWidget {
  const MaterialActionButton({
    super.key,
    required this.child,
    this.onPressed,
    this.backgroundColor,
  });

  final Widget child;
  final Function()? onPressed;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    if (isIosLiquidGlassEnabled(context)) {
      return IosLiquidGlassContainer(
        cornerRadius: 22.0,
        interactive: true,
        height: 40.0,
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        onTap: onPressed,
        child: DefaultTextStyle(
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
          child: child,
        ),
      );
    }
    return RawMaterialButton(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      shape: const StadiumBorder(),
      fillColor:
          backgroundColor ?? AppColors.of(context).text.withValues(alpha: .15),
      elevation: 0,
      highlightElevation: 0,
      onPressed: onPressed,
      child: DefaultTextStyle(
        style: Theme.of(context).textTheme.bodyMedium!.copyWith(
              fontWeight: FontWeight.w600,
              color: backgroundColor != null
                  ? ColorUtils.foregroundColor(backgroundColor!)
                  : null,
            ),
        child: child,
      ),
    );
  }
}
