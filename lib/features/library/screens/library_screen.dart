import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/book_record.dart';
import '../../../models/bookmark.dart';
import '../../../models/highlight.dart';
import '../../../models/note.dart';
import '../../reader/screens/reader_screen.dart';
import '../../settings/providers/theme_provider.dart';
import '../providers/library_provider.dart';
import '../widgets/book_card.dart';
import '../widgets/editorial_header.dart';
import '../widgets/empty_library_view.dart';

enum _NotesFilter { all, highlights, notes, bookmarks }

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  int _selectedNavIndex = 0;
  bool _isSearching = false;
  _NotesFilter _notesFilter = _NotesFilter.all;
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleImportPdf() async {
    final book = await ref.read(libraryControllerProvider.notifier).importPdf();
    if (!mounted) return;

    final actionState = ref.read(libraryControllerProvider);
    if (actionState.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(actionState.errorMessage!),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
      return;
    }

    if (book != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '"${book.title}" ditambahkan (${book.pageCount} hal.)',
          ),
        ),
      );
    }
  }

  Future<void> _confirmDelete(BookRecord book) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Buku?'),
        content: Text(
          'Hapus "${book.title}" beserta semua highlight, catatan, dan bookmark?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(libraryControllerProvider.notifier).deleteBook(book);
    }
  }

  void _openReader(BookRecord book, {int? pageNumber}) {
    ref.read(libraryControllerProvider.notifier).markOpened(book);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReaderScreen(
          book: book,
          initialPageOverride: pageNumber,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final actionState = ref.watch(libraryControllerProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            IndexedStack(
              index: _selectedNavIndex,
              children: [
                _buildHomeTab(context),
                _buildLibraryTab(context),
                _buildNotesTab(context),
                _buildMoreTab(context),
              ],
            ),
            if (actionState.isImporting)
              Container(
                color: Colors.black.withValues(alpha: 0.35),
                child: Center(
                  child: Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: 28, vertical: 22),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 16),
                          Text(
                            'Mengimpor PDF & mengekstrak sampul...',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: _selectedNavIndex == 1
          ? FloatingActionButton.extended(
              onPressed: actionState.isImporting ? null : _handleImportPdf,
              backgroundColor: colorScheme.primary,
              foregroundColor: colorScheme.onPrimary,
              shape: const StadiumBorder(),
              icon: const Icon(Icons.add, size: 20),
              label: const Text(
                'Import PDF',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            )
          : null,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          border: Border(
            top: BorderSide(color: colorScheme.outlineVariant, width: 0.8),
          ),
        ),
        child: NavigationBar(
          height: 66,
          backgroundColor: theme.cardColor,
          indicatorColor: Colors.transparent,
          selectedIndex: _selectedNavIndex,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: (index) {
            setState(() {
              _selectedNavIndex = index;
            });
          },
          destinations: [
            NavigationDestination(
              icon: Icon(
                Icons.home_outlined,
                color: colorScheme.onSurfaceVariant,
              ),
              selectedIcon: Icon(Icons.home, color: colorScheme.primary),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(
                Icons.library_books_outlined,
                color: colorScheme.onSurfaceVariant,
              ),
              selectedIcon: Icon(
                Icons.library_books,
                color: colorScheme.primary,
              ),
              label: 'Library',
            ),
            NavigationDestination(
              icon: Icon(
                Icons.explore_outlined,
                color: colorScheme.onSurfaceVariant,
              ),
              selectedIcon: Icon(Icons.explore, color: colorScheme.primary),
              label: 'Notes',
            ),
            NavigationDestination(
              icon: Icon(
                Icons.grid_view_outlined,
                color: colorScheme.onSurfaceVariant,
              ),
              selectedIcon: Icon(Icons.grid_view, color: colorScheme.primary),
              label: 'More',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeTab(BuildContext context) {
    final booksAsync = ref.watch(booksStreamProvider);
    final readingTheme = ref.watch(themeProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EditorialBrandBar(
          onSearchTap: () {
            setState(() {
              _selectedNavIndex = 1;
              _isSearching = true;
            });
          },
          trailingAction: IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Tema: ${readingTheme.label}',
            icon: CircleAvatar(
              radius: 14,
              backgroundColor: colorScheme.surfaceContainerHighest,
              child: Icon(
                readingTheme.icon,
                size: 15,
                color: colorScheme.onSurface,
              ),
            ),
            onPressed: () => ref.read(themeProvider.notifier).cycleTheme(),
          ),
        ),
        Expanded(
          child: booksAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text('Gagal memuat: $err')),
            data: (books) {
              if (books.isEmpty) {
                return EmptyLibraryView(onImportTap: _handleImportPdf);
              }

              final current = books.first;
              final pct = (current.progress * 100).round();
              final remainingPages =
                  (current.pageCount - current.currentPage).clamp(0, 99999);

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Continue reading',
                      style: AppTheme.serifDisplay(
                        fontSize: 30,
                        fontWeight: FontWeight.w500,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 22),

                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          flex: 7,
                          child: GestureDetector(
                            onTap: () => _openReader(current),
                            child: AspectRatio(
                              aspectRatio: 0.72,
                              child: BookCoverThumbnail(
                                coverPath: current.coverImagePath,
                                title: current.title,
                                width: double.infinity,
                                height: double.infinity,
                                borderRadius: 12,
                                cacheWidth: 640,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 18),
                        Expanded(
                          flex: 3,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'QUIETER\nPEOPLE\nSEE A\nBRIGHTER\nWORLD.',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  letterSpacing: 1.5,
                                  height: 1.55,
                                  fontSize: 10,
                                  color: colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 10),
                              const TerracottaRule(width: 24),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Expanded(
                          child: Text(
                            current.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.serifDisplay(
                              fontSize: 21,
                              fontWeight: FontWeight.w500,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '$pct%',
                          style: AppTheme.serifDisplay(
                            fontSize: 20,
                            fontWeight: FontWeight.w500,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: current.progress,
                        minHeight: 4.5,
                        backgroundColor: colorScheme.surfaceContainerHighest,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          colorScheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Page ${current.currentPage} of ${current.pageCount}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          remainingPages == 0
                              ? 'Completed'
                              : '$remainingPages pages left',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),

                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => _openReader(current),
                        style: FilledButton.styleFrom(
                          backgroundColor: colorScheme.primary,
                          foregroundColor: colorScheme.onPrimary,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: const StadiumBorder(),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Continue reading',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(width: 6),
                            Icon(Icons.chevron_right, size: 19),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildLibraryTab(BuildContext context) {
    final booksAsync = ref.watch(filteredBooksProvider);
    final activeFilter = ref.watch(libraryFilterProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EditorialBrandBar(
          searchIcon: _isSearching ? Icons.close : Icons.search,
          onSearchTap: () {
            setState(() {
              _isSearching = !_isSearching;
              if (!_isSearching) {
                _searchController.clear();
                ref.read(librarySearchQueryProvider.notifier).state = '';
              }
            });
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your library',
                style: AppTheme.serifDisplay(
                  fontSize: 30,
                  fontWeight: FontWeight.w500,
                  color: colorScheme.onSurface,
                ),
              ),
              if (_isSearching) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _searchController,
                  autofocus: true,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Cari judul atau penulis...',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    filled: true,
                    fillColor: colorScheme.surfaceContainerHighest,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: (value) {
                    ref.read(librarySearchQueryProvider.notifier).state = value;
                  },
                ),
              ],
              const SizedBox(height: 14),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final filter in LibraryFilter.values) ...[
                      EditorialFilterPill(
                        label: filter.label,
                        selected: activeFilter == filter,
                        onTap: () {
                          ref.read(libraryFilterProvider.notifier).state =
                              filter;
                        },
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: booksAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text('Terjadi kesalahan: $err')),
            data: (books) {
              if (books.isEmpty) {
                if (_searchController.text.isNotEmpty ||
                    activeFilter != LibraryFilter.all) {
                  return Center(
                    child: Text(
                      'Tidak ada buku di kategori ini.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  );
                }
                return EmptyLibraryView(onImportTap: _handleImportPdf);
              }

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
                itemCount: books.length,
                separatorBuilder: (_, _) => Divider(
                  height: 1,
                  color: colorScheme.outlineVariant,
                ),
                itemBuilder: (context, index) {
                  final book = books[index];
                  return BookCard(
                    book: book,
                    onTap: () => _openReader(book),
                    onDelete: () => _confirmDelete(book),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildNotesTab(BuildContext context) {
    final booksAsync = ref.watch(booksStreamProvider);
    final highlightsAsync = ref.watch(allHighlightsStreamProvider);
    final notesAsync = ref.watch(allNotesStreamProvider);
    final bookmarksAsync = ref.watch(allBookmarksStreamProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final booksById = <String, BookRecord>{
      for (final b in booksAsync.valueOrNull ?? const <BookRecord>[])
        b.bookId: b,
    };

    final highlights = highlightsAsync.valueOrNull ?? const <Highlight>[];
    final notes = notesAsync.valueOrNull ?? const <Note>[];
    final bookmarks = bookmarksAsync.valueOrNull ?? const <Bookmark>[];

    final entries = <_EditorialNoteEntry>[
      if (_notesFilter == _NotesFilter.all ||
          _notesFilter == _NotesFilter.notes)
        for (final n in notes)
          _EditorialNoteEntry(
            timestamp: n.updatedAt,
            book: booksById[n.bookId],
            pageNumber: n.pageNumber,
            title: 'Note · Hal. ${n.pageNumber}',
            body: n.content,
            kind: _EntryKind.note,
          ),
      if (_notesFilter == _NotesFilter.all ||
          _notesFilter == _NotesFilter.highlights)
        for (final h in highlights)
          _EditorialNoteEntry(
            timestamp: h.createdAt,
            book: booksById[h.bookId],
            pageNumber: h.pageNumber,
            title: 'Highlight (${h.color.label})',
            body: h.comment?.isNotEmpty == true
                ? h.comment!
                : 'Tandai teks pada halaman ${h.pageNumber}.',
            kind: _EntryKind.highlight,
            accentColor: h.color.solidColor,
          ),
      if (_notesFilter == _NotesFilter.all ||
          _notesFilter == _NotesFilter.bookmarks)
        for (final bm in bookmarks)
          _EditorialNoteEntry(
            timestamp: bm.createdAt,
            book: booksById[bm.bookId],
            pageNumber: bm.pageNumber,
            title: bm.label?.isNotEmpty == true
                ? bm.label!
                : 'Bookmark · Halaman ${bm.pageNumber}',
            body: 'Halaman ${bm.pageNumber} tersimpan untuk dibaca ulang.',
            kind: _EntryKind.bookmark,
          ),
    ]..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EditorialBrandBar(
          trailingAction: IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.more_horiz, color: colorScheme.onSurface),
            onPressed: () {
              setState(() => _selectedNavIndex = 3);
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Reading notes',
                style: AppTheme.serifDisplay(
                  fontSize: 30,
                  fontWeight: FontWeight.w500,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 14),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    EditorialFilterPill(
                      label: 'All',
                      selected: _notesFilter == _NotesFilter.all,
                      onTap: () =>
                          setState(() => _notesFilter = _NotesFilter.all),
                    ),
                    const SizedBox(width: 8),
                    EditorialFilterPill(
                      label: 'Highlights',
                      selected: _notesFilter == _NotesFilter.highlights,
                      onTap: () => setState(
                          () => _notesFilter = _NotesFilter.highlights),
                    ),
                    const SizedBox(width: 8),
                    EditorialFilterPill(
                      label: 'Notes',
                      selected: _notesFilter == _NotesFilter.notes,
                      onTap: () =>
                          setState(() => _notesFilter = _NotesFilter.notes),
                    ),
                    const SizedBox(width: 8),
                    EditorialFilterPill(
                      label: 'Bookmarks',
                      selected: _notesFilter == _NotesFilter.bookmarks,
                      onTap: () =>
                          setState(() => _notesFilter = _NotesFilter.bookmarks),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: entries.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      'Belum ada catatan, highlight, atau markah.\nTekan & tahan halaman saat membaca untuk membuat catatan.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  itemCount: entries.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final item = entries[index];
                    return _EditorialNoteCard(
                      entry: item,
                      onTap: item.book == null
                          ? null
                          : () => _openReader(
                                item.book!,
                                pageNumber: item.pageNumber,
                              ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildMoreTab(BuildContext context) {
    final readingTheme = ref.watch(themeProvider);
    final booksCount = ref.watch(booksStreamProvider).valueOrNull?.length ?? 0;
    final notesCount =
        ref.watch(allNotesStreamProvider).valueOrNull?.length ?? 0;
    final highlightsCount =
        ref.watch(allHighlightsStreamProvider).valueOrNull?.length ?? 0;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const EditorialBrandBar(),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              Text(
                'Reading settings',
                style: AppTheme.serifDisplay(
                  fontSize: 30,
                  fontWeight: FontWeight.w500,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TEMA BACA',
                      style: theme.textTheme.labelSmall?.copyWith(
                        letterSpacing: 1.6,
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        for (final mode in AppReadingTheme.values) ...[
                          Expanded(
                            child: EditorialFilterPill(
                              label: mode.label,
                              selected: readingTheme == mode,
                              onTap: () => ref
                                  .read(themeProvider.notifier)
                                  .setTheme(mode),
                            ),
                          ),
                          if (mode != AppReadingTheme.values.last)
                            const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _StatItem(label: 'Books', value: '$booksCount'),
                    _StatItem(label: 'Highlights', value: '$highlightsCount'),
                    _StatItem(label: 'Notes', value: '$notesCount'),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _handleImportPdf,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Import PDF Book'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

enum _EntryKind { note, highlight, bookmark }

class _EditorialNoteEntry {
  final int timestamp;
  final BookRecord? book;
  final int pageNumber;
  final String title;
  final String body;
  final _EntryKind kind;
  final Color? accentColor;

  const _EditorialNoteEntry({
    required this.timestamp,
    required this.book,
    required this.pageNumber,
    required this.title,
    required this.body,
    required this.kind,
    this.accentColor,
  });
}

class _EditorialNoteCard extends StatelessWidget {
  final _EditorialNoteEntry entry;
  final VoidCallback? onTap;

  const _EditorialNoteCard({
    required this.entry,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final dateStr = DateFormat('MMM d').format(
      DateTime.fromMillisecondsSinceEpoch(entry.timestamp),
    );
    final bookTitle = entry.book?.title ?? 'Buku';

    return Material(
      color: theme.cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colorScheme.outlineVariant, width: 0.9),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: entry.kind == _EntryKind.highlight ||
                  entry.kind == _EntryKind.bookmark
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            '"${entry.body}"',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.serifDisplay(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w500,
                              color: colorScheme.onSurface,
                              height: 1.4,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          entry.kind == _EntryKind.bookmark
                              ? Icons.bookmark
                              : Icons.bookmark_border,
                          size: 18,
                          color: entry.accentColor ?? colorScheme.primary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '$bookTitle · Page ${entry.pageNumber}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        Text(
                          dateStr,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BookCoverThumbnail(
                      coverPath: entry.book?.coverImagePath,
                      title: bookTitle,
                      width: 54,
                      height: 76,
                      borderRadius: 8,
                      cacheWidth: 240,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  entry.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.more_horiz,
                                size: 16,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            entry.body,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  '$bookTitle · Page ${entry.pageNumber}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              Text(
                                dateStr,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label;
  final String value;

  const _StatItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Text(
          value,
          style: AppTheme.serifDisplay(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: colorScheme.primary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}
