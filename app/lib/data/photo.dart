import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import 'package:uuid/uuid.dart';

import 'auth_service.dart';

/// Photo limits before sending (spec 8.5): longer side 1568 px, JPEG about
/// 80%, at most 2 MB, no EXIF metadata (it can hold the location, 12).
const photoMaxSide = 1568;
const photoMaxBytes = 2 * 1024 * 1024;

class PhotoFailure implements Exception {
  const PhotoFailure();
}

/// Decodes any common image, applies the EXIF orientation, scales the
/// longer side down to 1568 px and encodes a JPEG without metadata.
/// Quality starts at 80 and drops in steps until the file fits in 2 MB.
Uint8List preparePhoto(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw const PhotoFailure();
  var image = img.bakeOrientation(decoded);
  final longer = image.width > image.height ? image.width : image.height;
  if (longer > photoMaxSide) {
    image = image.width >= image.height
        ? img.copyResize(image, width: photoMaxSide)
        : img.copyResize(image, height: photoMaxSide);
  }
  image.exif = img.ExifData(); // drop every tag, location included
  for (var quality = 80; ; quality -= 10) {
    final jpeg = img.encodeJpg(image, quality: quality);
    if (jpeg.length <= photoMaxBytes || quality <= 40) return jpeg;
  }
}

enum PhotoSource { camera, gallery }

/// Takes or picks a photo; null when the user cancels.
abstract class PhotoPicker {
  Future<Uint8List?> pick(PhotoSource source);
}

class DevicePhotoPicker implements PhotoPicker {
  final _picker = ImagePicker();

  @override
  Future<Uint8List?> pick(PhotoSource source) async {
    final file = await _picker.pickImage(
      source: source == PhotoSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      requestFullMetadata: false,
    );
    return file?.readAsBytes();
  }
}

/// Puts a prepared JPEG into Storage; returns the path for `image_path`.
abstract class PhotoUploader {
  Future<String> upload(Uint8List jpeg);
}

/// Bucket `photos`, path `{user_id}/{uuid}.jpg` (the user's own folder,
/// spec 8.2; removed after 30 days by `maintenance`).
class StoragePhotoUploader implements PhotoUploader {
  StoragePhotoUploader(this.userId);
  final String userId;

  static String pathFor(String userId) => '$userId/${const Uuid().v4()}.jpg';

  @override
  Future<String> upload(Uint8List jpeg) async {
    final path = pathFor(userId);
    try {
      await sb.Supabase.instance.client.storage
          .from('photos')
          .uploadBinary(
            path,
            jpeg,
            fileOptions: const sb.FileOptions(contentType: 'image/jpeg'),
          );
    } on Object {
      throw const PhotoFailure();
    }
    return path;
  }
}

/// Prepares off the UI thread (decoding a 12 MP photo takes a while).
Future<Uint8List> preparePhotoInBackground(Uint8List bytes) =>
    compute(preparePhoto, bytes);

/// How photos are prepared; tests replace the background isolate.
final photoPreparerProvider = Provider<Future<Uint8List> Function(Uint8List)>(
  (ref) => preparePhotoInBackground,
);

final photoPickerProvider = Provider<PhotoPicker>((ref) => DevicePhotoPicker());

/// Null in demo mode or signed out: photos need an account.
final photoUploaderProvider = Provider<PhotoUploader?>((ref) {
  final user = ref.watch(authUserProvider).value;
  if (ref.watch(authServiceProvider) == null || user == null) return null;
  return StoragePhotoUploader(user.id);
});
