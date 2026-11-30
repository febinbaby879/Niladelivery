import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class AppLogger {
  static void info(String tag, String message) {
    debugPrint('[Nila][$tag] $message');
  }

  static void error(
    String tag,
    Object error, [
    StackTrace? stackTrace,
  ]) {
    if (error is FirebaseAuthException) {
      debugPrint(
        '[Nila][$tag] FirebaseAuthException(${error.code}): ${error.message}',
      );
    } else if (error is FirebaseException) {
      debugPrint(
        '[Nila][$tag] FirebaseException(${error.plugin}/${error.code}): ${error.message}',
      );
    } else {
      debugPrint('[Nila][$tag] ERROR: $error');
    }
    if (stackTrace != null) {
      debugPrint('[Nila][$tag] StackTrace:\n$stackTrace');
    }
  }
}
