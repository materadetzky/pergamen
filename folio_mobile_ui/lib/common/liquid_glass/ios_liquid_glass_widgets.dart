import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:folio/models/settings.dart';
import 'package:folio/services/ios_liquid_glass_service.dart';
import 'package:provider/provider.dart';

/// Returns true ONLY on iPhones/iPads running iOS 26.0+ when the user has
/// enabled standalone Liquid Glass mode in Settings -> Appearance.
/// Always false on Android and iOS <= 18.
bool isIosLiquidGlassEnabled(BuildContext context, {bool listen = true}) {
  if (!Platform.isIOS || !IosLiquidGlassService.isSupported) return false;
  return Provider.of<SettingsProvider>(context, listen: listen).iosLiquidGlass;
}

String _inferSfSymbol(String sfSymbol, IconData? iconData) {
  if (sfSymbol.isNotEmpty) return sfSymbol;
  if (iconData == null) return '';
  final int code = iconData.codePoint;
  if (code == Icons.arrow_back_ios_new_rounded.codePoint ||
      code == Icons.arrow_back_ios_rounded.codePoint ||
      code == Icons.arrow_back_rounded.codePoint ||
      code == Icons.chevron_left_rounded.codePoint) {
    return 'chevron.left';
  }
  if (code == Icons.chevron_right_rounded.codePoint ||
      code == Icons.arrow_forward_ios_rounded.codePoint) {
    return 'chevron.right';
  }
  if (code == Icons.close_rounded.codePoint ||
      code == Icons.close.codePoint ||
      code == Icons.clear_rounded.codePoint) {
    return 'xmark';
  }
  if (code == Icons.more_horiz_rounded.codePoint ||
      code == Icons.more_vert_rounded.codePoint) {
    return 'ellipsis';
  }
  if (code == Icons.add_rounded.codePoint || code == Icons.add.codePoint) {
    return 'plus';
  }
  if (code == Icons.edit_rounded.codePoint || code == Icons.edit.codePoint) {
    return 'pencil';
  }
  if (code == Icons.send_rounded.codePoint) {
    return 'paperplane.fill';
  }
  if (code == Icons.search_rounded.codePoint) {
    return 'magnifyingglass';
  }
  if (code == Icons.calculate_outlined.codePoint ||
      code == Icons.calculate_rounded.codePoint) {
    return 'plus.forwardslash.minus';
  }
  if (code == Icons.tune_rounded.codePoint) {
    return 'slider.horizontal.3';
  }
  if (code == Icons.info_outline_rounded.codePoint ||
      code == Icons.info_rounded.codePoint) {
    return 'info.circle';
  }
  return 'circle';
}

double _measureSingleLineTextWidth(
  BuildContext context,
  String text, {
  double fontSize = 14.0,
  FontWeight fontWeight = FontWeight.w600,
}) {
  if (text.isEmpty) return 0.0;
  final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(fontSize: fontSize, fontWeight: fontWeight),
    ),
    maxLines: 1,
    textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
    textScaler: scaler,
  )..layout();
  return painter.width;
}

/// Mounts a native `UiKitView` after any active route slide-in transition
/// completes, and lazily within viewport bounds (`[-120, screenHeight + 120]`)
/// when inside a long vertical [Scrollable] (e.g. SettingsScreen with 35+
/// controls). During the ~300ms route push animation, renders a lightweight
/// static geometry-matched [placeholder] so zero `UIHostingController`s spawn
/// mid-transition — eliminating route-push frame drops and flashes completely.
class _ViewportAwareUiKitHost extends StatefulWidget {
  const _ViewportAwareUiKitHost({
    required this.viewType,
    required this.creationParams,
    required this.onPlatformViewCreated,
    this.gestureRecognizers,
    this.eager = false,
    this.placeholder,
  });

  final String viewType;
  final Map<String, dynamic> creationParams;
  final PlatformViewCreatedCallback onPlatformViewCreated;
  final Set<Factory<OneSequenceGestureRecognizer>>? gestureRecognizers;
  final bool eager;
  final Widget? placeholder;

  @override
  State<_ViewportAwareUiKitHost> createState() =>
      _ViewportAwareUiKitHostState();
}

class _ViewportAwareUiKitHostState extends State<_ViewportAwareUiKitHost> {
  ScrollPosition? _scrollPosition;
  Animation<double>? _routeAnimation;
  bool _mountedNative = false;
  bool _checkScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_mountedNative) return;

    final anim = ModalRoute.of(context)?.animation;
    if (anim != null && anim.status != AnimationStatus.completed) {
      if (_routeAnimation != anim) {
        _routeAnimation?.removeStatusListener(_onRouteStatusChanged);
        _routeAnimation = anim;
        _routeAnimation!.addStatusListener(_onRouteStatusChanged);
      }
      return;
    }

    _detachRouteListener();
    _activateViewportOrMount(inBuildPhase: true);
  }

  void _detachRouteListener() {
    _routeAnimation?.removeStatusListener(_onRouteStatusChanged);
    _routeAnimation = null;
  }

  void _onRouteStatusChanged(AnimationStatus status) {
    if (!mounted || _mountedNative) return;
    if (status == AnimationStatus.completed) {
      _detachRouteListener();
      _activateViewportOrMount(inBuildPhase: false);
    }
  }

  void _activateViewportOrMount({required bool inBuildPhase}) {
    if (_mountedNative || !mounted) return;
    if (widget.eager) {
      if (inBuildPhase) {
        _mountedNative = true;
      } else {
        setState(() => _mountedNative = true);
      }
      return;
    }
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable == null ||
        scrollable.axisDirection == AxisDirection.left ||
        scrollable.axisDirection == AxisDirection.right) {
      if (inBuildPhase) {
        _mountedNative = true;
      } else {
        setState(() => _mountedNative = true);
      }
      return;
    }
    final pos = scrollable.position;
    if (_scrollPosition != pos) {
      _scrollPosition?.removeListener(_scheduleViewportCheck);
      _scrollPosition = pos;
      _scrollPosition!.addListener(_scheduleViewportCheck);
    }
    _scheduleViewportCheck();
  }

  void _scheduleViewportCheck() {
    if (_mountedNative || _checkScheduled || !mounted) return;
    _checkScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkScheduled = false;
      if (!mounted || _mountedNative) return;
      final anim = _routeAnimation;
      if (anim != null && anim.status != AnimationStatus.completed) {
        return;
      }
      final ro = context.findRenderObject();
      if (ro is! RenderBox || !ro.hasSize || !ro.attached) {
        return;
      }
      final double screenH = MediaQuery.sizeOf(context).height;
      final double dy = ro.localToGlobal(Offset.zero).dy;
      final double h = ro.size.height;
      if (dy + h >= -120.0 && dy <= screenH + 120.0) {
        _scrollPosition?.removeListener(_scheduleViewportCheck);
        _scrollPosition = null;
        setState(() => _mountedNative = true);
      }
    });
  }

  @override
  void dispose() {
    _detachRouteListener();
    _scrollPosition?.removeListener(_scheduleViewportCheck);
    _scrollPosition = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_mountedNative) {
      return widget.placeholder ?? const SizedBox.expand();
    }
    return UiKitView(
      viewType: widget.viewType,
      creationParams: widget.creationParams,
      creationParamsCodec: const StandardMessageCodec(),
      gestureRecognizers: widget.gestureRecognizers,
      onPlatformViewCreated: widget.onPlatformViewCreated,
    );
  }
}

/// Real native iOS 26 `UIGlassEffect` (`UIVisualEffectView`) surface backdrop.
class IosLiquidGlassSurface extends StatefulWidget {
  const IosLiquidGlassSurface({
    super.key,
    this.cornerRadius = 20.0,
    this.interactive = false,
    this.isClear = false,
    this.tintColor,
    this.blurSigma = 22.0,
  });

  final double cornerRadius;
  final bool interactive;
  final bool isClear;
  final Color? tintColor;
  final double blurSigma;

  @override
  State<IosLiquidGlassSurface> createState() => _IosLiquidGlassSurfaceState();
}

class _IosLiquidGlassSurfaceState extends State<IosLiquidGlassSurface> {
  MethodChannel? _channel;
  Map<String, dynamic>? _lastCfg;

  Map<String, dynamic> _buildCfg(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return <String, dynamic>{
      'isDark': isDark,
      'interactive': widget.interactive,
      'isClear': widget.isClear,
      'cornerRadius': widget.cornerRadius,
      if (widget.tintColor != null) 'tint': widget.tintColor!.toARGB32(),
    };
  }

  void _sync(BuildContext context) {
    final ch = _channel;
    if (ch == null) return;
    final next = _buildCfg(context);
    if (mapEquals(_lastCfg, next)) return;
    _lastCfg = next;
    ch.invokeMethod<void>('updateConfig', next);
  }

  void _onCreated(int id) {
    final ch = MethodChannel('app.pergamen.students/liquid_glass_surface_$id');
    _channel = ch;
    if (mounted) {
      final cfg = _buildCfg(context);
      _lastCfg = cfg;
      ch.invokeMethod<void>('updateConfig', cfg);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!Platform.isIOS || !IosLiquidGlassService.isSupported) {
      return const SizedBox.shrink();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync(context);
    });
    return IgnorePointer(
      child: _ViewportAwareUiKitHost(
        viewType: 'app.pergamen.students/liquid_glass_surface',
        creationParams: _buildCfg(context),
        onPlatformViewCreated: _onCreated,
      ),
    );
  }
}

/// Interactive container backed by real native iOS 26 `UIGlassEffect`.
class IosLiquidGlassContainer extends StatelessWidget {
  const IosLiquidGlassContainer({
    super.key,
    required this.child,
    this.cornerRadius = 20.0,
    this.interactive = false,
    this.isClear = false,
    this.padding,
    this.width,
    this.height,
    this.onTap,
    this.tintColor,
  });

  final Widget child;
  final double cornerRadius;
  final bool interactive;
  final bool isClear;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;
  final VoidCallback? onTap;
  final Color? tintColor;

  @override
  Widget build(BuildContext context) {
    final bool canInteract = onTap != null;
    Widget inner = padding != null ? Padding(padding: padding!, child: child) : child;

    Widget content = Stack(
      fit: StackFit.passthrough,
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: IosLiquidGlassSurface(
            cornerRadius: cornerRadius,
            interactive: interactive || canInteract,
            isClear: isClear,
            tintColor: tintColor,
          ),
        ),
        inner,
      ],
    );

    if (width != null || height != null) {
      content = SizedBox(width: width, height: height, child: content);
    }

    if (!canInteract) return content;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: content,
    );
  }
}

/// Real native SwiftUI iOS 26 Liquid Glass Button
/// (`Button(...).buttonStyle(.glass)` / `.buttonStyle(.glassProminent)` inside
/// `GlassEffectContainer`).
class IosLiquidGlassButton extends StatefulWidget {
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
  State<IosLiquidGlassButton> createState() => _IosLiquidGlassButtonState();
}

class _IosLiquidGlassButtonState extends State<IosLiquidGlassButton> {
  MethodChannel? _channel;
  Map<String, dynamic>? _lastCfg;

  Map<String, dynamic> _buildCfg(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tint = (widget.tintColor ?? theme.colorScheme.primary).toARGB32();
    final fg = (widget.foregroundColor ?? theme.colorScheme.onSurface).toARGB32();
    final resolvedSym = _inferSfSymbol(widget.sfSymbol, widget.iconData);

    return <String, dynamic>{
      'label': widget.label,
      'sfSymbol': resolvedSym,
      'isCircle': widget.isCircle,
      'isCapsule': widget.isCapsule,
      'isProminent': widget.isProminent,
      'cornerRadius': widget.cornerRadius,
      'fontSize': widget.fontSize,
      'iconSize': widget.iconSize,
      'isDark': isDark,
      'enabled': widget.onTap != null,
      'tint': tint,
      'foreground': fg,
    };
  }

  void _sync(BuildContext context) {
    final ch = _channel;
    if (ch == null) return;
    final next = _buildCfg(context);
    if (mapEquals(_lastCfg, next)) return;
    _lastCfg = next;
    ch.invokeMethod<void>('updateConfig', next);
  }

  void _onCreated(int id) {
    final ch = MethodChannel('app.pergamen.students/liquid_glass_button_$id');
    _channel = ch;
    ch.setMethodCallHandler((call) async {
      if (!mounted) return null;
      if (call.method == 'onTap') {
        HapticFeedback.lightImpact();
        widget.onTap?.call();
      }
      return null;
    });
    if (mounted) {
      final cfg = _buildCfg(context);
      _lastCfg = cfg;
      ch.invokeMethod<void>('updateConfig', cfg);
    }
  }

  double _resolveWidth(BuildContext context) {
    if (widget.width != null) return widget.width!;
    if (widget.isCircle) return widget.height;
    final resolvedSym = _inferSfSymbol(widget.sfSymbol, widget.iconData);
    final double textW = _measureSingleLineTextWidth(
      context,
      widget.label,
      fontSize: widget.fontSize,
    );
    final double iconW = resolvedSym.isNotEmpty
        ? (widget.iconSize + (widget.label.isNotEmpty ? 6.0 : 0.0))
        : 0.0;
    return (textW + iconW + 28.0).clamp(widget.height, 260.0);
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync(context);
    });

    final double resolvedW = _resolveWidth(context);
    final cs = Theme.of(context).colorScheme;
    final Color fgColor = widget.isProminent
        ? Colors.white
        : (widget.foregroundColor ?? cs.onSurface);
    final Color bgColor = widget.isProminent
        ? (widget.tintColor ?? cs.primary)
        : cs.onSurface.withValues(alpha: 0.08);
    return SizedBox(
      width: resolvedW,
      height: widget.height,
      child: _ViewportAwareUiKitHost(
        eager: true,
        viewType: 'app.pergamen.students/liquid_glass_button',
        creationParams: _buildCfg(context),
        placeholder: DecoratedBox(
          decoration: BoxDecoration(
            color: bgColor,
            shape: widget.isCircle ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: widget.isCircle
                ? null
                : BorderRadius.circular(
                    widget.isCapsule ? widget.height / 2 : widget.cornerRadius),
          ),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.iconData != null)
                  Icon(widget.iconData, size: widget.iconSize, color: fgColor)
                else if (widget.sfSymbol == 'chevron.left')
                  Icon(Icons.arrow_back_ios_new_rounded,
                      size: widget.iconSize, color: fgColor)
                else if (widget.sfSymbol == 'xmark')
                  Icon(Icons.close_rounded,
                      size: widget.iconSize, color: fgColor)
                else if (widget.sfSymbol == 'plus')
                  Icon(Icons.add_rounded,
                      size: widget.iconSize, color: fgColor)
                else if (widget.sfSymbol == 'checkmark')
                  Icon(Icons.check_rounded,
                      size: widget.iconSize, color: fgColor),
                if (widget.label.isNotEmpty &&
                    (widget.iconData != null || widget.sfSymbol.isNotEmpty))
                  const SizedBox(width: 5.0),
                if (widget.label.isNotEmpty)
                  Flexible(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: widget.fontSize,
                        fontWeight: FontWeight.w600,
                        color: fgColor,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
          Factory<TapGestureRecognizer>(() => TapGestureRecognizer()),
        },
        onPlatformViewCreated: _onCreated,
      ),
    );
  }
}

/// Real native SwiftUI iOS 26 Liquid Glass Pull-Down `Menu`
/// (`Menu { ... } label: { ... }.buttonStyle(.glass)` inside `GlassEffectContainer`).
class IosLiquidGlassMenuButton<T> extends StatefulWidget {
  const IosLiquidGlassMenuButton({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.width,
    this.height = 36.0,
    this.foregroundColor,
    this.iconOnlySfSymbol = '',
    this.isCircle = false,
  });

  final T value;
  final List<({T value, String label, String sfSymbol})> options;
  final ValueChanged<T> onChanged;
  final double? width;
  final double height;
  final Color? foregroundColor;
  final String iconOnlySfSymbol;
  final bool isCircle;

  @override
  State<IosLiquidGlassMenuButton<T>> createState() =>
      _IosLiquidGlassMenuButtonState<T>();
}

class _IosLiquidGlassMenuButtonState<T>
    extends State<IosLiquidGlassMenuButton<T>> {
  MethodChannel? _channel;
  Map<String, dynamic>? _lastCfg;

  int _selectedIndex() {
    final idx = widget.options.indexWhere((o) => o.value == widget.value);
    return idx >= 0 ? idx : 0;
  }

  Map<String, dynamic> _buildCfg(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final selIdx = _selectedIndex();
    final selLabel =
        widget.options.isNotEmpty ? widget.options[selIdx].label : '';
    final fg = (widget.foregroundColor ?? theme.colorScheme.onSurface).toARGB32();
    final tint = theme.colorScheme.primary.toARGB32();

    return <String, dynamic>{
      'selectedId': widget.iconOnlySfSymbol.isNotEmpty ? '' : '$selIdx',
      'selectedTitle': selLabel,
      'iconOnlySymbol': widget.iconOnlySfSymbol,
      'isCircle': widget.isCircle,
      'isDark': isDark,
      'tint': tint,
      'foreground': fg,
      'options': List<Map<String, String>>.generate(
        widget.options.length,
        (i) => <String, String>{
          'id': '$i',
          'title': widget.options[i].label,
          'sfSymbol': widget.options[i].sfSymbol,
        },
      ),
    };
  }

  bool _cfgEquals(Map<String, dynamic>? a, Map<String, dynamic> b) {
    if (a == null) return false;
    if (a['selectedId'] != b['selectedId'] ||
        a['selectedTitle'] != b['selectedTitle'] ||
        a['iconOnlySymbol'] != b['iconOnlySymbol'] ||
        a['isCircle'] != b['isCircle'] ||
        a['isDark'] != b['isDark'] ||
        a['tint'] != b['tint'] ||
        a['foreground'] != b['foreground']) {
      return false;
    }
    final ao = a['options'] as List;
    final bo = b['options'] as List;
    if (ao.length != bo.length) return false;
    for (int i = 0; i < ao.length; i++) {
      if (!mapEquals(ao[i] as Map, bo[i] as Map)) return false;
    }
    return true;
  }

  void _sync(BuildContext context) {
    final ch = _channel;
    if (ch == null) return;
    final next = _buildCfg(context);
    if (_cfgEquals(_lastCfg, next)) return;
    _lastCfg = next;
    ch.invokeMethod<void>('updateConfig', next);
  }

  void _onCreated(int id) {
    final ch = MethodChannel('app.pergamen.students/liquid_glass_menu_$id');
    _channel = ch;
    ch.setMethodCallHandler((call) async {
      if (!mounted) return null;
      if (call.method == 'onSelected' && call.arguments is Map) {
        final rawId = (call.arguments as Map)['id']?.toString() ?? '';
        final idx = int.tryParse(rawId);
        if (idx != null && idx >= 0 && idx < widget.options.length) {
          HapticFeedback.selectionClick();
          final picked = widget.options[idx].value;
          if (widget.iconOnlySfSymbol.isNotEmpty || picked != widget.value) {
            widget.onChanged(picked);
          }
        }
      }
      return null;
    });
    if (mounted) {
      final cfg = _buildCfg(context);
      _lastCfg = cfg;
      ch.invokeMethod<void>('updateConfig', cfg);
    }
  }

  double _resolveWidth(BuildContext context) {
    if (widget.width != null) return widget.width!;
    if (widget.isCircle) return widget.height;
    if (widget.iconOnlySfSymbol.isNotEmpty) return widget.height;
    final selIdx = _selectedIndex();
    final selLabel =
        widget.options.isNotEmpty ? widget.options[selIdx].label : '';
    final double textW =
        _measureSingleLineTextWidth(context, selLabel, fontSize: 13.5);
    return (textW + 42.0).clamp(82.0, 210.0);
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync(context);
    });
    final cs = Theme.of(context).colorScheme;
    final fgColor = widget.foregroundColor ?? cs.onSurface;
    final selIdx = _selectedIndex();
    final selLabel =
        widget.options.isNotEmpty ? widget.options[selIdx].label : '';

    return SizedBox(
      width: _resolveWidth(context),
      height: widget.height,
      child: _ViewportAwareUiKitHost(
        viewType: 'app.pergamen.students/liquid_glass_menu',
        creationParams: _buildCfg(context),
        placeholder: DecoratedBox(
          decoration: BoxDecoration(
            color: cs.onSurface.withValues(alpha: 0.08),
            shape: widget.isCircle ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: widget.isCircle
                ? null
                : BorderRadius.circular(widget.height / 2),
          ),
          child: Center(
            child: widget.iconOnlySfSymbol.isNotEmpty
                ? Icon(Icons.more_horiz_rounded, size: 18.0, color: fgColor)
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12.0),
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
                              color: fgColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4.0),
                        Icon(
                          Icons.unfold_more_rounded,
                          size: 15.0,
                          color: fgColor.withValues(alpha: 0.72),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
        gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
          Factory<TapGestureRecognizer>(() => TapGestureRecognizer()),
          Factory<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer()),
        },
        onPlatformViewCreated: _onCreated,
      ),
    );
  }
}

/// Real native SwiftUI iOS 26 Segmented Control
/// (`Picker(..., selection: ...).pickerStyle(.segmented)` for standard segments,
/// and `GlassEffectContainer` with `.glassEffect()` for 2-line Timetable days).
class IosLiquidGlassSegmentedControl extends StatefulWidget {
  const IosLiquidGlassSegmentedControl({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.sfSymbols = const <String>[],
    this.subtitles = const <String>[],
    this.dots = const <bool>[],
    this.height = 36.0,
    this.tintColor,
    this.foregroundColor,
  });

  final List<String> labels;
  final List<String> sfSymbols;
  final List<String> subtitles;
  final List<bool> dots;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final double height;
  final Color? tintColor;
  final Color? foregroundColor;

  @override
  State<IosLiquidGlassSegmentedControl> createState() =>
      _IosLiquidGlassSegmentedControlState();
}

class _IosLiquidGlassSegmentedControlState
    extends State<IosLiquidGlassSegmentedControl> {
  MethodChannel? _channel;
  Map<String, dynamic>? _lastCfg;

  Map<String, dynamic> _buildCfg(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tint = (widget.tintColor ?? theme.colorScheme.primary).toARGB32();
    final fg = (widget.foregroundColor ?? theme.colorScheme.onSurface).toARGB32();
    final int count = widget.labels.isNotEmpty
        ? widget.labels.length
        : widget.sfSymbols.length;
    final int safeIdx = count > 0 ? widget.selectedIndex.clamp(0, count - 1) : 0;

    return <String, dynamic>{
      'labels': widget.labels,
      'sfSymbols': widget.sfSymbols,
      'subtitles': widget.subtitles,
      'dots': widget.dots,
      'selectedIndex': safeIdx,
      'isDark': isDark,
      'tint': tint,
      'foreground': fg,
    };
  }

  bool _cfgEquals(Map<String, dynamic>? a, Map<String, dynamic> b) {
    if (a == null) return false;
    return a['selectedIndex'] == b['selectedIndex'] &&
        a['isDark'] == b['isDark'] &&
        a['tint'] == b['tint'] &&
        a['foreground'] == b['foreground'] &&
        listEquals(a['labels'] as List<String>, b['labels'] as List<String>) &&
        listEquals(
            a['sfSymbols'] as List<String>, b['sfSymbols'] as List<String>) &&
        listEquals(
            a['subtitles'] as List<String>, b['subtitles'] as List<String>) &&
        listEquals(a['dots'] as List<bool>, b['dots'] as List<bool>);
  }

  void _sync(BuildContext context) {
    final ch = _channel;
    if (ch == null) return;
    final next = _buildCfg(context);
    if (_cfgEquals(_lastCfg, next)) return;
    _lastCfg = next;
    ch.invokeMethod<void>('updateConfig', next);
  }

  void _onCreated(int id) {
    final ch =
        MethodChannel('app.pergamen.students/liquid_glass_segmented_$id');
    _channel = ch;
    ch.setMethodCallHandler((call) async {
      if (!mounted) return null;
      if (call.method == 'onChanged' && call.arguments is Map) {
        final idx = ((call.arguments as Map)['index'] as num?)?.toInt();
        if (idx != null) {
          HapticFeedback.selectionClick();
          widget.onChanged(idx);
        }
      }
      return null;
    });
    if (mounted) {
      final cfg = _buildCfg(context);
      _lastCfg = cfg;
      ch.invokeMethod<void>('updateConfig', cfg);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.labels.isEmpty && widget.sfSymbols.isEmpty) {
      return const SizedBox.shrink();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync(context);
    });

    final cs = Theme.of(context).colorScheme;
    final fgColor = widget.foregroundColor ?? cs.onSurface;
    final int count = widget.labels.length;
    final int safeIdx = count > 0 ? widget.selectedIndex.clamp(0, count - 1) : 0;

    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: _ViewportAwareUiKitHost(
        eager: true,
        viewType: 'app.pergamen.students/liquid_glass_segmented',
        creationParams: _buildCfg(context),
        placeholder: count == 0
            ? const SizedBox.expand()
            : Container(
                padding: const EdgeInsets.all(3.0),
                decoration: BoxDecoration(
                  color: cs.onSurface.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(widget.height / 2),
                ),
                child: Row(
                  children: List<Widget>.generate(count, (i) {
                    final bool sel = i == safeIdx;
                    return Expanded(
                      child: Container(
                        alignment: Alignment.center,
                        decoration: sel
                            ? BoxDecoration(
                                color: cs.surface.withValues(alpha: 0.85),
                                borderRadius:
                                    BorderRadius.circular(widget.height / 2),
                              )
                            : null,
                        child: Text(
                          widget.labels[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.0,
                            fontWeight:
                                sel ? FontWeight.w700 : FontWeight.w600,
                            color: sel
                                ? (widget.tintColor ?? cs.primary)
                                : fgColor.withValues(alpha: 0.72),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
        gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
          Factory<TapGestureRecognizer>(() => TapGestureRecognizer()),
          Factory<HorizontalDragGestureRecognizer>(
              () => HorizontalDragGestureRecognizer()),
        },
        onPlatformViewCreated: _onCreated,
      ),
    );
  }
}

/// Real native SwiftUI iOS 26 Timetable Week Stepper (`< X. hét >` inside
/// `GlassEffectContainer` with `.glassEffect(.regular.interactive(), in: .capsule)`).
class IosLiquidGlassWeekStepper extends StatefulWidget {
  const IosLiquidGlassWeekStepper({
    super.key,
    required this.title,
    required this.canPrev,
    required this.canNext,
    required this.onPrev,
    required this.onCurrent,
    required this.onNext,
    this.foregroundColor,
    this.height = 40.0,
  });

  final String title;
  final bool canPrev;
  final bool canNext;
  final VoidCallback onPrev;
  final VoidCallback onCurrent;
  final VoidCallback onNext;
  final Color? foregroundColor;
  final double height;

  @override
  State<IosLiquidGlassWeekStepper> createState() =>
      _IosLiquidGlassWeekStepperState();
}

class _IosLiquidGlassWeekStepperState extends State<IosLiquidGlassWeekStepper> {
  MethodChannel? _channel;
  Map<String, dynamic>? _lastCfg;

  Map<String, dynamic> _buildCfg(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tint = theme.colorScheme.primary.toARGB32();
    final fg = (widget.foregroundColor ?? theme.colorScheme.onPrimaryContainer)
        .toARGB32();
    return <String, dynamic>{
      'title': widget.title,
      'canPrev': widget.canPrev,
      'canNext': widget.canNext,
      'isDark': isDark,
      'tint': tint,
      'foreground': fg,
    };
  }

  void _sync(BuildContext context) {
    final ch = _channel;
    if (ch == null) return;
    final next = _buildCfg(context);
    if (mapEquals(_lastCfg, next)) return;
    _lastCfg = next;
    ch.invokeMethod<void>('updateConfig', next);
  }

  void _onCreated(int id) {
    final ch =
        MethodChannel('app.pergamen.students/liquid_glass_week_stepper_$id');
    _channel = ch;
    ch.setMethodCallHandler((call) async {
      if (!mounted) return null;
      if (call.method == 'onAction' && call.arguments is Map) {
        final act = (call.arguments as Map)['action']?.toString();
        if (act == 'prev') {
          widget.onPrev();
        } else if (act == 'current') {
          widget.onCurrent();
        } else if (act == 'next') {
          widget.onNext();
        }
      }
      return null;
    });
    if (mounted) {
      final cfg = _buildCfg(context);
      _lastCfg = cfg;
      ch.invokeMethod<void>('updateConfig', cfg);
    }
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync(context);
    });
    final double titleW =
        _measureSingleLineTextWidth(context, widget.title, fontSize: 14.5);
    final double totalW = (titleW + 94.0).clamp(136.0, 204.0);

    return SizedBox(
      width: totalW,
      height: widget.height,
      child: _ViewportAwareUiKitHost(
        eager: true,
        viewType: 'app.pergamen.students/liquid_glass_week_stepper',
        creationParams: _buildCfg(context),
        gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
          Factory<TapGestureRecognizer>(() => TapGestureRecognizer()),
        },
        onPlatformViewCreated: _onCreated,
      ),
    );
  }
}

/// Real native SwiftUI iOS 26 `Toggle` with interactive Liquid Glass thumb,
/// sized (`70x34`) and right-aligned so it never overflows left in Settings rows.
class IosLiquidGlassSwitch extends StatefulWidget {
  const IosLiquidGlassSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  State<IosLiquidGlassSwitch> createState() => _IosLiquidGlassSwitchState();
}

class _IosLiquidGlassSwitchState extends State<IosLiquidGlassSwitch> {
  MethodChannel? _channel;
  Map<String, dynamic>? _lastCfg;

  Map<String, dynamic> _buildCfg(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return <String, dynamic>{
      'value': widget.value,
      'enabled': widget.onChanged != null,
      'isDark': isDark,
      'tint': theme.colorScheme.primary.toARGB32(),
    };
  }

  void _sync(BuildContext context) {
    final ch = _channel;
    if (ch == null) return;
    final next = _buildCfg(context);
    if (mapEquals(_lastCfg, next)) return;
    _lastCfg = next;
    ch.invokeMethod<void>('updateConfig', next);
  }

  void _onCreated(int id) {
    final ch = MethodChannel('app.pergamen.students/liquid_glass_switch_$id');
    _channel = ch;
    ch.setMethodCallHandler((call) async {
      if (!mounted) return null;
      if (call.method == 'onChanged' && call.arguments is Map) {
        final val = (call.arguments as Map)['value'] as bool?;
        if (val != null) {
          widget.onChanged?.call(val);
        }
      }
      return null;
    });
    if (mounted) {
      final cfg = _buildCfg(context);
      _lastCfg = cfg;
      ch.invokeMethod<void>('updateConfig', cfg);
    }
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync(context);
    });
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: 70.0,
      height: 34.0,
      child: _ViewportAwareUiKitHost(
        viewType: 'app.pergamen.students/liquid_glass_switch',
        creationParams: _buildCfg(context),
        placeholder: Align(
          alignment: Alignment.centerRight,
          child: Container(
            width: 51.0,
            height: 31.0,
            padding: const EdgeInsets.all(2.0),
            decoration: BoxDecoration(
              color: widget.value
                  ? cs.primary
                  : cs.onSurface.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(16.0),
            ),
            alignment:
                widget.value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 27.0,
              height: 27.0,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
        gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
          Factory<TapGestureRecognizer>(() => TapGestureRecognizer()),
          Factory<HorizontalDragGestureRecognizer>(
              () => HorizontalDragGestureRecognizer()),
        },
        onPlatformViewCreated: _onCreated,
      ),
    );
  }
}

/// Renders real native SwiftUI [IosLiquidGlassSwitch] when iOS 26+ Liquid Glass
/// mode is enabled, and standard Material [Switch] otherwise.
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

/// Real native SwiftUI iOS 26 `Slider` with interactive Liquid Glass thumb.
class IosLiquidGlassSlider extends StatefulWidget {
  const IosLiquidGlassSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.onChangeEnd,
    this.min = 0.0,
    this.max = 1.0,
    this.divisions,
    this.activeColor,
  });

  final double value;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;
  final double min;
  final double max;
  final int? divisions;
  final Color? activeColor;

  @override
  State<IosLiquidGlassSlider> createState() => _IosLiquidGlassSliderState();
}

class _IosLiquidGlassSliderState extends State<IosLiquidGlassSlider> {
  MethodChannel? _channel;
  Map<String, dynamic>? _lastCfg;

  Map<String, dynamic> _buildCfg(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tint = (widget.activeColor ?? theme.colorScheme.primary).toARGB32();
    final double step =
        (widget.divisions != null && widget.divisions! > 0 && widget.max > widget.min)
            ? (widget.max - widget.min) / widget.divisions!
            : 0.0;
    return <String, dynamic>{
      'value': widget.value.clamp(widget.min, widget.max),
      'min': widget.min,
      'max': widget.max,
      'step': step,
      'enabled': widget.onChanged != null,
      'isDark': isDark,
      'tint': tint,
    };
  }

  void _sync(BuildContext context) {
    final ch = _channel;
    if (ch == null) return;
    final next = _buildCfg(context);
    if (mapEquals(_lastCfg, next)) return;
    _lastCfg = next;
    ch.invokeMethod<void>('updateConfig', next);
  }

  void _onCreated(int id) {
    final ch = MethodChannel('app.pergamen.students/liquid_glass_slider_$id');
    _channel = ch;
    ch.setMethodCallHandler((call) async {
      if (!mounted) return null;
      if (call.arguments is Map) {
        final val = ((call.arguments as Map)['value'] as num?)?.toDouble();
        if (val != null) {
          if (call.method == 'onChanged') {
            widget.onChanged?.call(val.clamp(widget.min, widget.max));
          } else if (call.method == 'onChangeEnd') {
            widget.onChangeEnd?.call(val.clamp(widget.min, widget.max));
          }
        }
      }
      return null;
    });
    if (mounted) {
      final cfg = _buildCfg(context);
      _lastCfg = cfg;
      ch.invokeMethod<void>('updateConfig', cfg);
    }
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync(context);
    });
    final cs = Theme.of(context).colorScheme;
    final activeC = widget.activeColor ?? cs.primary;
    final double ratio = widget.max > widget.min
        ? ((widget.value - widget.min) / (widget.max - widget.min))
            .clamp(0.0, 1.0)
        : 0.0;
    return SizedBox(
      height: 38.0,
      width: double.infinity,
      child: _ViewportAwareUiKitHost(
        viewType: 'app.pergamen.students/liquid_glass_slider',
        creationParams: _buildCfg(context),
        placeholder: Center(
          child: SizedBox(
            height: 6.0,
            width: double.infinity,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3.0),
              child: LinearProgressIndicator(
                value: ratio,
                backgroundColor: cs.onSurface.withValues(alpha: 0.14),
                valueColor: AlwaysStoppedAnimation<Color>(activeC),
              ),
            ),
          ),
        ),
        gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
          Factory<HorizontalDragGestureRecognizer>(
              () => HorizontalDragGestureRecognizer()),
          Factory<TapGestureRecognizer>(() => TapGestureRecognizer()),
        },
        onPlatformViewCreated: _onCreated,
      ),
    );
  }
}

/// Renders real native SwiftUI [IosLiquidGlassSlider] when iOS 26+ Liquid Glass
/// mode is enabled, and standard Material [Slider] otherwise.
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
    final color = activeColor ?? Theme.of(context).colorScheme.primary;
    if (isIosLiquidGlassEnabled(context)) {
      return IosLiquidGlassSlider(
        value: value,
        min: min,
        max: max,
        divisions: divisions,
        activeColor: color,
        onChanged: onChanged,
        onChangeEnd: onChangeEnd,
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

/// Drop-in replacement for [DropdownButton] that renders a real native SwiftUI
/// iOS 26 Liquid Glass `Menu` (`.buttonStyle(.glass)`) when Liquid Glass is on.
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
