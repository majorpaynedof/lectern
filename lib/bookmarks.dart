/// Bookmarks: a named spot in a book. Kept on the Audiobookshelf server
/// (per user), so they show up in the web app and the phone apps too.
///
/// The server finds a bookmark by book + exact time, so the time is the
/// bookmark's identity. Bookmarks made here use whole seconds; ones made
/// elsewhere may have fractions, which are kept exactly as the server sent
/// them.
library;

class Bookmark {
  const Bookmark({required this.itemId, required this.time, required this.title, this.createdAt = 0});

  final String itemId;
  final double time;
  final String title;

  /// Milliseconds since 1970 (as the server stores it). 0 if unknown.
  final int createdAt;

  static Bookmark? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['libraryItemId']?.toString();
    final t = j['time'];
    if (id == null || id.isEmpty || t is! num || !t.isFinite) return null;
    final title = j['title']?.toString() ?? '';
    final created = j['createdAt'];
    return Bookmark(
      itemId: id,
      time: t.toDouble(),
      title: title,
      createdAt: created is num ? created.toInt() : 0,
    );
  }

  Map<String, dynamic> toJson() => {'libraryItemId': itemId, 'time': time, 'title': title, 'createdAt': createdAt};

  Bookmark copyWith({String? title}) => Bookmark(itemId: itemId, time: time, title: title ?? this.title, createdAt: createdAt);

  String get key => bookmarkKey(itemId, time);
}

String bookmarkKey(String itemId, double time) => '$itemId@${timeText(time)}';

/// The time as the server writes it: "754" for whole seconds, "754.25"
/// otherwise. Used in the address when removing a bookmark, where the
/// server compares it exactly.
String timeText(double t) => t == t.roundToDouble() ? t.toInt().toString() : t.toString();

/// Reads the bookmarks from /api/me (or /api/me/bookmarks).
List<Bookmark> bookmarksFromMe(Map<String, dynamic> me) {
  final list = me['bookmarks'];
  if (list is! List) return const [];
  return list.map(Bookmark.fromJson).whereType<Bookmark>().toList();
}

/// The name a new bookmark gets: the chapter it's in, or just the time when
/// the book has no chapter names.
String defaultBookmarkTitle(double time, String? chapterTitle) {
  final ch = chapterTitle?.trim() ?? '';
  final at = _clock(time);
  return ch.isEmpty ? 'Bookmark at $at' : '$ch · $at';
}

String _clock(double seconds) {
  final s = seconds.isFinite && seconds > 0 ? seconds.floor() : 0;
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final sec = (s % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$sec' : '$m:$sec';
}

/// A bookmark already this close (seconds) to a new one counts as the same
/// spot, so pressing the button twice doesn't make two.
const bookmarkNearby = 3.0;

Bookmark? nearbyBookmark(Iterable<Bookmark> existing, double time) {
  Bookmark? best;
  for (final b in existing) {
    final d = (b.time - time).abs();
    if (d <= bookmarkNearby && (best == null || d < (best.time - time).abs())) best = b;
  }
  return best;
}

// ---------------------------------------------------------------------------
// Changes not yet on the server (made offline, or while the server was
// briefly unreachable). Sent in order when it's reachable again.

enum BookmarkChange { add, rename, remove }

class PendingBookmark {
  const PendingBookmark(this.change, this.itemId, this.time, [this.title = '']);
  final BookmarkChange change;
  final String itemId;
  final double time;
  final String title;

  String get key => bookmarkKey(itemId, time);

  Map<String, dynamic> toJson() => {'change': change.name, 'itemId': itemId, 'time': time, 'title': title};

  static PendingBookmark? fromJson(Object? j) {
    if (j is! Map) return null;
    final c = BookmarkChange.values.where((v) => v.name == j['change']).firstOrNull;
    final id = j['itemId']?.toString();
    final t = j['time'];
    if (c == null || id == null || t is! num) return null;
    return PendingBookmark(c, id, t.toDouble(), j['title']?.toString() ?? '');
  }
}

/// Adds a change to the waiting list, folding it into an earlier change to
/// the same bookmark: renaming one that hasn't been sent yet just changes
/// its name; removing one that was never sent drops both.
List<PendingBookmark> queueChange(List<PendingBookmark> pending, PendingBookmark next) {
  final out = [...pending];
  final i = out.lastIndexWhere((p) => p.key == next.key);
  if (i < 0) return out..add(next);
  final prev = out[i];
  switch ((prev.change, next.change)) {
    case (BookmarkChange.add, BookmarkChange.rename):
      out[i] = PendingBookmark(BookmarkChange.add, next.itemId, next.time, next.title);
    case (BookmarkChange.add, BookmarkChange.remove):
      out.removeAt(i);
    case (BookmarkChange.rename, BookmarkChange.rename):
      out[i] = next;
    default:
      // remove then add (put back), rename then remove, ...: the later one
      // decides. Adding is "make sure it exists with this name" on the
      // server, so this is safe in any order.
      out
        ..removeAt(i)
        ..add(next);
  }
  return out;
}

/// What the bookmarks of one book look like with the waiting changes
/// applied, oldest spot first.
List<Bookmark> withPending(Iterable<Bookmark> server, Iterable<PendingBookmark> pending, String itemId) {
  final byKey = {for (final b in server) if (b.itemId == itemId) b.key: b};
  for (final p in pending) {
    if (p.itemId != itemId) continue;
    switch (p.change) {
      case BookmarkChange.add:
        byKey[p.key] = Bookmark(itemId: itemId, time: p.time, title: p.title, createdAt: byKey[p.key]?.createdAt ?? 0);
      case BookmarkChange.rename:
        final b = byKey[p.key];
        if (b != null) byKey[p.key] = b.copyWith(title: p.title);
      case BookmarkChange.remove:
        byKey.remove(p.key);
    }
  }
  return byKey.values.toList()..sort((a, b) => a.time.compareTo(b.time));
}
