import 'dart:typed_data';

import 'printer_models.dart';

/// Engine that detects Bengali / Unicode text and converts it into ESC/POS raster bit-image commands (`GS v 0`).
/// This bypasses printer hardware code-page limitations where Bengali script would otherwise render as gibberish.
class BengaliRasterEngine {
  const BengaliRasterEngine();

  /// Regex pattern detecting Bengali Unicode block (U+0980 to U+09FF).
  static final RegExp _bengaliRegex = RegExp(r'[\u0980-\u09FF]');

  /// Checks if the provided text contains any Bengali Unicode characters.
  bool containsBengali(String text) {
    return _bengaliRegex.hasMatch(text);
  }

  /// Checks if the receipt contains any Bengali text in header, items, or footer.
  bool receiptRequiresRaster(List<String> textLines) {
    return textLines.any(containsBengali);
  }

  /// Converts a monochrome pixel matrix into standard ESC/POS `GS v 0` raster bit-image bytes.
  ///
  /// Format:
  /// `0x1D, 0x76, 0x30, m, xL, xH, yL, yH, [data bytes]`
  /// - `m = 0` (normal mode)
  /// - `xL, xH`: number of bytes horizontally = ceil(width / 8)
  /// - `yL, yH`: number of dots vertically = height
  Uint8List encodeMonochromeRaster({
    required List<List<bool>> pixels,
    required PaperWidth paperWidth,
  }) {
    if (pixels.isEmpty || pixels[0].isEmpty) {
      return Uint8List(0);
    }

    final height = pixels.length;
    final originalWidth = pixels[0].length;
    final targetWidth = paperWidth.dotWidth; // e.g., 384 for 58mm, 576 for 80mm

    // Number of horizontal bytes (must be multiple of 8 dots)
    final widthBytes = (targetWidth + 7) ~/ 8;

    final header = <int>[
      0x1D, 0x76, 0x30, 0x00, // GS v 0 m (m=0: normal mode)
      widthBytes & 0xFF, // xL
      (widthBytes >> 8) & 0xFF, // xH
      height & 0xFF, // yL
      (height >> 8) & 0xFF, // yH
    ];

    final dataBytes = <int>[];

    for (int y = 0; y < height; y++) {
      for (int b = 0; b < widthBytes; b++) {
        int byteVal = 0;
        for (int bit = 0; bit < 8; bit++) {
          final x = (b * 8) + bit;
          if (x < originalWidth && pixels[y][x]) {
            // Thermal printers use 1 = black (print dot), 0 = white (skip)
            byteVal |= (1 << (7 - bit));
          }
        }
        dataBytes.add(byteVal);
      }
    }

    return Uint8List.fromList([...header, ...dataBytes]);
  }

  /// Generates a test 1-bit raster pattern representing text or glyphs for thermal printer testing.
  /// Produces a clean graphical bar with solid markers.
  Uint8List generateTestRasterBanner({
    required String text,
    required PaperWidth paperWidth,
    int height = 24,
  }) {
    final width = paperWidth.dotWidth;
    final grid = List.generate(
      height,
      (y) => List.generate(width, (x) {
        // Draw decorative border with dotted interior
        if (y == 0 || y == height - 1) return true;
        if (x == 0 || x == width - 1) return true;
        if (y % 4 == 0 && x % 4 == 0) return true;
        return false;
      }),
    );

    return encodeMonochromeRaster(pixels: grid, paperWidth: paperWidth);
  }
}
