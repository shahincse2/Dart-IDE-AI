import 'dart:io';

/// Runs [action], and runs it again after a short [pause] if it fails with a
/// file error, up to [attempts] times in all; then the last error is thrown.
///
/// On Windows a file that has just been written or renamed can be held for a
/// few milliseconds by the virus scanner or the search indexer, and opening
/// it in that moment fails with "being used by another process". Waiting a
/// little and trying again is the way through. Other errors are not retried.
///
/// [wait] is how it waits (the program stops for [pause]); tests replace it.
T retryWhileBusy<T>(
  T Function() action, {
  int attempts = 200,
  Duration pause = const Duration(milliseconds: 10),
  void Function(Duration) wait = sleep,
}) {
  for (var attempt = 1;; attempt++) {
    try {
      return action();
    } on FileSystemException {
      if (attempt >= attempts) rethrow;
      wait(pause);
    }
  }
}
