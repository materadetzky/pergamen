import 'package:flutter/foundation.dart';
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

/// Real native iOS 26+ SwiftUI Liquid Glass Button (`GlassEffectContainer` +
/// `.glassEffect(.regular.interactive())` / `.buttonStyle(.glassProminent)`).
class IosLiquidGlassButton extends StatefulWidget {
  const IosLiquidGlassButton({
    super.key,
    this.label = '',
    this.sfSymbol = '',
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
  Map<String, dynamic>? _lastParams;

  Map<String, dynamic> _buildParams(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tint = (widget.tintColor ?? theme.colorScheme.primary).toARGB32();
    final fg = (widget.foregroundColor ?? theme.colorScheme.onSurface).toARGB32();
    return <String, dynamic>{
      'label': widget.label,
      'sfSymbol': widget.sfSymbol,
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
    final next = _buildParams(context);
    final prev = _lastParams;
    if (prev != null && mapEquals(prev, next)) return;
    _lastParams = next;
    ch.invokeMethod<void>('updateConfig', next);
  }

  void _onCreated(int viewId) {
    final ch = MethodChannel('app.pergamen.students/liquid_glass_button_$viewId');
    _channel = ch;
    ch.setMethodCallHandler((call) async {
      if (call.method == 'onTap') {
        widget.onTap?.call();
      }
      return null;
    });
    if (mounted) {
      final cfg = _buildParams(context);
      _lastParams = cfg;
      ch.invokeMethod<void>('updateConfig', cfg);
    }
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync(context);
    });

    final double resolvedWidth = widget.width ??
        (widget.isCircle
            ? widget.height
            : (widget.label.length * (widget.fontSize * 0.58) +
                    (widget.sfSymbol.isNotEmpty ? 28.0 : 0.0) +
                    28.0)
                .clamp(48.0, 240.0));

    return SizedBox(
      width: resolvedWidth,
      height: widget.height,
      child: UiKitView(
        viewType: 'app.pergamen.students/liquid_glass_button',
        creationParams: _buildParams(context),
        creationParamsCodec: const StandardMessageCodec(),
        onPlatformViewCreated: _onCreated,
      ),
    );
  }
}

/// Real native iOS 26+ SwiftUI `GlassEffectContainer` + SwiftUI `Menu` picker
/// replacing Material `DropdownButton` when Liquid Glass is active.
class IosLiquidGlassMenuButton<T> extends StatefulWidget {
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

  @override
  State<IosLiquidGlassMenuButton<T>> createState() =>
      _IosLiquidGlassMenuButtonState<T>();
}

class _IosLiquidGlassMenuButtonState<T>
    extends State<IosLiquidGlassMenuButton<T>> {
  MethodChannel? _channel;
  String _lastSig = '';

  int _selectedIndex() {
    final idx = widget.options.indexWhere((o) => o.value == widget.value);
    return idx >= 0 ? idx : 0;
  }

  Map<String, dynamic> _buildParams(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final selIdx = _selectedIndex();
    final selLabel = widget.options.isNotEmpty
        ? widget.options[selIdx].label
        : '';
    final fg = (widget.foregroundColor ?? theme.colorScheme.onSurface).toARGB32();

    return <String, dynamic>{
      'selectedId': '$selIdx',
      'selectedTitle': selLabel,
      'isDark': isDark,
      'tint': theme.colorScheme.primary.toARGB32(),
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

  void _sync(BuildContext context) {
    final ch = _channel;
    if (ch == null) return;
    final params = _buildParams(context);
    final sig =
        '${params['selectedId']}|${params['selectedTitle']}|${params['isDark']}|${params['tint']}|${params['foreground']}|${widget.options.map((e) => e.label).join(',')}';
    if (sig == _lastSig) return;
    _lastSig = sig;
    ch.invokeMethod<void>('updateConfig', params);
  }

  void _onCreated(int viewId) {
    final ch = MethodChannel('app.pergamen.students/liquid_glass_menu_$viewId');
    _channel = ch;
    ch.setMethodCallHandler((call) async {
      if (call.method == 'onSelected' && call.arguments is Map) {
        final String? idStr = (call.arguments as Map)['id'] as String?;
        final int? idx = idStr != null ? int.tryParse(idStr) : null;
        if (idx != null && idx >= 0 && idx < widget.options.length) {
          widget.onChanged(widget.options[idx].value);
        }
      }
      return null;
    });
    if (mounted) {
      _sync(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync(context);
    });

    final selIdx = _selectedIndex();
    final selLabel = widget.options.isNotEmpty
        ? widget.options[selIdx].label
        : '';
    final double resolvedWidth =
        widget.width ?? (selLabel.length * 8.0 + 46.0).clamp(92.0, 192.0);

    return SizedBox(
      width: resolvedWidth,
      height: widget.height,
      child: UiKitView(
        viewType: 'app.pergamen.students/liquid_glass_menu',
        creationParams: _buildParams(context),
        creationParamsCodec: const StandardMessageCodec(),
        onPlatformViewCreated: _onCreated,
      ),
    );
  }
}

/// Real native iOS 26+ `UISegmentedControl` with Apple's sliding Liquid Glass lens.
class IosLiquidGlassSegmentedControl extends StatefulWidget {
  const IosLiquidGlassSegmentedControl({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.sfSymbols = const <String>[],
    this.height = 38.0,
    this.tintColor,
  });

  final List<String> labels;
  final List<String> sfSymbols;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final double height;
  final Color? tintColor;

  @override
  State<IosLiquidGlassSegmentedControl> createState() =>
      _IosLiquidGlassSegmentedControlState();
}

class _IosLiquidGlassSegmentedControlState
    extends State<IosLiquidGlassSegmentedControl> {
  MethodChannel? _channel;
  String _lastSig = '';

  Map<String, dynamic> _buildParams(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tint = (widget.tintColor ?? theme.colorScheme.primary).toARGB32();
    return <String, dynamic>{
      'labels': widget.labels,
      'sfSymbols': widget.sfSymbols,
      'selectedIndex': widget.selectedIndex,
      'isDark': isDark,
      'tint': tint,
    };
  }

  void _sync(BuildContext context) {
    final ch = _channel;
    if (ch == null) return;
    final params = _buildParams(context);
    final sig =
        '${widget.selectedIndex}|${params['isDark']}|${params['tint']}|${widget.labels.join('|')}|${widget.sfSymbols.join('|')}';
    if (sig == _lastSig) return;
    _lastSig = sig;
    ch.invokeMethod<void>('updateConfig', params);
  }

  void _onCreated(int viewId) {
    final ch =
        MethodChannel('app.pergamen.students/liquid_glass_segmented_$viewId');
    _channel = ch;
    ch.setMethodCallHandler((call) async {
      if (call.method == 'onChanged' && call.arguments is Map) {
        final int? idx = ((call.arguments as Map)['index'] as num?)?.toInt();
        if (idx != null) {
          widget.onChanged(idx);
        }
      }
      return null;
    });
    if (mounted) {
      _sync(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync(context);
    });

    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: UiKitView(
        viewType: 'app.pergamen.students/liquid_glass_segmented',
        creationParams: _buildParams(context),
        creationParamsCodec: const StandardMessageCodec(),
        onPlatformViewCreated: _onCreated,
      ),
    );
  }
}

/// Real native iOS 26+ `UISwitch` with Apple's Liquid Glass toggle droplet.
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
  Map<String, dynamic>? _lastParams;

  Map<String, dynamic> _buildParams(BuildContext context) {
    final theme = Theme.of(context);
    return <String, dynamic>{
      'value': widget.value,
      'enabled': widget.onChanged != null,
      'isDark': theme.brightness == Brightness.dark,
      'tint': theme.colorScheme.primary.toARGB32(),
    };
  }

  void _sync(BuildContext context) {
    final ch = _channel;
    if (ch == null) return;
    final next = _buildParams(context);
    if (_lastParams != null && mapEquals(_lastParams, next)) return;
    _lastParams = next;
    ch.invokeMethod<void>('updateConfig', next);
  }

  void _onCreated(int viewId) {
    final ch =
        MethodChannel('app.pergamen.students/liquid_glass_switch_$viewId');
    _channel = ch;
    ch.setMethodCallHandler((call) async {
      if (call.method == 'onChanged' && call.arguments is Map) {
        final bool? val = (call.arguments as Map)['value'] as bool?;
        if (val != null) {
          widget.onChanged?.call(val);
        }
      }
      return null;
    });
    if (mounted) {
      final cfg = _buildParams(context);
      _lastParams = cfg;
      ch.invokeMethod<void>('updateConfig', cfg);
    }
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync(context);
    });

    return SizedBox(
      width: 56.0,
      height: 34.0,
      child: UiKitView(
        viewType: 'app.pergamen.students/liquid_glass_switch',
        creationParams: _buildParams(context),
        creationParamsCodec: const StandardMessageCodec(),
        onPlatformViewCreated: _onCreated,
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

/// Drop-in replacement for [DropdownButton] that renders a real native iOS 26+
/// SwiftUI `GlassEffectContainer` + SwiftUI `Menu` when Liquid Glass is active.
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

/// Real native iOS 26+ `UIVisualEffectView(effect: UIGlassEffect(style: .regular))`
/// surface backdrop.
class IosLiquidGlassSurface extends StatefulWidget {
  const IosLiquidGlassSurface({
    super.key,
    this.cornerRadius = 20.0,
    this.interactive = false,
  });

  final double cornerRadius;
  final bool interactive;

  @override
  State<IosLiquidGlassSurface> createState() => _IosLiquidGlassSurfaceState();
}

class _IosLiquidGlassSurfaceState extends State<IosLiquidGlassSurface> {
  MethodChannel? _channel;
  Map<String, dynamic>? _lastParams;

  Map<String, dynamic> _buildParams(BuildContext context) {
    return <String, dynamic>{
      'cornerRadius': widget.cornerRadius,
      'interactive': widget.interactive,
      'isDark': Theme.of(context).brightness == Brightness.dark,
    };
  }

  void _sync(BuildContext context) {
    final ch = _channel;
    if (ch == null) return;
    final next = _buildParams(context);
    if (_lastParams != null && mapEquals(_lastParams, next)) return;
    _lastParams = next;
    ch.invokeMethod<void>('updateConfig', next);
  }

  void _onCreated(int viewId) {
    final ch =
        MethodChannel('app.pergamen.students/liquid_glass_surface_$viewId');
    _channel = ch;
    if (mounted) {
      final cfg = _buildParams(context);
      _lastParams = cfg;
      ch.invokeMethod<void>('updateConfig', cfg);
    }
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync(context);
    });

    return IgnorePointer(
      child: UiKitView(
        viewType: 'app.pergamen.students/liquid_glass_surface',
        creationParams: _buildParams(context),
        creationParamsCodec: const StandardMessageCodec(),
        onPlatformViewCreated: _onCreated,
      ),
    );
  }
}

/// Wraps [child] on top of a real native iOS 26 `UIGlassEffect` backdrop.
class IosLiquidGlassContainer extends StatelessWidget {
  const IosLiquidGlassContainer({
    super.key,
    required this.child,
    this.cornerRadius = 20.0,
    this.interactive = false,
    this.padding,
    this.width,
    this.height,
    this.onTap,
  });

  final Widget child;
  final double cornerRadius;
  final bool interactive;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    Widget content = Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(cornerRadius),
            child: IosLiquidGlassSurface(
              cornerRadius: cornerRadius,
              interactive: interactive || onTap != null,
            ),
          ),
        ),
        if (padding != null)
          Padding(padding: padding!, child: child)
        else
          child,
      ],
    );

    if (width != null || height != null) {
      content = SizedBox(width: width, height: height, child: content);
    }

    if (onTap != null) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: content,
      );
    }
    return content;
  }
}
