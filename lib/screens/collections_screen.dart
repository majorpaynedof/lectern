import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../state/app_session.dart';
import '../state/player_controller.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/book_card.dart';
import '../widgets/series_card.dart' show CoverStack;

/// The library's collections and your own playlists, like the Collections
/// and Playlists pages in the Audiobookshelf web app.
class CollectionsScreen extends StatefulWidget {
  const CollectionsScreen({super.key, required this.library});
  final Library library;

  @override
  State<CollectionsScreen> createState() => _CollectionsScreenState();
}

class _CollectionsScreenState extends State<CollectionsScreen> {
  late Future<(List<BookList>, List<BookList>)> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<(List<BookList>, List<BookList>)> _load() async {
    final api = context.read<AppSession>().api!;
    final results = await Future.wait([
      api.collections(widget.library.id),
      // Playlists are optional: an older server without them still shows
      // the collections.
      api.playlists(widget.library.id).catchError((Object e) {
        debugPrint('Could not load playlists: $e');
        return <BookList>[];
      }),
    ]);
    return (results[0], results[1]);
  }

  void _reload() {
    // A block, not "=>": setState mustn't be handed back a Future.
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pal = context.colors;

    return Scaffold(
      body: FutureBuilder<(List<BookList>, List<BookList>)>(
        future: _future,
        builder: (context, snap) {
          final header = Padding(
            padding: const EdgeInsets.fromLTRB(40, 40, 40, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text('Collections',
                      style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800)),
                ),
                IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh_rounded), onPressed: _reload),
              ],
            ),
          );
          if (snap.connectionState != ConnectionState.done) {
            return Column(children: [header, const Expanded(child: Center(child: CircularProgressIndicator()))]);
          }
          if (snap.hasError) {
            return Column(children: [
              header,
              Expanded(
                child: Center(
                  child: Text('Could not load collections.\n${friendlyError(snap.error!)}',
                      textAlign: TextAlign.center, style: TextStyle(color: pal.muted)),
                ),
              ),
            ]);
          }
          final (collections, playlists) = snap.data!;
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: header),
              ..._section(
                context,
                title: 'Collections',
                lists: collections,
                empty: 'No collections in this library yet. Admins can make them in the Audiobookshelf web app: '
                    'select books, then "Add to collection". Everyone on the server sees them.',
              ),
              ..._section(
                context,
                title: 'Your playlists',
                lists: playlists,
                empty: 'You have no playlists in this library yet. Make one in the Audiobookshelf web app or a '
                    'phone app ("Add to playlist" on a book). Only you see your playlists.',
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 40)),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _section(BuildContext context,
      {required String title, required List<BookList> lists, required String empty}) {
    final theme = Theme.of(context);
    final pal = context.colors;
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(40, 28, 40, 16),
        sliver: SliverToBoxAdapter(
          child: Text(title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        ),
      ),
      if (lists.isEmpty)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(40, 0, 40, 8),
          sliver: SliverToBoxAdapter(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Text(empty, style: TextStyle(color: pal.muted, height: 1.5)),
            ),
          ),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(40, 0, 40, 8),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 200,
              mainAxisSpacing: 28,
              crossAxisSpacing: 26,
              childAspectRatio: 0.66,
            ),
            delegate: SliverChildBuilderDelegate(
              childCount: lists.length,
              (_, i) => _ListCard(
                list: lists[i],
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => BookListScreen(list: lists[i]),
                )),
              ),
            ),
          ),
        ),
    ];
  }
}

class _ListCard extends StatefulWidget {
  const _ListCard({required this.list, required this.onTap});
  final BookList list;
  final VoidCallback onTap;

  @override
  State<_ListCard> createState() => _ListCardState();
}

class _ListCardState extends State<_ListCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = widget.list;
    final n = l.books.length;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: AnimatedScale(
                scale: _hover ? 1.035 : 1,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                child: CoverStack(ids: [for (final b in l.books.take(3)) b.id]),
              ),
            ),
            const SizedBox(height: 10),
            Text(l.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text('$n ${n == 1 ? 'book' : 'books'}',
                style: theme.textTheme.bodySmall?.copyWith(color: context.colors.muted)),
          ],
        ),
      ),
    );
  }
}

/// One collection or playlist: its books in order, with a button that
/// picks up at the first one you haven't finished.
class BookListScreen extends StatelessWidget {
  const BookListScreen({super.key, required this.list});
  final BookList list;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pal = context.colors;
    final session = context.watch<AppSession>();
    final books = list.books;
    final finished = books.where((b) => session.finished.contains(b.id)).length;
    final next = books.where((b) => !session.finished.contains(b.id)).firstOrNull;
    final description = stripHtml(list.description);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(28, 24, 40, 0),
            sliver: SliverToBoxAdapter(
              child: Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(40, 12, 40, 8),
            sliver: SliverToBoxAdapter(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  SizedBox(
                    width: 220,
                    height: 220,
                    child: CoverStack(ids: [for (final b in books.take(3)) b.id], radius: 14),
                  ),
                  const SizedBox(width: 36),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(list.isPlaylist ? 'PLAYLIST' : 'COLLECTION',
                            style: theme.textTheme.labelMedium?.copyWith(color: pal.accent, letterSpacing: 1.4)),
                        const SizedBox(height: 6),
                        Text(list.name,
                            style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800, height: 1.1)),
                        const SizedBox(height: 10),
                        Text(
                          '${books.length} ${books.length == 1 ? 'book' : 'books'}'
                          '  ·  ${formatDuration(list.duration, compact: true)}'
                          '${finished > 0 ? '  ·  $finished finished' : ''}',
                          style: theme.textTheme.bodyMedium?.copyWith(color: pal.muted),
                        ),
                        if (description.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(description,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(color: pal.textSoft, height: 1.5)),
                        ],
                        const SizedBox(height: 22),
                        if (next != null)
                          FilledButton.icon(
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: Text(finished == 0 && (session.progress[next.id] ?? 0) == 0
                                ? 'Play ${next.title}'
                                : 'Continue with ${next.title}'),
                            onPressed: session.api == null
                                ? null
                                : () => context.read<PlayerController>().play(session.api!, session.deviceId, next.id),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (books.isEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(40, 28, 40, 48),
              sliver: SliverToBoxAdapter(
                child: Text('No audiobooks in this one yet.', style: TextStyle(color: pal.muted)),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(40, 28, 40, 48),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 190,
                  mainAxisSpacing: 26,
                  crossAxisSpacing: 24,
                  childAspectRatio: 0.64,
                ),
                delegate: SliverChildBuilderDelegate(
                  childCount: books.length,
                  (_, i) => BookCard(book: books[i]),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
