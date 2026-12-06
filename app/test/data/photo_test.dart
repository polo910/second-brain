import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:second_brain/data/photo.dart';

Uint8List jpegWithExif(int w, int h, {int orientation = 1}) {
  final image = img.Image(width: w, height: h);
  img.fill(image, color: img.ColorRgb8(200, 120, 60));
  image.exif.imageIfd['Orientation'] = orientation;
  image.exif.gpsIfd['GPSLatitude'] = img.IfdValueRational(52, 1);
  image.exif.imageIfd['Make'] = 'Telefon';
  return img.encodeJpg(image, quality: 95);
}

void main() {
  test('test photo really carries EXIF and GPS', () {
    final decoded = img.decodeJpg(jpegWithExif(64, 32))!;
    expect(decoded.exif.gpsIfd.isEmpty, isFalse);
  });

  test('scales the longer side to 1568 px and drops all metadata', () {
    final out = preparePhoto(jpegWithExif(3000, 2000));
    final decoded = img.decodeJpg(out)!;
    expect([decoded.width, decoded.height], [1568, 1045]);
    expect(decoded.exif.isEmpty, isTrue);
    expect(out.length, lessThanOrEqualTo(photoMaxBytes));
  });

  test('portrait photos: the height is the longer side', () {
    final decoded = img.decodeJpg(preparePhoto(jpegWithExif(1000, 4000)))!;
    expect([decoded.width, decoded.height], [392, 1568]);
  });

  test('EXIF orientation is applied before it is dropped', () {
    // Orientation 6 = rotate 90°: a 200×100 sensor image shows 100×200.
    final decoded = img.decodeJpg(
      preparePhoto(jpegWithExif(200, 100, orientation: 6)),
    )!;
    expect([decoded.width, decoded.height], [100, 200]);
    expect(decoded.exif.isEmpty, isTrue);
  });

  test('small photos keep their size; noise still fits in 2 MB', () {
    final small = img.decodeJpg(preparePhoto(jpegWithExif(800, 600)))!;
    expect([small.width, small.height], [800, 600]);
    final noisy = img.Image(width: 1568, height: 1568);
    var seed = 7;
    for (final p in noisy) {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      p
        ..r = seed & 255
        ..g = (seed >> 8) & 255
        ..b = (seed >> 16) & 255;
    }
    final out = preparePhoto(img.encodePng(noisy));
    expect(out.length, lessThanOrEqualTo(photoMaxBytes));
  });

  test('not an image', () {
    expect(
      () => preparePhoto(Uint8List.fromList([1, 2, 3])),
      throwsA(isA<PhotoFailure>()),
    );
  });

  test('storage path is in the user folder', () {
    expect(
      StoragePhotoUploader.pathFor('u1'),
      matches(RegExp(r'^u1/[0-9a-f-]{36}\.jpg$')),
    );
  });
}
