// Tooling (not part of the app): navigates the real app to every main
// screen/state on the connected device and prints a `@@SHOT@@ <name>` marker
// while it holds on that screen, so a host loop can grab
// `adb exec-out screencap -p` at the right moment. Captured PNGs are saved to
// docs/design-system/screenshots/ as design reference.
//
// Simplest driver (handles real-time capture for both themes):
//   python3 tool/screenshot/capture_driver.py L
//   python3 tool/screenshot/capture_driver.py D
// (Run the appropriate `adb shell cmd uimode night no|yes` first.)
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/integration_test_helpers.dart';

const String _theme = String.fromEnvironment('THEME', defaultValue: 'L');
const Duration _hold = Duration(seconds: 4);

String _key(DateTime date) {
  final value = DateTime(date.year, date.month, date.day);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${value.year}-${two(value.month)}-${two(value.day)}';
}

final DateTime _today = DateTime.now();
final String _todayKey = _key(_today);
final String _yesterdayKey = _key(_today.subtract(const Duration(days: 1)));

Map<String, Object?> _notification(
  String id,
  String time,
  String message,
  List<Map<String, Object?>> questions,
) => {'id': id, 'time': time, 'message': message, 'questions': questions};

Map<String, Object?> _question(String id, String text) => {
  'id': id,
  'text': text,
};

Map<String, Object?> _thread({
  required String id,
  required String title,
  required String instruction,
  int startOffsetDays = 0,
  String recurrence = 'daily',
  List<Map<String, Object?>> notifications = const [],
}) => {
  'id': id,
  'title': title,
  'instruction': instruction,
  'schedule': {
    'startOffsetDays': startOffsetDays,
    'recurrence': {'type': recurrence},
    'end': {'type': 'never'},
  },
  'notifications': notifications,
};

Map<String, Object?> _weave({
  required String id,
  required String title,
  required String status,
  String? startDate,
  String? description,
  List<Map<String, Object?>> threads = const [],
}) => {
  'id': id,
  'title': title,
  // ignore: use_null_aware_elements
  if (description != null) 'description': description,
  'status': status,
  // ignore: use_null_aware_elements
  if (startDate != null) 'startDate': startDate,
  'threads': threads,
};

Future<void> _seed(List<Map<String, Object?>> weaves) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.clear();
  if (weaves.isNotEmpty) {
    await prefs.setString('lesson_loom.weaves', jsonEncode(weaves));
  }
}

Future<void> _capture(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  debugPrint('@@SHOT@@ $_theme-$name');
  await Future<void>.delayed(_hold);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('$_theme-01 today empty', (tester) async {
    await _seed(const []);
    await launchApp(tester);
    await _capture(tester, '01-today-empty');
  });

  testWidgets('$_theme-02 today no active', (tester) async {
    await _seed([
      _weave(
        id: 'draft-a',
        title: 'A saved draft',
        status: 'draft',
        description: 'Review this before starting the Weave.',
        threads: [
          _thread(
            id: 'draft-a-1',
            title: 'Future thread',
            instruction: 'Something to practice later.',
          ),
        ],
      ),
      _weave(
        id: 'draft-b',
        title: 'Another draft',
        status: 'draft',
        threads: [
          _thread(
            id: 'draft-b-1',
            title: 'Another thread',
            instruction: 'More practice later.',
          ),
        ],
      ),
    ]);
    await launchApp(tester);
    await _capture(tester, '02-today-no-active');
  });

  testWidgets('$_theme-03 today scheduled', (tester) async {
    await _seed([
      _weave(
        id: 'active-1',
        title: 'Thoughtful communication',
        status: 'active',
        startDate: _todayKey,
        threads: [
          _thread(
            id: 'active-1-1',
            title: 'Listen first',
            instruction: 'Listen fully before preparing a response.',
            notifications: [
              _notification(
                'active-1-n1',
                '08:00',
                'Practice listening today.',
                [
                  _question(
                    'active-1-q1',
                    'What did you hear the person actually need?',
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      _weave(
        id: 'active-2',
        title: 'Giving better feedback',
        status: 'active',
        startDate: _todayKey,
        threads: [
          _thread(
            id: 'active-2-1',
            title: 'Be specific',
            instruction: 'Describe the concrete behavior you observed.',
            notifications: [
              _notification(
                'active-2-n1',
                '08:00',
                'Practice feedback today.',
                [
                  _question(
                    'active-2-q1',
                    'What specific behavior did you notice?',
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ]);
    await launchApp(tester);
    await _capture(tester, '03-today-scheduled');
  });

  testWidgets('$_theme-04 weaves grouped', (tester) async {
    await _seed([
      _weave(
        id: 'g-active',
        title: 'Active communication practice',
        status: 'active',
        startDate: _todayKey,
        description: 'A daily practice with a short reflection.',
        threads: [
          _thread(
            id: 'g-active-1',
            title: 'Practice thread',
            instruction: 'Practice the communication habit.',
            notifications: [
              _notification('g-active-n1', '08:00', 'Practice now.', [
                _question('g-active-q1', 'What went well today?'),
              ]),
            ],
          ),
        ],
      ),
      _weave(
        id: 'g-draft',
        title: 'A saved draft',
        status: 'draft',
        description: 'Not started yet.',
        threads: [
          _thread(
            id: 'g-draft-1',
            title: 'Draft thread',
            instruction: 'Draft practice.',
          ),
        ],
      ),
      _weave(
        id: 'g-paused',
        title: 'Paused reflection',
        status: 'paused',
        startDate: _todayKey,
        threads: [
          _thread(
            id: 'g-paused-1',
            title: 'Reflection thread',
            instruction: 'Reflect on the day.',
          ),
        ],
      ),
      _weave(
        id: 'g-finished',
        title: 'Finished course',
        status: 'finished',
        startDate: _todayKey,
        threads: [
          _thread(
            id: 'g-finished-1',
            title: 'Course thread',
            instruction: 'Course practice.',
          ),
        ],
      ),
    ]);
    await launchApp(tester);
    await tester.tap(find.text('Weaves').last);
    await tester.pumpAndSettle();
    await _capture(tester, '04-weaves-grouped');
  });

  testWidgets('$_theme-05 weaves archived', (tester) async {
    await _seed([
      _weave(
        id: 'arch-1',
        title: 'Archived coaching practice',
        status: 'archived',
        startDate: _yesterdayKey,
        threads: [
          _thread(
            id: 'arch-1-1',
            title: 'Coaching thread',
            instruction: 'Coaching practice.',
          ),
        ],
      ),
      _weave(
        id: 'arch-2',
        title: 'Old journaling weave',
        status: 'archived',
        startDate: _todayKey,
        threads: [
          _thread(
            id: 'arch-2-1',
            title: 'Journaling thread',
            instruction: 'Journaling practice.',
          ),
        ],
      ),
    ]);
    await launchApp(tester);
    await tester.tap(find.text('Weaves').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Archived Weaves'));
    await tester.pumpAndSettle();
    await _capture(tester, '05-weaves-archived');
  });

  testWidgets('$_theme-06 history entries', (tester) async {
    await _seed([
      _weave(
        id: 'hist-1',
        title: 'Morning practice',
        status: 'active',
        startDate: _yesterdayKey,
        threads: [
          _thread(
            id: 'hist-1-1',
            title: 'Morning thread',
            instruction: 'Begin the morning practice.',
            notifications: [
              _notification('hist-1-n1', '08:00', 'Morning practice.', [
                _question('hist-1-q1', 'What is the main focus for today?'),
                _question('hist-1-q2', 'What obstacle do you expect?'),
              ]),
            ],
          ),
        ],
      ),
    ]);
    await launchApp(tester);
    await tester.tap(find.text('History').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('What is the main focus for today?').first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('response-field-hist-1-q1')),
      'Practice the design system.',
    );
    await tester.tap(find.byKey(const ValueKey('save-response-button')));
    await tester.pumpAndSettle();
    // Pop back to the history list so the shot shows the list (one answered,
    // one not) rather than the question page.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await _capture(tester, '06-history-entries');
  });

  testWidgets('$_theme-07 reflection', (tester) async {
    await _seed([
      _weave(
        id: 'refl-1',
        title: 'Morning practice',
        status: 'active',
        startDate: _yesterdayKey,
        threads: [
          _thread(
            id: 'refl-1-1',
            title: 'Morning thread',
            instruction: 'Begin the morning practice.',
            notifications: [
              _notification('refl-1-n1', '08:00', 'Morning practice.', [
                _question(
                  'refl-1-q1',
                  'What did you notice while practicing this morning?',
                ),
              ]),
            ],
          ),
        ],
      ),
    ]);
    await launchApp(tester);
    await tester.tap(find.text('History').last);
    await tester.pumpAndSettle();
    await tester.tap(
      find.text('What did you notice while practicing this morning?').first,
    );
    await tester.pumpAndSettle();
    // Drop focus so the soft keyboard is dismissed for a clean layout shot.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await _capture(tester, '07-reflection');
  });

  testWidgets('$_theme-08 weave detail', (tester) async {
    await _seed([
      _weave(
        id: 'detail-1',
        title: 'Thoughtful communication',
        status: 'active',
        startDate: _todayKey,
        description: 'Daily practice in listening and giving feedback.',
        threads: [
          _thread(
            id: 'detail-1-1',
            title: 'Listen first',
            instruction: 'Listen fully before preparing a response.',
            notifications: [
              _notification('detail-1-n1', '08:00', 'Practice listening.', [
                _question(
                  'detail-1-q1',
                  'What did you hear the person actually need?',
                ),
              ]),
            ],
          ),
          _thread(
            id: 'detail-1-2',
            title: 'Be specific',
            instruction: 'Describe the concrete behavior you observed.',
            notifications: [
              _notification('detail-1-n2', '08:00', 'Practice feedback.', [
                _question(
                  'detail-1-q2',
                  'What specific behavior did you notice?',
                ),
              ]),
            ],
          ),
        ],
      ),
    ]);
    await launchApp(tester);
    await tester.tap(find.text('Weaves').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thoughtful communication'));
    await tester.pumpAndSettle();
    await _capture(tester, '08-weave-detail');
  });
}
