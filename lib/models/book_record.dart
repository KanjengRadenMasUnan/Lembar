class BookRecord {
  int id = 0;

  late String bookId;

  late String title;
  late String author;

  late String filePath;

  late String fileName;

  late int fileSize;

  late int pageCount;

  int currentPage = 1;

  String? coverImagePath;

  late int addedAt;

  late int lastOpenedAt;

  bool isSample = false;

  BookRecord({
    this.id = 0,
    required this.bookId,
    required this.title,
    required this.author,
    required this.filePath,
    required this.fileName,
    required this.fileSize,
    required this.pageCount,
    this.currentPage = 1,
    this.coverImagePath,
    required this.addedAt,
    required this.lastOpenedAt,
    this.isSample = false,
  });

  String get formattedFileSize {
    if (fileSize < 1024) return '$fileSize B';
    if (fileSize < 1024 * 1024) {
      return '${(fileSize / 1024).toStringAsFixed(1)} KB';
    }
    return '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  double get progress {
    if (pageCount <= 0) return 0.0;
    return (currentPage / pageCount).clamp(0.0, 1.0);
  }

  BookRecord copyWith({
    int? id,
    String? bookId,
    String? title,
    String? author,
    String? filePath,
    String? fileName,
    int? fileSize,
    int? pageCount,
    int? currentPage,
    String? coverImagePath,
    int? addedAt,
    int? lastOpenedAt,
    bool? isSample,
  }) {
    return BookRecord(
      id: id ?? this.id,
      bookId: bookId ?? this.bookId,
      title: title ?? this.title,
      author: author ?? this.author,
      filePath: filePath ?? this.filePath,
      fileName: fileName ?? this.fileName,
      fileSize: fileSize ?? this.fileSize,
      pageCount: pageCount ?? this.pageCount,
      currentPage: currentPage ?? this.currentPage,
      coverImagePath: coverImagePath ?? this.coverImagePath,
      addedAt: addedAt ?? this.addedAt,
      lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
      isSample: isSample ?? this.isSample,
    );
  }
}
