import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/book_record.dart' as model;
import '../models/bookmark.dart' as model;
import '../models/highlight.dart' as model;
import '../models/note.dart' as model;
import 'lembar_database.dart' as db;

class DatabaseService {
  DatabaseService._();

  static late final db.LembarDatabase _db;
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;

    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'lembar.sqlite'));
    _db = db.LembarDatabase(NativeDatabase.createInBackground(file));
    _initialized = true;
  }

  static model.BookRecord _mapBook(db.BookRecord row) => model.BookRecord(
        id: row.id,
        bookId: row.bookId,
        title: row.title,
        author: row.author,
        filePath: row.filePath,
        fileName: row.fileName,
        fileSize: row.fileSize,
        pageCount: row.pageCount,
        currentPage: row.currentPage,
        coverImagePath: row.coverImagePath,
        addedAt: row.addedAt,
        lastOpenedAt: row.lastOpenedAt,
        isSample: row.isSample,
      );

  static model.Highlight _mapHighlight(db.Highlight row) => model.Highlight(
        id: row.id,
        highlightId: row.highlightId,
        bookId: row.bookId,
        pageNumber: row.pageNumber,
        x: row.x,
        y: row.y,
        width: row.width,
        height: row.height,
        color: model.HighlightColor.values.firstWhere(
          (c) => c.name == row.color,
          orElse: () => model.HighlightColor.amber,
        ),
        comment: row.comment,
        createdAt: row.createdAt,
      );

  static model.Note _mapNote(db.Note row) => model.Note(
        id: row.id,
        noteId: row.noteId,
        bookId: row.bookId,
        pageNumber: row.pageNumber,
        x: row.x,
        y: row.y,
        content: row.content,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
      );

  static model.Bookmark _mapBookmark(db.Bookmark row) => model.Bookmark(
        id: row.id,
        bookmarkId: row.bookmarkId,
        bookId: row.bookId,
        pageNumber: row.pageNumber,
        label: row.label,
        createdAt: row.createdAt,
      );

  static Future<List<model.BookRecord>> getAllBooks() async {
    final rows = await _db.watchAllBooks().first;
    return rows.map(_mapBook).toList();
  }

  static Stream<List<model.BookRecord>> watchAllBooks() {
    return _db.watchAllBooks().map((rows) => rows.map(_mapBook).toList());
  }

  static Future<model.BookRecord?> getBookById(String bookId) async {
    final row = await _db.getBookById(bookId);
    return row == null ? null : _mapBook(row);
  }

  static Future<void> saveBook(model.BookRecord book) async {
    await _db.into(_db.bookRecords).insertOnConflictUpdate(
          db.BookRecordsCompanion.insert(
            bookId: book.bookId,
            title: book.title,
            author: book.author,
            filePath: book.filePath,
            fileName: book.fileName,
            fileSize: book.fileSize,
            pageCount: book.pageCount,
            currentPage: Value(book.currentPage),
            coverImagePath: Value(book.coverImagePath),
            addedAt: book.addedAt,
            lastOpenedAt: book.lastOpenedAt,
            isSample: Value(book.isSample),
          ),
        );
  }

  static Future<void> updateBookProgress(String bookId, int currentPage) async {
    await _db.updateBookProgress(bookId, currentPage);
  }

  static Future<void> deleteBook(model.BookRecord book) async {
    await _db.deleteBook(book.bookId);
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
    } catch (_) {}
  }

  static Stream<List<model.Highlight>> watchAllHighlights() {
    return _db
        .watchAllHighlights()
        .map((rows) => rows.map(_mapHighlight).toList());
  }

  static Future<List<model.Highlight>> getHighlightsForBook(String bookId) async {
    final rows = await _db.getHighlightsForBook(bookId);
    return rows.map(_mapHighlight).toList();
  }

  static Future<void> saveHighlight(model.Highlight highlight) async {
    await _db.into(_db.highlights).insertOnConflictUpdate(
          db.HighlightsCompanion.insert(
            highlightId: highlight.highlightId,
            bookId: highlight.bookId,
            pageNumber: highlight.pageNumber,
            x: highlight.x,
            y: highlight.y,
            width: highlight.width,
            height: highlight.height,
            color: Value(highlight.color.name),
            comment: Value(highlight.comment),
            createdAt: highlight.createdAt,
          ),
        );
  }

  static Future<void> deleteHighlight(String highlightId) async {
    await _db.deleteHighlight(highlightId);
  }

  static Stream<List<model.Note>> watchAllNotes() {
    return _db.watchAllNotes().map((rows) => rows.map(_mapNote).toList());
  }

  static Future<List<model.Note>> getNotesForBook(String bookId) async {
    final rows = await _db.getNotesForBook(bookId);
    return rows.map(_mapNote).toList();
  }

  static Future<void> saveNote(model.Note note) async {
    await _db.into(_db.notes).insertOnConflictUpdate(
          db.NotesCompanion.insert(
            noteId: note.noteId,
            bookId: note.bookId,
            pageNumber: note.pageNumber,
            x: note.x,
            y: note.y,
            content: note.content,
            createdAt: note.createdAt,
            updatedAt: note.updatedAt,
          ),
        );
  }

  static Future<void> deleteNote(String noteId) async {
    await _db.deleteNote(noteId);
  }

  static Stream<List<model.Bookmark>> watchAllBookmarks() {
    return _db
        .watchAllBookmarks()
        .map((rows) => rows.map(_mapBookmark).toList());
  }

  static Future<List<model.Bookmark>> getBookmarksForBook(String bookId) async {
    final rows = await _db.getBookmarksForBook(bookId);
    return rows.map(_mapBookmark).toList();
  }

  static Future<bool> toggleBookmark(
    String bookId,
    int pageNumber, {
    String? label,
  }) async {
    return _db.toggleBookmark(bookId, pageNumber, label: label);
  }

  static Future<void> deleteBookmark(String bookmarkId) async {
    await _db.deleteBookmark(bookmarkId);
  }
}
