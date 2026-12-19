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

abstract interface class ReceiptReader {
  Future<Uint8List> read(String path);
}

Future<Uint8List> readReceipt(ImageSourceService picker, String path) async {
  if (picker is ReceiptReader) return (picker as ReceiptReader).read(path);
  final file = File(path);
  if (await file.length() > 24 * 1024 * 1024) throw ScanFailure.failed;
  final bytes = await file.readAsBytes();
  final info = img.findDecoderForData(bytes)?.startDecode(bytes);
  if (info == null || info.width * info.height > 24000000) {
    throw ScanFailure.failed;
  }
  return bytes;
}

class AndroidPicker implements ImageSourceService {
  final picker = ImagePicker();
  @override
  Future<String?> pickFromCamera() => _pick(ImageSource.camera);
  @override
  Future<String?> pickFromGallery() => _pick(ImageSource.gallery);
  // retrieveLostData ne lie pas le fichier à la requête ni au compte.
  // Seul le retour direct du sélecteur est accepté.
  Future<String?> _pick(ImageSource source) async {
    try {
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

Uint8List receiptJpeg(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw const FormatException();
  final image = img.bakeOrientation(decoded)..exif = img.ExifData();
  return img.encodeJpg(image, quality: 88);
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

class LocalPhotos implements PhotoFiles, ScopedPhotos {
  LocalPhotos({this.documents = getApplicationDocumentsDirectory});
  final Future<Directory> Function() documents;
  @override
  LocalPhotos forAccount(String scope) => LocalPhotos(
    documents: () async => Directory('${(await _directory()).path}/$scope'),
  );
  Future<Directory> _directory() async =>
      Directory('${(await documents()).path}/photo_expense');
  Future<Uint8List?> thumbnail(String id) async {
    if (!RegExp(r'^scan-[0-9]+$').hasMatch(id)) return null;
    final f = File('${(await _directory()).path}/$id.jpg');
    return await f.exists() ? await f.readAsBytes() : null;
  }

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
