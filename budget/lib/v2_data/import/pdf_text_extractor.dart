import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:easy_localization/easy_localization.dart';

class PdfExtractionResult {
  final List<String> lines;
  final String fullText;
  final int pageCount;

  const PdfExtractionResult({
    required this.lines,
    required this.fullText,
    required this.pageCount,
  });
}

class _PdfObjectData {
  final int id;
  final String text;
  final Uint8List? streamBytes;
  final String? dictText;

  const _PdfObjectData({
    required this.id,
    required this.text,
    this.streamBytes,
    this.dictText,
  });
}

class _CMapTable {
  final Map<int, String> codeToText;
  final int maxKeyBytes;

  const _CMapTable({
    required this.codeToText,
    required this.maxKeyBytes,
  });
}

class _TextFragment {
  final double x;
  final double y;
  final String text;

  const _TextFragment(this.x, this.y, this.text);
}

class _Matrix2D {
  final double a;
  final double b;
  final double c;
  final double d;
  final double e;
  final double f;

  const _Matrix2D(this.a, this.b, this.c, this.d, this.e, this.f);

  static const identity = _Matrix2D(1, 0, 0, 1, 0, 0);

  _Matrix2D multiply(_Matrix2D other) {
    // [a b 0; c d 0; e f 1] * [oa ob 0; oc od 0; oe of 1] -> wait: PDF multiplies Tlm * CTM
    return _Matrix2D(
      a * other.a + b * other.c,
      a * other.b + b * other.d,
      c * other.a + d * other.c,
      c * other.b + d * other.d,
      e * other.a + f * other.c + other.e,
      e * other.b + f * other.d + other.f,
    );
  }

  double transformX(double x, double y) => a * x + c * y + e;
  double transformY(double x, double y) => b * x + d * y + f;
}

/// Pure-Dart PDF text & tabular line extractor.
/// Supports uncompressed streams, `/FlateDecode` (with optional PNG predictor),
/// `/ObjStm` compressed objects, and `/ToUnicode` UTF-16BE CMaps for Vietnamese diacritics.
class PdfTextExtractor {
  const PdfTextExtractor._();

  static const _zlib = ZLibDecoder();

  static bool looksLikePdf(Uint8List bytes) {
    if (bytes.length < 5) return false;
    final header = latin1.decode(bytes.sublist(0, bytes.length.clamp(0, 64)),
        allowInvalid: true);
    return header.contains('%PDF-');
  }

  static PdfExtractionResult extract(Uint8List bytes) {
    if (!looksLikePdf(bytes)) {
      throw FormatException('v2.import.error_invalid_pdf'.tr());
    }

    final latin = latin1.decode(bytes, allowInvalid: true);
    final objects = _parseObjects(bytes, latin);
    _unpackObjectStreams(objects);

    final cmapByObjId = <int, _CMapTable>{};
    for (final entry in objects.entries) {
      final stream = _decodeObjectStreamBytes(entry.value);
      if (stream != null) {
        final decoded = latin1.decode(stream, allowInvalid: true);
        if (decoded.contains('beginbfchar') || decoded.contains('beginbfrange')) {
          cmapByObjId[entry.key] = _parseToUnicodeCMap(decoded);
        }
      } else if (entry.value.text.contains('beginbfchar') ||
          entry.value.text.contains('beginbfrange')) {
        cmapByObjId[entry.key] = _parseToUnicodeCMap(entry.value.text);
      }
    }

    // Collect /Type /Page objects in document order
    final pageIds = <int>[];
    final objMatch = RegExp(r'(\d+)\s+\d+\s+obj\b');
    for (final m in objMatch.allMatches(latin)) {
      final id = int.tryParse(m.group(1) ?? '');
      if (id == null) continue;
      final obj = objects[id];
      if (obj != null && _isPageObject(obj.text)) {
        pageIds.add(id);
      }
    }
    // Also check unpacked ObjStm pages
    for (final entry in objects.entries) {
      if (!pageIds.contains(entry.key) && _isPageObject(entry.value.text)) {
        pageIds.add(entry.key);
      }
    }

    final allLines = <String>[];
    var pagesProcessed = 0;

    if (pageIds.isNotEmpty) {
      for (final pageId in pageIds) {
        final pageObj = objects[pageId];
        if (pageObj == null) continue;
        final fontCmaps = _resolvePageFontCmaps(
          pageObj.text,
          objects,
          cmapByObjId,
        );
        final contentIds = _extractContentRefs(pageObj.text);
        if (contentIds.isEmpty) continue;
        pagesProcessed++;

        final fragments = <_TextFragment>[];
        for (final cid in contentIds) {
          final cObj = objects[cid];
          if (cObj == null) continue;
          final stream = _decodeObjectStreamBytes(cObj);
          if (stream == null || stream.isEmpty) continue;
          final contentStr = latin1.decode(stream, allowInvalid: true);
          fragments.addAll(
            _parseContentStreamFragments(contentStr, fontCmaps),
          );
        }
        allLines.addAll(_groupFragmentsIntoLines(fragments));
      }
    }

    // Fallback when page references or CMaps could not be resolved cleanly
    if (allLines.isEmpty) {
      final fallbackFragments = <_TextFragment>[];
      for (final entry in objects.entries) {
        final obj = entry.value;
        final dict = obj.dictText ?? obj.text;
        if (dict.contains('/Subtype /Image') ||
            dict.contains('/Subtype/Image') ||
            dict.contains('/FontFile') ||
            dict.contains('/Type /ObjStm') ||
            dict.contains('/Type/ObjStm') ||
            dict.contains('/Type /XRef') ||
            dict.contains('/Type/XRef')) {
          continue;
        }
        final stream = _decodeObjectStreamBytes(obj);
        if (stream == null || stream.isEmpty) continue;
        final s = latin1.decode(stream, allowInvalid: true);
        if (s.contains('beginbfchar') || s.contains('beginbfrange')) continue;
        if (s.contains('BT') || s.contains('Tj') || s.contains('TJ')) {
          final mergedMap = cmapByObjId.isNotEmpty
              ? {'': cmapByObjId.values.first}
              : const <String, _CMapTable>{};
          fallbackFragments.addAll(_parseContentStreamFragments(s, mergedMap));
        }
      }
      if (fallbackFragments.isNotEmpty) {
        allLines.addAll(_groupFragmentsIntoLines(fallbackFragments));
      } else {
        // Last resort: plain UTF-16/Latin literal strings in uncompressed or text streams
        for (final entry in objects.entries) {
          final stream = _decodeObjectStreamBytes(entry.value);
          final textCandidate = stream != null
              ? latin1.decode(stream, allowInvalid: true)
              : entry.value.text;
          final lines = _extractFallbackPlainStrings(textCandidate);
          allLines.addAll(lines);
        }
      }
    }

    final cleanLines = allLines
        .map((l) => l.trimRight())
        .where((l) => l.trim().isNotEmpty)
        .toList();

    return PdfExtractionResult(
      lines: cleanLines,
      fullText: cleanLines.join('\n'),
      pageCount: pagesProcessed > 0 ? pagesProcessed : (pageIds.isNotEmpty ? pageIds.length : 1),
    );
  }

  static bool _isPageObject(String text) {
    final dictPart = text.split(RegExp(r'\bstream\b')).first;
    return RegExp(r'/Type\s*/Page(?![s\w])').hasMatch(dictPart);
  }

  static Map<int, _PdfObjectData> _parseObjects(Uint8List bytes, String latin) {
    final result = <int, _PdfObjectData>{};
    final objHeaderRe = RegExp(r'(\d+)\s+\d+\s+obj\b');
    final endObjRe = RegExp(r'\bendobj\b');

    for (final m in objHeaderRe.allMatches(latin)) {
      final id = int.tryParse(m.group(1) ?? '');
      if (id == null) continue;
      final bodyStart = m.end;
      final endMatch = endObjRe.firstMatch(latin.substring(bodyStart));
      if (endMatch == null) continue;
      final bodyEnd = bodyStart + endMatch.start;
      final objText = latin.substring(bodyStart, bodyEnd);

      Uint8List? streamBytes;
      String? dictText;
      final streamKw = RegExp(r'>>\s*stream(?:\r\n|\n|\r)').firstMatch(objText);
      if (streamKw != null) {
        final rawStart = bodyStart + streamKw.end;
        final endStreamIdx = latin.indexOf('endstream', rawStart);
        if (endStreamIdx != -1 && endStreamIdx <= bodyEnd) {
          var rawEnd = endStreamIdx;
          if (rawEnd > rawStart && bytes[rawEnd - 1] == 0x0A) {
            rawEnd--;
          }
          if (rawEnd > rawStart && bytes[rawEnd - 1] == 0x0D) {
            rawEnd--;
          }
          streamBytes = Uint8List.sublistView(bytes, rawStart, rawEnd);
          dictText = objText.substring(0, streamKw.start + 2);
        }
      }

      result[id] = _PdfObjectData(
        id: id,
        text: objText,
        streamBytes: streamBytes,
        dictText: dictText,
      );
    }
    return result;
  }

  static void _unpackObjectStreams(Map<int, _PdfObjectData> objects) {
    final existing = objects.values.toList();
    for (final obj in existing) {
      final dict = obj.dictText ?? obj.text;
      if (!RegExp(r'/Type\s*/ObjStm\b').hasMatch(dict)) continue;
      final nMatch = RegExp(r'/N\s+(\d+)').firstMatch(dict);
      final firstMatch = RegExp(r'/First\s+(\d+)').firstMatch(dict);
      if (nMatch == null || firstMatch == null) continue;
      final count = int.tryParse(nMatch.group(1)!) ?? 0;
      final first = int.tryParse(firstMatch.group(1)!) ?? 0;
      final decoded = _decodeObjectStreamBytes(obj);
      if (decoded == null || decoded.length <= first || count <= 0) continue;

      final header = latin1.decode(decoded.sublist(0, first), allowInvalid: true);
      final nums = RegExp(r'\d+')
          .allMatches(header)
          .map((m) => int.parse(m.group(0)!))
          .toList();
      final pairs = <MapEntry<int, int>>[];
      for (var i = 0; i + 1 < nums.length && pairs.length < count; i += 2) {
        pairs.add(MapEntry(nums[i], nums[i + 1]));
      }
      final bodyStr =
          latin1.decode(decoded.sublist(first), allowInvalid: true);
      for (var i = 0; i < pairs.length; i++) {
        final objId = pairs[i].key;
        final start = pairs[i].value;
        final end =
            (i + 1 < pairs.length) ? pairs[i + 1].value : bodyStr.length;
        if (start >= 0 && start <= end && end <= bodyStr.length) {
          objects.putIfAbsent(
            objId,
            () => _PdfObjectData(
              id: objId,
              text: bodyStr.substring(start, end),
            ),
          );
        }
      }
    }
  }

  static Uint8List? _decodeObjectStreamBytes(_PdfObjectData obj) {
    final raw = obj.streamBytes;
    if (raw == null) return null;
    final dict = obj.dictText ?? obj.text;
    if (!dict.contains('/FlateDecode')) {
      return raw;
    }

    List<int>? decompressed;
    try {
      decompressed = _zlib.decodeBytes(raw);
    } catch (_) {
      // Tolerate leading/trailing padding bytes if any
      try {
        if (raw.length > 2) {
          decompressed = _zlib.decodeBytes(raw.sublist(0, raw.length - 1));
        }
      } catch (_) {
        return null;
      }
    }
    if (decompressed == null) return null;

    final predictorMatch = RegExp(r'/Predictor\s+(\d+)').firstMatch(dict);
    final predictor =
        predictorMatch != null ? int.tryParse(predictorMatch.group(1)!) ?? 1 : 1;
    if (predictor >= 10) {
      final colsMatch = RegExp(r'/Columns\s+(\d+)').firstMatch(dict);
      final columns =
          colsMatch != null ? int.tryParse(colsMatch.group(1)!) ?? 1 : 1;
      return _applyPngPredictor(Uint8List.fromList(decompressed), columns);
    }
    return Uint8List.fromList(decompressed);
  }

  static Uint8List _applyPngPredictor(Uint8List data, int columns) {
    final stride = columns + 1;
    if (columns <= 0 || data.length < stride) return data;
    final rows = data.length ~/ stride;
    final out = Uint8List(rows * columns);
    for (var r = 0; r < rows; r++) {
      final rowStart = r * stride;
      final filter = data[rowStart];
      final outRowStart = r * columns;
      for (var c = 0; c < columns; c++) {
        final rawByte = data[rowStart + 1 + c];
        final left = c > 0 ? out[outRowStart + c - 1] : 0;
        final up = r > 0 ? out[(r - 1) * columns + c] : 0;
        final upLeft =
            (r > 0 && c > 0) ? out[(r - 1) * columns + (c - 1)] : 0;
        int val;
        switch (filter) {
          case 0:
            val = rawByte;
            break;
          case 1:
            val = rawByte + left;
            break;
          case 2:
            val = rawByte + up;
            break;
          case 3:
            val = rawByte + ((left + up) >> 1);
            break;
          case 4:
            val = rawByte + _paethPredictor(left, up, upLeft);
            break;
          default:
            val = rawByte;
        }
        out[outRowStart + c] = val & 0xFF;
      }
    }
    return out;
  }

  static int _paethPredictor(int a, int b, int c) {
    final p = a + b - c;
    final pa = (p - a).abs();
    final pb = (p - b).abs();
    final pc = (p - c).abs();
    if (pa <= pb && pa <= pc) return a;
    if (pb <= pc) return b;
    return c;
  }

  static _CMapTable _parseToUnicodeCMap(String cmapText) {
    final map = <int, String>{};
    var maxBytes = 1;

    final bfCharBlockRe =
        RegExp(r'beginbfchar([\s\S]*?)endbfchar', multiLine: true);
    final bfCharEntryRe = RegExp(r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>');
    for (final block in bfCharBlockRe.allMatches(cmapText)) {
      for (final m in bfCharEntryRe.allMatches(block.group(1)!)) {
        final srcHex = m.group(1)!;
        final dstHex = m.group(2)!;
        final byteLen = (srcHex.length + 1) ~/ 2;
        if (byteLen > maxBytes) maxBytes = byteLen;
        final srcCode = int.tryParse(srcHex, radix: 16);
        final dstText = _decodeUtf16BeHex(dstHex);
        if (srcCode != null && dstText.isNotEmpty) {
          map[srcCode] = dstText;
        }
      }
    }

    final bfRangeBlockRe =
        RegExp(r'beginbfrange([\s\S]*?)endbfrange', multiLine: true);
    final bfRangeSimpleRe =
        RegExp(r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>');
    final bfRangeArrayRe =
        RegExp(r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>\s*\[([\s\S]*?)\]');

    for (final block in bfRangeBlockRe.allMatches(cmapText)) {
      final body = block.group(1)!;
      for (final m in bfRangeSimpleRe.allMatches(body)) {
        final startHex = m.group(1)!;
        final endHex = m.group(2)!;
        final dstStartHex = m.group(3)!;
        final byteLen = (startHex.length + 1) ~/ 2;
        if (byteLen > maxBytes) maxBytes = byteLen;
        final start = int.tryParse(startHex, radix: 16);
        final end = int.tryParse(endHex, radix: 16);
        final dstBase = int.tryParse(dstStartHex, radix: 16);
        if (start != null && end != null && dstBase != null && end - start <= 4096) {
          for (var i = 0; i <= end - start; i++) {
            final unit = dstBase + i;
            if (unit <= 0x10FFFF) {
              map[start + i] = String.fromCharCode(unit);
            }
          }
        }
      }
      for (final m in bfRangeArrayRe.allMatches(body)) {
        final startHex = m.group(1)!;
        final endHex = m.group(2)!;
        final arrBody = m.group(3)!;
        final byteLen = (startHex.length + 1) ~/ 2;
        if (byteLen > maxBytes) maxBytes = byteLen;
        final start = int.tryParse(startHex, radix: 16);
        final end = int.tryParse(endHex, radix: 16);
        if (start == null || end == null) continue;
        final items = RegExp(r'<([0-9A-Fa-f]+)>').allMatches(arrBody).toList();
        for (var i = 0; i < items.length && start + i <= end; i++) {
          final dstText = _decodeUtf16BeHex(items[i].group(1)!);
          if (dstText.isNotEmpty) {
            map[start + i] = dstText;
          }
        }
      }
    }

    return _CMapTable(codeToText: map, maxKeyBytes: maxBytes);
  }

  static String _decodeUtf16BeHex(String hex) {
    if (hex.isEmpty) return '';
    final padded = hex.length.isOdd ? '0$hex' : hex;
    final bytes = <int>[];
    for (var i = 0; i < padded.length; i += 2) {
      bytes.add(int.parse(padded.substring(i, i + 2), radix: 16));
    }
    if (bytes.length == 1) {
      return String.fromCharCode(bytes.first);
    }
    final units = <int>[];
    for (var i = 0; i + 1 < bytes.length; i += 2) {
      final u = (bytes[i] << 8) | bytes[i + 1];
      if (u != 0) units.add(u);
    }
    return String.fromCharCodes(units);
  }

  static Map<String, _CMapTable> _resolvePageFontCmaps(
    String pageText,
    Map<int, _PdfObjectData> objects,
    Map<int, _CMapTable> cmapByObjId,
  ) {
    final result = <String, _CMapTable>{};
    String? resourcesBlock = _findResourcesString(pageText, objects);

    // Inherit /Resources from /Parent chain if missing on page itself
    var currentText = pageText;
    for (var depth = 0; depth < 4 && resourcesBlock == null; depth++) {
      final parentMatch = RegExp(r'/Parent\s+(\d+)\s+\d+\s+R').firstMatch(currentText);
      if (parentMatch == null) break;
      final parentId = int.tryParse(parentMatch.group(1)!);
      final parentObj = parentId == null ? null : objects[parentId];
      if (parentObj == null) break;
      resourcesBlock = _findResourcesString(parentObj.text, objects);
      currentText = parentObj.text;
    }

    if (resourcesBlock == null) {
      if (cmapByObjId.length == 1) {
        result[''] = cmapByObjId.values.first;
      }
      return result;
    }

    // Resolve /Font dictionary
    String fontDictText = resourcesBlock;
    final fontRefMatch = RegExp(r'/Font\s+(\d+)\s+\d+\s+R').firstMatch(resourcesBlock);
    if (fontRefMatch != null) {
      final fid = int.tryParse(fontRefMatch.group(1)!);
      if (fid != null && objects[fid] != null) {
        fontDictText = objects[fid]!.text;
      }
    } else {
      final fontInline = _extractSubDict(resourcesBlock, '/Font');
      if (fontInline != null) {
        fontDictText = fontInline;
      }
    }

    final fontEntryRe = RegExp(r'/([A-Za-z0-9_.+-]+)\s+(\d+)\s+\d+\s+R');
    for (final m in fontEntryRe.allMatches(fontDictText)) {
      final fontAlias = m.group(1)!;
      final fontObjId = int.tryParse(m.group(2)!);
      if (fontObjId == null) continue;
      final fontObj = objects[fontObjId];
      if (fontObj == null) continue;
      final toUnicodeMatch =
          RegExp(r'/ToUnicode\s+(\d+)\s+\d+\s+R').firstMatch(fontObj.text);
      if (toUnicodeMatch != null) {
        final cmapId = int.tryParse(toUnicodeMatch.group(1)!);
        final cmap = cmapId == null ? null : cmapByObjId[cmapId];
        if (cmap != null) {
          result[fontAlias] = cmap;
        }
      }
    }

    if (result.isEmpty && cmapByObjId.length == 1) {
      result[''] = cmapByObjId.values.first;
    }
    return result;
  }

  static String? _findResourcesString(
    String objText,
    Map<int, _PdfObjectData> objects,
  ) {
    final refMatch = RegExp(r'/Resources\s+(\d+)\s+\d+\s+R').firstMatch(objText);
    if (refMatch != null) {
      final rid = int.tryParse(refMatch.group(1)!);
      return rid == null ? null : objects[rid]?.text;
    }
    return _extractSubDict(objText, '/Resources');
  }

  static String? _extractSubDict(String text, String key) {
    final idx = text.indexOf(key);
    if (idx == -1) return null;
    final start = text.indexOf('<<', idx + key.length);
    if (start == -1) return null;
    var depth = 0;
    for (var i = start; i + 1 < text.length; i++) {
      if (text[i] == '<' && text[i + 1] == '<') {
        depth++;
        i++;
      } else if (text[i] == '>' && text[i + 1] == '>') {
        depth--;
        i++;
        if (depth == 0) {
          return text.substring(start, i + 1);
        }
      }
    }
    return null;
  }

  static List<int> _extractContentRefs(String pageText) {
    final dictPart = pageText.split(RegExp(r'\bstream\b')).first;
    final arrayMatch =
        RegExp(r'/Contents\s*\[([\s\S]*?)\]').firstMatch(dictPart);
    if (arrayMatch != null) {
      return RegExp(r'(\d+)\s+\d+\s+R')
          .allMatches(arrayMatch.group(1)!)
          .map((m) => int.parse(m.group(1)!))
          .toList();
    }
    final singleMatch =
        RegExp(r'/Contents\s+(\d+)\s+\d+\s+R').firstMatch(dictPart);
    if (singleMatch != null) {
      return [int.parse(singleMatch.group(1)!)];
    }
    return const [];
  }

  static List<_TextFragment> _parseContentStreamFragments(
    String content,
    Map<String, _CMapTable> fontCmaps,
  ) {
    final fragments = <_TextFragment>[];
    final ctmStack = <_Matrix2D>[];
    var ctm = _Matrix2D.identity;
    var textMatrix = _Matrix2D.identity;
    var textLineMatrix = _Matrix2D.identity;
    var leading = 14.0;
    var inText = false;
    var activeFont = fontCmaps.containsKey('') ? '' : '';

    final operands = <Object>[];

    var i = 0;
    final len = content.length;

    void addFragment(String text) {
      if (text.trim().isEmpty) return;
      final combined = textMatrix.multiply(ctm);
      fragments.add(_TextFragment(combined.e, combined.f, text));
    }

    while (i < len) {
      final ch = content.codeUnitAt(i);

      // Whitespace
      if (ch <= 0x20) {
        i++;
        continue;
      }

      // Comment
      if (ch == 0x25 /* % */) {
        while (i < len && content.codeUnitAt(i) != 0x0A && content.codeUnitAt(i) != 0x0D) {
          i++;
        }
        continue;
      }

      // Literal string (...)
      if (ch == 0x28 /* ( */) {
        final res = _readLiteralString(content, i);
        i = res.nextIndex;
        operands.add(_LiteralPdfString(res.bytes));
        continue;
      }

      // Dict <<...>> or Hex string <...>
      if (ch == 0x3C /* < */) {
        if (i + 1 < len && content.codeUnitAt(i + 1) == 0x3C) {
          var depth = 0;
          while (i + 1 < len) {
            if (content.codeUnitAt(i) == 0x3C && content.codeUnitAt(i + 1) == 0x3C) {
              depth++;
              i += 2;
            } else if (content.codeUnitAt(i) == 0x3E &&
                content.codeUnitAt(i + 1) == 0x3E) {
              depth--;
              i += 2;
              if (depth <= 0) break;
            } else {
              i++;
            }
          }
          continue;
        } else {
          final closeIdx = content.indexOf('>', i + 1);
          if (closeIdx == -1) break;
          final hex = content
              .substring(i + 1, closeIdx)
              .replaceAll(RegExp(r'\s+'), '');
          operands.add(_HexPdfString(hex));
          i = closeIdx + 1;
          continue;
        }
      }

      // Array [...]
      if (ch == 0x5B /* [ */) {
        final res = _readArray(content, i);
        i = res.nextIndex;
        operands.add(res.items);
        continue;
      }

      // Name /Foo
      if (ch == 0x2F /* / */) {
        var end = i + 1;
        while (end < len && !_isDelimiterOrSpace(content.codeUnitAt(end))) {
          end++;
        }
        operands.add(_PdfName(content.substring(i + 1, end)));
        i = end;
        continue;
      }

      // Number or operator word
      var end = i;
      while (end < len && !_isDelimiterOrSpace(content.codeUnitAt(end))) {
        end++;
      }
      final token = content.substring(i, end);
      i = end;

      final numVal = double.tryParse(token);
      if (numVal != null) {
        operands.add(numVal);
        continue;
      }

      // Execute operator
      switch (token) {
        case 'q':
          ctmStack.add(ctm);
          break;
        case 'Q':
          if (ctmStack.isNotEmpty) {
            ctm = ctmStack.removeLast();
          }
          break;
        case 'cm':
          if (operands.length >= 6) {
            final nums = _popNumbers(operands, 6);
            if (nums != null) {
              final m = _Matrix2D(
                  nums[0], nums[1], nums[2], nums[3], nums[4], nums[5]);
              ctm = m.multiply(ctm);
            }
          }
          break;
        case 'BT':
          inText = true;
          textMatrix = _Matrix2D.identity;
          textLineMatrix = _Matrix2D.identity;
          break;
        case 'ET':
          inText = false;
          break;
        case 'Tf':
          if (operands.length >= 2) {
            for (final op in operands.reversed) {
              if (op is _PdfName) {
                activeFont = op.name;
                break;
              }
            }
          }
          break;
        case 'TL':
          final n = _lastNumber(operands);
          if (n != null && n.abs() > 0) leading = n;
          break;
        case 'Tm':
          if (inText && operands.length >= 6) {
            final nums = _popNumbers(operands, 6);
            if (nums != null) {
              textMatrix = _Matrix2D(
                  nums[0], nums[1], nums[2], nums[3], nums[4], nums[5]);
              textLineMatrix = textMatrix;
            }
          }
          break;
        case 'Td':
        case 'TD':
          if (inText && operands.length >= 2) {
            final nums = _popNumbers(operands, 2);
            if (nums != null) {
              if (token == 'TD' && nums[1] != 0) {
                leading = -nums[1];
              }
              textLineMatrix = _Matrix2D(1, 0, 0, 1, nums[0], nums[1])
                  .multiply(textLineMatrix);
              textMatrix = textLineMatrix;
            }
          }
          break;
        case 'T*':
          if (inText) {
            textLineMatrix = _Matrix2D(1, 0, 0, 1, 0, -leading)
                .multiply(textLineMatrix);
            textMatrix = textLineMatrix;
          }
          break;
        case 'Tj':
          if (inText && operands.isNotEmpty) {
            final decoded = _decodePdfOperand(
              operands.last,
              fontCmaps[activeFont] ?? fontCmaps[''],
            );
            addFragment(decoded);
          }
          break;
        case 'TJ':
          if (inText && operands.isNotEmpty && operands.last is List) {
            final buf = StringBuffer();
            final cmap = fontCmaps[activeFont] ?? fontCmaps[''];
            for (final elem in operands.last as List) {
              if (elem is double) {
                if (elem <= -140 &&
                    buf.isNotEmpty &&
                    !buf.toString().endsWith(' ')) {
                  buf.write(' ');
                }
              } else {
                buf.write(_decodePdfOperand(elem, cmap));
              }
            }
            addFragment(buf.toString());
          }
          break;
        case "'":
        case '"':
          if (inText && operands.isNotEmpty) {
            textLineMatrix = _Matrix2D(1, 0, 0, 1, 0, -leading)
                .multiply(textLineMatrix);
            textMatrix = textLineMatrix;
            final decoded = _decodePdfOperand(
              operands.last,
              fontCmaps[activeFont] ?? fontCmaps[''],
            );
            addFragment(decoded);
          }
          break;
      }
      operands.clear();
    }

    return fragments;
  }

  static bool _isDelimiterOrSpace(int codeUnit) {
    return codeUnit <= 0x20 ||
        codeUnit == 0x28 ||
        codeUnit == 0x29 ||
        codeUnit == 0x3C ||
        codeUnit == 0x3E ||
        codeUnit == 0x5B ||
        codeUnit == 0x5D ||
        codeUnit == 0x7B ||
        codeUnit == 0x7D ||
        codeUnit == 0x2F ||
        codeUnit == 0x25;
  }

  static ({List<int> bytes, int nextIndex}) _readLiteralString(
      String content, int start) {
    final out = <int>[];
    var i = start + 1;
    var depth = 1;
    final len = content.length;

    while (i < len && depth > 0) {
      final ch = content.codeUnitAt(i);
      if (ch == 0x5C /* \ */) {
        if (i + 1 >= len) break;
        final next = content.codeUnitAt(i + 1);
        if (next == 0x6E /* n */) {
          out.add(0x0A);
          i += 2;
        } else if (next == 0x72 /* r */) {
          out.add(0x0D);
          i += 2;
        } else if (next == 0x74 /* t */) {
          out.add(0x09);
          i += 2;
        } else if (next == 0x62 /* b */) {
          out.add(0x08);
          i += 2;
        } else if (next == 0x66 /* f */) {
          out.add(0x0C);
          i += 2;
        } else if (next == 0x0A || next == 0x0D) {
          i += 2;
          if (next == 0x0D && i < len && content.codeUnitAt(i) == 0x0A) {
            i++;
          }
        } else if (next >= 0x30 && next <= 0x37) {
          var oct = next - 0x30;
          var consumed = 2;
          while (consumed <= 3 && i + consumed < len) {
            final d = content.codeUnitAt(i + consumed);
            if (d >= 0x30 && d <= 0x37) {
              oct = (oct << 3) + (d - 0x30);
              consumed++;
            } else {
              break;
            }
          }
          out.add(oct & 0xFF);
          i += consumed;
        } else {
          out.add(next);
          i += 2;
        }
      } else if (ch == 0x28 /* ( */) {
        depth++;
        out.add(ch);
        i++;
      } else if (ch == 0x29 /* ) */) {
        depth--;
        if (depth > 0) out.add(ch);
        i++;
      } else {
        out.add(ch & 0xFF);
        i++;
      }
    }
    return (bytes: out, nextIndex: i);
  }

  static ({List<Object> items, int nextIndex}) _readArray(
      String content, int start) {
    final items = <Object>[];
    var i = start + 1;
    final len = content.length;

    while (i < len) {
      final ch = content.codeUnitAt(i);
      if (ch <= 0x20) {
        i++;
        continue;
      }
      if (ch == 0x5D /* ] */) {
        i++;
        break;
      }
      if (ch == 0x28 /* ( */) {
        final s = _readLiteralString(content, i);
        i = s.nextIndex;
        items.add(_LiteralPdfString(s.bytes));
        continue;
      }
      if (ch == 0x3C /* < */) {
        final closeIdx = content.indexOf('>', i + 1);
        if (closeIdx == -1) break;
        final hex =
            content.substring(i + 1, closeIdx).replaceAll(RegExp(r'\s+'), '');
        items.add(_HexPdfString(hex));
        i = closeIdx + 1;
        continue;
      }
      var end = i;
      while (end < len && !_isDelimiterOrSpace(content.codeUnitAt(end))) {
        end++;
      }
      final tok = content.substring(i, end);
      final n = double.tryParse(tok);
      if (n != null) items.add(n);
      i = end;
    }

    return (items: items, nextIndex: i);
  }

  static List<double>? _popNumbers(List<Object> operands, int count) {
    if (operands.length < count) return null;
    final slice = operands.sublist(operands.length - count);
    if (slice.every((e) => e is double)) {
      return slice.cast<double>();
    }
    return null;
  }

  static double? _lastNumber(List<Object> operands) {
    for (final op in operands.reversed) {
      if (op is double) return op;
    }
    return null;
  }

  static String _decodePdfOperand(Object operand, _CMapTable? cmap) {
    if (operand is _HexPdfString) {
      final hex = operand.hex;
      if (hex.isEmpty) return '';
      final padded = hex.length.isOdd ? '${hex}0' : hex;
      final bytes = <int>[];
      for (var i = 0; i < padded.length; i += 2) {
        bytes.add(int.parse(padded.substring(i, i + 2), radix: 16));
      }
      if (cmap != null && cmap.codeToText.isNotEmpty) {
        final step = cmap.maxKeyBytes >= 2 && bytes.length >= 2 ? 2 : 1;
        final buf = StringBuffer();
        var hit = false;
        for (var i = 0; i < bytes.length; i += step) {
          final code = (step == 2 && i + 1 < bytes.length)
              ? ((bytes[i] << 8) | bytes[i + 1])
              : bytes[i];
          final mapped = cmap.codeToText[code];
          if (mapped != null) {
            buf.write(mapped);
            hit = true;
          } else if (code >= 0x20 && code <= 0x7E) {
            buf.writeCharCode(code);
          }
        }
        if (hit || buf.isNotEmpty) return buf.toString();
      }
      return _decodeRawBytesFallback(bytes);
    }

    if (operand is _LiteralPdfString) {
      final bytes = operand.bytes;
      if (cmap != null && cmap.codeToText.isNotEmpty) {
        final step = cmap.maxKeyBytes >= 2 && bytes.length >= 2 ? 2 : 1;
        final buf = StringBuffer();
        var hit = false;
        for (var i = 0; i < bytes.length; i += step) {
          final code = (step == 2 && i + 1 < bytes.length)
              ? ((bytes[i] << 8) | bytes[i + 1])
              : bytes[i];
          final mapped = cmap.codeToText[code];
          if (mapped != null) {
            buf.write(mapped);
            hit = true;
          } else if (bytes[i] >= 0x20 && bytes[i] <= 0x7E && step == 1) {
            buf.writeCharCode(bytes[i]);
          }
        }
        if (hit) return buf.toString();
      }
      return _decodeRawBytesFallback(bytes);
    }

    return '';
  }

  static String _decodeRawBytesFallback(List<int> bytes) {
    if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
      final units = <int>[];
      for (var i = 2; i + 1 < bytes.length; i += 2) {
        final u = (bytes[i] << 8) | bytes[i + 1];
        if (u != 0) units.add(u);
      }
      return String.fromCharCodes(units);
    }
    try {
      return utf8.decode(bytes);
    } catch (_) {
      return latin1.decode(bytes, allowInvalid: true);
    }
  }

  static List<String> _groupFragmentsIntoLines(List<_TextFragment> fragments) {
    if (fragments.isEmpty) return const [];
    final sorted = List<_TextFragment>.from(fragments)
      ..sort((a, b) {
        final dy = b.y.compareTo(a.y);
        if (dy != 0) return dy;
        return a.x.compareTo(b.x);
      });

    final rows = <List<_TextFragment>>[];
    for (final frag in sorted) {
      if (rows.isEmpty || (rows.last.first.y - frag.y).abs() > 3.5) {
        rows.add([frag]);
      } else {
        rows.last.add(frag);
      }
    }

    final lines = <String>[];
    for (final row in rows) {
      row.sort((a, b) => a.x.compareTo(b.x));
      final buf = StringBuffer();
      _TextFragment? prev;
      for (final frag in row) {
        final piece = frag.text.replaceAll(RegExp(r'\s+'), ' ').trim();
        if (piece.isEmpty) continue;
        if (prev != null) {
          final estimatedPrevEnd = prev.x + prev.text.length * 4.5;
          final gap = frag.x - estimatedPrevEnd;
          if (gap > 16) {
            buf.write('\t');
          } else if (!buf.toString().endsWith(' ')) {
            buf.write(' ');
          }
        }
        buf.write(piece);
        prev = frag;
      }
      final line = buf.toString().trim();
      if (line.isNotEmpty) lines.add(line);
    }
    return lines;
  }

  static List<String> _extractFallbackPlainStrings(String text) {
    final matches = RegExp(r'\(([^()\\]{3,})\)').allMatches(text);
    final lines = <String>[];
    for (final m in matches) {
      final candidate = m.group(1)?.trim() ?? '';
      if (candidate.isNotEmpty &&
          RegExp(r'[A-Za-z0-9]').hasMatch(candidate) &&
          !candidate.startsWith('PDF')) {
        lines.add(candidate);
      }
    }
    return lines;
  }
}

class _LiteralPdfString {
  final List<int> bytes;
  const _LiteralPdfString(this.bytes);
}

class _HexPdfString {
  final String hex;
  const _HexPdfString(this.hex);
}

class _PdfName {
  final String name;
  const _PdfName(this.name);
}
