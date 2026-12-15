import 'dart:io';

import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';

import '../models/book_record.dart';
import '../models/bookmark.dart';
import '../models/highlight.dart';
import '../models/note.dart';

class DatabaseService {
  DatabaseService._();

  static late final Isar isar;
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;

    final dir = await getApplicationDocumentsDirectory();
    isar = await Isar.open(
      [
        BookRecordSchema,
        HighlightSchema,
        NoteSchema,
        BookmarkSchema,
      ],
      directory: dir.path,
      name: 'lembar_db',
    );
    _initialized = true;
  }

  static Future<List<BookRecord>> getAllBooks() async {
    return isar.bookRecords.where().sortByLastOpenedAtDesc().findAll();
  }

  static Stream<List<BookRecord>> watchAllBooks() {
    return isar.bookRecords
        .where()
        .sortByLastOpenedAtDesc()
        .watch(fireImmediately: true);
  }

  static Future<BookRecord?> getBookById(String bookId) async {
    return isar.bookRecords.filter().bookIdEqualTo(bookId).findFirst();
  }

  static Future<void> saveBook(BookRecord book) async {
    await isar.writeTxn(() async {
      await isar.bookRecords.put(book);
    });
  }

  static Future<void> updateBookProgress(String bookId, int currentPage) async {
    await isar.writeTxn(() async {
      final book = await isar.bookRecords
          .filter()
          .bookIdEqualTo(bookId)
          .findFirst();
      if (book != null) {
        book.currentPage = currentPage.clamp(1, book.pageCount);
        book.lastOpenedAt = DateTime.now().millisecondsSinceEpoch;
        await isar.bookRecords.put(book);
      }
    });
  }

  static Future<void> deleteBook(BookRecord book) async {
    await isar.writeTxn(() async {
      await isar.bookRecords.filter().bookIdEqualTo(book.bookId).deleteAll();
      await isar.highlights.filter().bookIdEqualTo(book.bookId).deleteAll();
      await isar.notes.filter().bookIdEqualTo(book.bookId).deleteAll();
      await isar.bookmarks.filter().bookIdEqualTo(book.bookId).deleteAll();
    });

    await _safeDeleteFile(book.filePath);
    if (book.coverImagePath != null) {
      await _safeDeleteFile(book.coverImagePath!);
    }
  }

  static Future<void> _safeDeleteFile(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {

    }
  }

  static Stream<List<Highlight>> watchAllHighlights() {
    return isar.highlights.where().watch(fireImmediately: true).map((list) {
      final sorted = List<Highlight>.from(list)
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return sorted;
    });
  }

  static Future<List<Highlight>> getHighlightsForBook(String bookId) async {
    return isar.highlights
        .filter()
        .bookIdEqualTo(bookId)
        .sortByCreatedAt()
        .findAll();
  }

  static Future<List<Highlight>> getHighlightsForPage(
    String bookId,
    int pageNumber,
  ) async {
    return isar.highlights
        .filter()
        .bookIdEqualTo(bookId)
        .and()
        .pageNumberEqualTo(pageNumber)
        .findAll();
  }

  static Future<void> saveHighlight(Highlight highlight) async {
    await isar.writeTxn(() async {
      await isar.highlights.put(highlight);
    });
  }

  static Future<void> deleteHighlight(String highlightId) async {
    await isar.writeTxn(() async {
      await isar.highlights
          .filter()
          .highlightIdEqualTo(highlightId)
          .deleteAll();
    });
  }

  static Stream<List<Note>> watchAllNotes() {
    return isar.notes.where().watch(fireImmediately: true).map((list) {
      final sorted = List<Note>.from(list)
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return sorted;
    });
  }

  static Future<List<Note>> getNotesForBook(String bookId) async {
    return isar.notes
        .filter()
        .bookIdEqualTo(bookId)
        .sortByPageNumber()
        .thenByCreatedAt()
        .findAll();
  }

  static Future<List<Note>> getNotesForPage(
    String bookId,
    int pageNumber,
  ) async {
    return isar.notes
        .filter()
        .bookIdEqualTo(bookId)
        .and()
        .pageNumberEqualTo(pageNumber)
        .findAll();
  }

  static Future<void> saveNote(Note note) async {
    await isar.writeTxn(() async {
      await isar.notes.put(note);
    });
  }

  static Future<void> deleteNote(String noteId) async {
    await isar.writeTxn(() async {
      await isar.notes.filter().noteIdEqualTo(noteId).deleteAll();
    });
  }

  static Stream<List<Bookmark>> watchAllBookmarks() {
    return isar.bookmarks.where().watch(fireImmediately: true).map((list) {
      final sorted = List<Bookmark>.from(list)
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return sorted;
    });
  }

  static Future<List<Bookmark>> getBookmarksForBook(String bookId) async {
    return isar.bookmarks
        .filter()
        .bookIdEqualTo(bookId)
        .sortByPageNumber()
        .findAll();
  }

  static Future<bool> isPageBookmarked(String bookId, int pageNumber) async {
    final existing = await isar.bookmarks
        .filter()
        .bookIdEqualTo(bookId)
        .and()
        .pageNumberEqualTo(pageNumber)
        .findFirst();
    return existing != null;
  }

  static Future<bool> toggleBookmark(
    String bookId,
    int pageNumber, {
    String? label,
  }) async {
    return isar.writeTxn(() async {
      final existing = await isar.bookmarks
          .filter()
          .bookIdEqualTo(bookId)
          .and()
          .pageNumberEqualTo(pageNumber)
          .findFirst();

      if (existing != null) {
        await isar.bookmarks.delete(existing.id);
        return false;
      }

      final now = DateTime.now().millisecondsSinceEpoch;
      final bookmark = Bookmark(
        bookmarkId: '${bookId}_bm_${pageNumber}_$now',
        bookId: bookId,
        pageNumber: pageNumber,
        label: label,
        createdAt: now,
      );
      await isar.bookmarks.put(bookmark);
      return true;
    });
  }

  static Future<void> deleteBookmark(String bookmarkId) async {
    await isar.writeTxn(() async {
      await isar.bookmarks.filter().bookmarkIdEqualTo(bookmarkId).deleteAll();
    });
  }
}
