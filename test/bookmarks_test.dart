// Tests for bookmarks. Run with: flutter test
import 'package:flutter_test/flutter_test.dart';
import 'package:lectern/bookmarks.dart';

Bookmark bm(double t, [String title = 'x', String id = 'book']) => Bookmark(itemId: id, time: t, title: title);

PendingBookmark add(double t, [String title = 'x', String id = 'book']) =>
    PendingBookmark(BookmarkChange.add, id, t, title);
PendingBookmark rename(double t, String title, [String id = 'book']) =>
    PendingBookmark(BookmarkChange.rename, id, t, title);
PendingBookmark remove(double t, [String id = 'book']) => PendingBookmark(BookmarkChange.remove, id, t);

void main() {
  group('reading the server\'s bookmarks', () {
    test('from /api/me', () {
      final list = bookmarksFromMe({
        'bookmarks': [
          {'libraryItemId': 'a', 'time': 754, 'title': 'Good bit', 'createdAt': 1700000000000},
          {'libraryItemId': 'b', 'time': 12.5, 'title': 'Other'},
        ],
      });
      expect(list.length, 2);
      expect(list[0].itemId, 'a');
      expect(list[0].time, 754.0);
      expect(list[0].createdAt, 1700000000000);
      expect(list[1].time, 12.5);
    });

    test('skips broken entries and copes with none', () {
      expect(bookmarksFromMe({}), isEmpty);
      expect(
        bookmarksFromMe({
          'bookmarks': [
            {'time': 5, 'title': 'no book'},
            {'libraryItemId': 'a', 'title': 'no time'},
            'junk',
            {'libraryItemId': 'a', 'time': 5, 'title': 'ok'},
          ],
        }).length,
        1,
      );
    });

    test('a saved copy reads back the same', () {
      final b = Bookmark(itemId: 'a', time: 90, title: 'T', createdAt: 5);
      final back = Bookmark.fromJson(b.toJson())!;
      expect(back.key, b.key);
      expect(back.title, 'T');
      expect(back.createdAt, 5);
    });
  });

  test('time in the address matches what the server stored', () {
    expect(timeText(754), '754');
    expect(timeText(754.0), '754');
    expect(timeText(754.25), '754.25');
    expect(bookmarkKey('a', 10), bookmarkKey('a', 10.0));
  });

  group('names', () {
    test('chapter and time', () {
      expect(defaultBookmarkTitle(3725.9, 'Chapter 27'), 'Chapter 27 · 1:02:05');
    });
    test('no chapter name', () {
      expect(defaultBookmarkTitle(65, null), 'Bookmark at 1:05');
      expect(defaultBookmarkTitle(65, '  '), 'Bookmark at 1:05');
    });
  });

  group('pressing Bookmark twice', () {
    test('within a few seconds finds the one already there', () {
      final list = [bm(100), bm(200)];
      expect(nearbyBookmark(list, 102)?.time, 100);
      expect(nearbyBookmark(list, 197)?.time, 200);
    });
    test('further away does not', () {
      expect(nearbyBookmark([bm(100)], 104), isNull);
      expect(nearbyBookmark([], 5), isNull);
    });
    test('picks the closest', () {
      expect(nearbyBookmark([bm(100), bm(104)], 103)?.time, 104);
    });
  });

  group('waiting changes fold together', () {
    test('rename of an unsent bookmark just changes its name', () {
      final q = queueChange([add(10, 'old')], rename(10, 'new'));
      expect(q.length, 1);
      expect(q[0].change, BookmarkChange.add);
      expect(q[0].title, 'new');
    });

    test('removing an unsent bookmark drops both', () {
      expect(queueChange([add(10)], remove(10)), isEmpty);
    });

    test('two renames keep the last', () {
      final q = queueChange([rename(10, 'a')], rename(10, 'b'));
      expect(q.single.title, 'b');
    });

    test('remove then Undo becomes an add at the end', () {
      final q = queueChange([remove(10), add(50)], add(10, 'back'));
      expect(q.map((p) => p.change).toList(), [BookmarkChange.add, BookmarkChange.add]);
      expect(q.last.time, 10);
      expect(q.last.title, 'back');
    });

    test('rename then remove sends just the remove', () {
      final q = queueChange([rename(10, 'a')], remove(10));
      expect(q.single.change, BookmarkChange.remove);
    });

    test('other bookmarks are left alone', () {
      final q = queueChange([add(10), add(20)], remove(10));
      expect(q.single.time, 20);
      expect(queueChange([add(10, 'x', 'a')], remove(10, 'b')).length, 2);
    });

    test('saved waiting changes read back the same', () {
      final p = PendingBookmark.fromJson(rename(12.5, 'n').toJson())!;
      expect(p.change, BookmarkChange.rename);
      expect(p.time, 12.5);
      expect(p.title, 'n');
      expect(PendingBookmark.fromJson({'change': 'nope', 'itemId': 'a', 'time': 1}), isNull);
    });
  });

  group('what the list shows', () {
    test('server bookmarks plus waiting changes, earliest first', () {
      final server = [bm(300, 'c'), bm(100, 'a'), bm(50, 'other book', 'other')];
      final shown = withPending(server, [add(200, 'b'), rename(100, 'A'), remove(300)], 'book');
      expect(shown.map((b) => b.title).toList(), ['A', 'b']);
    });

    test('renaming one that is not there does nothing', () {
      expect(withPending([], [rename(5, 'x')], 'book'), isEmpty);
    });

    test('adding at the same time as an existing one replaces its name', () {
      final shown = withPending([bm(10, 'old')], [add(10, 'new')], 'book');
      expect(shown.single.title, 'new');
    });
  });
}
