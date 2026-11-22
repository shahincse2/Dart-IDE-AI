import 'dart:io';

import 'package:dart_ide/utils/retry_while_busy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('retryWhileBusy', () {
    test('an action that works runs once, with no waiting', () {
      var calls = 0;
      final waits = <Duration>[];

      final result = retryWhileBusy(() {
        calls++;
        return 'done';
      }, wait: waits.add);

      expect(result, 'done');
      expect(calls, 1);
      expect(waits, isEmpty);
    });

    test('a file error is tried again, after a pause, until it works', () {
      var calls = 0;
      final waits = <Duration>[];

      final result = retryWhileBusy(() {
        calls++;
        if (calls < 3) throw const FileSystemException('busy');
        return 'done';
      }, pause: const Duration(milliseconds: 7), wait: waits.add);

      expect(result, 'done');
      expect(calls, 3);
      expect(waits, [const Duration(milliseconds: 7), const Duration(milliseconds: 7)]);
    });

    test('after the last attempt the file error is thrown', () {
      var calls = 0;
      Object? error;

      try {
        retryWhileBusy<void>(() {
          calls++;
          throw const FileSystemException('still busy');
        }, attempts: 4, wait: (_) {});
      } on FileSystemException catch (e) {
        error = e;
      }

      expect(error is FileSystemException, isTrue);
      expect(calls, 4);
    });

    test('any other error is thrown at once', () {
      var calls = 0;
      Object? error;

      try {
        retryWhileBusy<void>(() {
          calls++;
          throw StateError('a bug, not a busy file');
        }, wait: (_) {});
      } on StateError catch (e) {
        error = e;
      }

      expect(error is StateError, isTrue);
      expect(calls, 1);
    });
  });
}
