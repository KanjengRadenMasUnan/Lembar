import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';

import '../models/book_record.dart';

class PdfMetadataExtractor {
  PdfMetadataExtractor._();

  static const double _maxCoverWidth = 480.0;

  static Future<BookRecord> importPdf({
    required String sourcePath,
    required String originalFileName,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final randomSuffix = math.Random().nextInt(9999).toString().padLeft(4, '0');
    final bookId = 'book_${now}_$randomSuffix';

    final appDocsDir = await getApplicationDocumentsDirectory();
    final booksDir = Directory(p.join(appDocsDir.path, 'lembar_books'));
    final coversDir = Directory(p.join(appDocsDir.path, 'lembar_covers'));

    if (!await booksDir.exists()) {
      await booksDir.create(recursive: true);
    }
    if (!await coversDir.exists()) {
      await coversDir.create(recursive: true);
    }

    final sourceFile = File(sourcePath);
    final destPdfPath = p.join(booksDir.path, '$bookId.pdf');
    final fileSize = await _smartLinkOrCopy(sourceFile, destPdfPath);

    final destPdfFile = File(destPdfPath);
    final rawMeta = await _extractRawPdfInfo(destPdfFile);

    int pageCount = 1;
    String? coverImagePath;
    PdfDocument? document;

    try {
      document = await PdfDocument.openFile(destPdfPath);
      pageCount = math.max(1, document.pagesCount);
      coverImagePath = await _renderFirstPageCover(
        document: document,
        outputPath: p.join(coversDir.path, '$bookId.jpg'),
      );
    } finally {
      await document?.close();
    }

    final fallbackTitle = _formatTitleFromFileName(originalFileName);
    final title = (rawMeta.title != null && rawMeta.title!.trim().isNotEmpty)
        ? rawMeta.title!.trim()
        : fallbackTitle;
    final author = (rawMeta.author != null && rawMeta.author!.trim().isNotEmpty)
        ? rawMeta.author!.trim()
        : 'Penulis Tidak Diketahui';

    return BookRecord(
      bookId: bookId,
      title: title,
      author: author,
      filePath: destPdfPath,
      fileName: originalFileName,
      fileSize: fileSize,
      pageCount: pageCount,
      currentPage: 1,
      coverImagePath: coverImagePath,
      addedAt: now,
      lastOpenedAt: now,
    );
  }

  static Future<int> _smartLinkOrCopy(File source, String destPath) async {
    final destFile = File(destPath);

    try {
      if (Platform.isWindows) {
        final result = await Process.run('mklink', [
          '/H',
          destPath,
          source.path,
        ]);
        if (result.exitCode == 0) {
          return await destFile.length();
        }
      } else {
        final result = await Process.run('ln', [source.path, destPath]);
        if (result.exitCode == 0) {
          return await destFile.length();
        }
      }
    } catch (_) {}

    try {
      await Link(destPath).create(source.path);
      return await destFile.length();
    } catch (_) {}

    await source.copy(destPath);
    return await destFile.length();
  }

  static Future<String?> _renderFirstPageCover({
    required PdfDocument document,
    required String outputPath,
  }) async {
    if (document.pagesCount < 1) return null;

    PdfPage? page;
    try {
      page = await document.getPage(1);
      final aspectRatio = page.height / math.max(1.0, page.width);
      final targetWidth = _maxCoverWidth;
      final targetHeight = targetWidth * aspectRatio;

      final pageImage = await page.render(
        width: targetWidth,
        height: targetHeight,
        format: PdfPageImageFormat.jpeg,
        backgroundColor: '#FFFFFF',
      );

      if (pageImage == null) return null;

      final coverFile = File(outputPath);
      await coverFile.writeAsBytes(pageImage.bytes, flush: true);
      return outputPath;
    } catch (_) {
      return null;
    } finally {
      await page?.close();
    }
  }

  static Future<({String? title, String? author})> _extractRawPdfInfo(
    File pdfFile,
  ) async {
    try {
      final length = await pdfFile.length();
      const chunkSize = 32 * 1024;

      final raf = await pdfFile.open();
      try {
        final headBytes = await raf.read(math.min(length, chunkSize));
        String combined = latin1.decode(headBytes, allowInvalid: true);

        if (length > chunkSize) {
          final tailOffset = math.max(chunkSize, length - chunkSize);
          await raf.setPosition(tailOffset);
          final tailBytes = await raf.read(length - tailOffset);
          combined += latin1.decode(tailBytes, allowInvalid: true);
        }

        final title = _matchPdfInfoField(combined, 'Title');
        final author = _matchPdfInfoField(combined, 'Author');

        return (title: title, author: author);
      } finally {
        await raf.close();
      }
    } catch (_) {
      return (title: null, author: null);
    }
  }

  static String? _matchPdfInfoField(String content, String field) {
    final regex = RegExp('/$field\\s*\\(([^)]{1,200})\\)');
    final match = regex.firstMatch(content);

    if (match == null) return null;

    var raw = match.group(1);
    if (raw == null) return null;

    if (raw.startsWith('\u00FE\u00FF')) {
      final codeUnits = raw.codeUnits;
      if (codeUnits.length >= 4 && codeUnits.length.isEven) {
        final chars = <int>[];
        for (var i = 2; i < codeUnits.length; i += 2) {
          chars.add((codeUnits[i] << 8) | codeUnits[i + 1]);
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

  static String _formatTitleFromFileName(String fileName) {
    final withoutExt = p.basenameWithoutExtension(fileName);
    final spaced = withoutExt.replaceAll(RegExp(r'[_\-]+'), ' ').trim();

    if (spaced.isEmpty) return 'Dokumen Tanpa Judul';

    return spaced
        .split(RegExp(r'\s+'))
        .map((word) {
          if (word.isEmpty) return word;
          return word[0].toUpperCase() + word.substring(1);
        })
        .join(' ');
  }
}
