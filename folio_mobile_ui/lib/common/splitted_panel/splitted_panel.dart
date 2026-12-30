import 'package:folio/models/settings.dart';
import 'package:folio/theme/colors/colors.dart';
import 'package:flutter/material.dart';
import 'package:folio_mobile_ui/common/liquid_glass/ios_liquid_glass_widgets.dart';
import 'package:provider/provider.dart';

class SplittedPanel extends StatelessWidget {
  const SplittedPanel({
    super.key,
    this.children,
    this.title,
    this.padding,
    this.cardPadding,
    this.hasShadow = true,
    this.isSeparated = false,
    this.spacing = 6.0,
    this.isTransparent = false,
    this.hasBorder = false,
  });

  final List<Widget>? children;
  final Widget? title;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? cardPadding;
  final bool hasShadow;
  final bool isSeparated;
  final double spacing;
  final bool isTransparent;
  final bool hasBorder;

  @override
  Widget build(BuildContext context) {
    final bool useGlass =
        !isTransparent && isIosLiquidGlassEnabled(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    double sp = spacing;

    if (isSeparated && spacing == 6.0) {
      sp = 9.0;
    }

    List<Widget> childrenInMyBasement = [];

    if (children != null) {
      var i = 0;

      for (var widget in children!) {
        final double topR = i == 0 ? 22.0 : (isSeparated ? 20.0 : 6.0);
        final double bottomR =
            children!.length == i + 1 ? 22.0 : (isSeparated ? 20.0 : 6.0);

        var w = Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: isTransparent
                ? Colors.transparent
                : (useGlass
                    ? Color.alphaBlend(
                        Colors.white.withValues(alpha: isDark ? 0.06 : 0.45),
                        Theme.of(context)
                            .colorScheme
                            .surface
                            .withValues(alpha: isDark ? 0.72 : 0.80),
                      )
                    : Theme.of(context).colorScheme.surface),
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(topR),
              bottom: Radius.circular(bottomR),
            ),
            border: useGlass
                ? Border.all(
                    color: Colors.white.withValues(alpha: isDark ? 0.16 : 0.82),
                    width: 1.0,
                  )
                : (hasBorder
                    ? Border.all(
                        color: Theme.of(context)
                            .colorScheme
                            .secondary
                            .withValues(alpha: .25),
                        width: 1.0)
                    : null),
          ),
          margin: EdgeInsets.only(top: i == 0 ? 0.0 : sp),
          padding: cardPadding ?? EdgeInsets.zero,
          child: widget,
        );

        childrenInMyBasement.add(w);

        i++;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // title
        if (title != null)
          SplittedPanelTitle(
            title: title!,
            leftPadding: (padding?.horizontal ?? 48.0) / 2,
          ),

        // body
        if (children != null)
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.transparent,
              boxShadow: [
                if (hasShadow &&
                    Provider.of<SettingsProvider>(context, listen: false)
                        .shadowEffect)
                  BoxShadow(
                    offset: const Offset(0, 21),
                    blurRadius: 23.0,
                    color: Theme.of(context).shadowColor,
                  )
              ],
            ),
            padding: padding ??
                const EdgeInsets.only(bottom: 20.0, left: 24.0, right: 24.0),
            child: Column(children: childrenInMyBasement),
          ),
      ],
    );
  }
}

class SplittedPanelTitle extends StatelessWidget {
  const SplittedPanelTitle(
      {super.key, required this.title, this.leftPadding = 24.0});

  final Widget title;
  final double leftPadding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: 14.0 + leftPadding, bottom: 8.0),
      child: DefaultTextStyle(
        style: Theme.of(context).textTheme.titleMedium!.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.of(context).text.withValues(alpha: 0.65)),
        child: title,
      ),
    );
  }
}
