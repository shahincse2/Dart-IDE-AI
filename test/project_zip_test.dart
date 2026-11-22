import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:dart_ide/services/archive/project_zip.dart';
import 'package:flutter_test/flutter_test.dart';

/// A ZIP holding these files (name -> text).
Uint8List zipOf(Map<String, String> files) {
  final archive = Archive();
  for (final entry in files.entries) {
    archive.addFile(ArchiveFile.bytes(entry.key, utf8.encode(entry.value)));
  }
  final dynamic encoded = ZipEncoder().encode(archive);
  return Uint8List.fromList(List<int>.from(encoded as List));
}

String textOf(UnpackedProject project, String path) =>
    utf8.decode(project.files[path]!);

/// What running [action] throws, if it is a [FormatException].
String? formatErrorOf(void Function() action) {
  try {
    action();
  } on FormatException catch (e) {
    return e.message;
  }
  return null;
}

void main() {
  const zip = ProjectZip();

  group('pack and unpack', () {
    late Directory dir;

    setUp(() => dir = Directory.systemTemp.createTempSync('zip_test_'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('a packed project comes back as the same files', () async {
      File('${dir.path}/main.dart').writeAsStringSync('void main() {}\n');
      Directory('${dir.path}/lib').createSync();
      File('${dir.path}/lib/util.dart').writeAsStringSync('// শাহিন\nint a = 1;\n');

      final unpacked = zip.unpack(await zip.pack(dir.path, topFolder: 'Demo'));

      expect(unpacked.files.keys.toList()..sort(), ['lib/util.dart', 'main.dart']);
      expect(textOf(unpacked, 'main.dart'), 'void main() {}\n');
      expect(textOf(unpacked, 'lib/util.dart'), '// শাহিন\nint a = 1;\n');
      expect(unpacked.skipped, 0);
    });

    test('an empty project makes a valid, empty ZIP', () async {
      final unpacked = zip.unpack(await zip.pack(dir.path, topFolder: 'Demo'));

      expect(unpacked.files, isEmpty);
    });

    test('every file is packed, but only Dart files come back', () async {
      File('${dir.path}/a.dart').writeAsStringSync('x');
      File('${dir.path}/notes.txt').writeAsStringSync('y');

      final unpacked = zip.unpack(await zip.pack(dir.path, topFolder: 'Demo'));

      expect(unpacked.files.keys.toList(), ['a.dart']);
      expect(unpacked.skipped, 1);
    });
  });

  group('unpack leaves out what must not be extracted', () {
    test('names that would write outside the project', () {
      final unpacked = zip.unpack(zipOf({
        'main.dart': 'ok',
        '../evil.dart': 'bad',
        'a/../../evil2.dart': 'bad',
        '/abs/evil3.dart': 'bad',
        r'C:\evil4.dart': 'bad',
      }));

      expect(unpacked.files.keys.toList(), ['main.dart']);
      expect(unpacked.skipped, 4);
    });

    test('files that are not Dart, and macOS leftovers', () {
      final unpacked = zip.unpack(zipOf({
        'main.dart': 'ok',
        'logo.png': 'binary',
        'pubspec.yaml': 'name: x',
        '__MACOSX/._main.dart': 'junk',
      }));

      expect(unpacked.files.keys.toList(), ['main.dart']);
      expect(unpacked.skipped, 3);
    });

    test('folders (entries without content)', () {
      final archive = Archive()
        ..addFile(ArchiveFile.directory('lib/'))
        ..addFile(ArchiveFile.bytes('lib/a.dart', utf8.encode('ok')))
        ..addFile(ArchiveFile.bytes('main.dart', utf8.encode('ok')));
      final dynamic encoded = ZipEncoder().encode(archive);

      final unpacked = zip.unpack(List<int>.from(encoded as List));

      expect(unpacked.files.keys.toList()..sort(), ['lib/a.dart', 'main.dart']);
    });
  });

  group('unpack and the top folder', () {
    test('a project with a single folder comes back with that folder', () async {
      final dir = Directory.systemTemp.createTempSync('zip_single_');
      addTearDown(() => dir.deleteSync(recursive: true));
      Directory('${dir.path}/lib').createSync();
      File('${dir.path}/lib/a.dart').writeAsStringSync('x');

      final unpacked = zip.unpack(await zip.pack(dir.path, topFolder: 'P'));

      expect(unpacked.files.keys.toList(), ['lib/a.dart']);
    });

    test('a project name with odd characters still packs, and unpacks', () async {
      final dir = Directory.systemTemp.createTempSync('zip_name_');
      addTearDown(() => dir.deleteSync(recursive: true));
      File('${dir.path}/main.dart').writeAsStringSync('x');

      final unpacked = zip.unpack(await zip.pack(dir.path, topFolder: 'My:App?*'));

      expect(unpacked.files.keys.toList(), ['main.dart']);
    });

    test('one folder around everything is taken off', () {
      final unpacked = zip.unpack(zipOf({
        'repo-main/main.dart': 'a',
        'repo-main/lib/b.dart': 'b',
      }));

      expect(unpacked.files.keys.toList()..sort(), ['lib/b.dart', 'main.dart']);
    });

    test('folders that differ are kept as they are', () {
      final unpacked = zip.unpack(zipOf({
        'one/a.dart': 'a',
        'two/b.dart': 'b',
      }));

      expect(unpacked.files.keys.toList()..sort(), ['one/a.dart', 'two/b.dart']);
    });

    test('a file at the top stops any folder being taken off', () {
      final unpacked = zip.unpack(zipOf({
        'main.dart': 'a',
        'lib/b.dart': 'b',
      }));

      expect(unpacked.files.keys.toList()..sort(), ['lib/b.dart', 'main.dart']);
    });
  });

  group('unpack refuses what is too big or not a ZIP', () {
    test('more files than allowed', () {
      const small = ProjectZip(limits: ZipLimits(maxFiles: 3));
      final bytes = zipOf({for (var i = 0; i < 4; i++) 'f$i.dart': 'x'});

      expect(formatErrorOf(() => small.unpack(bytes)), 'This ZIP has too many files.');
    });

    test('more bytes than allowed', () {
      const small = ProjectZip(limits: ZipLimits(maxBytes: 10));
      final bytes = zipOf({'a.dart': 'x' * 30});

      expect(formatErrorOf(() => small.unpack(bytes)), 'This ZIP is too big.');
    });

    test('the total of many small files counts too', () {
      const small = ProjectZip(limits: ZipLimits(maxBytes: 25));
      final bytes = zipOf({for (var i = 0; i < 4; i++) 'f$i.dart': 'x' * 10});

      expect(formatErrorOf(() => small.unpack(bytes)), 'This ZIP is too big.');
    });

    test('bytes that are not a ZIP', () {
      expect(formatErrorOf(() => zip.unpack([1, 2, 3, 4, 5])), 'This is not a valid ZIP file.');
      expect(formatErrorOf(() => zip.unpack(<int>[])), 'This is not a valid ZIP file.');
      expect(
        formatErrorOf(() => zip.unpack(utf8.encode('just some text, not a zip'))),
        'This is not a valid ZIP file.',
      );
    });

    test('a ZIP cut short', () {
      final good = zipOf({'a.dart': 'hello' * 100});

      expect(
        formatErrorOf(() => zip.unpack(good.sublist(0, good.length ~/ 2))),
        'This is not a valid ZIP file.',
      );
    });
  });
}
