import 'package:isar/isar.dart';

part 'bookmark.g.dart';

@collection
class Bookmark {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late String bookmarkId;

  @Index(
    composite: [CompositeIndex('pageNumber')],
    unique: true,
    replace: true,
  )
  late String bookId;

  late int pageNumber;

  String? label;

  late int createdAt;

  Bookmark({
    this.id = Isar.autoIncrement,
    required this.bookmarkId,
    required this.bookId,
    required this.pageNumber,
    this.label,
    required this.createdAt,
  });

  Bookmark copyWith({
    Id? id,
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
