import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Keeps what Lectern notes while running (the messages that show in the
/// console during development) in a small file, so a problem in an
/// installed copy can be looked into: %APPDATA%\Lectern\Lectern\lectern.log.
/// The previous run's file is kept as lectern-previous.log. Sign-in tokens
/// are blanked out before anything is written.
class AppLog {
  AppLog._();

  static IOSink? _sink;
  static String? folder;

  static Future<void> start() async {
    try {
      final dir = await getApplicationSupportDirectory();
      await dir.create(recursive: true);
      folder = dir.path;
      final file = File('${dir.path}${Platform.pathSeparator}lectern.log');
      final previous = File('${dir.path}${Platform.pathSeparator}lectern-previous.log');
      if (await file.exists()) {
        if (await previous.exists()) await previous.delete();
        await file.rename(previous.path);
      }
      final sink = File(file.path).openWrite();
      _sink = sink;
      var written = 0;
      final original = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) {
        original(message, wrapWidth: wrapWidth);
        if (message == null || written > _maxBytes) return;
        final line = '${DateTime.now().toIso8601String().substring(0, 19)}  ${redact(message)}\n';
        written += line.length;
        sink.write(line);
        if (written > _maxBytes) sink.write('(log full; the rest of this run is not kept)\n');
      };
      debugPrint('Lectern started (${Platform.operatingSystemVersion}).');
    } catch (e) {
      debugPrint('Could not start the log file: $e');
    }
  }

  static const _maxBytes = 2 * 1024 * 1024;

  /// Blanks out sign-in tokens (in addresses and in "Bearer ..." headers).
  static String redact(String s) => s
      .replaceAll(RegExp(r'token=[^&\s"]+', caseSensitive: false), 'token=…')
      .replaceAll(RegExp(r'Bearer\s+[^\s"]+', caseSensitive: false), 'Bearer …');

  static Future<void> flush() async {
    try {
      await _sink?.flush();
    } catch (_) {}
  }
}
