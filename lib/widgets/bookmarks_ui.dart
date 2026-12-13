import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../bookmarks.dart';
import '../state/bookmarks.dart';
import '../state/player_controller.dart';
import '../theme.dart';
import '../util.dart';
import 'toast.dart';

void _snack(BuildContext context, String text, {SnackBarAction? action}) =>
    showToast(ScaffoldMessenger.of(context), text, action: action);

/// The B key adds a bookmark anywhere in Lectern while a book is loaded,
/// except while you're typing in a box. Returns false so the key still
/// reaches everything else.
bool bookmarkKey(KeyEvent e, BuildContext context) {
  if (e is! KeyDownEvent || e.logicalKey != LogicalKeyboardKey.keyB) return false;
  final k = HardwareKeyboard.instance;
  if (k.isControlPressed || k.isAltPressed || k.isMetaPressed || k.isShiftPressed) return false;
  final focus = FocusManager.instance.primaryFocus?.context;
  if (focus != null && (focus.widget is EditableText || focus.findAncestorWidgetOfExactType<EditableText>() != null)) {
    return false;
  }
  if (context.read<PlayerController>().session == null) return false;
  addBookmarkHere(context);
  return false;
}

/// Adds a bookmark where the player is now, named after the chapter.
void addBookmarkHere(BuildContext context) {
  final player = context.read<PlayerController>();
  final s = player.session;
  if (s == null) return;
  final store = context.read<BookmarkStore>();
  final root = Navigator.of(context, rootNavigator: true).context;
  final t = player.position.value;
  final r = store.add(s.libraryItemId, t, defaultBookmarkTitle(t, player.chapterAt(t)?.title));
  if (!r.added) {
    _snack(context, 'There\'s already a bookmark here: ${r.bookmark.title}');
    return;
  }
  _snack(
    context,
    'Bookmark added at ${formatDuration(r.bookmark.time)}',
    // The snack bar can outlive this screen or dialog, so rename from the
    // app's top level.
    action: SnackBarAction(label: 'Rename', onPressed: () => renameBookmark(root, r.bookmark)),
  );
}

Future<void> renameBookmark(BuildContext context, Bookmark b) async {
  final store = context.read<BookmarkStore>();
  final ctrl = TextEditingController(text: b.title);
  final name = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Rename bookmark'),
      content: SizedBox(
        width: 420,
        child: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 200,
          decoration: InputDecoration(helperText: 'At ${formatDuration(b.time)}'),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.of(ctx).pop(ctrl.text), child: const Text('Save')),
      ],
    ),
  );
  ctrl.dispose();
  if (name != null) store.rename(b, name);
}

void removeBookmark(BuildContext context, Bookmark b) {
  final store = context.read<BookmarkStore>();
  store.remove(b);
  _snack(context, 'Bookmark removed', action: SnackBarAction(label: 'Undo', onPressed: () => store.restore(b)));
}

/// One bookmark in a list: tap to go there; rename and remove on the right.
class BookmarkTile extends StatelessWidget {
  const BookmarkTile({super.key, required this.bookmark, required this.onTap, this.active = false});
  final Bookmark bookmark;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final b = bookmark;
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      selected: active,
      selectedTileColor: context.colors.accentSoft,
      selectedColor: context.colors.accent,
      leading: Icon(Icons.bookmark_rounded, color: context.colors.accent),
      title: Text(b.title.isEmpty ? 'Bookmark' : b.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      // Names Lectern gives already end with the time; don't show it twice.
      subtitle: b.title.contains(formatDuration(b.time))
          ? null
          : Text(formatDuration(b.time),
              style: TextStyle(color: context.colors.muted, fontFeatures: [FontFeature.tabularFigures()])),
      onTap: onTap,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Rename',
            icon: const Icon(Icons.edit_outlined, size: 20),
            onPressed: () => renameBookmark(context, b),
          ),
          IconButton(
            tooltip: 'Remove',
            icon: const Icon(Icons.delete_outline_rounded, size: 20),
            onPressed: () => removeBookmark(context, b),
          ),
        ],
      ),
    );
  }
}

/// The player's list of bookmarks for the book that's playing.
void showBookmarks(BuildContext context) {
  showDialog(
    context: context,
    builder: (ctx) {
      final player = ctx.watch<PlayerController>();
      final s = player.session;
      final list = s == null ? const <Bookmark>[] : ctx.watch<BookmarkStore>().forItem(s.libraryItemId);
      return Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 620),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 16, 8),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text('Bookmarks', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: s == null ? null : () => addBookmarkHere(ctx),
                      icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                      label: const Text('Add here'),
                    ),
                  ],
                ),
              ),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                  child: Text(
                    'No bookmarks in this book yet. Press "Add here" (or B anywhere in Lectern) to mark the spot. '
                    'Bookmarks are kept on your server, so they also show in the web app and the phone apps.',
                    style: TextStyle(color: ctx.colors.muted, height: 1.5),
                  ),
                )
              else
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                    itemCount: list.length,
                    itemBuilder: (_, i) => BookmarkTile(
                      bookmark: list[i],
                      onTap: () {
                        player.seekTo(list[i].time);
                        Navigator.of(ctx).pop();
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
