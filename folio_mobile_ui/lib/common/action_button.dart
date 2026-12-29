import 'package:flutter/material.dart';
import 'package:folio_mobile_ui/common/liquid_glass/ios_liquid_glass_widgets.dart';

class ActionButton extends StatelessWidget {
  const ActionButton(
      {super.key, required this.label, this.activeColor, this.onTap});

  final Color? activeColor;
  final void Function()? onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    if (isIosLiquidGlassEnabled(context)) {
      final Color accent =
          activeColor ?? Theme.of(context).colorScheme.primary;
      return Padding(
        padding: const EdgeInsets.only(top: 4.0, bottom: 4.0, right: 4.0),
        child: IosLiquidGlassButton(
          label: label,
          height: 36.0,
          fontSize: 14.0,
          isCapsule: true,
          tintColor: accent,
          foregroundColor: accent,
          onTap: onTap,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6.0, bottom: 6.0, right: 3.0),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6.0),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          height: 32.0,
          decoration: BoxDecoration(
            color: (activeColor ?? Theme.of(context).colorScheme.secondary)
                .withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(6.0),
          ),
          padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 12.0),
          child: Center(
              child: Text(label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 15.0,
                      fontWeight: FontWeight.w600,
                      color: activeColor ??
                          Theme.of(context).colorScheme.secondary))),
        ),
      ),
    );
  }
}
