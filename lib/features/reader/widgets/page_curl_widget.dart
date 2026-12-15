import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

class PageCurlController extends ChangeNotifier {
  _PageCurlWidgetState? _state;

  void _attach(_PageCurlWidgetState state) {
    _state = state;
  }

  void _detach(_PageCurlWidgetState state) {
    if (_state == state) {
      _state = null;
    }
  }

  Future<void> nextPage() async {
    await _state?._animateProgrammaticTurn(forward: true);
  }

  Future<void> previousPage() async {
    await _state?._animateProgrammaticTurn(forward: false);
  }

  void jumpToPage(int pageNumber) {
    _state?._jumpToPage(pageNumber);
  }
}

class PageCurlWidget extends StatefulWidget {
  final int pageCount;
  final int initialPage;
  final PageCurlController? controller;
  final Widget Function(BuildContext context, int pageNumber) pageBuilder;
  final ValueChanged<int> onPageChanged;
  final VoidCallback? onCenterTap;
  final bool isCurlEnabled;

  final Color paperBackColor;

  const PageCurlWidget({
    super.key,
    required this.pageCount,
    this.initialPage = 1,
    this.controller,
    required this.pageBuilder,
    required this.onPageChanged,
    this.onCenterTap,
    this.isCurlEnabled = true,
    this.paperBackColor = const Color(0xFFF3EFE6),
  });

  @override
  State<PageCurlWidget> createState() => _PageCurlWidgetState();
}

class _CurlFrameNotifier extends ChangeNotifier {
  _PageCurlGeometry? geometry;

  void update(_PageCurlGeometry? next) {
    if (identical(geometry, next)) return;
    geometry = next;
    notifyListeners();
  }
}

class _PageCurlWidgetState extends State<PageCurlWidget>
    with SingleTickerProviderStateMixin {
  static const double _dragDeadzonePx = 18.0;
  static const double _dragSensitivity = 1.18;
  static const double _commitProgressThreshold = 0.42;
  static const double _flingVelocityThreshold = 680.0;
  static const double _edgeTapFraction = 0.12;

  late int _currentPage;
  late AnimationController _animController;
  final _CurlFrameNotifier _frameNotifier = _CurlFrameNotifier();

  int _turnDirection = 0;
  bool _isDragging = false;
  bool _willCommitTurn = false;

  Size _viewportSize = Size.zero;
  Offset _anchorCorner = Offset.zero;
  Offset _currentPointer = Offset.zero;
  Offset _dragStartPoint = Offset.zero;
  bool _hasPassedDeadzone = false;

  Offset _animStartPointer = Offset.zero;
  Offset _animEndPointer = Offset.zero;
  double _arcLiftStrength = 0.0;

  final Map<int, Widget> _pageWidgetCache = <int, Widget>{};

  bool _pageCacheDirty = false;

  @override
  void initState() {
    super.initState();
    _currentPage =
        widget.initialPage.clamp(1, math.max(1, widget.pageCount)).toInt();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..addListener(_onAnimationTick);

    widget.controller?._attach(this);
  }

  @override
  void didUpdateWidget(covariant PageCurlWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._detach(this);
      widget.controller?._attach(this);
    }
    if (widget.pageCount != oldWidget.pageCount &&
        _currentPage > widget.pageCount) {
      _currentPage = math.max(1, widget.pageCount);
    }

    if (_turnDirection != 0) {
      _pageCacheDirty = true;
    } else {
      _pageWidgetCache.clear();
    }
  }

  Widget _pageFor(BuildContext context, int pageNumber) {
    return _pageWidgetCache.putIfAbsent(
      pageNumber,
      () => widget.pageBuilder(context, pageNumber),
    );
  }

  void _resetTurnState() {
    _turnDirection = 0;
    _willCommitTurn = false;
    _hasPassedDeadzone = false;
    _arcLiftStrength = 0.0;
    _frameNotifier.update(null);
    if (_pageCacheDirty) {
      _pageWidgetCache.clear();
      _pageCacheDirty = false;
    }
  }

  void _updateFrameGeometry() {
    if (_turnDirection == 0 || _viewportSize.isEmpty) {
      _frameNotifier.update(null);
      return;
    }
    _frameNotifier.update(
      _PageCurlGeometry.compute(
        size: _viewportSize,
        anchor: _anchorCorner,
        pointer: _currentPointer,
      ),
    );
  }

  @override
  void dispose() {
    widget.controller?._detach(this);
    _animController.removeListener(_onAnimationTick);
    _animController.dispose();
    _frameNotifier.dispose();
    super.dispose();
  }

  void _jumpToPage(int pageNumber) {
    final target = pageNumber.clamp(1, math.max(1, widget.pageCount)).toInt();
    if (target == _currentPage && _turnDirection == 0) return;

    _animController.stop();
    setState(() {
      _resetTurnState();
      _isDragging = false;
      _currentPage = target;
    });
    widget.onPageChanged(target);
  }

  void _onAnimationTick() {
    if (_viewportSize.isEmpty || _turnDirection == 0) return;

    final curved = Curves.easeOutQuart.transform(_animController.value);
    var lerped = Offset.lerp(_animStartPointer, _animEndPointer, curved)!;

    if (_arcLiftStrength != 0.0) {
      final arch = math.sin(curved * math.pi) * _arcLiftStrength;
      lerped = Offset(lerped.dx, lerped.dy - arch);
    }

    _currentPointer = _constrainToSpine(
      lerped,
      _anchorCorner,
      _viewportSize,
    );
    _updateFrameGeometry();
  }

  void _handleDragStart(DragStartDetails details) {
    if (!widget.isCurlEnabled || _viewportSize.isEmpty) return;
    if (_animController.isAnimating) return;

    _dragStartPoint = details.localPosition;
    _hasPassedDeadzone = false;
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (!widget.isCurlEnabled || _viewportSize.isEmpty) return;
    final local = details.localPosition;

    if (!_hasPassedDeadzone) {
      final dx = local.dx - _dragStartPoint.dx;
      if (dx.abs() < _dragDeadzonePx) return;

      if (dx < 0 && _currentPage < widget.pageCount) {
        _hasPassedDeadzone = true;
        _dragStartPoint = Offset(local.dx, _dragStartPoint.dy);
        _beginTurn(direction: 1, touchPoint: _dragStartPoint);
      } else if (dx > 0 && _currentPage > 1) {
        _hasPassedDeadzone = true;
        _dragStartPoint = Offset(local.dx, _dragStartPoint.dy);
        _beginTurn(direction: -1, touchPoint: _dragStartPoint);
      } else {
        return;
      }
    }

    if (_turnDirection == 0) return;

    final w = _viewportSize.width;
    final h = _viewportSize.height;

    double rawX;
    if (_turnDirection == 1) {
      final deltaLeft = _dragStartPoint.dx - local.dx;
      rawX = (w - deltaLeft * _dragSensitivity).clamp(-w, w);
    } else {
      final deltaRight = local.dx - _dragStartPoint.dx;
      rawX = (-w + deltaRight * _dragSensitivity).clamp(-w, w);
    }

    final verticalOffset = (local.dy - _dragStartPoint.dy) * 0.45;
    final rawY = (_anchorCorner.dy + verticalOffset).clamp(-h * 0.15, h * 1.15);

    _currentPointer = _constrainToSpine(
      Offset(rawX, rawY),
      _anchorCorner,
      _viewportSize,
    );
    _updateFrameGeometry();
  }

  void _handleDragEnd(DragEndDetails details) {
    if (!_isDragging || _turnDirection == 0) {
      _hasPassedDeadzone = false;
      return;
    }

    final w = _viewportSize.width;
    final vx = details.velocity.pixelsPerSecond.dx;
    final progress = ((w - _currentPointer.dx) / (2 * w)).clamp(0.0, 1.0);

    bool commit;
    if (_turnDirection == 1) {
      commit = vx < -_flingVelocityThreshold ||
          (vx <= 180 && progress > _commitProgressThreshold);
    } else {
      commit = vx > _flingVelocityThreshold ||
          (vx >= -180 && progress < (1.0 - _commitProgressThreshold));
    }

    _finishTurnAnimation(commit: commit);
  }

  void _handleDragCancel() {
    _hasPassedDeadzone = false;
    if (_isDragging && _turnDirection != 0) {
      _finishTurnAnimation(commit: false);
    }
  }

  void _beginTurn({required int direction, required Offset touchPoint}) {
    final w = _viewportSize.width;
    final h = _viewportSize.height;
    final isBottomHalf = touchPoint.dy >= h * 0.5;
    final anchorY = isBottomHalf ? h : 0.0;

    _turnDirection = direction;
    _isDragging = true;
    _anchorCorner = Offset(w, anchorY);
    _currentPointer = direction == 1 ? Offset(w, anchorY) : Offset(-w, anchorY);
    _updateFrameGeometry();

    setState(() {});
  }

  Future<void> _finishTurnAnimation({required bool commit}) async {
    if (_viewportSize.isEmpty || _turnDirection == 0) return;

    final w = _viewportSize.width;
    final targetX = _turnDirection == 1
        ? (commit ? -w : w)
        : (commit ? w : -w);

    _isDragging = false;
    _willCommitTurn = commit;
    _animStartPointer = _currentPointer;
    _animEndPointer = Offset(targetX, _anchorCorner.dy);
    _arcLiftStrength = (_anchorCorner.dy > 0 ? 1.0 : -1.0) * 14.0;

    final remainingFraction =
        ((_animEndPointer.dx - _animStartPointer.dx).abs() / (2 * w))
            .clamp(0.25, 1.0);
    _animController.duration = Duration(
      milliseconds: (240 + remainingFraction * 200).round(),
    );

    await _animController.forward(from: 0.0);
    if (!mounted) return;

    final committedDirection = _turnDirection;
    final didCommit = _willCommitTurn;

    setState(() {
      if (didCommit) {
        _currentPage = (_currentPage + committedDirection)
            .clamp(1, widget.pageCount)
            .toInt();
      }
      _resetTurnState();
    });

    if (didCommit) {
      widget.onPageChanged(_currentPage);
    }
  }

  Future<void> _animateProgrammaticTurn({required bool forward}) async {
    if (!mounted || _viewportSize.isEmpty) return;
    if (_animController.isAnimating || _isDragging) return;

    if (forward && _currentPage >= widget.pageCount) return;
    if (!forward && _currentPage <= 1) return;

    final w = _viewportSize.width;
    final h = _viewportSize.height;
    final direction = forward ? 1 : -1;
    final anchor = Offset(w, h);

    _turnDirection = direction;
    _isDragging = false;
    _willCommitTurn = true;
    _anchorCorner = anchor;
    _currentPointer = forward ? Offset(w, h) : Offset(-w, h);
    _updateFrameGeometry();

    setState(() {});

    _animStartPointer = _currentPointer;
    _animEndPointer = forward ? Offset(-w, h) : Offset(w, h);
    _arcLiftStrength = h * 0.11;
    _animController.duration = const Duration(milliseconds: 440);

    await _animController.forward(from: 0.0);
    if (!mounted) return;

    setState(() {
      _currentPage =
          (_currentPage + direction).clamp(1, widget.pageCount).toInt();
      _resetTurnState();
    });

    widget.onPageChanged(_currentPage);
  }

  void _handleTapUp(TapUpDetails details) {
    if (_viewportSize.isEmpty || _animController.isAnimating) return;

    final xRatio = details.localPosition.dx / _viewportSize.width;
    if (xRatio < _edgeTapFraction && _currentPage > 1) {
      _animateProgrammaticTurn(forward: false);
    } else if (xRatio > (1.0 - _edgeTapFraction) &&
        _currentPage < widget.pageCount) {
      _animateProgrammaticTurn(forward: true);
    } else {
      widget.onCenterTap?.call();
    }
  }

  Offset _constrainToSpine(Offset pointer, Offset anchor, Size size) {
    final w = size.width;
    final h = size.height;
    final spinePivot = Offset(0, anchor.dy);
    final oppositePivot = Offset(0, h - anchor.dy);
    final maxOppositeRadius = math.sqrt(w * w + h * h);

    var p = pointer;
    for (var i = 0; i < 2; i++) {
      final d1 = p - spinePivot;
      if (d1.distance > w && d1.distance > 0) {
        p = spinePivot + (d1 / d1.distance) * w;
      }
      final d2 = p - oppositePivot;
      if (d2.distance > maxOppositeRadius && d2.distance > 0) {
        p = oppositePivot + (d2 / d2.distance) * maxOppositeRadius;
      }
    }
    return p;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _viewportSize = Size(constraints.maxWidth, constraints.maxHeight);

        final bool isTurning = _turnDirection != 0;
        final int topPageNumber =
            _turnDirection == -1 ? (_currentPage - 1) : _currentPage;
        final int? bottomPageNumber = !isTurning
            ? null
            : (_turnDirection == 1 ? (_currentPage + 1) : _currentPage);

        final bool hasBottomPage = bottomPageNumber != null &&
            bottomPageNumber >= 1 &&
            bottomPageNumber <= widget.pageCount;

        if (!_pageCacheDirty) {
          _pageWidgetCache.removeWhere(
            (page, _) => page != topPageNumber && page != bottomPageNumber,
          );
        }

        return RepaintBoundary(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: _handleTapUp,
            onHorizontalDragStart:
                widget.isCurlEnabled ? _handleDragStart : null,
            onHorizontalDragUpdate:
                widget.isCurlEnabled ? _handleDragUpdate : null,
            onHorizontalDragEnd: widget.isCurlEnabled ? _handleDragEnd : null,
            onHorizontalDragCancel:
                widget.isCurlEnabled ? _handleDragCancel : null,
            child: Stack(
              fit: StackFit.expand,
              children: [

                if (hasBottomPage)
                  _buildPageLayer(context, bottomPageNumber, isTopLayer: false),

                if (isTurning)
                  IgnorePointer(
                    key: const ValueKey('curl_under_shadow'),
                    child: CustomPaint(
                      painter: _UnderlyingShadowPainter(
                        frameNotifier: _frameNotifier,
                      ),
                    ),
                  ),

                _buildPageLayer(context, topPageNumber, isTopLayer: isTurning),

                if (isTurning)
                  IgnorePointer(
                    key: const ValueKey('curl_flap'),
                    child: CustomPaint(
                      painter: _CurledFlapPainter(
                        frameNotifier: _frameNotifier,
                        paperBackColor: widget.paperBackColor,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPageLayer(
    BuildContext context,
    int pageNumber, {
    required bool isTopLayer,
  }) {
    return ClipPath(
      key: ValueKey<int>(pageNumber),
      clipper: isTopLayer ? _PageCurlClipper(_frameNotifier) : null,
      clipBehavior: isTopLayer ? Clip.antiAlias : Clip.none,
      child: RepaintBoundary(child: _pageFor(context, pageNumber)),
    );
  }
}

class _PageCurlGeometry {
  final bool isFlat;
  final bool isFullyTurned;
  final List<Offset> frontPolygon;
  final List<Offset> backFlapPolygon;
  final Offset foldStart;
  final Offset foldEnd;
  final Offset normal;
  final double progress;

  const _PageCurlGeometry({
    required this.isFlat,
    required this.isFullyTurned,
    required this.frontPolygon,
    required this.backFlapPolygon,
    required this.foldStart,
    required this.foldEnd,
    required this.normal,
    required this.progress,
  });

  factory _PageCurlGeometry.compute({
    required Size size,
    required Offset anchor,
    required Offset pointer,
  }) {
    final w = size.width;
    final h = size.height;
    final delta = pointer - anchor;
    final dist = delta.distance;

    if (dist < 1.0) {
      return const _PageCurlGeometry(
        isFlat: true,
        isFullyTurned: false,
        frontPolygon: [],
        backFlapPolygon: [],
        foldStart: Offset.zero,
        foldEnd: Offset.zero,
        normal: Offset(-1, 0),
        progress: 0.0,
      );
    }

    final progress = ((w - pointer.dx) / (2.0 * w)).clamp(0.0, 1.0);
    if (progress >= 0.992) {
      return const _PageCurlGeometry(
        isFlat: false,
        isFullyTurned: true,
        frontPolygon: [],
        backFlapPolygon: [],
        foldStart: Offset.zero,
        foldEnd: Offset.zero,
        normal: Offset(-1, 0),
        progress: 1.0,
      );
    }

    final normal = delta / dist;
    final midpoint = (anchor + pointer) / 2.0;

    final rectPoly = <Offset>[
      Offset.zero,
      Offset(w, 0),
      Offset(w, h),
      Offset(0, h),
    ];

    final frontPoly = _clipPolygon(
      rectPoly,
      midpoint,
      normal,
      keepPositive: true,
    );

    if (frontPoly.length < 3) {
      return const _PageCurlGeometry(
        isFlat: false,
        isFullyTurned: true,
        frontPolygon: [],
        backFlapPolygon: [],
        foldStart: Offset.zero,
        foldEnd: Offset.zero,
        normal: Offset(-1, 0),
        progress: 1.0,
      );
    }

    final peeledPoly = _clipPolygon(
      rectPoly,
      midpoint,
      normal,
      keepPositive: false,
    );

    final backFlapPoly = peeledPoly.map((q) {
      final signedDist = _dot(q - midpoint, normal);
      return q - normal * (2.0 * signedDist);
    }).toList();

    final creasePoints = <Offset>[];
    for (final q in frontPoly) {
      if (_dot(q - midpoint, normal).abs() < 0.5) {
        creasePoints.add(q);
      }
    }

    final foldStart = creasePoints.isNotEmpty ? creasePoints.first : midpoint;
    final foldEnd = creasePoints.length >= 2 ? creasePoints.last : midpoint;

    return _PageCurlGeometry(
      isFlat: false,
      isFullyTurned: false,
      frontPolygon: frontPoly,
      backFlapPolygon: backFlapPoly,
      foldStart: foldStart,
      foldEnd: foldEnd,
      normal: normal,
      progress: progress,
    );
  }

  static double _dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

  static List<Offset> _clipPolygon(
    List<Offset> polygon,
    Offset origin,
    Offset normal, {
    required bool keepPositive,
  }) {
    if (polygon.isEmpty) return const [];
    final output = <Offset>[];
    final sign = keepPositive ? 1.0 : -1.0;

    for (var i = 0; i < polygon.length; i++) {
      final current = polygon[i];
      final prev = polygon[(i - 1 + polygon.length) % polygon.length];

      final dCurr = _dot(current - origin, normal) * sign;
      final dPrev = _dot(prev - origin, normal) * sign;

      final currInside = dCurr >= -1e-4;
      final prevInside = dPrev >= -1e-4;

      if (currInside != prevInside) {
        final denom = dPrev - dCurr;
        if (denom.abs() > 1e-6) {
          final t = dPrev / denom;
          output.add(Offset.lerp(prev, current, t.clamp(0.0, 1.0))!);
        }
      }
      if (currInside) {
        output.add(current);
      }
    }
    return output;
  }
}

class _PageCurlClipper extends CustomClipper<Path> {
  final _CurlFrameNotifier frameNotifier;

  _PageCurlClipper(this.frameNotifier) : super(reclip: frameNotifier);

  @override
  Path getClip(Size size) {
    final geometry = frameNotifier.geometry;
    if (geometry == null || geometry.isFlat) {
      return Path()..addRect(Offset.zero & size);
    }
    if (geometry.isFullyTurned) {
      return Path();
    }
    final path = Path();
    if (geometry.frontPolygon.length >= 3) {
      path.addPolygon(geometry.frontPolygon, true);
    }
    return path;
  }

  @override
  bool shouldReclip(covariant _PageCurlClipper oldClipper) =>
      !identical(oldClipper.frameNotifier, frameNotifier);
}

class _UnderlyingShadowPainter extends CustomPainter {
  final _CurlFrameNotifier frameNotifier;

  _UnderlyingShadowPainter({required this.frameNotifier})
      : super(repaint: frameNotifier);

  @override
  void paint(Canvas canvas, Size size) {
    final geometry = frameNotifier.geometry;
    if (geometry == null || geometry.isFlat || geometry.isFullyTurned) return;

    final creaseVector = geometry.foldEnd - geometry.foldStart;
    if (creaseVector.distanceSquared < 1.0) return;

    final intensity = math.sin(geometry.progress * math.pi).clamp(0.0, 1.0);
    final shadowWidth = (28.0 + 36.0 * intensity).clamp(12.0, 64.0);

    final shadowDir = -geometry.normal;
    final midCrease = (geometry.foldStart + geometry.foldEnd) / 2.0;
    final gradientEnd = midCrease + shadowDir * shadowWidth;

    final p1 = geometry.foldStart - creaseVector * 2.0;
    final p2 = geometry.foldEnd + creaseVector * 2.0;
    final p3 = p2 + shadowDir * shadowWidth;
    final p4 = p1 + shadowDir * shadowWidth;

    final shadowPath = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p3.dx, p3.dy)
      ..lineTo(p4.dx, p4.dy)
      ..close();

    final paint = Paint()
      ..shader = ui.Gradient.linear(
        midCrease,
        gradientEnd,
        [
          Colors.black.withValues(alpha: 0.36 * intensity),
          Colors.black.withValues(alpha: 0.14 * intensity),
          Colors.transparent,
        ],
        const [0.0, 0.38, 1.0],
      );

    canvas.drawPath(shadowPath, paint);
  }

  @override
  bool shouldRepaint(covariant _UnderlyingShadowPainter oldDelegate) =>
      !identical(oldDelegate.frameNotifier, frameNotifier);
}

class _CurledFlapPainter extends CustomPainter {
  final _CurlFrameNotifier frameNotifier;
  final Color paperBackColor;

  _CurledFlapPainter({
    required this.frameNotifier,
    required this.paperBackColor,
  }) : super(repaint: frameNotifier);

  @override
  void paint(Canvas canvas, Size size) {
    final geometry = frameNotifier.geometry;
    if (geometry == null ||
        geometry.isFlat ||
        geometry.isFullyTurned ||
        geometry.backFlapPolygon.length < 3) {
      return;
    }

    final flapPath = Path()..addPolygon(geometry.backFlapPolygon, true);

    final midCrease = (geometry.foldStart + geometry.foldEnd) / 2.0;
    double maxProj = 24.0;
    for (final pt in geometry.backFlapPolygon) {
      final proj = (pt - midCrease).dx * geometry.normal.dx +
          (pt - midCrease).dy * geometry.normal.dy;
      if (proj > maxProj) maxProj = proj;
    }
    final flapTip = midCrease + geometry.normal * maxProj;

    _paintGradientElevationShadow(canvas, geometry, midCrease, flapTip);

    final baseBack = paperBackColor;
    final shadedCrease = Color.lerp(baseBack, Colors.black, 0.18)!;
    final specularHighlight = Color.lerp(baseBack, Colors.white, 0.55)!;
    final outerEdgeTint = Color.lerp(baseBack, Colors.black, 0.06)!;

    final flapPaint = Paint()
      ..shader = ui.Gradient.linear(
        midCrease,
        flapTip,
        [
          shadedCrease,
          specularHighlight,
          baseBack,
          outerEdgeTint,
        ],
        const [0.0, 0.14, 0.45, 1.0],
      );

    canvas.drawPath(flapPath, flapPaint);

    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = Colors.black.withValues(alpha: 0.12);
    canvas.drawPath(flapPath, borderPaint);

    final creaseVector = geometry.foldEnd - geometry.foldStart;
    if (creaseVector.distanceSquared > 1.0) {
      const frontShadowWidth = 14.0;
      final frontShadowEnd = midCrease + geometry.normal * frontShadowWidth;
      final p1 = geometry.foldStart;
      final p2 = geometry.foldEnd;
      final p3 = p2 + geometry.normal * frontShadowWidth;
      final p4 = p1 + geometry.normal * frontShadowWidth;

      final frontCreasePath = Path()
        ..moveTo(p1.dx, p1.dy)
        ..lineTo(p2.dx, p2.dy)
        ..lineTo(p3.dx, p3.dy)
        ..lineTo(p4.dx, p4.dy)
        ..close();

      canvas.save();
      canvas.clipPath(flapPath);
      canvas.drawPath(
        frontCreasePath,
        Paint()
          ..shader = ui.Gradient.linear(
            midCrease,
            frontShadowEnd,
            [
              Colors.black.withValues(alpha: 0.18),
              Colors.transparent,
            ],
            const [0.0, 1.0],
          ),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _CurledFlapPainter oldDelegate) =>
      !identical(oldDelegate.frameNotifier, frameNotifier) ||
      oldDelegate.paperBackColor != paperBackColor;

  void _paintGradientElevationShadow(
    Canvas canvas,
    _PageCurlGeometry geometry,
    Offset midCrease,
    Offset flapTip,
  ) {
    final polygon = geometry.backFlapPolygon;
    final intensity =
        math.sin(geometry.progress * math.pi).clamp(0.25, 1.0).toDouble();

    var centroid = Offset.zero;
    for (final p in polygon) {
      centroid += p;
    }
    centroid = centroid / polygon.length.toDouble();

    final lightOffset = Offset(1.5, 3.0) * intensity;

    const passes = <(double, double)>[(9.0, 0.10), (4.0, 0.16)];

    for (final (spread, peakAlpha) in passes) {
      final grown = <Offset>[];
      for (final p in polygon) {
        final d = p - centroid;
        final len = d.distance;
        final dir = len > 0 ? d / len : Offset.zero;
        grown.add(p + dir * (spread * intensity) + lightOffset);
      }

      final paint = Paint()
        ..isAntiAlias = true
        ..shader = ui.Gradient.linear(
          midCrease,
          flapTip + geometry.normal * spread,
          [
            Colors.black.withValues(alpha: peakAlpha * 0.5 * intensity),
            Colors.black.withValues(alpha: peakAlpha * intensity),
            Colors.black.withValues(alpha: 0.0),
          ],
          const [0.0, 0.6, 1.0],
        );

      canvas.drawPath(Path()..addPolygon(grown, true), paint);
    }
  }
}
