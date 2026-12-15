import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';

import '../../../models/book_record.dart';
import '../../../models/highlight.dart';
import '../../../models/note.dart';
import '../../settings/providers/theme_provider.dart';
import '../providers/reader_provider.dart';
import '../services/pdf_page_preloader.dart';
import '../widgets/annotation_layer.dart';
import '../widgets/page_curl_widget.dart';
import '../widgets/pdf_page_view.dart';
import '../widgets/reader_drawer.dart';

class ReaderScreen extends ConsumerStatefulWidget {
  final BookRecord book;
  final int? initialPageOverride;

  const ReaderScreen({
    super.key,
    required this.book,
    this.initialPageOverride,
  });

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  late final BookRecord _activeBook;
  late final PdfPagePreloader _preloader;
  late final PageCurlController _curlController;

  bool _initialized = false;
  bool _isHighlightMode = false;
  HighlightColor _activeHighlightColor = HighlightColor.amber;

  @override
  void initState() {
    super.initState();
    _activeBook = widget.initialPageOverride != null
        ? widget.book.copyWith(currentPage: widget.initialPageOverride!)
        : widget.book;
    _preloader = PdfPagePreloader(filePath: _activeBook.filePath);
    _curlController = PageCurlController();
    _preloader.addListener(_onPreloaderChanged);

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final mq = MediaQuery.of(context);
      final renderWidth = mq.size.width * mq.devicePixelRatio.clamp(1.5, 2.5);
      final initialPage = ref.read(readerProvider(_activeBook)).currentPage;

      unawaited(
        _preloader.initialize(
          initialPage: initialPage,
          renderWidthPx: renderWidth,
          precacheContext: context,
        ),
      );
    }
  }

  void _onPreloaderChanged() {
    if (!mounted) return;
    if (_preloader.isReady && _preloader.pageCount > 0) {
      ref
          .read(readerProvider(_activeBook).notifier)
          .syncPageCount(_preloader.pageCount);
    }
    setState(() {});
  }

  @override
  void dispose() {

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _preloader.removeListener(_onPreloaderChanged);
    _preloader.dispose();
    _curlController.dispose();
    super.dispose();
  }

  Color _paperBackColorFor(AppReadingTheme theme) {
    switch (theme) {
      case AppReadingTheme.light:
        return const Color(0xFFF2EFE8);
      case AppReadingTheme.sepia:
        return const Color(0xFFE5DAC4);
      case AppReadingTheme.dark:
        return const Color(0xFF282522);
    }
  }

  Future<void> _handleBookmarkToggle() async {
    final added = await ref
        .read(readerProvider(_activeBook).notifier)
        .toggleBookmark();
    if (!mounted) return;

    ref.read(readerProvider(_activeBook).notifier).showOverlayTemporarily();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Text(
          added
              ? 'Halaman ${ref.read(readerProvider(_activeBook)).currentPage} ditandai'
              : 'Bookmark halaman dihapus',
        ),
      ),
    );
  }

  Future<void> _handleCreateOrEditNote({
    required int pageNumber,
    required Offset normalizedPos,
    Note? existingNote,
  }) async {
    final result = await showNoteEditorSheet(
      context: context,
      pageNumber: pageNumber,
      existingNote: existingNote,
    );
    if (!mounted || result == null) return;

    final notifier = ref.read(readerProvider(_activeBook).notifier);
    if (result.deleted && existingNote != null) {
      await notifier.deleteNote(existingNote.noteId);
    } else if (result.content != null) {
      await notifier.saveNote(
        existing: existingNote,
        pageNumber: pageNumber,
        normalizedPosition: normalizedPos,
        content: result.content!,
      );
    }
  }

  Future<void> _handleHighlightTap(Highlight highlight) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Highlight?'),
        content: Text(
          'Hapus highlight ${highlight.color.label} pada halaman ${highlight.pageNumber}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (shouldDelete == true) {
      await ref
          .read(readerProvider(_activeBook).notifier)
          .deleteHighlight(highlight.highlightId);
    }
  }

  void _jumpToPage(int pageNumber) {
    _curlController.jumpToPage(pageNumber);
    unawaited(_preloader.preloadWindow(pageNumber, precacheContext: context));
  }

  @override
  Widget build(BuildContext context) {
    final readerState = ref.watch(readerProvider(_activeBook));
    final readingTheme = ref.watch(themeProvider);
    final theme = Theme.of(context);
    final showTopChrome = readerState.showOverlay || _isHighlightMode;
    return Scaffold(
      key: _scaffoldKey,
      extendBody: true,
      extendBodyBehindAppBar: true,

      endDrawerEnableOpenDragGesture: false,
      endDrawer: ReaderDrawer(
        book: _activeBook,
        currentPage: readerState.currentPage,
        pageCount: readerState.pageCount,
        preloader: _preloader,
        bookmarks: readerState.bookmarks,
        notes: readerState.notes,
        onJumpToPage: _jumpToPage,
        onDeleteBookmark: (id) {
          ref.read(readerProvider(_activeBook).notifier).deleteBookmark(id);
        },
        onOpenNote: (note) {
          Future.delayed(const Duration(milliseconds: 220), () {
            if (!mounted) return;
            _handleCreateOrEditNote(
              pageNumber: note.pageNumber,
              normalizedPos: Offset(note.x, note.y),
              existingNote: note,
            );
          });
        },
        onDeleteNote: (id) {
          ref.read(readerProvider(_activeBook).notifier).deleteNote(id);
        },
      ),
      body: MediaQuery.removePadding(
        context: context,
        removeTop: true,
        removeBottom: true,
        removeLeft: true,
        removeRight: true,
        child: Stack(
          fit: StackFit.expand,
          children: [

            if (_preloader.error != null)
              _ReaderErrorView(message: _preloader.error!)
            else if (!_preloader.isReady)
              const Center(child: CircularProgressIndicator())
            else
              PageCurlWidget(
                pageCount: readerState.pageCount,
                initialPage: readerState.currentPage,
                controller: _curlController,
                isCurlEnabled: !_isHighlightMode,
                paperBackColor: _paperBackColorFor(readingTheme),
                onCenterTap: () {
                  ref
                      .read(readerProvider(_activeBook).notifier)
                      .toggleOverlay();
                },
                onPageChanged: (newPage) {
                  ref
                      .read(readerProvider(_activeBook).notifier)
                      .onPageChanged(newPage);
                  unawaited(
                    _preloader.preloadWindow(newPage, precacheContext: context),
                  );
                },
                pageBuilder: (context, pageNumber) {
                  return PdfPageView(
                    preloader: _preloader,
                    pageNumber: pageNumber,
                    readingTheme: readingTheme,
                    overlayBuilder: (context, pageSize) {
                      return AnnotationLayer(
                        pageSize: pageSize,
                        highlights: readerState.highlightsOnPage(pageNumber),
                        notes: readerState.notesOnPage(pageNumber),
                        isHighlightMode: _isHighlightMode,
                        activeHighlightColor: _activeHighlightColor,
                        onHighlightCreated: (normalizedRect) {
                          ref
                              .read(readerProvider(_activeBook).notifier)
                              .addHighlight(
                                pageNumber: pageNumber,
                                normalizedRect: normalizedRect,
                                color: _activeHighlightColor,
                              );
                        },
                        onHighlightTap: _handleHighlightTap,
                        onNoteCreateRequested: (normalizedPos) {
                          _handleCreateOrEditNote(
                            pageNumber: pageNumber,
                            normalizedPos: normalizedPos,
                          );
                        },
                        onNoteTap: (note) {
                          _handleCreateOrEditNote(
                            pageNumber: note.pageNumber,
                            normalizedPos: Offset(note.x, note.y),
                            existingNote: note,
                          );
                        },
                      );
                    },
                  );
                },
              ),

            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                ignoring: !showTopChrome,
                child: AnimatedOpacity(
                  opacity: showTopChrome ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  child: AnimatedSlide(
                    offset: showTopChrome
                        ? Offset.zero
                        : const Offset(0, -0.25),
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          decoration: BoxDecoration(

                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                theme.colorScheme.surface.withValues(
                                  alpha: 0.85,
                                ),
                                theme.colorScheme.surface.withValues(
                                  alpha: 0.0,
                                ),
                              ],
                            ),
                          ),
                          child: SafeArea(
                            bottom: false,
                            child: SizedBox(
                              height: kToolbarHeight,
                              child: Row(
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.chevron_left),
                                    tooltip: 'Kembali',
                                    onPressed: () => Navigator.pop(context),
                                  ),
                                  Expanded(
                                    child: Text(
                                      widget.book.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: _isHighlightMode
                                        ? 'Keluar Mode Highlight'
                                        : 'Mode Highlight',
                                    icon: Icon(
                                      Icons.border_color_outlined,
                                      size: 20,
                                      color: _isHighlightMode
                                          ? _activeHighlightColor.solidColor
                                          : null,
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        _isHighlightMode = !_isHighlightMode;
                                      });
                                    },
                                  ),

                                  IconButton(
                                    tooltip: 'Tema: ${readingTheme.label}',
                                    icon: Icon(readingTheme.icon, size: 20),
                                    onPressed: () {
                                      ref
                                          .read(themeProvider.notifier)
                                          .cycleTheme();
                                      ref
                                          .read(
                                            readerProvider(_activeBook)
                                                .notifier,
                                          )
                                          .showOverlayTemporarily();
                                    },
                                  ),
                                  IconButton(
                                    tooltip: readerState.isCurrentPageBookmarked
                                        ? 'Hapus Bookmark'
                                        : 'Tandai Halaman',
                                    icon: Icon(
                                      readerState.isCurrentPageBookmarked
                                          ? Icons.bookmark
                                          : Icons.bookmark_border,
                                      color: readerState.isCurrentPageBookmarked
                                          ? theme.colorScheme.primary
                                          : null,
                                    ),
                                    onPressed: _handleBookmarkToggle,
                                  ),
                                  IconButton(
                                    tooltip: 'Daftar Isi, Thumbnail & Catatan',
                                    icon: const Icon(Icons.menu, size: 20),
                                    onPressed: () {
                                      _scaffoldKey.currentState
                                          ?.openEndDrawer();
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (_isHighlightMode)
                          _HighlightToolbar(
                            activeColor: _activeHighlightColor,
                            onColorSelected: (color) {
                              setState(() {
                                _activeHighlightColor = color;
                              });
                            },
                            onDone: () {
                              setState(() {
                                _isHighlightMode = false;
                              });
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            Positioned(
              left: 0,
              right: 0,
              bottom: 24,
              child: SafeArea(
                top: false,
                child: Center(
                  child: IgnorePointer(
                    ignoring: !readerState.showOverlay,
                    child: AnimatedOpacity(
                      opacity: readerState.showOverlay ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOut,
                      child: AnimatedSlide(
                        offset: readerState.showOverlay
                            ? Offset.zero
                            : const Offset(0, 0.35),
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOut,
                        child: _BottomPagePill(
                          currentPage: readerState.currentPage,
                          pageCount: readerState.pageCount,
                          onPrevious: readerState.currentPage > 1
                              ? () {
                                  ref
                                      .read(
                                        readerProvider(_activeBook).notifier,
                                      )
                                      .showOverlayTemporarily();
                                  _curlController.previousPage();
                                }
                              : null,
                          onNext:
                              readerState.currentPage < readerState.pageCount
                              ? () {
                                  ref
                                      .read(
                                        readerProvider(_activeBook).notifier,
                                      )
                                      .showOverlayTemporarily();
                                  _curlController.nextPage();
                                }
                              : null,
                        ),
                      ),
                    ),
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

class _HighlightToolbar extends StatelessWidget {
  final HighlightColor activeColor;
  final ValueChanged<HighlightColor> onColorSelected;
  final VoidCallback onDone;

  const _HighlightToolbar({
    required this.activeColor,
    required this.onColorSelected,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Seret untuk highlight:',
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 10),
          for (final color in HighlightColor.values)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: GestureDetector(
                onTap: () => onColorSelected(color),
                child: Tooltip(
                  message: color.label,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: color.solidColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: activeColor == color
                            ? theme.colorScheme.onSurface
                            : Colors.transparent,
                        width: 2.2,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onDone,
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            child: const Text('Selesai'),
          ),
        ],
      ),
    );
  }
}

class _BottomPagePill extends StatelessWidget {
  final int currentPage;
  final int pageCount;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  const _BottomPagePill({
    required this.currentPage,
    required this.pageCount,
    this.onPrevious,
    this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.chevron_left, size: 18),
            color: onPrevious != null ? Colors.white : Colors.white30,
            onPressed: onPrevious,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              'Halaman $currentPage dari $pageCount',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.chevron_right, size: 18),
            color: onNext != null ? Colors.white : Colors.white30,
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}

class _ReaderErrorView extends StatelessWidget {
  final String message;

  const _ReaderErrorView({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Kembali ke Rak Buku'),
            ),
          ],
        ),
      ),
    );
  }
}
