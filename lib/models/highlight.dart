import 'package:flutter/material.dart';

enum HighlightColor { amber, sage, rose, sky }

extension HighlightColorX on HighlightColor {
  Color get fillColor {
    switch (this) {
      case HighlightColor.amber:
        return const Color(0x66FFC107);
      case HighlightColor.sage:
        return const Color(0x6681C784);
      case HighlightColor.rose:
        return const Color(0x66F06292);
      case HighlightColor.sky:
        return const Color(0x664FC3F7);
    }
  }

  Color get solidColor {
    switch (this) {
      case HighlightColor.amber:
        return const Color(0xFFFFC107);
      case HighlightColor.sage:
        return const Color(0xFF81C784);
      case HighlightColor.rose:
        return const Color(0xFFF06292);
      case HighlightColor.sky:
        return const Color(0xFF4FC3F7);
    }
  }

  String get label {
    switch (this) {
      case HighlightColor.amber:
        return 'Amber';
      case HighlightColor.sage:
        return 'Sage';
      case HighlightColor.rose:
        return 'Rose';
      case HighlightColor.sky:
        return 'Sky';
    }
  }
}

class Highlight {
  int id = 0;

  late String highlightId;

  late String bookId;

  late int pageNumber;

  late double x;

  late double y;

  late double width;

  late double height;

  HighlightColor color = HighlightColor.amber;

  String? comment;

  late int createdAt;

  Highlight({
    this.id = 0,
    required this.highlightId,
    required this.bookId,
    required this.pageNumber,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.color = HighlightColor.amber,
    this.comment,
    required this.createdAt,
  });

  Rect toRect(Size pageSize) {
    return Rect.fromLTWH(
      x * pageSize.width,
      y * pageSize.height,
      width * pageSize.width,
      height * pageSize.height,
    );
  }
}
