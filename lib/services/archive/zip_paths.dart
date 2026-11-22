/// The path inside a project that a ZIP entry may be written to, or null when
/// the entry must not be extracted at all.
///
/// A ZIP can hold names like `../../other/app.dart` or `/data/x.dart` or
/// `C:\x.dart`; extracting those blindly writes outside the project (the
/// "zip slip" attack). Only plain relative paths pass; `\` is read as `/`,
/// and `./` and doubled slashes are tidied away.
String? safeProjectPath(String entryName) {
  var name = entryName.replaceAll('\\', '/');
  while (name.startsWith('./')) {
    name = name.substring(2);
  }
  if (name.isEmpty || name.startsWith('/') || name.contains('\u0000')) {
    return null;
  }
  final parts = name.split('/');
  // `..` goes up out of the project; a colon is a drive (`C:`) or, on
  // Windows, a hidden data stream (`file.dart:stream`).
  if (parts.any((part) => part == '..' || part.contains(':'))) return null;
  final clean = parts.where((part) => part.isNotEmpty && part != '.').toList();
  return clean.isEmpty ? null : clean.join('/');
}

/// The project name for a ZIP picked as [fileName]: the name without `.zip`.
String projectNameFromZip(String fileName) {
  final base = fileName.split(RegExp(r'[\\/]')).last;
  final name = base.toLowerCase().endsWith('.zip')
      ? base.substring(0, base.length - 4)
      : base;
  final trimmed = name.trim();
  return trimmed.isEmpty ? 'Imported project' : trimmed;
}
