import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;

import 'zip_paths.dart';

/// How much a ZIP may hold before it is refused (a ZIP can claim a few
/// kilobytes and unpack to gigabytes).
class ZipLimits {
  const ZipLimits({this.maxFiles = 2000, this.maxBytes = 50 * 1024 * 1024});

  final int maxFiles;
  final int maxBytes;
}

/// The Dart files found in a ZIP, ready to become a project.
class UnpackedProject {
  const UnpackedProject({required this.files, required this.skipped});

  /// Path inside the project -> the file's bytes.
  final Map<String, Uint8List> files;

  /// How many entries were left out: not Dart files, or paths that are not
  /// allowed.
  final int skipped;
}

/// Packing a project into a ZIP, and unpacking a ZIP into project files.
class ProjectZip {
  const ProjectZip({this.limits = const ZipLimits()});

  final ZipLimits limits;

  /// Every file under [rootPath], in a ZIP, inside one folder named
  /// [topFolder] (the project's name), the way a zipped folder looks. Unpacking
  /// takes that folder off again, so a project comes back as it was.
  Future<Uint8List> pack(String rootPath, {required String topFolder}) async {
    final folder = topFolder.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_').trim();
    final files = await Directory(rootPath)
        .list(recursive: true, followLinks: false)
        .where((entry) => entry is File)
        .cast<File>()
        .toList();
    final named = [
      for (final file in files)
        (
          '${folder.isEmpty ? 'project' : folder}/'
              '${p.relative(file.path, from: rootPath).replaceAll('\\', '/')}',
          file,
        ),
    ]..sort((a, b) => a.$1.compareTo(b.$1));

    final archive = Archive();
    for (final (name, file) in named) {
      archive.addFile(ArchiveFile.bytes(name, await file.readAsBytes()));
    }
    // The type of what encode() returns differs between versions of the
    // package, so it is checked here rather than assumed.
    final dynamic encoded = ZipEncoder().encode(archive);
    if (encoded == null) throw const FormatException('Could not make the ZIP.');
    return Uint8List.fromList(List<int>.from(encoded as List));
  }

  /// The Dart files in [zipBytes]. Throws [FormatException] when it is not a
  /// ZIP, or holds more than [limits] allow.
  UnpackedProject unpack(List<int> zipBytes) {
    const notAZip = FormatException('This is not a valid ZIP file.');
    // Every ZIP starts with "PK" (a ZIP with nothing in it is 22 bytes).
    if (zipBytes.length < 22 || zipBytes[0] != 0x50 || zipBytes[1] != 0x4B) {
      throw notAZip;
    }
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(zipBytes, verify: true);
    } catch (_) {
      // A damaged ZIP fails in many ways (errors as well as exceptions).
      throw notAZip;
    }
    // A ZIP cut short has no list of files left to read.
    if (archive.files.isEmpty && zipBytes.length > 22) throw notAZip;

    var skipped = 0;
    final entries = <String, ArchiveFile>{};
    for (final file in archive.files) {
      if (!file.isFile) continue;
      final path = safeProjectPath(file.name);
      if (path == null || path.startsWith('__MACOSX/')) {
        skipped++;
        continue;
      }
      entries[path] = file;
    }
    if (entries.length > limits.maxFiles) {
      throw const FormatException('This ZIP has too many files.');
    }

    final prefix = _commonFolder(entries.keys);
    final files = <String, Uint8List>{};
    var total = 0;
    for (final MapEntry(key: path, value: file) in entries.entries) {
      final name = prefix == null ? path : path.substring(prefix.length);
      if (!name.toLowerCase().endsWith('.dart')) {
        skipped++;
        continue;
      }
      if (file.size > limits.maxBytes) {
        throw const FormatException('This ZIP is too big.');
      }
      final Uint8List bytes;
      try {
        final dynamic content = file.content;
        bytes = Uint8List.fromList(List<int>.from(content as List));
      } catch (_) {
        throw notAZip;
      }
      total += bytes.length;
      if (total > limits.maxBytes) {
        throw const FormatException('This ZIP is too big.');
      }
      files[name] = bytes;
    }
    return UnpackedProject(files: files, skipped: skipped);
  }

  /// `folder/` when every path is inside the same single folder (how a
  /// downloaded repository or a zipped folder usually looks), else null.
  String? _commonFolder(Iterable<String> paths) {
    String? folder;
    for (final path in paths) {
      final slash = path.indexOf('/');
      if (slash < 0) return null;
      final first = path.substring(0, slash + 1);
      if (folder != null && folder != first) return null;
      folder = first;
    }
    return folder;
  }
}
