import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../models/project_model.dart';
import 'project_zip.dart';

/// A project as a ZIP, ready to be saved or shared.
class ProjectZipService {
  const ProjectZipService({ProjectZip zip = const ProjectZip()}) : _zip = zip;

  final ProjectZip _zip;

  /// The name the ZIP file gets.
  String fileNameFor(ProjectModel project) => '${project.name}.zip';

  /// All of [project], in a ZIP.
  Future<Uint8List> pack(ProjectModel project) =>
      _zip.pack(project.rootPath, topFolder: project.name);

  /// Writes [bytes] to a file in the temporary folder, for another app to
  /// read (sharing); returns its path.
  Future<String> writeToTemp(String fileName, Uint8List bytes) async {
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }
}
