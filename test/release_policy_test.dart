import 'dart:io';

import 'package:dart_ide/utils/feature_flags.dart';
import 'package:flutter_test/flutter_test.dart';

/// These tests guard what the privacy policy and the Play Data Safety form say
/// about v1.0: the app is offline and asks for no permissions. When a test here
/// fails because of a real, wanted change (for example Git in v1.1), update the
/// policy and the Data Safety form first, then this test.
///
/// Permissions are the tricky part: a plugin can add its own to the app
/// without asking (the merged manifest, `build/app/intermediates/
/// merged_manifests/release/.../AndroidManifest.xml`, is the real list). The
/// app's own manifest may therefore only REMOVE permissions
/// (`tools:node="remove"`), never request one.
void main() {
  String normalised(String path) => path.replaceAll('\\', '/');

  /// Every `<uses-permission ... />` tag in the app's own manifest.
  List<String> permissionTags() {
    final manifest =
    File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    return RegExp(r'<uses-permission[\s\S]*?/>')
        .allMatches(manifest)
        .map((m) => m.group(0)!)
        .toList();
  }

  bool removes(String permission) => permissionTags().any(
        (tag) =>
    tag.contains('"$permission"') && tag.contains('tools:node="remove"'),
  );

  group('v1.0 stays offline', () {
    test('only the Git service uses the network', () {
      final offenders = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final usesHttp = entity.readAsStringSync().contains('package:http/');
        if (usesHttp &&
            !normalised(entity.path).endsWith('services/git_service.dart')) {
          offenders.add(normalised(entity.path));
        }
      }

      expect(offenders, isEmpty);
    });

    test('Git is switched off until the policy and Data Safety cover it', () {
      expect(kGitEnabled, isFalse);
    });
  });

  group('the app asks for no permissions', () {
    test('its own manifest only removes permissions, never requests one', () {
      final requested = [
        for (final tag in permissionTags())
          if (!tag.contains('tools:node="remove"')) tag,
      ];

      expect(requested, isEmpty);
    });

    test('permissions that plugins add on their own are removed', () {
      // plugin in pubspec.yaml -> the permissions it adds (from the merged
      // manifest). Add a line here when a new plugin turns out to add some.
      const pluginPermissions = {
        'open_filex': [
          'android.permission.READ_EXTERNAL_STORAGE',
          'android.permission.READ_MEDIA_IMAGES',
          'android.permission.READ_MEDIA_VIDEO',
          'android.permission.READ_MEDIA_AUDIO',
        ],
      };
      final pubspec = File('pubspec.yaml').readAsStringSync();

      for (final entry in pluginPermissions.entries) {
        final usesPlugin =
        RegExp('^\\s*${entry.key}:', multiLine: true).hasMatch(pubspec);
        if (!usesPlugin) continue;
        for (final permission in entry.value) {
          expect(removes(permission), isTrue,
              reason: '${entry.key} adds $permission: remove it in the manifest');
        }
      }
    });
  });
}