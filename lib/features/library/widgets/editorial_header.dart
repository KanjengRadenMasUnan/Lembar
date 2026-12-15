import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class EditorialBrandBar extends StatelessWidget {
  final VoidCallback? onSearchTap;
  final IconData? searchIcon;
  final Widget? trailingAction;

  const EditorialBrandBar({
    super.key,
    this.onSearchTap,
    this.searchIcon,
    this.trailingAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 16, 4),
      child: Row(
        children: [
          RichText(
            text: TextSpan(
              style: theme.textTheme.labelMedium?.copyWith(
                letterSpacing: 2.8,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
                fontSize: 11.5,
              ),
              children: [
                const TextSpan(text: 'LEMBAR '),
                TextSpan(
                  text: '/ ',
                  style: TextStyle(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const TextSpan(text: 'SATU'),
              ],
            ),
          ),
          const Spacer(),
          if (onSearchTap != null)
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: Icon(
                searchIcon ?? Icons.search,
                size: 21,
                color: colorScheme.onSurface,
              ),
              onPressed: onSearchTap,
            ),
          if (trailingAction != null) trailingAction!,
        ],
      ),
    );
  }
}

class EditorialFilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const EditorialFilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: selected
          ? colorScheme.primary
          : colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected
                    ? colorScheme.onPrimary
                    : colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class TerracottaRule extends StatelessWidget {
  final double width;

  const TerracottaRule({super.key, this.width = 24});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 1.5,
      color: Theme.of(context).colorScheme.primary,
    );
  }
}

class BookCoverThumbnail extends StatelessWidget {
  final String? coverPath;
  final String title;
  final double width;
  final double height;
  final double borderRadius;
  final int cacheWidth;

  const BookCoverThumbnail({
    super.key,
    required this.coverPath,
    required this.title,
    required this.width,
    required this.height,
    this.borderRadius = 10,
    this.cacheWidth = 360,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: coverPath != null
          ? Image.file(
              File(coverPath!),
              fit: BoxFit.cover,
              cacheWidth: cacheWidth,
              gaplessPlayback: true,
              filterQuality: FilterQuality.low,
              errorBuilder: (_, _, _) => _FallbackEditorialCover(
                title: title,
                colorScheme: colorScheme,
              ),
            )
          : _FallbackEditorialCover(
              title: title,
              colorScheme: colorScheme,
            ),
    );
  }
}

class _FallbackEditorialCover extends StatelessWidget {
  final String title;
  final ColorScheme colorScheme;

  const _FallbackEditorialCover({
    required this.title,
    required this.colorScheme,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF20384A),
            colorScheme.primary.withValues(alpha: 0.88),
          ],
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: const BoxDecoration(
              color: Color(0xFFEBD9C3),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTheme.serifDisplay(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
