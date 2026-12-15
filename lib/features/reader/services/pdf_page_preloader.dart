import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:pdfx/pdfx.dart';

class PdfPagePreloader extends ChangeNotifier {

  static const double maxRenderWidthPx = 1440.0;
  static const double minRenderWidthPx = 480.0;
  final String filePath;
  final int maxCacheEntries;

  PdfDocument? _document;
  bool _isDisposed = false;
  bool _isReady = false;
  String? _error;

  final LinkedHashMap<int, Uint8List> _cache = LinkedHashMap<int, Uint8List>();

  final LinkedHashMap<int, Uint8List> _thumbnailCache =
      LinkedHashMap<int, Uint8List>();

  final Map<int, double> _aspectRatios = <int, double>{};

  final Map<int, Future<Uint8List?>> _inFlight = <int, Future<Uint8List?>>{};
  final Map<int, Future<Uint8List?>> _inFlightThumbnails =
      <int, Future<Uint8List?>>{};

  Future<void> _renderQueue = Future<void>.value();

  double _targetWidth = 1080;

  void _notifyStructuralChange() {
    if (!_isDisposed) notifyListeners();
  }

  PdfPagePreloader({
    required this.filePath,
    this.maxCacheEntries = 9,
  });

  bool get isReady => _isReady;
  String? get error => _error;
  int get pageCount => _document?.pagesCount ?? 0;

  Future<void> initialize({
    required int initialPage,
    required double renderWidthPx,
    BuildContext? precacheContext,
  }) async {
    _targetWidth = renderWidthPx.clamp(minRenderWidthPx, maxRenderWidthPx);

    try {
      _document = await PdfDocument.openFile(filePath);
      if (_isDisposed) {
        await _document?.close();
        return;
      }
      _isReady = true;
      _notifyStructuralChange();

      await preloadWindow(
        initialPage,
        precacheContext: precacheContext,
      );
    } catch (e) {
      _error = 'Gagal membuka file PDF: $e';
      _notifyStructuralChange();
    }
  }

  Uint8List? getCachedBytes(int pageNumber) {
    final bytes = _cache.remove(pageNumber);
    if (bytes != null) {

      _cache[pageNumber] = bytes;
    }
    return bytes;
  }

  double? getPageAspectRatio(int pageNumber) => _aspectRatios[pageNumber];

  Uint8List? getCachedThumbnail(int pageNumber) {
    final bytes = _thumbnailCache.remove(pageNumber);
    if (bytes != null) {
      _thumbnailCache[pageNumber] = bytes;
    }
    return bytes;
  }

  Future<void> preloadWindow(
    int centerPage, {
    BuildContext? precacheContext,
  }) async {
    if (_isDisposed || _document == null) return;
    final total = _document!.pagesCount;
    if (total <= 0) return;

    final priorityOrder = <int>[
      centerPage,
      centerPage + 1,
      centerPage - 1,
      centerPage + 2,
      centerPage - 2,
    ].where((p) => p >= 1 && p <= total).toList();

    for (final pageNumber in priorityOrder) {
      if (_isDisposed) return;
      final bytes = await ensurePageRendered(pageNumber);
      if (bytes != null &&
          precacheContext != null &&
          precacheContext.mounted) {

        unawaited(
          precacheImage(MemoryImage(bytes), precacheContext).catchError((_) {}),
        );
      }
    }
  }

  Future<Uint8List?> ensurePageRendered(int pageNumber) {
    if (_isDisposed || _document == null) return Future.value(null);
    if (pageNumber < 1 || pageNumber > _document!.pagesCount) {
      return Future.value(null);
    }

    final cached = getCachedBytes(pageNumber);
    if (cached != null) return Future.value(cached);

    final existingFuture = _inFlight[pageNumber];
    if (existingFuture != null) return existingFuture;

    final completer = Completer<Uint8List?>();
    _inFlight[pageNumber] = completer.future;

    _renderQueue = _renderQueue.then((_) async {
      try {
        if (_isDisposed || _document == null) {
          completer.complete(null);
          return;
        }

        final alreadyCached = _cache[pageNumber];
        if (alreadyCached != null) {
          completer.complete(alreadyCached);
          return;
        }

        final bytes = await _renderSinglePage(pageNumber);
        if (!_isDisposed && bytes != null) {

          _putCache(pageNumber, bytes);
        }
        completer.complete(bytes);
      } catch (e) {
        completer.complete(null);
      } finally {
        _inFlight.remove(pageNumber);
      }
    });

    return completer.future;
  }

  Future<Uint8List?> _renderSinglePage(int pageNumber) async {
    final doc = _document;
    if (doc == null || _isDisposed) return null;

    PdfPage? page;
    try {
      page = await doc.getPage(pageNumber);
      _aspectRatios[pageNumber] = page.width / math.max(1.0, page.height);
      final aspect = page.height / math.max(1.0, page.width);
      final width = _targetWidth;
      final height = width * aspect;

      final rendered = await page.render(
        width: width,
        height: height,
        format: PdfPageImageFormat.png,
        backgroundColor: '#FFFFFF',
      );
      return rendered?.bytes;
    } finally {
      await page?.close();
    }
  }

  Future<Uint8List?> ensureThumbnailRendered(int pageNumber) {
    if (_isDisposed || _document == null) return Future.value(null);
    if (pageNumber < 1 || pageNumber > _document!.pagesCount) {
      return Future.value(null);
    }

    final cached = getCachedThumbnail(pageNumber);
    if (cached != null) return Future.value(cached);

    final existing = _inFlightThumbnails[pageNumber];
    if (existing != null) return existing;

    final completer = Completer<Uint8List?>();
    _inFlightThumbnails[pageNumber] = completer.future;

    _renderQueue = _renderQueue.then((_) async {
      try {
        if (_isDisposed || _document == null) {
          completer.complete(null);
          return;
        }
        final already = _thumbnailCache[pageNumber];
        if (already != null) {
          completer.complete(already);
          return;
        }

        PdfPage? page;
        try {
          page = await _document!.getPage(pageNumber);
          _aspectRatios[pageNumber] ??=
              page.width / math.max(1.0, page.height);
          const thumbWidth = 240.0;
          final thumbHeight =
              thumbWidth * (page.height / math.max(1.0, page.width));
          final rendered = await page.render(
            width: thumbWidth,
            height: thumbHeight,
            format: PdfPageImageFormat.jpeg,
            backgroundColor: '#FFFFFF',
          );
          final bytes = rendered?.bytes;
          if (!_isDisposed && bytes != null) {
            _thumbnailCache.remove(pageNumber);
            _thumbnailCache[pageNumber] = bytes;
            while (_thumbnailCache.length > 48) {
              _thumbnailCache.remove(_thumbnailCache.keys.first);
            }
          }
          completer.complete(bytes);
        } finally {
          await page?.close();
        }
      } catch (_) {
        completer.complete(null);
      } finally {
        _inFlightThumbnails.remove(pageNumber);
      }
    });

    return completer.future;
  }

  void _putCache(int pageNumber, Uint8List bytes) {
    _cache.remove(pageNumber);
    _cache[pageNumber] = bytes;

    while (_cache.length > maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _cache.clear();
    _thumbnailCache.clear();
    _aspectRatios.clear();
    _inFlight.clear();
    _inFlightThumbnails.clear();
    final doc = _document;
    _document = null;
    if (doc != null) {
      unawaited(doc.close().catchError((_) {}));
    }
    super.dispose();
  }
}
