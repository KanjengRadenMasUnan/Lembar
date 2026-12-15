import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../../models/highlight.dart';
import '../../../models/note.dart';

class AnnotationLayer extends StatefulWidget {
  final Size pageSize;
  final List<Highlight> highlights;
  final List<Note> notes;
  final bool isHighlightMode;
  final HighlightColor activeHighlightColor;
  final ValueChanged<Rect> onHighlightCreated;
  final ValueChanged<Highlight> onHighlightTap;
  final ValueChanged<Offset> onNoteCreateRequested;
  final ValueChanged<Note> onNoteTap;

  const AnnotationLayer({
    super.key,
    required this.pageSize,
    required this.highlights,
    required this.notes,
    required this.isHighlightMode,
    required this.activeHighlightColor,
    required this.onHighlightCreated,
    required this.onHighlightTap,
    required this.onNoteCreateRequested,
    required this.onNoteTap,
  });

  @override
  State<AnnotationLayer> createState() => _AnnotationLayerState();
}

class _AnnotationLayerState extends State<AnnotationLayer> {
  Offset? _dragStart;
  Offset? _dragCurrent;

  Rect? get _activeDragRect {
    if (_dragStart == null || _dragCurrent == null) return null;
    return Rect.fromPoints(_dragStart!, _dragCurrent!);
  }

  Offset _normalizeOffset(Offset local) {
    final w = math.max(1.0, widget.pageSize.width);
    final h = math.max(1.0, widget.pageSize.height);
    return Offset(
      (local.dx / w).clamp(0.0, 1.0),
      (local.dy / h).clamp(0.0, 1.0),
    );
  }

  Rect _normalizeRect(Rect rect) {
    final w = math.max(1.0, widget.pageSize.width);
    final h = math.max(1.0, widget.pageSize.height);
    final clamped = rect.intersect(Offset.zero & widget.pageSize);
    return Rect.fromLTWH(
      (clamped.left / w).clamp(0.0, 1.0),
      (clamped.top / h).clamp(0.0, 1.0),
      (clamped.width / w).clamp(0.0, 1.0),
      (clamped.height / h).clamp(0.0, 1.0),
    );
  }

  void _handleTapUp(TapUpDetails details) {
    if (!widget.isHighlightMode) return;

    final pos = details.localPosition;
    for (final h in widget.highlights.reversed) {
      if (h.toRect(widget.pageSize).contains(pos)) {
        widget.onHighlightTap(h);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: widget.isHighlightMode
          ? HitTestBehavior.opaque
          : HitTestBehavior.translucent,
      onTapUp: widget.isHighlightMode ? _handleTapUp : null,
      onPanStart: widget.isHighlightMode
          ? (details) {
              setState(() {
                _dragStart = details.localPosition;
                _dragCurrent = details.localPosition;
              });
            }
          : null,
      onPanUpdate: widget.isHighlightMode
          ? (details) {
              setState(() {
                _dragCurrent = details.localPosition;
              });
            }
          : null,
      onPanEnd: widget.isHighlightMode
          ? (_) {
              final rect = _activeDragRect;
              setState(() {
                _dragStart = null;
                _dragCurrent = null;
              });
              if (rect != null && rect.width >= 10 && rect.height >= 6) {
                widget.onHighlightCreated(_normalizeRect(rect));
              }
            }
          : null,
      onPanCancel: widget.isHighlightMode
          ? () {
              setState(() {
                _dragStart = null;
                _dragCurrent = null;
              });
            }
          : null,
      onLongPressStart: (details) {
        widget.onNoteCreateRequested(_normalizeOffset(details.localPosition));
      },
      child: Stack(
        fit: StackFit.expand,
        children: [

          CustomPaint(
            painter: _HighlightPainter(
              highlights: widget.highlights,
              activePreviewRect: _activeDragRect,
              activeColor: widget.activeHighlightColor,
            ),
          ),

          for (final note in widget.notes)
            _PositionedNotePin(
              note: note,
              pageSize: widget.pageSize,
              onTap: () => widget.onNoteTap(note),
            ),
        ],
      ),
    );
  }
}

class _HighlightPainter extends CustomPainter {
  final List<Highlight> highlights;
  final Rect? activePreviewRect;
  final HighlightColor activeColor;

  const _HighlightPainter({
    required this.highlights,
    required this.activePreviewRect,
    required this.activeColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final highlight in highlights) {
      final rect = highlight.toRect(size);
      final paint = Paint()
        ..color = highlight.color.fillColor
        ..style = PaintingStyle.fill;
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(4)),
        paint,
      );
    }

    if (activePreviewRect != null) {
      final fillPaint = Paint()
        ..color = activeColor.fillColor
        ..style = PaintingStyle.fill;
      final borderPaint = Paint()
        ..color = activeColor.solidColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;

      final rrect = RRect.fromRectAndRadius(
        activePreviewRect!,
        const Radius.circular(4),
      );
      canvas.drawRRect(rrect, fillPaint);
      canvas.drawRRect(rrect, borderPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _HighlightPainter oldDelegate) {

    return !listEquals(oldDelegate.highlights, highlights) ||
        oldDelegate.activePreviewRect != activePreviewRect ||
        oldDelegate.activeColor != activeColor;
  }
}

class _PositionedNotePin extends StatelessWidget {
  final Note note;
  final Size pageSize;
  final VoidCallback onTap;

  const _PositionedNotePin({
    required this.note,
    required this.pageSize,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const pinSize = 28.0;
    final offset = note.toOffset(pageSize);
    final left = (offset.dx - pinSize / 2)
        .clamp(0.0, math.max(0.0, pageSize.width - pinSize))
        .toDouble();
    final top = (offset.dy - pinSize / 2)
        .clamp(0.0, math.max(0.0, pageSize.height - pinSize))
        .toDouble();

    return Positioned(
      left: left,
      top: top,
      child: Tooltip(
        message: note.content,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            width: pinSize,
            height: pinSize,
            decoration: BoxDecoration(
              color: const Color(0xFFFFB300),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Icon(
              Icons.sticky_note_2_outlined,
              size: 14,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class NoteEditorResult {
  final String? content;
  final bool deleted;

  const NoteEditorResult({this.content, this.deleted = false});
}

Future<NoteEditorResult?> showNoteEditorSheet({
  required BuildContext context,
  required int pageNumber,
  Note? existingNote,
}) {
  final controller = TextEditingController(text: existingNote?.content ?? '');

  return showModalBottomSheet<NoteEditorResult>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      final bottomInset = MediaQuery.of(sheetContext).viewInsets.bottom;
      return Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.sticky_note_2_outlined, size: 18),
                const SizedBox(width: 8),
                Text(
                  existingNote == null
                      ? 'Catatan Baru · Hal. $pageNumber'
                      : 'Edit Catatan · Hal. $pageNumber',
                  style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const Spacer(),
                if (existingNote != null)
                  IconButton(
                    tooltip: 'Hapus Catatan',
                    icon: Icon(
                      Icons.delete_outline,
                      size: 18,
                      color: Theme.of(sheetContext).colorScheme.error,
                    ),
                    onPressed: () {
                      Navigator.pop(
                        sheetContext,
                        const NoteEditorResult(deleted: true),
                      );
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              maxLines: 5,
              minLines: 3,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                hintText: 'Tulis catatan margin Anda di sini...',
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: const Text('Batal'),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () {
                    final text = controller.text.trim();
                    if (text.isEmpty) {
                      Navigator.pop(sheetContext);
                      return;
                    }
                    Navigator.pop(
                      sheetContext,
                      NoteEditorResult(content: text),
                    );
                  },
                  icon: const Icon(Icons.check, size: 16),
                  label: const Text('Simpan'),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}
