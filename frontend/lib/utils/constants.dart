import 'package:flutter/foundation.dart';
import 'dart:io' show Platform;
import 'dart:html' as html; // hanya aktif saat web

class AppConstants {
  static const String appName = 'Toko Rizki';

  // URL otomatis berdasarkan platform
  static String get apiBaseUrl {
    // Flutter Web
    if (kIsWeb) {
      return "http://localhost:5000";
    }

    // Android Emulator
    if (Platform.isAndroid) {
      return "http://10.0.2.2:5000";
    }

    // Windows / Linux / Mac Desktop
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      return "http://localhost:5000";
    }

    // iOS Emulator
    if (Platform.isIOS) {
      return "http://localhost:5000";
    }

    return "http://localhost:5000";
  }
}
