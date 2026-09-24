import 'dart:io';

import 'package:lesson_loom/models/weave.dart';

/// Validates a Lesson Loom import document with the app's own parser.
///
/// Usage (from the lesson_loom repository root):
///
/// ```sh
/// dart run .pi/skills/lesson-loom-weave/scripts/validate_import.dart <file.json>
/// ```
///
/// Exits 0 and prints a summary when the document parses; exits 1 and prints
/// the parser's error message otherwise.
void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln(
      'Usage: dart run '
      '.pi/skills/lesson-loom-weave/scripts/validate_import.dart <file.json>',
    );
    exitCode = 1;
    return;
  }
  final file = File(args.first);
  if (!file.existsSync()) {
    stderr.writeln('No such file: ${args.first}');
    exitCode = 1;
    return;
  }
  try {
    final weave = parseWeaveImport(file.readAsStringSync());
    stdout.writeln(
      'OK: "${weave.title}" with ${weave.threads.length} thread(s)',
    );
    for (final thread in weave.threads) {
      final end = thread.schedule.end;
      final endText = end.days != null ? ', ${end.days} days' : ', open-ended';
      stdout.writeln(
        '  - ${thread.title}: ${thread.schedule.recurrence.type}, '
        'starts on day ${thread.schedule.startOffsetDays}$endText, '
        '${thread.notifications.length} notification(s)',
      );
    }
  } on FormatException catch (error) {
    stderr.writeln('INVALID: ${error.message}');
    exitCode = 1;
  }
}
