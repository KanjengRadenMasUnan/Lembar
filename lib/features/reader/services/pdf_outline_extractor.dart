import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

class PdfTocEntry {
  final String title;
  final int pageNumber;
  final int depth;

  const PdfTocEntry({
    required this.title,
    required this.pageNumber,
    this.depth = 0,
  });
}

class PdfOutlineExtractor {
  PdfOutlineExtractor._();

  static Future<List<PdfTocEntry>> extractToc(String filePath) async {
    try {
      return await Isolate.run(() => _extractTocSync(filePath));
    } catch (_) {
      return const [];
    }
  }

  static List<PdfTocEntry> _extractTocSync(String filePath) {
    try {
      final file = File(filePath);
      if (!file.existsSync()) return const [];

      final length = file.lengthSync();
      if (length > 50 * 1024 * 1024) return const [];

      final bytes = file.readAsBytesSync();
      final raw = latin1.decode(bytes, allowInvalid: true);

      final objectBodies = <int, String>{};
      final objRegex = RegExp(
        r'(\d+)\s+\d+\s+obj\b([\s\S]*?)endobj',
        multiLine: true,
      );
      for (final m in objRegex.allMatches(raw)) {
        final objId = int.tryParse(m.group(1) ?? '');
        final body = m.group(2);
        if (objId != null && body != null) {
          objectBodies[objId] = body;
        }
      }

      if (objectBodies.isEmpty) return const [];

      final pageNumberByObjId = _buildPageNumberMap(objectBodies);

      int? outlinesObjId;
      for (final body in objectBodies.values) {
        if (body.contains('/Type') && body.contains('/Catalog')) {
          final match = RegExp(r'/Outlines\s+(\d+)\s+\d+\s+R').firstMatch(body);
          if (match != null) {
            outlinesObjId = int.tryParse(match.group(1) ?? '');
            break;
          }
        }
      }

      if (outlinesObjId == null) return const [];
      final outlinesRoot = objectBodies[outlinesObjId];
      if (outlinesRoot == null) return const [];

      final firstMatch =
          RegExp(r'/First\s+(\d+)\s+\d+\s+R').firstMatch(outlinesRoot);
      final firstId = int.tryParse(firstMatch?.group(1) ?? '');
      if (firstId == null) return const [];

      final entries = <PdfTocEntry>[];
      final visited = <int>{};
      _walkOutlineNode(
        objId: firstId,
        depth: 0,
        objectBodies: objectBodies,
        pageNumberByObjId: pageNumberByObjId,
        visited: visited,
        out: entries,
      );

      return entries;
    } catch (_) {
      return const [];
    }
  }

  static Map<int, int> _buildPageNumberMap(Map<int, String> objectBodies) {
    int? pagesRootId;
    for (final entry in objectBodies.entries) {
      if (entry.value.contains('/Catalog')) {
        final match =
            RegExp(r'/Pages\s+(\d+)\s+\d+\s+R').firstMatch(entry.value);
        if (match != null) {
          pagesRootId = int.tryParse(match.group(1) ?? '');
          break;
        }
      }
    }

    final orderedPageIds = <int>[];
    if (pagesRootId != null) {
      _collectPageIds(pagesRootId, objectBodies, orderedPageIds, <int>{});
    }

    final map = <int, int>{};
    for (var i = 0; i < orderedPageIds.length; i++) {
      map[orderedPageIds[i]] = i + 1;
    }
    return map;
  }

  static void _collectPageIds(
    int nodeId,
    Map<int, String> objectBodies,
    List<int> out,
    Set<int> visited,
  ) {
    if (!visited.add(nodeId) || out.length > 5000) return;
    final body = objectBodies[nodeId];
    if (body == null) return;

    final kidsMatch = RegExp(r'/Kids\s*\[([\s\S]*?)\]').firstMatch(body);
    if (kidsMatch != null) {
      final refMatches =
          RegExp(r'(\d+)\s+\d+\s+R').allMatches(kidsMatch.group(1) ?? '');
      for (final ref in refMatches) {
        final childId = int.tryParse(ref.group(1) ?? '');
        if (childId != null) {
          _collectPageIds(childId, objectBodies, out, visited);
        }
      }
    } else if (body.contains('/Page')) {
      out.add(nodeId);
    }
  }

  static void _walkOutlineNode({
    required int objId,
    required int depth,
    required Map<int, String> objectBodies,
    required Map<int, int> pageNumberByObjId,
    required Set<int> visited,
    required List<PdfTocEntry> out,
  }) {
    int? currentId = objId;
    while (currentId != null && out.length < 300) {
      if (!visited.add(currentId)) break;
      final body = objectBodies[currentId];
      if (body == null) break;

      final title = _extractTitle(body);
      final targetPage = _extractTargetPage(body, pageNumberByObjId);

      if (title != null && targetPage != null) {
        out.add(PdfTocEntry(
          title: title,
          pageNumber: targetPage,
          depth: depth.clamp(0, 3),
        ));
      }

      final firstChildMatch =
          RegExp(r'/First\s+(\d+)\s+\d+\s+R').firstMatch(body);
      final firstChildId = int.tryParse(firstChildMatch?.group(1) ?? '');
      if (firstChildId != null) {
        _walkOutlineNode(
          objId: firstChildId,
          depth: depth + 1,
          objectBodies: objectBodies,
          pageNumberByObjId: pageNumberByObjId,
          visited: visited,
          out: out,
        );
      }

      final nextMatch = RegExp(r'/Next\s+(\d+)\s+\d+\s+R').firstMatch(body);
      currentId = int.tryParse(nextMatch?.group(1) ?? '');
    }
  }

  static String? _extractTitle(String body) {
    final match = RegExp(r'/Title\s*\(([^)]{1,200})\)').firstMatch(body);
    if (match == null) return null;
    var raw = match.group(1);
    if (raw == null) return null;

    if (raw.startsWith('\u00FE\u00FF')) {
      final units = raw.codeUnits;
      if (units.length >= 4 && units.length.isEven) {
        final chars = <int>[];
        for (var i = 2; i < units.length; i += 2) {
          chars.add((units[i] << 8) | units[i + 1]);
        }
        raw = String.fromCharCodes(chars);
      } else {
        return null;
      }
    }

    final cleaned = raw
        .replaceAll(r'\(', '(')
        .replaceAll(r'\)', ')')
        .replaceAll(r'\\', r'\')
        .replaceAll(RegExp(r'[\x00-\x1F]'), ' ')
        .trim();
    return cleaned.isEmpty ? null : cleaned;
  }

  static int? _extractTargetPage(
    String body,
    Map<int, int> pageNumberByObjId,
  ) {

    final destMatch =
        RegExp(r'/(?:Dest|D)\s*\[\s*(\d+)\s+\d+\s+R').firstMatch(body);
    final refId = int.tryParse(destMatch?.group(1) ?? '');
    if (refId != null && pageNumberByObjId.containsKey(refId)) {
      return pageNumberByObjId[refId];
    }
    return null;
  }
}
