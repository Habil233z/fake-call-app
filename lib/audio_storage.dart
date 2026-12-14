import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The two independent audio slots. Each slot holds at most one file.
enum AudioCategory {
  ringtone(label: 'Ringtone', fileBase: 'ringtone'),
  conversation(label: 'Recorded conversation', fileBase: 'recorded_conversation');

  const AudioCategory({required this.label, required this.fileBase});

  /// Human readable name for the UI.
  final String label;

  /// Base name of the stored file. The extension of the picked file is appended.
  final String fileBase;

  String get _prefsKey => 'audio_$fileBase';
}

/// An audio file that has been copied into the app's persistent storage.
class StoredAudio {
  const StoredAudio({required this.path, required this.originalName});

  /// Absolute path of the app-owned copy.
  final String path;

  /// Name of the file the user originally picked (for display only).
  final String originalName;
}

/// Copies user-picked audio into app-private persistent storage.
///
/// * One file per [AudioCategory], stored as `<documents>/audio/<fileBase>.<ext>`.
/// * Picking again for the same category replaces the previous file; the other
///   category is never touched.
/// * Only the file name is persisted (never an absolute path), because the app
///   container path can change between updates on iOS.
class AudioStorage {
  AudioStorage._();

  static const _dirName = 'audio';
  static const _nameSuffix = '_original_name';
  static const _fileSuffix = '_file';

  static Future<Directory> _dir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/$_dirName');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static String _extensionOf(String name) {
    final dot = name.lastIndexOf('.');
    if (dot <= 0 || dot == name.length - 1) return '';
    return name.substring(dot).toLowerCase();
  }

  /// Returns the stored audio for [category], or null if none (or if the file
  /// has gone missing).
  static Future<StoredAudio?> load(AudioCategory category) async {
    final prefs = await SharedPreferences.getInstance();
    final fileName = prefs.getString('${category._prefsKey}$_fileSuffix');
    if (fileName == null) return null;

    final dir = await _dir();
    final file = File('${dir.path}/$fileName');
    if (!await file.exists()) return null;

    return StoredAudio(
      path: file.path,
      originalName:
          prefs.getString('${category._prefsKey}$_nameSuffix') ?? fileName,
    );
  }

  /// Opens the system file picker and stores the chosen audio file for
  /// [category], replacing any previous file of that category.
  ///
  /// Returns the new [StoredAudio], or null if the user cancelled.
  /// Throws if the file could not be read or written; in that case the
  /// previously stored file is left untouched.
  static Future<StoredAudio?> pickAndStore(AudioCategory category) async {
    final picked = await FilePicker.pickFile(type: FileType.audio);
    if (picked == null) return null; // user cancelled

    final dir = await _dir();
    final ext = _extensionOf(picked.name);
    final finalName = '${category.fileBase}$ext';

    // 1. Copy to a temp file first so a failed copy never destroys the
    //    existing file. Streaming also avoids loading big files into memory
    //    and works for Android content URIs where `path` may be unavailable.
    final tmp = File('${dir.path}/${category.fileBase}.tmp');
    if (await tmp.exists()) await tmp.delete();
    try {
      final sink = tmp.openWrite();
      try {
        await sink.addStream(picked.readAsByteStream());
      } finally {
        await sink.close();
      }
      if (await tmp.length() == 0) {
        throw const FileSystemException('Selected audio file is empty');
      }
    } catch (_) {
      if (await tmp.exists()) await tmp.delete();
      rethrow;
    }

    // 2. Remove the previous file(s) of THIS category only. The extension can
    //    differ between picks (e.g. .mp3 -> .m4a), so match on the base name.
    await _deleteCategoryFiles(dir, category, except: tmp.path);

    // 3. Move the new file into place.
    final stored = await tmp.rename('${dir.path}/$finalName');

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('${category._prefsKey}$_fileSuffix', finalName);
    await prefs.setString('${category._prefsKey}$_nameSuffix', picked.name);

    return StoredAudio(path: stored.path, originalName: picked.name);
  }

  /// Deletes the stored audio for [category] (if any).
  static Future<void> clear(AudioCategory category) async {
    final dir = await _dir();
    await _deleteCategoryFiles(dir, category);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('${category._prefsKey}$_fileSuffix');
    await prefs.remove('${category._prefsKey}$_nameSuffix');
  }

  static Future<void> _deleteCategoryFiles(
    Directory dir,
    AudioCategory category, {
    String? except,
  }) async {
    await for (final entity in dir.list()) {
      if (entity is! File || entity.path == except) continue;
      final name = entity.uri.pathSegments.last;
      // Match "<base>" or "<base>.<ext>" exactly, so "ringtone" can never
      // match "recorded_conversation" files (or vice versa).
      if (name == category.fileBase || name.startsWith('${category.fileBase}.')) {
        await entity.delete();
      }
    }
  }
}
