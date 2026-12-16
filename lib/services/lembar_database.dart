import 'package:drift/drift.dart';

part 'lembar_database.g.dart';

class BookRecords extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get bookId => text().unique()();
  TextColumn get title => text()();
  TextColumn get author => text()();
  TextColumn get filePath => text()();
  TextColumn get fileName => text()();
  IntColumn get fileSize => integer()();
  IntColumn get pageCount => integer()();
  IntColumn get currentPage => integer().withDefault(const Constant(1))();
  TextColumn get coverImagePath => text().nullable()();
  IntColumn get addedAt => integer()();
  IntColumn get lastOpenedAt => integer()();
  BoolColumn get isSample => boolean().withDefault(const Constant(false))();
}

class Highlights extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get highlightId => text().unique()();
  TextColumn get bookId => text()();
  IntColumn get pageNumber => integer()();
  RealColumn get x => real()();
  RealColumn get y => real()();
  RealColumn get width => real()();
  RealColumn get height => real()();
  TextColumn get color => text().withDefault(const Constant('amber'))();
  TextColumn get comment => text().nullable()();
  IntColumn get createdAt => integer()();
}

class Notes extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get noteId => text().unique()();
  TextColumn get bookId => text()();
  IntColumn get pageNumber => integer()();
  RealColumn get x => real()();
  RealColumn get y => real()();
  TextColumn get content => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
}

class Bookmarks extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get bookmarkId => text().unique()();
  TextColumn get bookId => text()();
  IntColumn get pageNumber => integer()();
  TextColumn get label => text().nullable()();
  IntColumn get createdAt => integer()();
}

@DriftDatabase(tables: [BookRecords, Highlights, Notes, Bookmarks])
class LembarDatabase extends _$LembarDatabase {
  LembarDatabase(super.e);

  @override
  int get schemaVersion => 1;

  Stream<List<BookRecord>> watchAllBooks() {
    return (select(
      bookRecords,
    )..orderBy([(t) => OrderingTerm.desc(t.lastOpenedAt)])).watch();
  }

  Future<List<BookRecord>> getAllBooks() {
    return (select(
      bookRecords,
    )..orderBy([(t) => OrderingTerm.desc(t.lastOpenedAt)])).get();
  }

  Future<BookRecord?> getBookById(String bookId) {
    return (select(
      bookRecords,
    )..where((t) => t.bookId.equals(bookId))).getSingleOrNull();
  }

  Future<int> saveBook(BookRecord book) {
    return into(bookRecords).insertOnConflictUpdate(book);
  }

  Future<void> updateBookProgress(String bookId, int currentPage) async {
    await (update(bookRecords)..where((t) => t.bookId.equals(bookId))).write(
      BookRecordsCompanion(
        currentPage: Value(currentPage),
        lastOpenedAt: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  Future<void> deleteBook(String bookId) async {
    await (delete(bookRecords)..where((t) => t.bookId.equals(bookId))).go();
    await (delete(highlights)..where((t) => t.bookId.equals(bookId))).go();
    await (delete(notes)..where((t) => t.bookId.equals(bookId))).go();
    await (delete(bookmarks)..where((t) => t.bookId.equals(bookId))).go();
  }

  Stream<List<Highlight>> watchAllHighlights() {
    return (select(
      highlights,
    )..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch();
  }

  Future<List<Highlight>> getHighlightsForBook(String bookId) {
    return (select(highlights)
          ..where((t) => t.bookId.equals(bookId))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
  }

  Future<int> saveHighlight(Highlight highlight) {
    return into(highlights).insertOnConflictUpdate(highlight);
  }

  Future<void> deleteHighlight(String highlightId) {
    return (delete(
      highlights,
    )..where((t) => t.highlightId.equals(highlightId))).go();
  }

  Stream<List<Note>> watchAllNotes() {
    return (select(
      notes,
    )..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])).watch();
  }

  Future<List<Note>> getNotesForBook(String bookId) {
    return (select(notes)
          ..where((t) => t.bookId.equals(bookId))
          ..orderBy([
            (t) => OrderingTerm.asc(t.pageNumber),
            (t) => OrderingTerm.asc(t.createdAt),
          ]))
        .get();
  }

  Future<int> saveNote(Note note) {
    return into(notes).insertOnConflictUpdate(note);
  }

  Future<void> deleteNote(String noteId) {
    return (delete(notes)..where((t) => t.noteId.equals(noteId))).go();
  }

  Stream<List<Bookmark>> watchAllBookmarks() {
    return (select(
      bookmarks,
    )..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch();
  }

  Future<List<Bookmark>> getBookmarksForBook(String bookId) {
    return (select(bookmarks)
          ..where((t) => t.bookId.equals(bookId))
          ..orderBy([(t) => OrderingTerm.asc(t.pageNumber)]))
        .get();
  }

  Future<bool> toggleBookmark(
    String bookId,
    int pageNumber, {
    String? label,
  }) async {
    final existing =
        await (select(bookmarks)..where(
              (t) => t.bookId.equals(bookId) & t.pageNumber.equals(pageNumber),
            ))
            .getSingleOrNull();

    if (existing != null) {
      await deleteBookmark(existing.bookmarkId);
      return false;
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    await into(bookmarks).insert(
      BookmarksCompanion.insert(
        bookmarkId: '${bookId}_bm_${pageNumber}_$now',
        bookId: bookId,
        pageNumber: pageNumber,
        label: Value(label),
        createdAt: now,
      ),
    );
    return true;
  }

  Future<int> saveBookmark(Bookmark bookmark) {
    return into(bookmarks).insertOnConflictUpdate(bookmark);
  }

  Future<void> deleteBookmark(String bookmarkId) {
    return (delete(
      bookmarks,
    )..where((t) => t.bookmarkId.equals(bookmarkId))).go();
  }
}
