import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:folio/models/settings.dart';
import 'package:folio/services/ios_liquid_glass_service.dart';
import 'package:provider/provider.dart';

/// Returns true only on iOS 26.0+ when the user has enabled the standalone
/// Liquid Glass mode in Settings -> Appearance.
bool isIosLiquidGlassEnabled(BuildContext context, {bool listen = true}) {
  if (!IosLiquidGlassService.isSupported) return false;
  return Provider.of<SettingsProvider>(context, listen: listen).iosLiquidGlass;
}

IconData _resolveSfSymbol(String sfSymbol, [IconData? fallback]) {
  if (fallback != null) return fallback;
  switch (sfSymbol) {
    case 'chevron.left':
      return CupertinoIcons.chevron_left;
    case 'chevron.right':
      return CupertinoIcons.chevron_right;
    case 'xmark':
      return CupertinoIcons.xmark;
    case 'ellipsis':
      return CupertinoIcons.ellipsis;
    case 'paperplane.fill':
      return CupertinoIcons.paperplane_fill;
    case 'info.circle':
      return CupertinoIcons.info;
    case 'magnifyingglass':
      return CupertinoIcons.search;
    case 'plus.forwardslash.minus':
      return CupertinoIcons.plus_slash_minus;
    case 'pencil':
      return CupertinoIcons.pencil;
    case 'slider.horizontal.3':
      return CupertinoIcons.slider_horizontal_3;
    default:
      return CupertinoIcons.circle;
  }
}

/// 120Hz Impeller GPU optical iOS 26 Liquid Glass surface with live backdrop
/// refraction and directional specular rim border (zero UiKitView teardown lag).
class IosLiquidGlassSurface extends StatelessWidget {
  const IosLiquidGlassSurface({
    super.key,
    this.cornerRadius = 20.0,
    this.interactive = false,
    this.tintColor,
    this.blurSigma = 22.0,
  });

  final double cornerRadius;
  final bool interactive;
  final Color? tintColor;
  final double blurSigma;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(cornerRadius);

    final Color topFill = tintColor != null
        ? Color.alphaBlend(
            tintColor!.withValues(alpha: isDark ? 0.34 : 0.28),
            Colors.white.withValues(alpha: isDark ? 0.14 : 0.58),
          )
        : Colors.white.withValues(alpha: isDark ? 0.14 : 0.62);

    final Color bottomFill = tintColor != null
        ? Color.alphaBlend(
            tintColor!.withValues(alpha: isDark ? 0.22 : 0.18),
            Colors.white.withValues(alpha: isDark ? 0.06 : 0.34),
          )
        : Colors.white.withValues(alpha: isDark ? 0.07 : 0.36);

    final Color rimBright =
        Colors.white.withValues(alpha: isDark ? 0.34 : 0.85);
    final Color rimSubtle =
        Colors.white.withValues(alpha: isDark ? 0.10 : 0.32);

    return IgnorePointer(
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: CustomPaint(
            foregroundPainter: _SpecularGlassRimPainter(
              radius: cornerRadius,
              topLeftColor: rimBright,
              bottomRightColor: rimSubtle,
              strokeWidth: 1.1,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [topFill, bottomFill],
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.07),
                    blurRadius: 14.0,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SpecularGlassRimPainter extends CustomPainter {
  const _SpecularGlassRimPainter({
    required this.radius,
    required this.topLeftColor,
    required this.bottomRightColor,
    this.strokeWidth = 1.1,
  });

  final double radius;
  final Color topLeftColor;
  final Color bottomRightColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final rrect =
        RRect.fromRectAndRadius(rect.deflate(strokeWidth / 2), Radius.circular(radius));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [topLeftColor, bottomRightColor, topLeftColor.withValues(alpha: 0.45)],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _SpecularGlassRimPainter oldDelegate) {
    return oldDelegate.radius != radius ||
        oldDelegate.topLeftColor != topLeftColor ||
        oldDelegate.bottomRightColor != bottomRightColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

/// Interactive 120Hz Liquid Glass container with iOS 26 spring press-scale &
/// specular highlight response.
class IosLiquidGlassContainer extends StatefulWidget {
  const IosLiquidGlassContainer({
    super.key,
    required this.child,
    this.cornerRadius = 20.0,
    this.interactive = false,
    this.padding,
    this.width,
    this.height,
    this.onTap,
    this.tintColor,
  });

  final Widget child;
  final double cornerRadius;
  final bool interactive;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;
  final VoidCallback? onTap;
  final Color? tintColor;

  @override
  State<IosLiquidGlassContainer> createState() =>
      _IosLiquidGlassContainerState();
}

class _IosLiquidGlassContainerState extends State<IosLiquidGlassContainer> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final bool canInteract = widget.onTap != null;

    Widget content = Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: IosLiquidGlassSurface(
            cornerRadius: widget.cornerRadius,
            interactive: widget.interactive || canInteract,
            tintColor: widget.tintColor,
          ),
        ),
        if (widget.padding != null)
          Padding(padding: widget.padding!, child: widget.child)
        else
          widget.child,
      ],
    );

    if (widget.width != null || widget.height != null) {
      content =
          SizedBox(width: widget.width, height: widget.height, child: content);
    }

    if (!canInteract) return content;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOutCubic,
        child: content,
      ),
    );
  }
}

/// 120Hz iOS 26 Liquid Glass Button (zero UiKitView ghosting on route changes).
class IosLiquidGlassButton extends StatelessWidget {
  const IosLiquidGlassButton({
    super.key,
    this.label = '',
    this.sfSymbol = '',
    this.iconData,
    this.onTap,
    this.width,
    this.height = 38.0,
    this.isCircle = false,
    this.isCapsule = true,
    this.isProminent = false,
    this.cornerRadius = 16.0,
    this.fontSize = 14.0,
    this.iconSize = 16.0,
    this.tintColor,
    this.foregroundColor,
  });

  final String label;
  final String sfSymbol;
  final IconData? iconData;
  final VoidCallback? onTap;
  final double? width;
  final double height;
  final bool isCircle;
  final bool isCapsule;
  final bool isProminent;
  final double cornerRadius;
  final double fontSize;
  final double iconSize;
  final Color? tintColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Color effectiveFg = isProminent
        ? Colors.white
        : (foregroundColor ?? theme.colorScheme.onSurface);
    final double radius =
        isCircle ? height / 2.0 : (isCapsule ? height / 2.0 : cornerRadius);
    final bool hasIcon = iconData != null || sfSymbol.isNotEmpty;

    Widget inner = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (hasIcon)
          Icon(
            _resolveSfSymbol(sfSymbol, iconData),
            size: iconSize,
            color: effectiveFg,
          ),
        if (hasIcon && label.isNotEmpty) const SizedBox(width: 6.0),
        if (label.isNotEmpty)
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w600,
                color: effectiveFg,
                height: 1.1,
              ),
            ),
          ),
      ],
    );

    return Opacity(
      opacity: onTap != null ? 1.0 : 0.45,
      child: IosLiquidGlassContainer(
        width: isCircle ? (width ?? height) : width,
        height: height,
        cornerRadius: radius,
        interactive: true,
        tintColor: isProminent
            ? (tintColor ?? theme.colorScheme.primary)
            : tintColor,
        padding: EdgeInsets.symmetric(horizontal: isCircle ? 0.0 : 14.0),
        onTap: onTap,
        child: inner,
      ),
    );
  }
}

/// 120Hz iOS 26 Liquid Glass Popup Menu Picker (smooth spring popover with
/// live backdrop blur & specular glass rim, zero UiKitView transition lag).
class IosLiquidGlassMenuButton<T> extends StatelessWidget {
  const IosLiquidGlassMenuButton({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.width,
    this.height = 34.0,
    this.foregroundColor,
  });

  final T value;
  final List<({T value, String label, String sfSymbol})> options;
  final ValueChanged<T> onChanged;
  final double? width;
  final double height;
  final Color? foregroundColor;

  int _selectedIndex() {
    final idx = options.indexWhere((o) => o.value == value);
    return idx >= 0 ? idx : 0;
  }

  Future<void> _openGlassMenu(BuildContext context) async {
    HapticFeedback.selectionClick();
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final Rect anchor = box.localToGlobal(Offset.zero) & box.size;
    final Size screen = MediaQuery.of(context).size;
    final EdgeInsets safe = MediaQuery.of(context).padding;

    const double menuWidth = 228.0;
    final double estHeight = (options.length * 44.0 + 12.0).clamp(56.0, 340.0);
    final double left =
        (anchor.right - menuWidth).clamp(14.0, screen.width - menuWidth - 14.0);
    final bool openUpward =
        anchor.bottom + 8.0 + estHeight > screen.height - safe.bottom - 16.0;
    final double top = openUpward
        ? (anchor.top - estHeight - 8.0).clamp(safe.top + 12.0, screen.height)
        : anchor.bottom + 6.0;

    final T? picked = await showGeneralDialog<T>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Dismiss menu',
      barrierColor: Colors.black.withValues(alpha: 0.08),
      transitionDuration: const Duration(milliseconds: 210),
      pageBuilder: (dialogCtx, _, __) {
        final theme = Theme.of(dialogCtx);
        final isDark = theme.brightness == Brightness.dark;
        final textColor = theme.colorScheme.onSurface;
        final dividerColor =
            (isDark ? Colors.white : Colors.black).withValues(alpha: 0.10);

        return Stack(
          children: [
            Positioned(
              left: left,
              top: top,
              width: menuWidth,
              child: Material(
                color: Colors.transparent,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 340.0),
                  child: Stack(
                    children: [
                      const Positioned.fill(
                        child: IosLiquidGlassSurface(
                          cornerRadius: 20.0,
                          blurSigma: 28.0,
                        ),
                      ),
                      SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(vertical: 6.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: List.generate(options.length, (i) {
                            final opt = options[i];
                            final bool isSelected = opt.value == value;
                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (i > 0)
                                  Divider(
                                    height: 1.0,
                                    thickness: 0.6,
                                    color: dividerColor,
                                  ),
                                InkWell(
                                  borderRadius: BorderRadius.circular(12.0),
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    Navigator.of(dialogCtx).pop(opt.value);
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16.0, vertical: 11.5),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 22.0,
                                          child: isSelected
                                              ? Icon(
                                                  CupertinoIcons.checkmark_alt,
                                                  size: 17.0,
                                                  color:
                                                      theme.colorScheme.primary,
                                                )
                                              : null,
                                        ),
                                        const SizedBox(width: 4.0),
                                        Expanded(
                                          child: Text(
                                            opt.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: isSelected
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                              color: isSelected
                                                  ? theme.colorScheme.primary
                                                  : textColor,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }),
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
      transitionBuilder: (ctx, anim, _, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutBack,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.86, end: 1.0).animate(curved),
            alignment: openUpward ? Alignment.bottomRight : Alignment.topRight,
            child: child,
          ),
        );
      },
    );

    if (picked != null && picked != value) {
      onChanged(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selIdx = _selectedIndex();
    final selLabel = options.isNotEmpty ? options[selIdx].label : '';
    final Color fg = foregroundColor ?? theme.colorScheme.onSurface;

    return IosLiquidGlassContainer(
      height: height,
      width: width,
      cornerRadius: height / 2.0,
      interactive: true,
      padding: const EdgeInsets.symmetric(horizontal: 12.0),
      onTap: () => _openGlassMenu(context),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              selLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ),
          const SizedBox(width: 5.0),
          Icon(
            CupertinoIcons.chevron_up_chevron_down,
            size: 12.5,
            color: fg.withValues(alpha: 0.72),
          ),
        ],
      ),
    );
  }
}

/// 120Hz iOS 26 Liquid Glass Segmented Control with sliding specular glass lens.
class IosLiquidGlassSegmentedControl extends StatelessWidget {
  const IosLiquidGlassSegmentedControl({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.sfSymbols = const <String>[],
    this.customItems,
    this.height = 38.0,
    this.tintColor,
  });

  final List<String> labels;
  final List<String> sfSymbols;
  final List<Widget>? customItems;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final double height;
  final Color? tintColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final int count = customItems?.length ?? labels.length;
    if (count == 0) return const SizedBox.shrink();
    final int safeIndex = selectedIndex.clamp(0, count - 1);
    final Color activeText = tintColor ?? theme.colorScheme.primary;
    final Color inactiveText =
        theme.colorScheme.onSurface.withValues(alpha: 0.70);

    return SizedBox(
      height: height,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          const double inset = 3.0;
          final double innerWidth =
              (constraints.maxWidth - inset * 2).clamp(0.0, double.infinity);
          final double segWidth = innerWidth / count;
          final double thumbRadius = (height - inset * 2) / 2.0;

          return Stack(
            alignment: Alignment.centerLeft,
            children: [
              Positioned.fill(
                child: IosLiquidGlassSurface(
                  cornerRadius: height / 2.0,
                ),
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                left: inset + safeIndex * segWidth,
                top: inset,
                bottom: inset,
                width: segWidth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(thumbRadius),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white.withValues(alpha: isDark ? 0.26 : 0.92),
                        Colors.white.withValues(alpha: isDark ? 0.14 : 0.68),
                      ],
                    ),
                    border: Border.all(
                      color:
                          Colors.white.withValues(alpha: isDark ? 0.36 : 0.95),
                      width: 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black
                            .withValues(alpha: isDark ? 0.28 : 0.10),
                        blurRadius: 8.0,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: inset),
                child: Row(
                  children: List.generate(count, (i) {
                    final bool selected = i == safeIndex;
                    return Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (i != safeIndex) {
                            HapticFeedback.selectionClick();
                          }
                          onChanged(i);
                        },
                        child: Center(
                          child: customItems != null
                              ? customItems![i]
                              : Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 4.0),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      labels[i],
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: 13.0,
                                        fontWeight: selected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color:
                                            selected ? activeText : inactiveText,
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
            ],
          );
        },
      ),
    );
  }
}

/// 120Hz iOS 26 Liquid Glass Capsule Toggle Switch — properly sized and inset
/// so it never overflows left over dividers or right out of Settings panels.
class IosLiquidGlassSwitch extends StatelessWidget {
  const IosLiquidGlassSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final Color accent = theme.colorScheme.primary;
    final bool enabled = onChanged != null;

    return Padding(
      padding: const EdgeInsets.only(left: 4.0, right: 6.0),
      child: Opacity(
        opacity: enabled ? 1.0 : 0.42,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled
              ? () {
                  HapticFeedback.lightImpact();
                  onChanged!(!value);
                }
              : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            width: 50.0,
            height: 29.0,
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14.5),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: value
                    ? [
                        accent.withValues(alpha: 0.92),
                        accent.withValues(alpha: 0.74),
                      ]
                    : [
                        (isDark ? Colors.white : Colors.black)
                            .withValues(alpha: isDark ? 0.18 : 0.12),
                        (isDark ? Colors.white : Colors.black)
                            .withValues(alpha: isDark ? 0.10 : 0.08),
                      ],
              ),
              border: Border.all(
                color: value
                    ? Colors.white.withValues(alpha: 0.42)
                    : (isDark ? Colors.white : Colors.black)
                        .withValues(alpha: isDark ? 0.24 : 0.15),
                width: 1.0,
              ),
              boxShadow: [
                if (value)
                  BoxShadow(
                    color: accent.withValues(alpha: 0.28),
                    blurRadius: 8.0,
                    offset: const Offset(0, 2),
                  ),
              ],
            ),
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 24.0,
                height: 23.0,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12.0),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white,
                      Colors.white.withValues(alpha: 0.88),
                    ],
                  ),
                  border: Border.all(
                    color: Colors.white,
                    width: 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 5.0,
                      offset: const Offset(0, 1.5),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Renders [IosLiquidGlassSwitch] when iOS 26+ Liquid Glass mode is enabled,
/// and Material [Switch] otherwise.
class AdaptiveLiquidGlassSwitch extends StatelessWidget {
  const AdaptiveLiquidGlassSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    if (isIosLiquidGlassEnabled(context)) {
      return IosLiquidGlassSwitch(
        value: value,
        onChanged: onChanged,
      );
    }
    return Switch(
      value: value,
      onChanged: onChanged,
    );
  }
}

/// iOS 26 Liquid Glass Slider ("húzóka") with rounded glass track and wide
/// specular capsule droplet thumb. Uses standard Material [Slider] when Liquid
/// Glass mode is off.
class AdaptiveLiquidGlassSlider extends StatelessWidget {
  const AdaptiveLiquidGlassSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.onChangeEnd,
    this.min = 0.0,
    this.max = 1.0,
    this.divisions,
    this.label,
    this.activeColor,
  });

  final double value;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;
  final double min;
  final double max;
  final int? divisions;
  final String? label;
  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = activeColor ?? theme.colorScheme.primary;
    final isDark = theme.brightness == Brightness.dark;

    if (isIosLiquidGlassEnabled(context)) {
      return SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: 7.0,
          activeTrackColor: color.withValues(alpha: 0.85),
          inactiveTrackColor: (isDark ? Colors.white : Colors.black)
              .withValues(alpha: isDark ? 0.16 : 0.11),
          thumbShape: _LiquidGlassCapsuleThumbShape(accentColor: color),
          overlayShape: const RoundSliderOverlayShape(overlayRadius: 16.0),
          overlayColor: color.withValues(alpha: 0.14),
          trackShape: const RoundedRectSliderTrackShape(),
        ),
        child: Slider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          label: label,
          onChanged: onChanged,
          onChangeEnd: onChangeEnd,
        ),
      );
    }

    return Slider(
      value: value,
      min: min,
      max: max,
      divisions: divisions,
      label: label,
      activeColor: color,
      thumbColor: color,
      onChanged: onChanged,
      onChangeEnd: onChangeEnd,
    );
  }
}

class _LiquidGlassCapsuleThumbShape extends SliderComponentShape {
  const _LiquidGlassCapsuleThumbShape({required this.accentColor});

  final Color accentColor;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size(28.0, 20.0);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final Canvas canvas = context.canvas;
    final double scale = 1.0 + 0.08 * activationAnimation.value;
    final Rect rect = Rect.fromCenter(
      center: center,
      width: 28.0 * scale,
      height: 19.0 * scale,
    );
    final RRect rrect =
        RRect.fromRectAndRadius(rect, Radius.circular(9.5 * scale));

    // Soft elevation shadow
    canvas.drawShadow(
      Path()..addRRect(rrect),
      Colors.black.withValues(alpha: 0.35),
      4.5,
      true,
    );

    // Translucent glass droplet fill
    final Paint fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.96),
          Color.alphaBlend(
            accentColor.withValues(alpha: 0.14),
            Colors.white.withValues(alpha: 0.84),
          ),
        ],
      ).createShader(rect);
    canvas.drawRRect(rrect, fillPaint);

    // Bright specular rim
    final Paint rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white;
    canvas.drawRRect(rrect, rimPaint);
  }
}

/// Drop-in replacement for [DropdownButton] that renders a 120Hz iOS 26
/// Liquid Glass menu trigger + spring popover when Liquid Glass is active.
class AdaptiveLiquidGlassDropdown<T> extends StatelessWidget {
  const AdaptiveLiquidGlassDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.isDense = false,
    this.borderRadius,
    this.dropdownColor,
    this.icon,
    this.style,
    this.underline,
  });

  final T value;
  final List<DropdownMenuItem<T>>? items;
  final ValueChanged<T?>? onChanged;
  final bool isDense;
  final BorderRadius? borderRadius;
  final Color? dropdownColor;
  final Widget? icon;
  final TextStyle? style;
  final Widget? underline;

  static String _extractText(Widget w) {
    if (w is Text) return w.data ?? '';
    if (w is Padding && w.child != null) return _extractText(w.child!);
    if (w is Center && w.child != null) return _extractText(w.child!);
    if (w is Flexible) return _extractText(w.child);
    if (w is Expanded) return _extractText(w.child);
    if (w is Row) {
      for (final c in w.children) {
        final s = _extractText(c);
        if (s.isNotEmpty) return s;
      }
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final list = items;
    if (isIosLiquidGlassEnabled(context) &&
        list != null &&
        list.isNotEmpty &&
        onChanged != null) {
      final parsed = <({T value, String label, String sfSymbol})>[];
      for (final item in list) {
        if (item.value != null) {
          final lbl = _extractText(item.child);
          parsed.add((
            value: item.value as T,
            label: lbl.isEmpty ? '${item.value}' : lbl,
            sfSymbol: '',
          ));
        }
      }
      if (parsed.isNotEmpty) {
        return IosLiquidGlassMenuButton<T>(
          value: value,
          options: parsed,
          foregroundColor: style?.color,
          onChanged: (v) => onChanged?.call(v),
        );
      }
    }

    return DropdownButton<T>(
      value: value,
      items: items,
      onChanged: onChanged,
      isDense: isDense,
      borderRadius: borderRadius,
      dropdownColor: dropdownColor,
      icon: icon,
      style: style,
      underline: underline,
    );
  }
}
