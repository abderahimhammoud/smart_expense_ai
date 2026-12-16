import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:smart_expense_ai/photo_expense/ocr.dart';
import 'package:smart_expense_ai/photo_expense/photo_provider.dart';

class MlKitTextRecognizerService implements TextRecognizerService {
  @override
  Future<OcrResult> recognize(String imagePath) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result = await recognizer.processImage(
        InputImage.fromFilePath(imagePath),
      );
      final size = await compute(orientedSize, imagePath);
      final lines = <OcrLine>[];
      for (final block in result.blocks) {
        for (final line in block.lines) {
          final box = line.boundingBox;
          lines.add(
            OcrLine(line.text, box.left, box.top, box.right, box.bottom),
          );
        }
      }
      return OcrResult(lines, size.$1, size.$2);
    } finally {
      await recognizer.close();
    }
  }
}

(int, int) orientedSize(String path) {
  final bytes = File(path).readAsBytesSync();
  final info = img.findDecoderForData(bytes)?.startDecode(bytes);
  if (info == null) return (0, 0);
  // ML Kit returns boxes in upright coordinates.
  if (bytes.length >= 2 && bytes[0] == 0xff && bytes[1] == 0xd8) {
    final orientation = img.decodeJpgExif(bytes)?.imageIfd.orientation ?? 1;
    if (orientation >= 5 && orientation <= 8) return (info.height, info.width);
  }
  return (info.width, info.height);
}

class AndroidPicker implements ImageSourceService {
  final picker = ImagePicker();
  @override
  Future<String?> pickFromCamera() => _pick(ImageSource.camera);
  @override
  Future<String?> pickFromGallery() => _pick(ImageSource.gallery);
  Future<String?> recover() => _pick(null);
  Future<String?> _pick(ImageSource? source) async {
    try {
      if (source == null) {
        final lost = await picker.retrieveLostData();
        if (lost.exception != null) throw lost.exception!;
        return lost.files?.firstOrNull?.path;
      }
      return (await picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
        requestFullMetadata: false,
      ))?.path;
    } on PlatformException catch (e) {
      if (e.code.contains('denied') || e.code.contains('access')) {
        throw ScanFailure.denied;
      }
      throw ScanFailure.unavailable;
    }
  }
}

void _compress((String, String) paths) {
  final decoded = img.decodeImage(File(paths.$1).readAsBytesSync());
  if (decoded == null) throw const FormatException();
  var image = img.bakeOrientation(decoded);
  if (image.width > 1024 || image.height > 1024) {
    image = image.width > image.height
        ? img.copyResize(image, width: 1024)
        : img.copyResize(image, height: 1024);
  }
  image.exif = img.ExifData();
  File(paths.$2).writeAsBytesSync(img.encodeJpg(image, quality: 80));
}

class LocalPhotos implements PhotoFiles {
  LocalPhotos({this.documents = getApplicationDocumentsDirectory});
  final Future<Directory> Function() documents;
  Future<Directory> _directory() async =>
      Directory('${(await documents()).path}/photo_expense');
  @override
  Future<void> keep(String path, String id) async {
    final dir = await (await _directory()).create(recursive: true);
    await compute(_compress, (path, '${dir.path}/$id.jpg'));
  }

  @override
  Future<void> prune(Set<String> ids) async {
    final dir = await _directory();
    if (!await dir.exists()) return;
    await for (final f in dir.list(followLinks: false)) {
      if (f is File &&
          !ids.contains(f.uri.pathSegments.last.replaceFirst('.jpg', ''))) {
        await f.delete();
      }
    }
  }

  @override
  Future<void> release(String path) async {
    final cache = await getTemporaryDirectory();
    final f = File(path);
    if (path.startsWith('${cache.path}/') && await f.exists()) await f.delete();
  }
}

Future<String> demoPath(String name) async {
  final data = await rootBundle.load('assets/demo_receipts/$name.png');
  final file = File('${(await getTemporaryDirectory()).path}/demo-$name.png');
  await file.writeAsBytes(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
  );
  return file.path;
}
