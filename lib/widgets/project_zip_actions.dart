import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/project_model.dart';
import '../providers/file_provider.dart';
import '../services/archive/project_zip.dart';
import '../services/archive/project_zip_service.dart';
import '../services/archive/zip_paths.dart';
import '../services/file_share_service.dart';

/// Saves [project] as a ZIP in Downloads and says where.
Future<void> exportProjectZipFlow(
  BuildContext context,
  ProjectModel project,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final files = context.read<FileProvider>();
  const zipService = ProjectZipService();

  try {
    // What is being typed must be in the ZIP too.
    await files.flushAllPendingSaves();
    final outcome = await FileShareService().exportBytes(
      bytes: await zipService.pack(project),
      fileName: zipService.fileNameFor(project),
    );
    if (outcome.failed) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not save the ZIP')),
      );
    } else if (outcome.savedTo != null) {
      messenger.showSnackBar(
        SnackBar(content: Text('Saved to ${outcome.savedTo}')),
      );
    }
  } on Exception {
    messenger.showSnackBar(
      const SnackBar(content: Text('Could not make the ZIP')),
    );
  }
}

/// Hands [project] as a ZIP to the app the user picks in the share sheet.
Future<void> shareProjectZipFlow(
  BuildContext context,
  ProjectModel project,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final files = context.read<FileProvider>();
  const zipService = ProjectZipService();

  try {
    await files.flushAllPendingSaves();
    final path = await zipService.writeToTemp(
      zipService.fileNameFor(project),
      await zipService.pack(project),
    );
    await SharePlus.instance.share(
      ShareParams(files: [XFile(path)], subject: project.name),
    );
  } on Exception {
    messenger.showSnackBar(
      const SnackBar(content: Text('Could not share the project')),
    );
  }
}

/// Lets the user pick a ZIP and makes a new project from the Dart files in it.
Future<void> importProjectZipFlow(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final files = context.read<FileProvider>();

  final picked = await FileShareService().importZipFile();
  if (picked == null) return;

  try {
    final unpacked = const ProjectZip().unpack(picked.bytes);
    if (unpacked.files.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('There are no Dart files in this ZIP')),
      );
      return;
    }
    final project = await files.importProject(
      projectNameFromZip(picked.name),
      unpacked.files,
    );
    final skipped = unpacked.skipped == 0
        ? ''
        : ' (${unpacked.skipped} left out: not Dart files)';
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Imported "${project.name}": ${unpacked.files.length} files$skipped',
        ),
      ),
    );
  } on FormatException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  } on Exception {
    messenger.showSnackBar(
      const SnackBar(content: Text('Could not import the project')),
    );
  }
}
