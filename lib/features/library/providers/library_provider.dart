import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/book_record.dart';
import '../../../models/bookmark.dart';
import '../../../models/highlight.dart';
import '../../../models/note.dart';
import '../../../services/database_service.dart';
import '../../../services/pdf_metadata_extractor.dart';

enum LibraryFilter { all, reading, toRead, finished }

extension LibraryFilterX on LibraryFilter {
  String get label {
    switch (this) {
      case LibraryFilter.all:
        return 'All';
      case LibraryFilter.reading:
        return 'Reading';
      case LibraryFilter.toRead:
        return 'To Read';
      case LibraryFilter.finished:
        return 'Finished';
    }
  }
}

final booksStreamProvider = StreamProvider<List<BookRecord>>((ref) {
  return DatabaseService.watchAllBooks();
});

final allHighlightsStreamProvider = StreamProvider<List<Highlight>>((ref) {
  return DatabaseService.watchAllHighlights();
});

final allNotesStreamProvider = StreamProvider<List<Note>>((ref) {
  return DatabaseService.watchAllNotes();
});

final allBookmarksStreamProvider = StreamProvider<List<Bookmark>>((ref) {
  return DatabaseService.watchAllBookmarks();
});

final libraryFilterProvider =
    StateProvider<LibraryFilter>((ref) => LibraryFilter.all);

final librarySearchQueryProvider = StateProvider<String>((ref) => '');

final filteredBooksProvider = Provider<AsyncValue<List<BookRecord>>>((ref) {
  final booksAsync = ref.watch(booksStreamProvider);
  final filter = ref.watch(libraryFilterProvider);
  final query = ref.watch(librarySearchQueryProvider).trim().toLowerCase();

  return booksAsync.whenData((books) {
    return books.where((book) {
      final matchesFilter = switch (filter) {
        LibraryFilter.all => true,
        LibraryFilter.reading =>
          book.currentPage > 1 && book.currentPage < book.pageCount,
        LibraryFilter.toRead => book.currentPage <= 1 && book.pageCount > 1,
        LibraryFilter.finished =>
          book.pageCount > 0 && book.currentPage >= book.pageCount,
      };
      if (!matchesFilter) return false;
      if (query.isEmpty) return true;
      return book.title.toLowerCase().contains(query) ||
          book.author.toLowerCase().contains(query);
    }).toList();
  });
});

class LibraryActionState {
  final bool isImporting;
  final String? errorMessage;

  const LibraryActionState({
    this.isImporting = false,
    this.errorMessage,
  });

  LibraryActionState copyWith({
    bool? isImporting,
    String? errorMessage,
  }) {
    return LibraryActionState(
      isImporting: isImporting ?? this.isImporting,
      errorMessage: errorMessage,
    );
  }
}

class LibraryController extends Notifier<LibraryActionState> {
  @override
  LibraryActionState build() => const LibraryActionState();

  Future<BookRecord?> importPdf() async {
    if (state.isImporting) return null;

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        allowMultiple: false,
      );

      if (result == null || result.files.isEmpty) {
        return null;
      }

      final pickedFile = result.files.single;
      final sourcePath = pickedFile.path;
      if (sourcePath == null) {
        state = state.copyWith(
          isImporting: false,
          errorMessage: 'Path file PDF tidak dapat diakses.',
        );
        return null;
      }

      state = const LibraryActionState(isImporting: true);

      final record = await PdfMetadataExtractor.importPdf(
        sourcePath: sourcePath,
        originalFileName: pickedFile.name,
      );

      await DatabaseService.saveBook(record);
      state = const LibraryActionState(isImporting: false);
      return record;
    } catch (e) {
      state = LibraryActionState(
        isImporting: false,
        errorMessage: 'Gagal mengimpor PDF: $e',
      );
      return null;
    }
  }

  Future<void> deleteBook(BookRecord book) async {
    await DatabaseService.deleteBook(book);
  }

  Future<void> markOpened(BookRecord book) async {
    await DatabaseService.updateBookProgress(book.bookId, book.currentPage);
  }
}

final libraryControllerProvider =
    NotifierProvider<LibraryController, LibraryActionState>(
  LibraryController.new,
);
