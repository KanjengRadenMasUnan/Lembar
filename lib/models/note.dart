import 'package:flutter/material.dart';

class Note {
  int id = 0;

  late String noteId;

  late String bookId;

  late int pageNumber;

  /// Normalized horizontal pin position (0.0 - 1.0).
  late double x;

  /// Normalized vertical pin position (0.0 - 1.0).
  late double y;

  /// Markdown or plain-text note content.
  late String content;

  /// Unix timestamp (milliseconds) when created.
  late int createdAt;

  /// Unix timestamp (milliseconds) when last edited.
  late int updatedAt;

  Note({
    this.id = 0,
    required this.noteId,
    required this.bookId,
    required this.pageNumber,
    required this.x,
    required this.y,
    required this.content,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Converts normalized pin position into a pixel [Offset] for a given page [Size].
  Offset toOffset(Size pageSize) {
    return Offset(x * pageSize.width, y * pageSize.height);
  }

  Note copyWith({
    int? id,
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
