import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/book_record.dart';
import 'editorial_header.dart';

class BookCard extends StatelessWidget {
  final BookRecord book;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const BookCard({
    super.key,
    required this.book,
    required this.onTap,
    required this.onDelete,
  });

  String get _statusLabel {
    if (book.pageCount > 0 && book.currentPage >= book.pageCount) {
      return 'Finished';
    }
    if (book.currentPage <= 1) {
      return 'To Read · ${book.formattedFileSize}';
    }
    final pct = (book.progress * 100).round();
    return 'Reading · $pct%';
  }

  bool get _isActivelyReading =>
      book.currentPage > 1 && book.currentPage < book.pageCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return InkWell(
      onTap: onTap,
      onLongPress: onDelete,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            BookCoverThumbnail(
              coverPath: book.coverImagePath,
              title: book.title,
              width: 66,
              height: 82,
              borderRadius: 10,
              cacheWidth: 360,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.serifDisplay(
                      fontSize: 17,
                      fontWeight: FontWeight.w500,
                      color: colorScheme.onSurface,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _statusLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 12.5,
                    ),
                  ),
                  if (_isActivelyReading) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: book.progress,
                        minHeight: 3.5,
                        backgroundColor: colorScheme.surfaceContainerHighest,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Opsi Buku',
              icon: Icon(
                Icons.chevron_right,
                size: 20,
                color: colorScheme.onSurfaceVariant,
              ),
              onPressed: onTap,
            ),
          ],
        ),
      ),
    );
  }
}
