import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:folio/api/providers/update_provider.dart';
import 'package:folio/api/providers/user_provider.dart';
import 'package:folio/models/settings.dart';
import 'package:folio_mobile_ui/common/haptic.dart';
import 'package:folio_mobile_ui/common/screens.i18n.dart';
import 'package:folio_mobile_ui/common/widgets/update/update_dialog.dart';
import 'package:folio_mobile_ui/pages/absences/absences_page.dart';
import 'package:folio_mobile_ui/pages/messages/messages_page.dart';
import 'package:folio_mobile_ui/pages/notes/notes_page.dart';
import 'package:folio_mobile_ui/screens/navigation/navigation_screen.dart';
import 'package:folio_mobile_ui/screens/settings/profile_screen.dart';
import 'package:folio_mobile_ui/screens/settings/settings_screen.dart';
import 'package:folio_mobile_ui/screens/settings/settings_screen.i18n.dart';
import 'package:provider/provider.dart';

String _scr(String key) => ScreensLocalization(key).i18n;
String _set(String key) => SettingsLocalization(key).i18n;

/// Hosts Apple's real native iOS 26+ Liquid Glass `UITabBar` + SwiftUI
/// `GlassEffectContainer` & native `Menu` via `UiKitView`.
class IosLiquidGlassNavbar extends StatefulWidget {
  const IosLiquidGlassNavbar({
    super.key,
    required this.selectedIndex,
    required this.navbarOrder,
    required this.onSelected,
  });

  final int selectedIndex;
  final List<String> navbarOrder;
  final void Function(int index) onSelected;

  @override
  State<IosLiquidGlassNavbar> createState() => _IosLiquidGlassNavbarState();
}

class _IosLiquidGlassNavbarState extends State<IosLiquidGlassNavbar> {
  static const List<String> _allPages = <String>[
    'home',
    'grades',
    'timetable',
    'messages',
    'absences',
    'notes',
  ];

  MethodChannel? _channel;
  Map<String, dynamic>? _lastSentSignature;

  Map<String, dynamic> _buildConfig(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tint = theme.colorScheme.primary.toARGB32();
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final user = Provider.of<UserProvider>(context, listen: false);
    final updateProvider = Provider.of<UpdateProvider>(context, listen: false);

    final List<String> tabs = List<String>.from(widget.navbarOrder);
    final List<String> labels = tabs.map(_scr).toList();
    final List<Map<String, String>> morePages = _allPages
        .where((p) => !tabs.contains(p))
        .map((p) => <String, String>{
              'id': p,
              'title': _scr(p),
            })
        .toList();

    final String userName = settings.presentationMode
        ? 'Teszt János'
        : (user.displayName ?? '');

    return <String, dynamic>{
      'tabs': tabs,
      'labels': labels,
      'selectedIndex': widget.selectedIndex,
      'isDark': isDark,
      'tint': tint,
      'moreLabel': _scr('more'),
      'userName': userName,
      'profileTitle': _scr('profile'),
      'settingsTitle': _scr('settings'),
      'updateTitle': _set('update_available'),
      'hasUpdate': updateProvider.available,
      'avatarBase64': user.picture,
      'morePages': morePages,
    };
  }

  bool _configChanged(Map<String, dynamic> next) {
    final prev = _lastSentSignature;
    if (prev == null) return true;
    if (prev['selectedIndex'] != next['selectedIndex'] ||
        prev['isDark'] != next['isDark'] ||
        prev['tint'] != next['tint'] ||
        prev['moreLabel'] != next['moreLabel'] ||
        prev['userName'] != next['userName'] ||
        prev['profileTitle'] != next['profileTitle'] ||
        prev['settingsTitle'] != next['settingsTitle'] ||
        prev['updateTitle'] != next['updateTitle'] ||
        prev['hasUpdate'] != next['hasUpdate'] ||
        prev['avatarBase64'] != next['avatarBase64']) {
      return true;
    }
    if (!listEquals(
      (prev['tabs'] as List).cast<String>(),
      (next['tabs'] as List).cast<String>(),
    )) {
      return true;
    }
    if (!listEquals(
      (prev['labels'] as List).cast<String>(),
      (next['labels'] as List).cast<String>(),
    )) {
      return true;
    }
    final prevMore = (prev['morePages'] as List).cast<Map<String, String>>();
    final nextMore = (next['morePages'] as List).cast<Map<String, String>>();
    if (prevMore.length != nextMore.length) return true;
    for (int i = 0; i < prevMore.length; i++) {
      if (prevMore[i]['id'] != nextMore[i]['id'] ||
          prevMore[i]['title'] != nextMore[i]['title']) {
        return true;
      }
    }
    return false;
  }

  void _syncNativeConfig(BuildContext context) {
    final ch = _channel;
    if (ch == null) return;
    final next = _buildConfig(context);
    if (!_configChanged(next)) return;
    _lastSentSignature = next;
    ch.invokeMethod<void>('updateConfig', next);
  }

  void _onPlatformViewCreated(int viewId) {
    final ch = MethodChannel('app.pergamen.students/liquid_glass_navbar_$viewId');
    _channel = ch;
    ch.setMethodCallHandler(_handleNativeCallback);
    if (mounted) {
      final cfg = _buildConfig(context);
      _lastSentSignature = cfg;
      ch.invokeMethod<void>('updateConfig', cfg);
    }
  }

  Future<dynamic> _handleNativeCallback(MethodCall call) async {
    if (!mounted) return null;
    final args = call.arguments;
    if (call.method == 'onTabSelected') {
      if (args is Map) {
        final int? idx = (args['index'] as num?)?.toInt();
        if (idx != null) {
          widget.onSelected(idx);
        }
      }
    } else if (call.method == 'onMenuAction') {
      if (args is Map) {
        final String? action = args['action'] as String?;
        if (action != null) {
          _handleMenuAction(action);
        }
      }
    }
    return null;
  }

  void _handleMenuAction(String action) {
    if (!mounted) return;
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final updateProvider = Provider.of<UpdateProvider>(context, listen: false);
    performHapticFeedback(settings.vibrate);

    if (action == 'profile') {
      Navigator.of(context, rootNavigator: true).push(
        CupertinoPageRoute(builder: (_) => const ProfileScreen()),
      );
      return;
    }

    if (action == 'settings') {
      Navigator.of(context, rootNavigator: true).push(
        CupertinoPageRoute(builder: (_) => const SettingsScreen()),
      );
      return;
    }

    if (action == 'update') {
      if (updateProvider.releases.isNotEmpty) {
        UpdateDialog.show(context, updateProvider.releases.first);
      } else {
        Navigator.of(context, rootNavigator: true).push(
          CupertinoPageRoute(builder: (_) => const SettingsScreen()),
        );
      }
      return;
    }

    if (action.startsWith('page:')) {
      final String page = action.substring(5);
      if (page == 'home' || page == 'grades' || page == 'timetable') {
        NavigationScreen.of(context)?.navigateToPage(page);
      } else {
        Navigator.of(context, rootNavigator: true).push(
          CupertinoPageRoute(builder: (_) => _buildOverflowPage(page)),
        );
      }
    }
  }

  Widget _buildOverflowPage(String page) {
    switch (page) {
      case 'messages':
        return const MessagesPage();
      case 'absences':
        return const AbsencesPage();
      case 'notes':
        return const NotesPage();
      default:
        return const MessagesPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Watch providers so theme/language/user/update changes sync to native iOS 26 view
    Provider.of<SettingsProvider>(context);
    Provider.of<UserProvider>(context);
    Provider.of<UpdateProvider>(context);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _syncNativeConfig(context);
      }
    });

    final double sysBottom = MediaQuery.of(context).padding.bottom;
    final double barHeight = 68.0 + sysBottom;
    final initialParams = _buildConfig(context);

    return Padding(
      padding: EdgeInsets.only(bottom: sysBottom > 0 ? 0.0 : 8.0),
      child: SizedBox(
        height: barHeight,
        width: double.infinity,
        child: UiKitView(
          viewType: 'app.pergamen.students/liquid_glass_navbar',
          creationParams: initialParams,
          creationParamsCodec: const StandardMessageCodec(),
          onPlatformViewCreated: _onPlatformViewCreated,
        ),
      ),
    );
  }
}
