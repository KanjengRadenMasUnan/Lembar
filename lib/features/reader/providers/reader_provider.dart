import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/book_record.dart';
import '../../../models/bookmark.dart';
import '../../../models/highlight.dart';
import '../../../models/note.dart';
import '../../../services/database_service.dart';

class ReaderState {
  final BookRecord book;
  final int currentPage;
  final int pageCount;
  final bool showOverlay;
  final List<Highlight> highlights;
  final List<Note> notes;
  final List<Bookmark> bookmarks;

  const ReaderState({
    required this.book,
    required this.currentPage,
    required this.pageCount,
    this.showOverlay = true,
    this.highlights = const [],
    this.notes = const [],
    this.bookmarks = const [],
  });

  bool get isCurrentPageBookmarked =>
      bookmarks.any((b) => b.pageNumber == currentPage);

  List<Highlight> highlightsOnPage(int page) =>
      highlights.where((h) => h.pageNumber == page).toList();

  List<Note> notesOnPage(int page) =>
      notes.where((n) => n.pageNumber == page).toList();

  ReaderState copyWith({
    BookRecord? book,
    int? currentPage,
    int? pageCount,
    bool? showOverlay,
    List<Highlight>? highlights,
    List<Note>? notes,
    List<Bookmark>? bookmarks,
  }) {
    return ReaderState(
      book: book ?? this.book,
      currentPage: currentPage ?? this.currentPage,
      pageCount: pageCount ?? this.pageCount,
      showOverlay: showOverlay ?? this.showOverlay,
      highlights: highlights ?? this.highlights,
      notes: notes ?? this.notes,
      bookmarks: bookmarks ?? this.bookmarks,
    );
  }
}

class ReaderNotifier extends FamilyNotifier<ReaderState, BookRecord> {
  Timer? _hideOverlayTimer;

  @override
  ReaderState build(BookRecord arg) {
    ref.onDispose(() {
      _hideOverlayTimer?.cancel();
    });

    final initialPage = arg.currentPage.clamp(
      1,
      arg.pageCount > 0 ? arg.pageCount : 1,
    );
    Future.microtask(_loadAnnotationsAndBookmarks);
    _scheduleOverlayAutoHide();

    return ReaderState(
      book: arg,
      currentPage: initialPage,
      pageCount: arg.pageCount > 0 ? arg.pageCount : 1,
      showOverlay: true,
    );
  }

  Future<void> _loadAnnotationsAndBookmarks() async {
    final results = await Future.wait([
      DatabaseService.getHighlightsForBook(arg.bookId),
      DatabaseService.getNotesForBook(arg.bookId),
      DatabaseService.getBookmarksForBook(arg.bookId),
    ]);

    state = state.copyWith(
      highlights: results[0] as List<Highlight>,
      notes: results[1] as List<Note>,
      bookmarks: results[2] as List<Bookmark>,
    );
  }

  Future<void> onPageChanged(int newPage) async {
    final clamped = newPage.clamp(1, state.pageCount);
    if (clamped == state.currentPage) return;

    state = state.copyWith(currentPage: clamped);
    if (state.showOverlay) {
      _scheduleOverlayAutoHide();
    }
    await DatabaseService.updateBookProgress(arg.bookId, clamped);
  }

  void syncPageCount(int actualCount) {
    if (actualCount <= 0 || actualCount == state.pageCount) return;
    state = state.copyWith(
      pageCount: actualCount,
      currentPage: state.currentPage.clamp(1, actualCount),
    );
  }

  void toggleOverlay() {
    final nextVisible = !state.showOverlay;
    state = state.copyWith(showOverlay: nextVisible);
    if (nextVisible) {
      _scheduleOverlayAutoHide();
    } else {
      _hideOverlayTimer?.cancel();
    }
  }

  void showOverlayTemporarily() {
    if (!state.showOverlay) {
      state = state.copyWith(showOverlay: true);
    }
    _scheduleOverlayAutoHide();
  }

  void _scheduleOverlayAutoHide() {
    _hideOverlayTimer?.cancel();
    _hideOverlayTimer = Timer(const Duration(seconds: 3), () {
      state = state.copyWith(showOverlay: false);
    });
  }

  Future<bool> toggleBookmark({String? label}) async {
    final added = await DatabaseService.toggleBookmark(
      arg.bookId,
      state.currentPage,
      label: label,
    );
    final updated = await DatabaseService.getBookmarksForBook(arg.bookId);
    state = state.copyWith(bookmarks: updated);
    return added;
  }

  Future<void> deleteBookmark(String bookmarkId) async {
    await DatabaseService.deleteBookmark(bookmarkId);
    final updated = await DatabaseService.getBookmarksForBook(arg.bookId);
    state = state.copyWith(bookmarks: updated);
  }

  Future<void> addHighlight({
    required int pageNumber,
    required Rect normalizedRect,
    required HighlightColor color,
    String? comment,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final suffix = math.Random().nextInt(9999).toString().padLeft(4, '0');
    final highlight = Highlight(
      highlightId: '${arg.bookId}_hl_${now}_$suffix',
      bookId: arg.bookId,
      pageNumber: pageNumber,
      x: normalizedRect.left.clamp(0.0, 1.0),
      y: normalizedRect.top.clamp(0.0, 1.0),
      width: normalizedRect.width.clamp(0.0, 1.0),
      height: normalizedRect.height.clamp(0.0, 1.0),
      color: color,
      comment: comment,
      createdAt: now,
    );
    await DatabaseService.saveHighlight(highlight);
    final updated = await DatabaseService.getHighlightsForBook(arg.bookId);
    state = state.copyWith(highlights: updated);
  }

  Future<void> deleteHighlight(String highlightId) async {
    await DatabaseService.deleteHighlight(highlightId);
    final updated = await DatabaseService.getHighlightsForBook(arg.bookId);
    state = state.copyWith(highlights: updated);
  }

  Future<void> saveNote({
    Note? existing,
    required int pageNumber,
    required Offset normalizedPosition,
    required String content,
  }) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    final suffix = math.Random().nextInt(9999).toString().padLeft(4, '0');

    final note = existing != null
        ? existing.copyWith(content: trimmed, updatedAt: now)
        : Note(
            noteId: '${arg.bookId}_note_${now}_$suffix',
            bookId: arg.bookId,
            pageNumber: pageNumber,
            x: normalizedPosition.dx.clamp(0.0, 1.0),
            y: normalizedPosition.dy.clamp(0.0, 1.0),
            content: trimmed,
            createdAt: now,
            updatedAt: now,
          );

    await DatabaseService.saveNote(note);
    final updated = await DatabaseService.getNotesForBook(arg.bookId);
    state = state.copyWith(notes: updated);
  }

  Future<void> deleteNote(String noteId) async {
    await DatabaseService.deleteNote(noteId);
    final updated = await DatabaseService.getNotesForBook(arg.bookId);
    state = state.copyWith(notes: updated);
  }

  Future<void> refreshAnnotations() async {
    await _loadAnnotationsAndBookmarks();
  }
}

final readerProvider =
    NotifierProvider.family<ReaderNotifier, ReaderState, BookRecord>(
      ReaderNotifier.new,
    );
