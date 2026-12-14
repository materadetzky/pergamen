import 'package:flutter/material.dart';
import 'package:folio_mobile_ui/screens/navigation/navbar_item.dart';

/// Material 3 Expressive Expanding FAB Speed-Dial Navigation Menu.
class FabNavMenu extends StatefulWidget {
  const FabNavMenu({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    required this.items,
  });

  final int selectedIndex;
  final void Function(int index) onSelected;
  final List<NavItem> items;

  @override
  State<FabNavMenu> createState() => _FabNavMenuState();
}

class _FabNavMenuState extends State<FabNavMenu>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _isOpen = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() {
      _isOpen = !_isOpen;
      if (_isOpen) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    });
  }

  void _close() {
    if (!_isOpen) return;
    setState(() {
      _isOpen = false;
      _controller.reverse();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final double t = CurvedAnimation(
          parent: _controller,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        ).value;

        return Stack(
          alignment: Alignment.bottomRight,
          children: [
            // Dismissible translucent scrim when expanded
            if (t > 0.001)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _close,
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: 0.22 * t),
                  ),
                ),
              ),

            // Stacked pills + circular FAB button in bottom-right
            Positioned(
              right: 20.0,
              bottom: bottomPadding + 16.0,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (t > 0.001) ...[
                    ...List.generate(widget.items.length, (i) {
                      final item = widget.items[i];
                      final bool active = i == widget.selectedIndex;
                      // Stagger bottom-up
                      final int reverseIdx = widget.items.length - 1 - i;
                      final double delay =
                          (reverseIdx * 0.06).clamp(0.0, 0.45);
                      final double itemT =
                          ((t - delay) / (1.0 - delay)).clamp(0.0, 1.0);

                      final Color pillColor = active
                          ? colorScheme.primary
                          : Color.alphaBlend(
                              colorScheme.primary
                                  .withValues(alpha: isDark ? 0.18 : 0.10),
                              colorScheme.secondaryContainer,
                            );
                      final Color fgColor = active
                          ? colorScheme.onPrimary
                          : colorScheme.onSecondaryContainer;

                      return Opacity(
                        opacity: itemT,
                        child: Transform.translate(
                          offset: Offset(0, (1.0 - itemT) * 18.0),
                          child: Transform.scale(
                            scale: 0.88 + (0.12 * itemT),
                            alignment: Alignment.bottomRight,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 10.0),
                              child: GestureDetector(
                                onTap: () {
                                  _close();
                                  widget.onSelected(i);
                                },
                                child: Container(
                                  height: 50.0,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 22.0),
                                  decoration: BoxDecoration(
                                    color: pillColor,
                                    borderRadius: BorderRadius.circular(25.0),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                            alpha: isDark ? 0.30 : 0.10),
                                        blurRadius: 14.0,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconTheme(
                                        data: IconThemeData(
                                          color: fgColor,
                                          size: 20.0,
                                        ),
                                        child:
                                            active ? item.activeIcon : item.icon,
                                      ),
                                      const SizedBox(width: 10.0),
                                      Text(
                                        item.title,
                                        style: TextStyle(
                                          fontSize: 15.0,
                                          fontWeight: active
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                          color: fgColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 4.0),
                  ],

                  // Main Circular Toggle FAB (morphs into X when open)
                  GestureDetector(
                    onTap: _toggle,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      width: 58.0,
                      height: 58.0,
                      decoration: BoxDecoration(
                        color: colorScheme.primary,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black
                                .withValues(alpha: isDark ? 0.35 : 0.16),
                            blurRadius: 18.0,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Center(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          transitionBuilder: (child, anim) => RotationTransition(
                            turns: Tween<double>(begin: 0.75, end: 1.0)
                                .animate(anim),
                            child: ScaleTransition(scale: anim, child: child),
                          ),
                          child: _isOpen
                              ? Icon(
                                  Icons.close_rounded,
                                  key: const ValueKey('close'),
                                  color: colorScheme.onPrimary,
                                  size: 26.0,
                                )
                              : Icon(
                                  Icons.widgets_rounded,
                                  key: const ValueKey('open'),
                                  color: colorScheme.onPrimary,
                                  size: 25.0,
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
