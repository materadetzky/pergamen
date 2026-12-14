import 'package:flutter/material.dart';
import 'package:folio_mobile_ui/screens/navigation/navbar_item.dart';

class Navbar extends StatelessWidget {
  const Navbar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    required this.items,
    this.style = 'floating',
  });

  final int selectedIndex;
  final void Function(int index) onSelected;
  final List<NavItem> items;
  final String style;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final Color pillBgColor = Color.alphaBlend(
      colorScheme.primary.withValues(alpha: isDark ? 0.08 : 0.06),
      colorScheme.surfaceContainerHigh,
    );

    // ── 1. Non-floating (Docked) Flush Bottom Navigation Bar ──────────────
    if (style == 'docked') {
      return ColoredBox(
        color: pillBgColor,
        child: SafeArea(
          top: false,
          left: false,
          right: false,
          child: SizedBox(
            height: 64.0,
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: List.generate(
                  items.length,
                  (index) => Expanded(
                    child: NavbarItem(
                      item: items[index],
                      active: index == selectedIndex,
                      onTap: () => onSelected(index),
                      itemsCount: items.length,
                      docked: true,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    // ── 2. M3 Expressive Connected Button Group (Image 3) ─────────────────
    if (style == 'connected') {
      final Color unselectedSegmentColor = Color.alphaBlend(
        colorScheme.primary.withValues(alpha: isDark ? 0.14 : 0.09),
        colorScheme.surfaceContainerHigh,
      );

      return SafeArea(
        top: false,
        left: false,
        right: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16.0, 4.0, 16.0, 14.0),
          child: SizedBox(
            height: 56.0,
            child: Row(
              children: List.generate(items.length, (index) {
                final bool active = index == selectedIndex;
                final bool isFirst = index == 0;
                final bool isLast = index == items.length - 1;
                final item = items[index];
                final bool showLabelOnInactive = items.length <= 4;

                final BorderRadius segmentRadius = active
                    ? BorderRadius.circular(28.0)
                    : BorderRadius.horizontal(
                        left: Radius.circular(isFirst ? 26.0 : 6.0),
                        right: Radius.circular(isLast ? 26.0 : 6.0),
                      );

                return Expanded(
                  flex: active ? 16 : (showLabelOnInactive ? 12 : 9),
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: isFirst ? 0.0 : 1.5,
                      right: isLast ? 0.0 : 1.5,
                    ),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelected(index),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        height: 54.0,
                        padding: const EdgeInsets.symmetric(horizontal: 10.0),
                        decoration: BoxDecoration(
                          color: active
                              ? colorScheme.primary
                              : unselectedSegmentColor,
                          borderRadius: segmentRadius,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black
                                  .withValues(alpha: isDark ? 0.24 : 0.07),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconTheme(
                              data: IconThemeData(
                                color: active
                                    ? colorScheme.onPrimary
                                    : colorScheme.onSurfaceVariant,
                                size: 20.0,
                              ),
                              child: active ? item.activeIcon : item.icon,
                            ),
                            if (active || showLabelOnInactive) ...[
                              const SizedBox(width: 6.0),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    item.title,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 13.0,
                                      fontWeight: active
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: active
                                          ? colorScheme.onPrimary
                                          : colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      );
    }

    // ── 3. M3 Expressive Morphing Pill Toolbar (Image 4) ──────────────────
    if (style == 'morphing') {
      final Color circleColor = Color.alphaBlend(
        colorScheme.primary.withValues(alpha: isDark ? 0.16 : 0.10),
        colorScheme.secondaryContainer.withValues(alpha: isDark ? 0.55 : 0.70),
      );

      return SafeArea(
        top: false,
        left: false,
        right: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20.0, 4.0, 20.0, 14.0),
          child: Container(
            height: 62.0,
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0),
            decoration: BoxDecoration(
              color: pillBgColor,
              borderRadius: BorderRadius.circular(31.0),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.08),
                  blurRadius: 20,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: List.generate(items.length, (index) {
                final bool active = index == selectedIndex;
                final item = items[index];

                return Expanded(
                  flex: active ? 22 : 10,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3.0),
                    child: Tooltip(
                      message: item.title,
                      waitDuration: const Duration(milliseconds: 500),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onSelected(index),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                          height: 46.0,
                          decoration: BoxDecoration(
                            color: active ? colorScheme.primary : circleColor,
                            borderRadius: BorderRadius.circular(23.0),
                          ),
                          child: Center(
                            child: IconTheme(
                              data: IconThemeData(
                                color: active
                                    ? colorScheme.onPrimary
                                    : colorScheme.onSecondaryContainer,
                                size: 22.0,
                              ),
                              child: active ? item.activeIcon : item.icon,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      );
    }

    // ── 4. Default Floating Pill + Separate Squircle Action Button ─────────
    final bool hasActionItem = items.length > 1;
    final List<NavItem> mainItems =
        hasActionItem ? items.sublist(0, items.length - 1) : items;
    final NavItem? actionItem = hasActionItem ? items.last : null;
    final int actionIndex = items.length - 1;

    final Color actionBgColor = Color.alphaBlend(
      colorScheme.tertiary.withValues(alpha: isDark ? 0.28 : 0.22),
      colorScheme.surfaceContainerHigh,
    );

    return SafeArea(
      top: false,
      left: false,
      right: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20.0, 4.0, 20.0, 14.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Main Material You Floating Pill Toolbar
            Expanded(
              child: Container(
                height: 62.0,
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                decoration: BoxDecoration(
                  color: pillBgColor,
                  borderRadius: BorderRadius.circular(31.0),
                  boxShadow: [
                    BoxShadow(
                      color:
                          Colors.black.withValues(alpha: isDark ? 0.28 : 0.08),
                      blurRadius: 20,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(
                    mainItems.length,
                    (index) => Expanded(
                      child: NavbarItem(
                        item: mainItems[index],
                        active: index == selectedIndex,
                        onTap: () => onSelected(index),
                        itemsCount: mainItems.length,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Separate Material You Squircle Action Button
            if (actionItem != null) ...[
              const SizedBox(width: 10.0),
              Tooltip(
                message: actionItem.title,
                waitDuration: const Duration(milliseconds: 500),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSelected(actionIndex),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutCubic,
                    width: 56.0,
                    height: 56.0,
                    decoration: BoxDecoration(
                      color: actionBgColor,
                      borderRadius: BorderRadius.circular(20.0),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black
                              .withValues(alpha: isDark ? 0.25 : 0.07),
                          blurRadius: 18,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Center(
                      child: IconTheme(
                        data: IconThemeData(
                          color: colorScheme.onTertiaryContainer,
                          size: 24.0,
                        ),
                        child: actionItem.icon,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
