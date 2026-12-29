import 'dart:io' show Platform;

import 'package:flutter/services.dart';

/// Detects whether the current device runs iOS 26.0 or newer and supports
/// Apple's real native iOS 26 Liquid Glass UIKit & SwiftUI components.
class IosLiquidGlassService {
  static const MethodChannel _channel =
      MethodChannel('app.pergamen.students/liquid_glass');

  static bool? _nativeConfirmed;

  /// True ONLY on iPhones/iPads running iOS 26.0 or newer.
  /// False on Android, desktop, and iOS 18 or below.
  static bool get isSupported {
    if (!Platform.isIOS) return false;
    if (_nativeConfirmed != null) return _nativeConfirmed!;
    return _parseMajorIosVersion(Platform.operatingSystemVersion) >= 26;
  }

  static Future<void> initialize() async {
    if (!Platform.isIOS) {
      _nativeConfirmed = false;
      return;
    }
    try {
      final bool? supported = await _channel.invokeMethod<bool>('isSupported');
      if (supported != null) {
        _nativeConfirmed = supported;
      }
    } catch (_) {
      // Fallback to synchronous OS version parsing if channel is unavailable.
    }
  }

  static int _parseMajorIosVersion(String osVersion) {
    final match = RegExp(r'(\d+)\.(\d+)').firstMatch(osVersion);
    if (match == null) return 0;
    return int.tryParse(match.group(1) ?? '') ?? 0;
  }
}
