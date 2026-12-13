import 'dart:async';

import 'package:flutter/material.dart';

/// Shows a message at the bottom of the window that goes away by itself,
/// even when it has a button such as Undo. (Newer Flutter versions keep a
/// message with a button on screen until it's clicked.)
void showToast(
  ScaffoldMessengerState messenger,
  String text, {
  SnackBarAction? action,
  Duration duration = const Duration(seconds: 6),
}) {
  messenger.hideCurrentSnackBar();
  final c = messenger.showSnackBar(SnackBar(
    content: Text(text),
    action: action,
    duration: duration,
    behavior: SnackBarBehavior.floating,
  ));
  var closed = false;
  c.closed.then((_) => closed = true);
  Timer(duration, () {
    if (closed) return;
    try {
      c.close();
    } catch (_) {
      // Already on its way out.
    }
  });
}
