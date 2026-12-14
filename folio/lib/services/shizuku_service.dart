import 'dart:io';

import 'package:flutter/services.dart';

class ShizukuStatus {
  final bool running;
  final bool granted;
  final int uid;
  final bool wifi;
  final int batteryLevel;
  final bool charging;

  const ShizukuStatus({
    this.running = false,
    this.granted = false,
    this.uid = -1,
    this.wifi = false,
    this.batteryLevel = 100,
    this.charging = false,
  });

  factory ShizukuStatus.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) return const ShizukuStatus();
    return ShizukuStatus(
      running: map['running'] == true,
      granted: map['granted'] == true,
      uid: (map['uid'] as num?)?.toInt() ?? -1,
      wifi: map['wifi'] == true,
      batteryLevel: (map['batteryLevel'] as num?)?.toInt() ?? 100,
      charging: map['charging'] == true,
    );
  }
}

class ShizukuService {
  static const MethodChannel _channel =
      MethodChannel('app.pergamen.students/shizuku');

  static Future<ShizukuStatus> getStatus() async {
    if (!Platform.isAndroid) return const ShizukuStatus();
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>('getStatus');
      return ShizukuStatus.fromMap(res);
    } catch (_) {
      return const ShizukuStatus();
    }
  }

  static Future<bool> requestPermission() async {
    if (!Platform.isAndroid) return false;
    try {
      final granted = await _channel.invokeMethod<bool>('requestPermission');
      return granted == true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> syncSchedule({
    required bool enabled,
    required int startHour,
    required int endHour,
  }) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('syncSchedule', {
        'enabled': enabled,
        'startHour': startHour,
        'endHour': endHour,
      });
    } catch (_) {}
  }

  static Future<({bool success, String message})> installApk(
      String filePath) async {
    if (!Platform.isAndroid) {
      return (success: false, message: 'Only supported on Android');
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'installApk',
        {'path': filePath},
      );
      return (
        success: res?['success'] == true,
        message: res?['message']?.toString() ?? '',
      );
    } catch (e) {
      return (success: false, message: e.toString());
    }
  }
}
