import 'dart:io';

import 'package:flutter/services.dart';

class PrivilegedBackendInfo {
  final bool installed;
  final bool running;
  final bool granted;
  final int uid;

  const PrivilegedBackendInfo({
    this.installed = false,
    this.running = false,
    this.granted = false,
    this.uid = -1,
  });

  factory PrivilegedBackendInfo.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) return const PrivilegedBackendInfo();
    return PrivilegedBackendInfo(
      installed: map['installed'] == true,
      running: map['running'] == true,
      granted: map['granted'] == true,
      uid: (map['uid'] as num?)?.toInt() ?? -1,
    );
  }
}

class ShizukuStatus {
  final bool running;
  final bool granted;
  final bool installed;
  final int uid;
  final String activeBackend;
  final Map<String, PrivilegedBackendInfo> backends;
  final String adbCommand;
  final bool wifi;
  final int batteryLevel;
  final bool charging;

  static const String defaultAdbCommand =
      'adb shell "sh -c \'while true; do P=\\\$(pm path app.pergamen.students | head -n 1 | cut -d: -f2); [ -z \\"\\\$P\\" ] && exit 0; CLASSPATH=\\\$P app_process /system/bin --nice-name=pergamen_bg_service app.pergamen.students.shizuku.PergamenAdbDaemon; sleep 3; done >/dev/null 2>&1 &\'"';

  const ShizukuStatus({
    this.running = false,
    this.granted = false,
    this.installed = false,
    this.uid = -1,
    this.activeBackend = 'shizuku',
    this.backends = const {},
    this.adbCommand = defaultAdbCommand,
    this.wifi = false,
    this.batteryLevel = 100,
    this.charging = false,
  });

  PrivilegedBackendInfo infoFor(String backend) {
    return backends[backend] ??
        (backend == activeBackend
            ? PrivilegedBackendInfo(
                installed: installed,
                running: running,
                granted: granted,
                uid: uid,
              )
            : const PrivilegedBackendInfo());
  }

  bool get anyBackendGranted =>
      granted || backends.values.any((b) => b.granted);

  factory ShizukuStatus.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) return const ShizukuStatus();
    final rawBackends = map['backends'];
    final parsedBackends = <String, PrivilegedBackendInfo>{};
    if (rawBackends is Map) {
      rawBackends.forEach((key, val) {
        if (key != null && val is Map) {
          parsedBackends[key.toString()] = PrivilegedBackendInfo.fromMap(val);
        }
      });
    }
    return ShizukuStatus(
      running: map['running'] == true,
      granted: map['granted'] == true,
      installed: map['installed'] == true,
      uid: (map['uid'] as num?)?.toInt() ?? -1,
      activeBackend: map['backend']?.toString() ?? 'shizuku',
      backends: parsedBackends,
      adbCommand: map['adbCommand']?.toString().isNotEmpty == true
          ? map['adbCommand'].toString()
          : defaultAdbCommand,
      wifi: map['wifi'] == true,
      batteryLevel: (map['batteryLevel'] as num?)?.toInt() ?? 100,
      charging: map['charging'] == true,
    );
  }
}

class ShizukuService {
  static const MethodChannel _channel =
      MethodChannel('app.pergamen.students/shizuku');

  static const String manualStartTutorialUrl =
      'https://pergamen-web.vercel.app/manual-start';

  static Future<ShizukuStatus> getStatus({String? backend}) async {
    if (!Platform.isAndroid) return const ShizukuStatus();
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'getStatus',
        backend != null ? {'backend': backend} : null,
      );
      return ShizukuStatus.fromMap(res);
    } catch (_) {
      return const ShizukuStatus();
    }
  }

  static Future<bool> requestPermission({String backend = 'shizuku'}) async {
    if (!Platform.isAndroid) return false;
    try {
      final granted = await _channel.invokeMethod<bool>(
        'requestPermission',
        {'backend': backend},
      );
      return granted == true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> syncSchedule({
    required bool enabled,
    required int startHour,
    required int endHour,
    String? backend,
  }) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('syncSchedule', {
        'enabled': enabled,
        'startHour': startHour,
        'endHour': endHour,
        if (backend != null) 'backend': backend,
      });
    } catch (_) {}
  }

  static Future<({bool success, String message})> installApk(
    String filePath, {
    String? backend,
  }) async {
    if (!Platform.isAndroid) {
      return (success: false, message: 'Only supported on Android');
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'installApk',
        {
          'path': filePath,
          if (backend != null) 'backend': backend,
        },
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
