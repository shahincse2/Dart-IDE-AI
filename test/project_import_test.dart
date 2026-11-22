import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:dart_ide/providers/file_provider.dart';
import 'package:dart_ide/services/archive/project_zip.dart';
import 'package:dart_ide/services/archive/zip_paths.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

Uint8List zipOf(Map<String, String> files) {
  final archive = Archive();
  for (final entry in files.entries) {
    archive.addFile(ArchiveFile.bytes(entry.key, utf8.encode(entry.value)));
  }
  final dynamic encoded = ZipEncoder().encode(archive);
  return Uint8List.fromList(List<int>.from(encoded as List));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory docs;
  late FileProvider files;

  setUp(() {
    docs = Directory.systemTemp.createTempSync('dart_ide_import_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProviderChannel, (call) async {
      return call.method == 'getApplicationDocumentsDirectory'
          ? docs.path
          : null;
    });
    files = FileProvider();
  });

  tearDown(() {
    files.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProviderChannel, null);
    docs.deleteSync(recursive: true);
  });

  Future<void> importZip(String zipName, Map<String, String> entries) async {
    final unpacked = const ProjectZip().unpack(zipOf(entries));
    await files.importProject(projectNameFromZip(zipName), unpacked.files);
  }

  test('a ZIP becomes a project with its files', () async {
    await importZip('Shop.zip', {
      'Shop/main.dart': 'void main() {}',
      'Shop/lib/cart.dart': '// শাহিন',
      'Shop/readme.md': 'not Dart',
    });

    expect([for (final p in files.projects) p.name], ['Shop']);
    final root = files.projects.single.rootPath;
    expect(
        File(p.join(root, 'main.dart')).readAsStringSync(), 'void main() {}');
    expect(
        File(p.join(root, 'lib', 'cart.dart')).readAsStringSync(), '// শাহিন');
    expect(File(p.join(root, 'readme.md')).existsSync(), isFalse);
  });

  test('a second ZIP with the same name does not replace the first', () async {
    await importZip('Shop.zip', {'main.dart': 'first'});
    await importZip('Shop.zip', {'main.dart': 'second'});

    final names = [for (final p in files.projects) p.name]..sort();
    expect(names, ['Shop', 'Shop (2)']);
    final first = files.projects.firstWhere((p) => p.name == 'Shop');
    expect(
        File(p.join(first.rootPath, 'main.dart')).readAsStringSync(), 'first');
  });

  test('a ZIP that tries to write outside never does', () async {
    await importZip('Evil.zip', {
      'main.dart': 'ok',
      '../outside.dart': 'bad',
    });

    expect(File(p.join(docs.path, 'projects', 'outside.dart')).existsSync(),
        isFalse);
    expect(File(p.join(docs.path, 'outside.dart')).existsSync(), isFalse);
    final root = files.projects.single.rootPath;
    expect(Directory(root).listSync().map((e) => p.basename(e.path)).toList(),
        ['main.dart']);
  });
}
