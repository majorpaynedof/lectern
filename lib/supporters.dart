import 'package:flutter/services.dart';

/// Names thanked under Appearance → About. They live in
/// assets/supporters.txt, one per line, so adding one is just typing it.
Future<List<String>> loadSupporters() async {
  try {
    return parseSupporters(await rootBundle.loadString('assets/supporters.txt'));
  } catch (_) {
    return const [];
  }
}

/// One name per line; blank lines and lines starting with # are skipped.
List<String> parseSupporters(String text) => [
      for (final line in text.split('\n'))
        if (line.trim().isNotEmpty && !line.trim().startsWith('#')) line.trim(),
    ];
