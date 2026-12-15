import 'package:flutter/material.dart';
import 'package:isar/isar.dart';

part 'note.g.dart';

@collection
class Note {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late String noteId;

  @Index()
  late String bookId;

  @Index()
  late int pageNumber;

  late double x;

  late double y;

  late String content;

  late int createdAt;

  late int updatedAt;

  Note({
    this.id = Isar.autoIncrement,
    required this.noteId,
    required this.bookId,
    required this.pageNumber,
    required this.x,
    required this.y,
    required this.content,
    required this.createdAt,
    required this.updatedAt,
  });

  Offset toOffset(Size pageSize) {
    return Offset(x * pageSize.width, y * pageSize.height);
  }

  Note copyWith({
    Id? id,
    String? noteId,
    String? bookId,
    int? pageNumber,
    double? x,
    double? y,
    String? content,
    int? createdAt,
    int? updatedAt,
  }) {
    return Note(
      id: id ?? this.id,
      noteId: noteId ?? this.noteId,
      bookId: bookId ?? this.bookId,
      pageNumber: pageNumber ?? this.pageNumber,
      x: x ?? this.x,
      y: y ?? this.y,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
