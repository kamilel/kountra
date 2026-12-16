import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Small text files saved on the phone, by name. Used for:
///   `queue_<user>`     entries waiting to be uploaded (see UploadQueue)
///   `snapshot_<user>`  the last downloaded copy of a worker's data, so the
///                      app opens and shows jobs without a connection
///
/// An interface, so the tests can use [MemoryStore] instead of real files.
abstract class LocalStore {
  /// The saved text, or null if there is none (or it can't be read).
  Future<String?> read(String key);

  Future<void> write(String key, String value);

  Future<void> delete(String key);
}

/// Files in the app's private "Application Support" folder: kept between
/// app starts, not visible in the Files app, removed when the app is deleted.
class FileStore implements LocalStore {
  FileStore._(this._folder);

  final Directory _folder;

  static Future<FileStore> open() async {
    final base = await getApplicationSupportDirectory();
    final folder = Directory('${base.path}/offline');
    await folder.create(recursive: true);
    return FileStore._(folder);
  }

  File _file(String key) => File('${_folder.path}/$key.json');

  @override
  Future<String?> read(String key) async {
    try {
      final file = _file(key);
      return await file.exists() ? await file.readAsString() : null;
    } catch (error) {
      debugPrint('Could not read $key: $error');
      return null;
    }
  }

  /// Writes a temporary file first, then renames it: if the app is closed
  /// halfway, the old file is still complete (a rename is all-or-nothing).
  @override
  Future<void> write(String key, String value) async {
    final file = _file(key);
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(value, flush: true);
    await temporary.rename(file.path);
  }

  @override
  Future<void> delete(String key) async {
    final file = _file(key);
    if (await file.exists()) await file.delete();
  }
}

/// Keeps the "files" in memory: for tests, and as the default when no
/// store is given. Nothing survives an app restart.
class MemoryStore implements LocalStore {
  final Map<String, String> files = {};

  @override
  Future<String?> read(String key) async => files[key];

  @override
  Future<void> write(String key, String value) async {
    files[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    files.remove(key);
  }
}
