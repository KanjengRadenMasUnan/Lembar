import 'dart:async';
import 'dart:collection';
import 'dart:developer' as developer;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:pdfx/pdfx.dart';

class PdfPagePreloader extends ChangeNotifier with WidgetsBindingObserver {
  static const double maxRenderWidthPx = 1440.0;
  static const double minRenderWidthPx = 480.0;

  final String filePath;
  final int maxCacheEntries;

  PdfDocument? _document;
  bool _isDisposed = false;
  bool _isReady = false;
  String? _error;

  final LinkedHashMap<int, _CachedPage> _cache =
      LinkedHashMap<int, _CachedPage>();
  final LinkedHashMap<int, Uint8List> _thumbnailCache =
      LinkedHashMap<int, Uint8List>();
  final Map<int, double> _aspectRatios = <int, double>{};
  final Map<int, Future<Uint8List?>> _inFlight = <int, Future<Uint8List?>>{};
  final Map<int, Future<Uint8List?>> _inFlightThumbnails =
      <int, Future<Uint8List?>>{};

  Future<void> _renderQueue = Future<void>.value();
  double _targetWidth = 1080;

  int _currentMemoryUsage = 0;
  int _maxMemoryBudget = 150 * 1024 * 1024;
  bool _isLowMemoryMode = false;

  PdfPagePreloader({required this.filePath, this.maxCacheEntries = 9}) {
    WidgetsBinding.instance.addObserver(this);
    _calculateMemoryBudget();
  }

  @override
  void didHaveMemoryPressure() {
    _handleMemoryPressure();
  }

  void _calculateMemoryBudget() {
    if (defaultTargetPlatform == TargetPlatform.android) {
      _maxMemoryBudget = 200 * 1024 * 1024;
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      _maxMemoryBudget = 250 * 1024 * 1024;
    } else {
      _maxMemoryBudget = 300 * 1024 * 1024;
    }
  }

  void _handleMemoryPressure() {
    developer.log(
      'Memory pressure detected! Evicting cache...',
      name: 'PdfPagePreloader',
    );
    _isLowMemoryMode = true;

    final entriesToEvict = (_cache.length * 0.5).ceil();
    for (var i = 0; i < entriesToEvict && _cache.isNotEmpty; i++) {
      final key = _cache.keys.first;
      final removed = _cache.remove(key);
      if (removed != null) {
        _currentMemoryUsage -= removed.bytes.length;
      }
    }

    _thumbnailCache.clear();

    _notifyStructuralChange();
  }

  void _notifyStructuralChange() {
    if (!_isDisposed) notifyListeners();
  }

  bool get isReady => _isReady;
  String? get error => _error;
  int get pageCount => _document?.pagesCount ?? 0;
  int get currentMemoryUsage => _currentMemoryUsage;
  bool get isLowMemoryMode => _isLowMemoryMode;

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
      final safeContext =
          (precacheContext != null && precacheContext.mounted)
              ? precacheContext
              : null;
      await preloadWindow(initialPage, precacheContext: safeContext);
    } catch (e) {
      _error = 'Gagal membuka file PDF: $e';
      _notifyStructuralChange();
    }
  }

  Uint8List? getCachedBytes(int pageNumber) {
    final cached = _cache.remove(pageNumber);
    if (cached != null) {
      _cache[pageNumber] = cached;
      return cached.bytes;
    }
    return null;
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

    final windowSize = _isLowMemoryMode ? 1 : 2;

    final priorityOrder = <int>[
      centerPage,
      centerPage + 1,
      centerPage - 1,
      if (windowSize > 1) centerPage + 2,
      if (windowSize > 1) centerPage - 2,
    ].where((p) => p >= 1 && p <= total).toList();

    for (final pageNumber in priorityOrder) {
      if (_isDisposed) return;
      final bytes = await ensurePageRendered(pageNumber);
      if (bytes != null && precacheContext != null && precacheContext.mounted) {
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
          completer.complete(alreadyCached.bytes);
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

  void _putCache(int pageNumber, Uint8List bytes) {
    final existing = _cache.remove(pageNumber);
    if (existing != null) {
      _currentMemoryUsage -= existing.bytes.length;
    }

    while (_currentMemoryUsage + bytes.length > _maxMemoryBudget &&
        _cache.isNotEmpty) {
      final key = _cache.keys.first;
      final removed = _cache.remove(key);
      if (removed != null) {
        _currentMemoryUsage -= removed.bytes.length;
      }
    }

    _cache[pageNumber] = _CachedPage(
      bytes: bytes,
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
    _currentMemoryUsage += bytes.length;

    while (_cache.length > maxCacheEntries) {
      final key = _cache.keys.first;
      final removed = _cache.remove(key);
      if (removed != null) {
        _currentMemoryUsage -= removed.bytes.length;
      }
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
          _aspectRatios[pageNumber] ??= page.width / math.max(1.0, page.height);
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

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _isDisposed = true;
    _cache.clear();
    _thumbnailCache.clear();
    _aspectRatios.clear();
    _inFlight.clear();
    _inFlightThumbnails.clear();
    _currentMemoryUsage = 0;

    final doc = _document;
    _document = null;
    if (doc != null) {
      unawaited(doc.close().catchError((_) {}));
    }
    super.dispose();
  }
}

class _CachedPage {
  final Uint8List bytes;
  final int timestamp;

  _CachedPage({required this.bytes, required this.timestamp});
}
