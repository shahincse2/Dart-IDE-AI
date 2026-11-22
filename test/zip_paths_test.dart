import 'package:dart_ide/services/archive/zip_paths.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('safeProjectPath', () {
    test('plain relative paths pass, tidied', () {
      expect(safeProjectPath('main.dart'), 'main.dart');
      expect(safeProjectPath('lib/a.dart'), 'lib/a.dart');
      expect(safeProjectPath(r'lib\a.dart'), 'lib/a.dart');
      expect(safeProjectPath('./lib//a.dart'), 'lib/a.dart');
      expect(safeProjectPath('বাংলা/ফাইল.dart'), 'বাংলা/ফাইল.dart');
    });

    test('names that climb out of the project are refused', () {
      expect(safeProjectPath('../x.dart'), isNull);
      expect(safeProjectPath('a/../../x.dart'), isNull);
      expect(safeProjectPath(r'..\x.dart'), isNull);
      expect(safeProjectPath('a/..'), isNull);
    });

    test('absolute and drive paths are refused', () {
      expect(safeProjectPath('/etc/x.dart'), isNull);
      expect(safeProjectPath(r'\windows\x.dart'), isNull);
      expect(safeProjectPath(r'C:\x.dart'), isNull);
      expect(safeProjectPath('C:/x.dart'), isNull);
    });

    test('a hidden data stream, a null byte and an empty name are refused', () {
      expect(safeProjectPath('a/b.dart:stream'), isNull);
      expect(safeProjectPath('a\u0000b.dart'), isNull);
      expect(safeProjectPath(''), isNull);
      expect(safeProjectPath('.'), isNull);
      expect(safeProjectPath('./'), isNull);
    });
  });

  group('projectNameFromZip', () {
    test('is the file name without .zip', () {
      expect(projectNameFromZip('My App.zip'), 'My App');
      expect(projectNameFromZip('x.ZIP'), 'x');
      expect(projectNameFromZip('/storage/emulated/0/Download/app.zip'), 'app');
      expect(projectNameFromZip('noextension'), 'noextension');
    });

    test('has a fallback for no name', () {
      expect(projectNameFromZip('.zip'), 'Imported project');
      expect(projectNameFromZip('  .zip'), 'Imported project');
    });
  });
}
