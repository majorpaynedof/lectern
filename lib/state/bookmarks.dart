import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/abs_api.dart';
import '../bookmarks.dart';

/// Your bookmarks, kept on the server. A copy is kept on this PC so they
/// show while offline, and changes made offline wait here until the server
/// can be reached.
class BookmarkStore extends ChangeNotifier {
  List<Bookmark> _server = [];
  List<PendingBookmark> _pending = [];
  AbsApi? _api;
  bool _sending = false;

  /// The change being sent right now. Kept out of [_pending] so a change
  /// made meanwhile can't be folded into one that's already on its way.
  PendingBookmark? _inFlight;

  List<PendingBookmark> get _allPending => [if (_inFlight != null) _inFlight!, ..._pending];

  static const _cacheKey = 'bookmarks.cache';
  static const _pendingKey = 'bookmarks.pending';

  bool get hasPending => _pending.isNotEmpty || _inFlight != null;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _server = _decodeList(prefs.getString(_cacheKey), Bookmark.fromJson);
      _pending = _decodeList(prefs.getString(_pendingKey), PendingBookmark.fromJson);
      notifyListeners();
    } catch (e) {
      debugPrint('Could not read saved bookmarks: $e');
    }
  }

  /// The server answered /api/me: take its bookmarks and send anything
  /// that was waiting.
  void online(AbsApi api, List<Bookmark> fromServer) {
    _api = api;
    _server = fromServer;
    notifyListeners();
    _save();
    send();
  }

  void signedOut() {
    _api = null;
    _server = [];
    _pending = [];
    notifyListeners();
    _save();
  }

  /// One book's bookmarks, earliest first.
  List<Bookmark> forItem(String itemId) => withPending(_server, _allPending, itemId);

  /// Adds a bookmark at [time] (whole seconds). If there's already one within
  /// a few seconds, nothing is added and that one is returned with
  /// `added: false`.
  ({Bookmark bookmark, bool added}) add(String itemId, double time, String title) {
    final t = time.floorToDouble().clamp(0, double.infinity).toDouble();
    final near = nearbyBookmark(forItem(itemId), t);
    if (near != null) return (bookmark: near, added: false);
    _queue(PendingBookmark(BookmarkChange.add, itemId, t, title));
    return (bookmark: Bookmark(itemId: itemId, time: t, title: title), added: true);
  }

  /// Puts back a bookmark that was just removed (Undo).
  void restore(Bookmark b) => _queue(PendingBookmark(BookmarkChange.add, b.itemId, b.time, b.title));

  void rename(Bookmark b, String title) {
    final t = title.trim();
    if (t.isEmpty || t == b.title) return;
    _queue(PendingBookmark(BookmarkChange.rename, b.itemId, b.time, t));
  }

  void remove(Bookmark b) => _queue(PendingBookmark(BookmarkChange.remove, b.itemId, b.time));

  void _queue(PendingBookmark p) {
    _pending = queueChange(_pending, p);
    notifyListeners();
    _save();
    send();
  }

  /// Sends waiting changes, oldest first. Stops at the first one the server
  /// can't be reached for; the rest go next time.
  Future<void> send() async {
    final api = _api;
    if (api == null || _sending) return;
    _sending = true;
    try {
      while (_pending.isNotEmpty) {
        final p = _pending.removeAt(0);
        _inFlight = p;
        try {
          switch (p.change) {
            case BookmarkChange.add:
              await api.addBookmark(p.itemId, p.time, p.title);
            case BookmarkChange.rename:
              await api.renameBookmark(p.itemId, p.time, p.title);
            case BookmarkChange.remove:
              await api.removeBookmark(p.itemId, p.time);
          }
          _applySent(p);
        } on AbsApiException catch (e) {
          final s = e.status ?? 0;
          if (s >= 400 && s < 500 && s != 401 && s != 408 && s != 429) {
            // The server said no for good (the book or bookmark is gone,
            // or not allowed): drop this change rather than retry forever.
            debugPrint('Bookmark change dropped (${p.change.name} at ${p.time}): $e');
            if (p.change == BookmarkChange.remove) _applySent(p); // already gone
          } else {
            debugPrint('Bookmark change not sent yet: $e');
            _pending.insert(0, p);
            break;
          }
        } catch (e) {
          debugPrint('Bookmark change not sent yet (server unreachable): $e');
          _pending.insert(0, p);
          break;
        } finally {
          _inFlight = null;
        }
        notifyListeners();
        await _save();
      }
    } finally {
      _sending = false;
      notifyListeners();
      await _save();
    }
  }

  /// Keeps our copy of the server's list in step with what was just sent.
  void _applySent(PendingBookmark p) {
    final rest = _server.where((b) => b.key != p.key).toList();
    switch (p.change) {
      case BookmarkChange.add:
        final old = _server.where((b) => b.key == p.key).firstOrNull;
        rest.add(Bookmark(
          itemId: p.itemId,
          time: p.time,
          title: p.title,
          createdAt: old?.createdAt ?? DateTime.now().millisecondsSinceEpoch,
        ));
      case BookmarkChange.rename:
        final old = _server.where((b) => b.key == p.key).firstOrNull;
        if (old != null) rest.add(old.copyWith(title: p.title));
      case BookmarkChange.remove:
        break;
    }
    _server = rest;
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, jsonEncode([for (final b in _server) b.toJson()]));
      await prefs.setString(_pendingKey, jsonEncode([for (final p in _allPending) p.toJson()]));
    } catch (e) {
      debugPrint('Could not save bookmarks: $e');
    }
  }

  static List<T> _decodeList<T>(String? raw, T? Function(Object?) read) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return [];
      return list.map(read).whereType<T>().toList();
    } catch (_) {
      return [];
    }
  }
}
