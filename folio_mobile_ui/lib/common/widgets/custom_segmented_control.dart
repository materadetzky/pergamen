import 'package:flutter/material.dart';
import 'package:custom_sliding_segmented_control/custom_sliding_segmented_control.dart';
import 'package:folio/theme/colors/colors.dart';
import 'package:folio_mobile_ui/common/liquid_glass/ios_liquid_glass_widgets.dart';

class CustomSegmentedControl extends StatelessWidget {
  final void Function(int)? onChanged;
  final int value;
  final List<Widget> children;
  final int duration;
  final bool showDivider;
  final double height;

  const CustomSegmentedControl({
    super.key,
    this.onChanged,
    required this.value,
    required this.children,
    this.duration = 200,
    this.showDivider = true,
    this.height = 40,
  });

  static String? _extractLabel(Widget w) {
    if (w is Text) return w.data;
    if (w is Tab && w.text != null) return w.text;
    if (w is Padding && w.child != null) return _extractLabel(w.child!);
    if (w is Center && w.child != null) return _extractLabel(w.child!);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (isIosLiquidGlassEnabled(context)) {
      final extracted = children.map(_extractLabel).toList();
      if (extracted.every((e) => e != null && e.isNotEmpty)) {
        return IosLiquidGlassSegmentedControl(
          labels: extracted.cast<String>(),
          selectedIndex: value,
          height: height,
          onChanged: (idx) => onChanged?.call(idx),
        );
      }
    }

    Map<int, Widget> finalChildren = {};

    var i = 0;
    for (var e in children) {
      finalChildren.addAll({i: e});
      i++;
    }

    return CustomSlidingSegmentedControl<int>(
      initialValue: value,
      children: finalChildren,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondary.withValues(alpha: .069),
        borderRadius: BorderRadius.circular(12.0),
      ),
      thumbDecoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(10.0),
        // boxShadow: [
        //   BoxShadow(
        //     color: Colors.black.withValues(alpha: .3),
        //     blurRadius: 4.0,
        //     spreadRadius: 1.0,
        //     offset: const Offset(
        //       0.0,
        //       2.0,
        //     ),
        //   ),
        // ],
      ),
      duration: Duration(milliseconds: duration),
      curve: Curves.easeInOutCubic,
      onValueChanged: onChanged ?? (v) {},
      isStretch: true,
      innerPadding: const EdgeInsets.all(4.0),
      padding: 2.0,
      isShowDivider: showDivider,
      dividerSettings: DividerSettings(
        indent: (height / 4) + 1,
        endIndent: (height / 4) + 1,
        // indent: 0,
        // endIndent: 2,
        // thickness: 2,
        decoration: BoxDecoration(
          color: AppColors.of(context).text.withValues(alpha: 0.2),
        ),
      ),
      height: height,
      customSegmentSettings:
          CustomSegmentSettings(hoverColor: Colors.transparent),
    );
  }
}
