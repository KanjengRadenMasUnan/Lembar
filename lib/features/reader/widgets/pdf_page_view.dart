import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../services/pdf_page_preloader.dart';

class PdfPageView extends StatefulWidget {
  final PdfPagePreloader preloader;
  final int pageNumber;
  final AppReadingTheme readingTheme;

  final Widget Function(BuildContext context, Size pageSize)? overlayBuilder;

  const PdfPageView({
    super.key,
    required this.preloader,
    required this.pageNumber,
    required this.readingTheme,
    this.overlayBuilder,
  });

  @override
  State<PdfPageView> createState() => _PdfPageViewState();
}

class _PdfPageViewState extends State<PdfPageView> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _loadPageBytes();
  }

  @override
  void didUpdateWidget(covariant PdfPageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageNumber != widget.pageNumber ||
        oldWidget.preloader != widget.preloader) {
      _loadPageBytes();
    }
  }

  void _loadPageBytes() {
    final cached = widget.preloader.getCachedBytes(widget.pageNumber);
    if (cached != null) {
      _bytes = cached;
      return;
    }

    _bytes = null;
    final requestedPage = widget.pageNumber;
    widget.preloader.ensurePageRendered(requestedPage).then((bytes) {
      if (!mounted || bytes == null) return;

      if (widget.pageNumber != requestedPage) return;
      setState(() {
        _bytes = bytes;
      });
    });
  }

  Color get _backgroundColor {
    switch (widget.readingTheme) {
      case AppReadingTheme.light:
        return Colors.white;
      case AppReadingTheme.sepia:
        return const Color(0xFFEFE6D5);
      case AppReadingTheme.dark:
        return const Color(0xFF141312);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes ?? widget.preloader.getCachedBytes(widget.pageNumber);

    return ColoredBox(
      color: _backgroundColor,
      child: SizedBox.expand(
        child: bytes == null
            ? const _PageLoadingPlaceholder()
            : _buildFittedPage(bytes),
      ),
    );
  }

  Widget _buildFittedPage(Uint8List bytes) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final pageSize = Size(constraints.maxWidth, constraints.maxHeight);

        Widget pageContent = Image.memory(
          bytes,
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.fill,
          gaplessPlayback: true,
          filterQuality: FilterQuality.low,
        );

        if (widget.readingTheme == AppReadingTheme.sepia) {
          pageContent = ColorFiltered(
            colorFilter: const ColorFilter.mode(
              Color(0xFFF3E9D2),
              BlendMode.multiply,
            ),
            child: pageContent,
          );
        }

        if (widget.overlayBuilder == null) return pageContent;

        return Stack(
          fit: StackFit.expand,
          children: [
            pageContent,
            widget.overlayBuilder!(context, pageSize),
          ],
        );
      },
    );
  }
}

class _PageLoadingPlaceholder extends StatelessWidget {
  const _PageLoadingPlaceholder();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            color: colorScheme.primary.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Menyiapkan halaman...',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
