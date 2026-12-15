import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../models/book_record.dart';
import '../../../models/bookmark.dart';
import '../../../models/note.dart';
import '../services/pdf_outline_extractor.dart';
import '../services/pdf_page_preloader.dart';

class ReaderDrawer extends StatefulWidget {
  final BookRecord book;
  final int currentPage;
  final int pageCount;
  final PdfPagePreloader preloader;
  final List<Bookmark> bookmarks;
  final List<Note> notes;
  final ValueChanged<int> onJumpToPage;
  final ValueChanged<String> onDeleteBookmark;
  final ValueChanged<Note> onOpenNote;
  final ValueChanged<String> onDeleteNote;

  const ReaderDrawer({
    super.key,
    required this.book,
    required this.currentPage,
    required this.pageCount,
    required this.preloader,
    required this.bookmarks,
    required this.notes,
    required this.onJumpToPage,
    required this.onDeleteBookmark,
    required this.onOpenNote,
    required this.onDeleteNote,
  });

  @override
  State<ReaderDrawer> createState() => _ReaderDrawerState();
}

class _ReaderDrawerState extends State<ReaderDrawer> {
  late Future<List<PdfTocEntry>> _tocFuture;

  @override
  void initState() {
    super.initState();
    _tocFuture = PdfOutlineExtractor.extractToc(widget.book.filePath);
  }

  void _selectPage(int pageNumber) {
    Navigator.of(context).pop();
    widget.onJumpToPage(pageNumber);
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final drawerWidth = math.min(360.0, screenWidth * 0.86);
    final theme = Theme.of(context);

    return Drawer(
      width: drawerWidth,
      child: SafeArea(
        child: DefaultTabController(
          length: 4,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [

              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.book.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Halaman ${widget.currentPage} dari ${widget.pageCount}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),

              const TabBar(
                isScrollable: false,
                labelPadding: EdgeInsets.symmetric(horizontal: 4),
                tabs: [
                  Tab(icon: Icon(Icons.toc, size: 18), text: 'TOC'),
                  Tab(icon: Icon(Icons.grid_view_outlined, size: 18), text: 'Halaman'),
                  Tab(icon: Icon(Icons.bookmark_border, size: 18), text: 'Markah'),
                  Tab(icon: Icon(Icons.sticky_note_2_outlined, size: 18), text: 'Catatan'),
                ],
              ),
              const Divider(height: 1),

              Expanded(
                child: TabBarView(
                  children: [
                    _TocTab(
                      tocFuture: _tocFuture,
                      currentPage: widget.currentPage,
                      pageCount: widget.pageCount,
                      onSelectPage: _selectPage,
                    ),
                    _ThumbnailsTab(
                      preloader: widget.preloader,
                      pageCount: widget.pageCount,
                      currentPage: widget.currentPage,
                      onSelectPage: _selectPage,
                    ),
                    _BookmarksTab(
                      bookmarks: widget.bookmarks,
                      onSelectPage: _selectPage,
                      onDelete: widget.onDeleteBookmark,
                    ),
                    _NotesTab(
                      notes: widget.notes,
                      onSelectNote: (note) {
                        Navigator.of(context).pop();
                        widget.onJumpToPage(note.pageNumber);
                        widget.onOpenNote(note);
                      },
                      onDelete: widget.onDeleteNote,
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

class _TocTab extends StatefulWidget {
  final Future<List<PdfTocEntry>> tocFuture;
  final int currentPage;
  final int pageCount;
  final ValueChanged<int> onSelectPage;

  const _TocTab({
    required this.tocFuture,
    required this.currentPage,
    required this.pageCount,
    required this.onSelectPage,
  });

  @override
  State<_TocTab> createState() => _TocTabState();
}

class _TocTabState extends State<_TocTab> {
  final TextEditingController _jumpController = TextEditingController();

  @override
  void dispose() {
    _jumpController.dispose();
    super.dispose();
  }

  void _submitJump() {
    final parsed = int.tryParse(_jumpController.text.trim());
    if (parsed != null && parsed >= 1 && parsed <= widget.pageCount) {
      widget.onSelectPage(parsed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: [

        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _jumpController,
                  keyboardType: TextInputType.number,
                  onSubmitted: (_) => _submitJump(),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Lompat ke halaman (1–${widget.pageCount})',
                    prefixIcon: const Icon(Icons.tag, size: 16),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _submitJump,
                child: const Text('Buka'),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: FutureBuilder<List<PdfTocEntry>>(
            future: widget.tocFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final entries = snapshot.data ?? const [];
              if (entries.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.toc,
                          size: 40,
                          color: theme.colorScheme.onSurfaceVariant
                              .withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Daftar isi tidak tersedia di metadata PDF ini.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: entries.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final entry = entries[index];
                  final isCurrent = entry.pageNumber == widget.currentPage;

                  return ListTile(
                    dense: true,
                    selected: isCurrent,
                    contentPadding: EdgeInsets.only(
                      left: 16.0 + entry.depth * 14.0,
                      right: 16.0,
                    ),
                    title: Text(
                      entry.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight:
                            entry.depth == 0 ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                    trailing: Text(
                      '${entry.pageNumber}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () => widget.onSelectPage(entry.pageNumber),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ThumbnailsTab extends StatelessWidget {
  final PdfPagePreloader preloader;
  final int pageCount;
  final int currentPage;
  final ValueChanged<int> onSelectPage;

  const _ThumbnailsTab({
    required this.preloader,
    required this.pageCount,
    required this.currentPage,
    required this.onSelectPage,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        childAspectRatio: 0.68,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: pageCount,
      itemBuilder: (context, index) {
        final pageNumber = index + 1;
        return _ThumbnailTile(
          preloader: preloader,
          pageNumber: pageNumber,
          isSelected: pageNumber == currentPage,
          onTap: () => onSelectPage(pageNumber),
        );
      },
    );
  }
}

class _ThumbnailTile extends StatefulWidget {
  final PdfPagePreloader preloader;
  final int pageNumber;
  final bool isSelected;
  final VoidCallback onTap;

  const _ThumbnailTile({
    required this.preloader,
    required this.pageNumber,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_ThumbnailTile> createState() => _ThumbnailTileState();
}

class _ThumbnailTileState extends State<_ThumbnailTile> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final cached = widget.preloader.getCachedThumbnail(widget.pageNumber);
    if (cached != null) {
      _bytes = cached;
      return;
    }
    widget.preloader.ensureThumbnailRendered(widget.pageNumber).then((bytes) {
      if (!mounted || bytes == null) return;
      setState(() {
        _bytes = bytes;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return InkWell(
      onTap: widget.onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: widget.isSelected
                ? colorScheme.primary
                : colorScheme.outlineVariant,
            width: widget.isSelected ? 2.2 : 1,
          ),
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_bytes != null)
              Image.memory(
                _bytes!,
                fit: BoxFit.cover,
                gaplessPlayback: true,
              )
            else
              Center(
                child: Text(
                  '${widget.pageNumber}',
                  style: TextStyle(color: colorScheme.onSurfaceVariant),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                color: widget.isSelected
                    ? colorScheme.primary.withValues(alpha: 0.9)
                    : Colors.black54,
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  '${widget.pageNumber}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: widget.isSelected
                        ? colorScheme.onPrimary
                        : Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookmarksTab extends StatelessWidget {
  final List<Bookmark> bookmarks;
  final ValueChanged<int> onSelectPage;
  final ValueChanged<String> onDelete;

  const _BookmarksTab({
    required this.bookmarks,
    required this.onSelectPage,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (bookmarks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.bookmark_border,
                size: 40,
                color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
              ),
              const SizedBox(height: 12),
              Text(
                'Belum ada halaman yang ditandai.\nKetuk ikon markah di kanan atas untuk menyimpan.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: bookmarks.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final bm = bookmarks[index];
        final dt = DateTime.fromMillisecondsSinceEpoch(bm.createdAt);
        return ListTile(
          leading: CircleAvatar(
            radius: 18,
            child: Text(
              '${bm.pageNumber}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
          title: Text(
            bm.label?.isNotEmpty == true
                ? bm.label!
                : 'Halaman ${bm.pageNumber}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            DateFormat('dd MMM yyyy · HH:mm').format(dt),
            style: theme.textTheme.bodySmall,
          ),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline, size: 16),
            onPressed: () => onDelete(bm.bookmarkId),
          ),
          onTap: () => onSelectPage(bm.pageNumber),
        );
      },
    );
  }
}

class _NotesTab extends StatelessWidget {
  final List<Note> notes;
  final ValueChanged<Note> onSelectNote;
  final ValueChanged<String> onDelete;

  const _NotesTab({
    required this.notes,
    required this.onSelectNote,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (notes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.sticky_note_2_outlined,
                size: 40,
                color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
              ),
              const SizedBox(height: 12),
              Text(
                'Belum ada catatan margin.\nTekan & tahan di mana saja pada halaman untuk menambahkan catatan.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: notes.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final note = notes[index];
        final dt = DateTime.fromMillisecondsSinceEpoch(note.updatedAt);

        return ListTile(
          leading: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFFFB300).withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Hal. ${note.pageNumber}',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          title: Text(
            note.content,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            DateFormat('dd MMM yyyy · HH:mm').format(dt),
            style: theme.textTheme.bodySmall,
          ),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline, size: 16),
            onPressed: () => onDelete(note.noteId),
          ),
          onTap: () => onSelectNote(note),
        );
      },
    );
  }
}
