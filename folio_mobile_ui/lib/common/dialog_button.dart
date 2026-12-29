import 'package:flutter/material.dart';
import 'package:folio_mobile_ui/common/liquid_glass/ios_liquid_glass_widgets.dart';

class DialogButton extends StatelessWidget {
  const DialogButton({super.key, required this.label, this.onTap});

  final String label;
  final Function()? onTap;

  @override
  Widget build(BuildContext context) {
    if (isIosLiquidGlassEnabled(context)) {
      final accent = Theme.of(context).colorScheme.primary;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3.0, vertical: 2.0),
        child: IosLiquidGlassButton(
          label: label,
          height: 36.0,
          fontSize: 13.5,
          isCapsule: true,
          tintColor: accent,
          foregroundColor: accent,
          onTap: onTap,
        ),
      );
    }
    return RawMaterialButton(
      onPressed: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.secondary,
        ),
      ),
    );
  }
}
