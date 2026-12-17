import 'dart:math';

class OcrLine {
  const OcrLine(this.text, this.left, this.top, this.right, this.bottom);
  final String text;
  final double left, top, right, bottom;
  double get centerY => (top + bottom) / 2;
  double get height => bottom - top;
}

class OcrResult {
  const OcrResult(this.lines, this.imageWidth, this.imageHeight);
  final List<OcrLine> lines;
  final int imageWidth, imageHeight;

  List<OcrLine> get rows {
    final sorted = lines.where((l) => l.text.trim().isNotEmpty).toList()
      ..sort((a, b) => a.centerY.compareTo(b.centerY));
    final groups = <List<OcrLine>>[];
    for (final line in sorted) {
      if (groups.isEmpty ||
          (line.centerY - groups.last.first.centerY).abs() >=
              .6 * max(1, min(line.height, groups.last.first.height))) {
        groups.add([]);
      }
      groups.last.add(line);
    }
    return groups.map((g) {
      g.sort((a, b) => a.left.compareTo(b.left));
      return OcrLine(
        g.map((l) => l.text.trim()).join(' '),
        g.first.left,
        g.map((l) => l.top).reduce(min),
        g.map((l) => l.right).reduce(max),
        g.map((l) => l.bottom).reduce(max),
      );
    }).toList();
  }
}

abstract interface class TextRecognizerService {
  Future<OcrResult> recognize(String imagePath);
}

class FakeTextRecognizerService implements TextRecognizerService {
  FakeTextRecognizerService(this.result);
  final OcrResult result;
  @override
  Future<OcrResult> recognize(String imagePath) async => result;
}

abstract interface class ImageSourceService {
  Future<String?> pickFromCamera();
  Future<String?> pickFromGallery();
}
