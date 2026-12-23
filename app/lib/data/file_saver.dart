import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Saves a text file where the user chooses (the system "save as" screen),
/// behind an interface; tests use a fake.
abstract class FileSaver {
  /// False when the user backed out. Throws when it cannot be written.
  Future<bool> save(String name, String content);
}

/// `MainActivity.kt` (ACTION_CREATE_DOCUMENT): no storage permission and
/// no extra package. Android only; elsewhere it throws.
class PlatformFileSaver implements FileSaver {
  static const _channel = MethodChannel('second_brain/files');

  @override
  Future<bool> save(String name, String content) async =>
      await _channel.invokeMethod<bool>('save', {
        'name': name,
        'content': content,
      }) ??
      false;
}

final fileSaverProvider = Provider<FileSaver>((ref) => PlatformFileSaver());
