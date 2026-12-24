import 'dart:convert';
import 'dart:typed_data';

/// Pure-Dart ISO/IEC 18004 QR Code matrix generator (Byte mode, EC Level M,
/// Versions 1–10 supporting up to 213 UTF-8 bytes — 100% offline, zero packages).
///
/// Generates standard scannable QR matrices for Indian `upi://pay?...` strings.
class QrMatrix {
  final int version;
  final int size;
  final List<List<bool>> modules;

  const QrMatrix._({
    required this.version,
    required this.size,
    required this.modules,
  });

  bool isDark(int row, int col) => modules[row][col];

  /// Encodes [text] into a standard EC-Level-M QR matrix.
  static QrMatrix encode(String text) {
    final bytes = utf8.encode(text);
    final spec = _pickSpec(bytes.length);
    final codewords = _buildCodewords(bytes, spec);
    final interleaved = _addErrorCorrectionAndInterleave(codewords, spec);

    final size = 17 + 4 * spec.version;
    final matrix = List.generate(size, (_) => List<bool>.filled(size, false));
    final isFunction = List.generate(size, (_) => List<bool>.filled(size, false));

    _placeFunctionPatterns(matrix, isFunction, spec.version, size);
    _placeDataBits(matrix, isFunction, interleaved, size);

    // Choose optimal mask (0..7) by ISO/IEC 18004 penalty score.
    int bestMask = 0;
    int bestPenalty = 1 << 30;
    List<List<bool>>? bestModules;

    for (int mask = 0; mask < 8; mask++) {
      final candidate = List.generate(size, (r) => List<bool>.from(matrix[r]));
      _applyMask(candidate, isFunction, mask, size);
      _drawFormatBits(candidate, mask, size);
      if (spec.version >= 7) {
        _drawVersionBits(candidate, spec.version, size);
      }
      final penalty = _penaltyScore(candidate, size);
      if (penalty < bestPenalty) {
        bestPenalty = penalty;
        bestMask = mask;
        bestModules = candidate;
      }
    }

    assert(bestMask >= 0 && bestModules != null);
    return QrMatrix._(
      version: spec.version,
      size: size,
      modules: bestModules!,
    );
  }

  /// Builds a standards-compliant NPCI UPI payment URI (`upi://pay?...`).
  static String buildUpiUri({
    required String upiId,
    required String payeeName,
    double? amount,
    String? note,
  }) {
    final params = <String, String>{
      'pa': upiId.trim(),
      'pn': payeeName.trim().isEmpty ? 'HostelGrid' : payeeName.trim(),
      'cu': 'INR',
    };
    if (amount != null && amount > 0) {
      params['am'] = amount == amount.roundToDouble()
          ? amount.toStringAsFixed(0)
          : amount.toStringAsFixed(2);
    }
    if (note != null && note.trim().isNotEmpty) {
      final clean = note.trim();
      params['tn'] = clean.length > 48 ? clean.substring(0, 48) : clean;
    }
    final query = params.entries
        .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
        .join('&');
    return 'upi://pay?$query';
  }

  // ---- ISO/IEC 18004 Version 1–10 Tables (EC Level M) ----

  static const List<_QrVersionSpec> _specs = [
    // v, totalDataCW, ecPerBlock, g1Blocks, g1Data, g2Blocks, g2Data
    _QrVersionSpec(1, 16, 10, 1, 16, 0, 0),
    _QrVersionSpec(2, 28, 16, 1, 28, 0, 0),
    _QrVersionSpec(3, 44, 26, 1, 44, 0, 0),
    _QrVersionSpec(4, 64, 18, 2, 32, 0, 0),
    _QrVersionSpec(5, 86, 24, 2, 43, 0, 0),
    _QrVersionSpec(6, 108, 16, 4, 27, 0, 0),
    _QrVersionSpec(7, 124, 18, 4, 31, 0, 0),
    _QrVersionSpec(8, 154, 22, 2, 38, 2, 39),
    _QrVersionSpec(9, 182, 22, 3, 36, 2, 37),
    _QrVersionSpec(10, 216, 26, 4, 43, 1, 44),
  ];

  static const List<List<int>> _alignmentPositions = [
    [], // 0 unused
    [], // V1
    [6, 18], // V2
    [6, 22], // V3
    [6, 26], // V4
    [6, 30], // V5
    [6, 34], // V6
    [6, 22, 38], // V7
    [6, 24, 42], // V8
    [6, 26, 46], // V9
    [6, 28, 50], // V10
  ];

  // Format information bits for EC Level M (indicator 00) & masks 0..7
  // Already BCH(15,5) encoded and XORed with 0x5412.
  static const List<int> _formatInfoM = [
    0x5412,
    0x5125,
    0x5E7C,
    0x5B4B,
    0x45F9,
    0x40CE,
    0x4F97,
    0x4AA0,
  ];

  // Version information bits (BCH(18,6)) for V7..V10.
  static const Map<int, int> _versionInfo = {
    7: 0x07C94,
    8: 0x085BC,
    9: 0x09A99,
    10: 0x0A4D3,
  };

  static _QrVersionSpec _pickSpec(int byteLen) {
    for (final s in _specs) {
      final countBits = s.version <= 9 ? 8 : 16;
      final neededBits = 4 + countBits + byteLen * 8;
      if (neededBits <= s.totalDataCodewords * 8) {
        return s;
      }
    }
    throw ArgumentError('QR payload too long ($byteLen bytes; max 213 bytes).');
  }

  static Uint8List _buildCodewords(List<int> bytes, _QrVersionSpec spec) {
    final bits = <int>[];
    void appendBits(int value, int length) {
      for (int i = length - 1; i >= 0; i--) {
        bits.add((value >> i) & 1);
      }
    }

    // Mode indicator: Byte mode = 0100
    appendBits(0x4, 4);
    // Character count indicator
    appendBits(bytes.length, spec.version <= 9 ? 8 : 16);
    for (final b in bytes) {
      appendBits(b, 8);
    }

    final totalDataBits = spec.totalDataCodewords * 8;
    // Terminator (up to 4 zero bits)
    final termLen = (totalDataBits - bits.length).clamp(0, 4);
    appendBits(0, termLen);
    // Pad to byte boundary
    while (bits.length % 8 != 0) {
      bits.add(0);
    }

    final out = Uint8List(spec.totalDataCodewords);
    int idx = 0;
    for (int i = 0; i < bits.length; i += 8) {
      int v = 0;
      for (int b = 0; b < 8; b++) {
        v = (v << 1) | bits[i + b];
      }
      out[idx++] = v;
    }

    // Pad codewords alternating 0xEC and 0x11
    bool toggle = true;
    while (idx < out.length) {
      out[idx++] = toggle ? 0xEC : 0x11;
      toggle = !toggle;
    }
    return out;
  }

  static Uint8List _addErrorCorrectionAndInterleave(
    Uint8List data,
    _QrVersionSpec spec,
  ) {
    final dataBlocks = <Uint8List>[];
    final ecBlocks = <Uint8List>[];
    final gen = _rsGenerator(spec.ecPerBlock);

    int offset = 0;
    for (int i = 0; i < spec.g1Blocks; i++) {
      final blk = Uint8List.sublistView(data, offset, offset + spec.g1Data);
      offset += spec.g1Data;
      dataBlocks.add(blk);
      ecBlocks.add(_rsCompute(blk, gen));
    }
    for (int i = 0; i < spec.g2Blocks; i++) {
      final blk = Uint8List.sublistView(data, offset, offset + spec.g2Data);
      offset += spec.g2Data;
      dataBlocks.add(blk);
      ecBlocks.add(_rsCompute(blk, gen));
    }

    final result = <int>[];
    final maxDataLen = spec.g2Blocks > 0 ? spec.g2Data : spec.g1Data;
    for (int i = 0; i < maxDataLen; i++) {
      for (final blk in dataBlocks) {
        if (i < blk.length) result.add(blk[i]);
      }
    }
    for (int i = 0; i < spec.ecPerBlock; i++) {
      for (final blk in ecBlocks) {
        result.add(blk[i]);
      }
    }
    return Uint8List.fromList(result);
  }

  // ---- GF(256) Reed-Solomon (primitive poly 0x11D) ----

  static int _gfMul(int x, int y) {
    int z = 0;
    for (int i = 7; i >= 0; i--) {
      z = (z << 1) ^ ((z >> 7) * 0x11D);
      z ^= ((y >> i) & 1) * x;
    }
    return z;
  }

  static Uint8List _rsGenerator(int degree) {
    var poly = Uint8List(degree);
    poly[degree - 1] = 1;
    int root = 1;
    for (int i = 0; i < degree; i++) {
      for (int j = 0; j < degree; j++) {
        poly[j] = _gfMul(poly[j], root);
        if (j + 1 < degree) {
          poly[j] ^= poly[j + 1];
        }
      }
      root = _gfMul(root, 0x02);
    }
    return poly;
  }

  static Uint8List _rsCompute(Uint8List data, Uint8List gen) {
    final rem = Uint8List(gen.length);
    for (final b in data) {
      final factor = b ^ rem[0];
      for (int i = 0; i < rem.length - 1; i++) {
        rem[i] = rem[i + 1];
      }
      rem[rem.length - 1] = 0;
      for (int i = 0; i < gen.length; i++) {
        rem[i] ^= _gfMul(gen[i], factor);
      }
    }
    return rem;
  }

  // ---- Function Patterns & Placement ----

  static void _setFn(
    List<List<bool>> matrix,
    List<List<bool>> isFn,
    int r,
    int c,
    bool dark,
  ) {
    if (r < 0 || c < 0 || r >= matrix.length || c >= matrix.length) return;
    matrix[r][c] = dark;
    isFn[r][c] = true;
  }

  static void _drawFinder(
    List<List<bool>> matrix,
    List<List<bool>> isFn,
    int top,
    int left,
  ) {
    for (int dr = -1; dr <= 7; dr++) {
      for (int dc = -1; dc <= 7; dc++) {
        final r = top + dr;
        final c = left + dc;
        final inSep = dr == -1 || dr == 7 || dc == -1 || dc == 7;
        final dist = (dr - 3).abs() > (dc - 3).abs()
            ? (dr - 3).abs()
            : (dc - 3).abs();
        final dark = !inSep && dist != 2;
        _setFn(matrix, isFn, r, c, dark);
      }
    }
  }

  static void _drawAlignment(
    List<List<bool>> matrix,
    List<List<bool>> isFn,
    int centerR,
    int centerC,
  ) {
    for (int dr = -2; dr <= 2; dr++) {
      for (int dc = -2; dc <= 2; dc++) {
        final dist = dr.abs() > dc.abs() ? dr.abs() : dc.abs();
        _setFn(matrix, isFn, centerR + dr, centerC + dc, dist != 1);
      }
    }
  }

  static void _placeFunctionPatterns(
    List<List<bool>> matrix,
    List<List<bool>> isFn,
    int version,
    int size,
  ) {
    // Timing patterns
    for (int i = 0; i < size; i++) {
      _setFn(matrix, isFn, 6, i, i % 2 == 0);
      _setFn(matrix, isFn, i, 6, i % 2 == 0);
    }

    // 3 Finder patterns + separators
    _drawFinder(matrix, isFn, 0, 0);
    _drawFinder(matrix, isFn, 0, size - 7);
    _drawFinder(matrix, isFn, size - 7, 0);

    // Alignment patterns
    final pos = _alignmentPositions[version];
    for (int i = 0; i < pos.length; i++) {
      for (int j = 0; j < pos.length; j++) {
        final isCorner = (i == 0 && j == 0) ||
            (i == 0 && j == pos.length - 1) ||
            (i == pos.length - 1 && j == 0);
        if (!isCorner) {
          _drawAlignment(matrix, isFn, pos[i], pos[j]);
        }
      }
    }

    // Reserve format info areas & dark module
    for (int i = 0; i <= 8; i++) {
      if (i != 6) {
        _setFn(matrix, isFn, 8, i, false);
        _setFn(matrix, isFn, i, 8, false);
      }
    }
    for (int i = size - 8; i < size; i++) {
      _setFn(matrix, isFn, 8, i, false);
      _setFn(matrix, isFn, i, 8, false);
    }
    _setFn(matrix, isFn, size - 8, 8, true); // fixed dark module

    // Reserve version info areas for V7+
    if (version >= 7) {
      for (int i = 0; i < 6; i++) {
        for (int j = 0; j < 3; j++) {
          _setFn(matrix, isFn, i, size - 11 + j, false);
          _setFn(matrix, isFn, size - 11 + j, i, false);
        }
      }
    }
  }

  static void _placeDataBits(
    List<List<bool>> matrix,
    List<List<bool>> isFn,
    Uint8List codewords,
    int size,
  ) {
    int bitIndex = 0;
    final totalBits = codewords.length * 8;
    bool upward = true;

    for (int right = size - 1; right >= 1; right -= 2) {
      if (right == 6) right = 5; // skip vertical timing column
      for (int vert = 0; vert < size; vert++) {
        final row = upward ? (size - 1 - vert) : vert;
        for (int j = 0; j < 2; j++) {
          final col = right - j;
          if (!isFn[row][col]) {
            bool dark = false;
            if (bitIndex < totalBits) {
              dark = ((codewords[bitIndex >> 3] >> (7 - (bitIndex & 7))) & 1) != 0;
              bitIndex++;
            }
            matrix[row][col] = dark;
          }
        }
      }
      upward = !upward;
    }
  }

  static void _applyMask(
    List<List<bool>> matrix,
    List<List<bool>> isFn,
    int mask,
    int size,
  ) {
    for (int r = 0; r < size; r++) {
      for (int c = 0; c < size; c++) {
        if (isFn[r][c]) continue;
        bool invert;
        switch (mask) {
          case 0:
            invert = (r + c) % 2 == 0;
            break;
          case 1:
            invert = r % 2 == 0;
            break;
          case 2:
            invert = c % 3 == 0;
            break;
          case 3:
            invert = (r + c) % 3 == 0;
            break;
          case 4:
            invert = ((r ~/ 2) + (c ~/ 3)) % 2 == 0;
            break;
          case 5:
            invert = ((r * c) % 2) + ((r * c) % 3) == 0;
            break;
          case 6:
            invert = (((r * c) % 2) + ((r * c) % 3)) % 2 == 0;
            break;
          default:
            invert = (((r + c) % 2) + ((r * c) % 3)) % 2 == 0;
            break;
        }
        if (invert) {
          matrix[r][c] = !matrix[r][c];
        }
      }
    }
  }

  static void _drawFormatBits(List<List<bool>> matrix, int mask, int size) {
    final bits = _formatInfoM[mask];
    bool bit(int i) => ((bits >> i) & 1) != 0;

    // First copy (around top-left finder)
    for (int i = 0; i <= 5; i++) {
      matrix[8][i] = bit(14 - i);
    }
    matrix[8][7] = bit(8);
    matrix[8][8] = bit(7);
    matrix[7][8] = bit(6);
    for (int i = 9; i < 15; i++) {
      matrix[14 - i][8] = bit(14 - i);
    }

    // Second copy (bottom-left & top-right)
    for (int i = 0; i < 8; i++) {
      matrix[8][size - 1 - i] = bit(i);
    }
    for (int i = 8; i < 15; i++) {
      matrix[size - 15 + i][8] = bit(i);
    }
    matrix[size - 8][8] = true;
  }

  static void _drawVersionBits(List<List<bool>> matrix, int version, int size) {
    final bits = _versionInfo[version];
    if (bits == null) return;
    for (int i = 0; i < 18; i++) {
      final dark = ((bits >> i) & 1) != 0;
      final a = size - 11 + (i % 3);
      final b = i ~/ 3;
      matrix[a][b] = dark;
      matrix[b][a] = dark;
    }
  }

  static int _penaltyScore(List<List<bool>> m, int size) {
    int score = 0;

    // Rule 1: runs of 5+ same-colored modules in rows & cols
    for (int r = 0; r < size; r++) {
      int run = 1;
      for (int c = 1; c < size; c++) {
        if (m[r][c] == m[r][c - 1]) {
          run++;
          if (run == 5) {
            score += 3;
          } else if (run > 5) {
            score += 1;
          }
        } else {
          run = 1;
        }
      }
    }
    for (int c = 0; c < size; c++) {
      int run = 1;
      for (int r = 1; r < size; r++) {
        if (m[r][c] == m[r - 1][c]) {
          run++;
          if (run == 5) {
            score += 3;
          } else if (run > 5) {
            score += 1;
          }
        } else {
          run = 1;
        }
      }
    }

    // Rule 2: 2x2 same-colored blocks
    for (int r = 0; r < size - 1; r++) {
      for (int c = 0; c < size - 1; c++) {
        final v = m[r][c];
        if (v == m[r][c + 1] && v == m[r + 1][c] && v == m[r + 1][c + 1]) {
          score += 3;
        }
      }
    }

    // Rule 4: dark module balance
    int dark = 0;
    for (int r = 0; r < size; r++) {
      for (int c = 0; c < size; c++) {
        if (m[r][c]) dark++;
      }
    }
    final pct = (dark * 100) ~/ (size * size);
    score += ((pct - 50).abs() ~/ 5) * 10;
    return score;
  }
}

class _QrVersionSpec {
  final int version;
  final int totalDataCodewords;
  final int ecPerBlock;
  final int g1Blocks;
  final int g1Data;
  final int g2Blocks;
  final int g2Data;

  const _QrVersionSpec(
    this.version,
    this.totalDataCodewords,
    this.ecPerBlock,
    this.g1Blocks,
    this.g1Data,
    this.g2Blocks,
    this.g2Data,
  );
}
