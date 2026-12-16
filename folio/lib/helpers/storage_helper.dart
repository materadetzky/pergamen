// ignore_for_file: avoid_print

import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

class StorageHelper {
  static Future<bool> write(String path, Uint8List data) async {
    try {
      final file = File(path);
      await file.parent.create(recursive: true);
      await file.writeAsBytes(data);
      return true;
    } catch (error) {
      print("ERROR: StorageHelper.write: $error");
      return false;
    }
  }

  static Future<String> downloadsPath() async {
    final dir = await getTemporaryDirectory();
    return dir.path;
  }
}
