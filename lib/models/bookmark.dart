class Bookmark {
  int id = 0;

  late String bookmarkId;

  late String bookId;

  late int pageNumber;

  String? label;

  late int createdAt;

  Bookmark({
    this.id = 0,
    required this.bookmarkId,
    required this.bookId,
    required this.pageNumber,
    this.label,
    required this.createdAt,
  });

  Bookmark copyWith({
    int? id,
    String? bookmarkId,
    String? bookId,
    int? pageNumber,
    String? label,
    int? createdAt,
  }) {
    return Bookmark(
      id: id ?? this.id,
      bookmarkId: bookmarkId ?? this.bookmarkId,
      bookId: bookId ?? this.bookId,
      pageNumber: pageNumber ?? this.pageNumber,
      label: label ?? this.label,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
