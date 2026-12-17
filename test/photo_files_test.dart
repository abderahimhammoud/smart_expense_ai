import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:smart_expense_ai/photo_expense/android_scan.dart';

void main() {
  test('oriented dimensions, private JPEG cap and file deletion', () async {
    final root = await Directory.systemTemp.createTemp('photo-test-');
    addTearDown(() => root.delete(recursive: true));
    final input = File('${root.path}/fake.jpg');
    final pixels = img.Image(width: 1200, height: 600);
    pixels.exif.imageIfd.orientation = 6;
    await input.writeAsBytes(img.encodeJpg(pixels));
    expect(orientedSize(input.path), (600, 1200));
    final photos = LocalPhotos(documents: () async => root);
    final copy = File('${root.path}/photo_expense/scan-1.jpg');
    expect(copy.existsSync(), isFalse);
    await photos.keep(input.path, 'scan-1');
    expect(orientedSize(copy.path), (512, 1024));
    await photos.prune({'scan-1'});
    expect(copy.existsSync(), isTrue);
    await photos.prune({});
    expect(copy.existsSync(), isFalse);
    expect(input.existsSync(), isTrue);
  });
}
