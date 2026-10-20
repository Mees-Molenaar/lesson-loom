import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/integration_test_helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Each test starts from an empty store and leaves one behind: tests are
  // independent of run order, and an interrupted run leaves at most the
  // single in-flight test's data instead of accumulating active Weaves
  // (and their notifications) across the whole suite.
  setUp(() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.clear();
  });

  tearDown(() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.clear();
  });

  group('Today home page', () {
    Map<String, Object?> configuration({
      required String title,
      required String threadTitle,
      required String instruction,
      int startOffsetDays = 0,
      String recurrence = 'daily',
    }) {
      return {
        'format': 'lesson-loom',
        'version': 1,
        'weave': {
          'title': title,
          'threads': [
            {
              'title': threadTitle,
              'instruction': instruction,
              'schedule': {
                'startOffsetDays': startOffsetDays,
                'recurrence': {'type': recurrence},
                if (recurrence != 'once') 'end': {'type': 'never'},
              },
              'notifications': [
                {'time': '08:00', 'message': instruction, 'questions': []},
              ],
            },
          ],
        },
      };
    }

    Future<void> importDraft(
      WidgetTester tester, {
      required String title,
      required String threadTitle,
      required String instruction,
      int startOffsetDays = 0,
      String recurrence = 'daily',
    }) async {
      await importWeaveDraft(
        tester,
        configuration(
          title: title,
          threadTitle: threadTitle,
          instruction: instruction,
          startOffsetDays: startOffsetDays,
          recurrence: recurrence,
        ),
        reviewLabels: [title, threadTitle],
      );
    }

    Future<void> startWeave(WidgetTester tester, String title) async {
      await openPrimaryDestination(tester, 'Weaves');
      await tester.tap(find.text(title));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Start'));
      await tester.pumpAndSettle();
      expect(find.text('Start date'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Start Weave'));
      await tester.pumpAndSettle();

      expect(find.text('Active'), findsOneWidget);
      await openPrimaryDestination(tester, 'Today');
    }

    Future<void> pauseWeave(WidgetTester tester, String title) async {
      await openPrimaryDestination(tester, 'Weaves');
      final card = find.ancestor(
        of: find.text(title),
        matching: find.byType(Card),
      );
      await tester.tap(
        find.descendant(of: card, matching: find.byTooltip('More actions')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pause').last);
      await tester.pumpAndSettle();
    }

    Future<void> deleteWeave(WidgetTester tester, String title) async {
      await openPrimaryDestination(tester, 'Weaves');
      final card = find.ancestor(
        of: find.text(title),
        matching: find.byType(Card),
      );
      await tester.tap(
        find.descendant(of: card, matching: find.byTooltip('More actions')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
    }

    testWidgets('is the initial page and provides primary navigation', (
      tester,
    ) async {
      await launchApp(tester);

      final navigationBar = tester.widget<NavigationBar>(
        find.byType(NavigationBar),
      );
      expect(navigationBar.selectedIndex, 0);
      expect(
        navigationBar.destinations.cast<NavigationDestination>().map(
          (destination) => destination.label,
        ),
        orderedEquals(['Today', 'Weaves', 'History']),
      );

      await openPrimaryDestination(tester, 'Weaves');
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );

      await openPrimaryDestination(tester, 'History');
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        2,
      );
    });

    testWidgets(
      'introduces Lesson Loom and offers Create and Import when no Weaves exist',
      (tester) async {
        await launchApp(tester);

        expect(find.text('Welcome to Lesson Loom'), findsOneWidget);
        expect(
          find.text(
            'Turn lessons into deliberate practice through timely reminders '
            'and thoughtful reflection.',
          ),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(FilledButton, 'Create a Weave'),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(OutlinedButton, 'Import a Weave'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'refreshes Today immediately after creating and importing a Weave',
      (tester) async {
        const createdTitle = 'Created directly from Today';
        const importedTitle = 'Imported directly from Today';

        final preferences = await SharedPreferences.getInstance();
        await preferences.clear();
        addTearDown(preferences.clear);
        await launchApp(tester);
        await tester.tap(find.widgetWithText(FilledButton, 'Create a Weave'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), createdTitle);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Create'));
        await tester.pumpAndSettle();

        expect(find.text('Welcome to Lesson Loom'), findsNothing);
        expect(find.text('No active Weaves'), findsOneWidget);

        await deleteWeave(tester, createdTitle);
        await openPrimaryDestination(tester, 'Today');
        expect(find.text('Welcome to Lesson Loom'), findsOneWidget);

        await importDraft(
          tester,
          title: importedTitle,
          threadTitle: 'Imported Thread',
          instruction: 'The Today page should refresh as soon as this saves.',
        );

        expect(find.text('Welcome to Lesson Loom'), findsNothing);
        expect(find.text('No active Weaves'), findsOneWidget);

        await deleteWeave(tester, importedTitle);
      },
    );

    testWidgets(
      'always offers Create and Import through the app-bar Add Weave action',
      (tester) async {
        await launchApp(tester);
        await importDraft(
          tester,
          title: 'App bar persistence check',
          threadTitle: 'A saved draft Thread',
          instruction: 'This Draft must survive an application restart.',
        );
        await restartApp(tester);

        expect(find.text('No active Weaves'), findsOneWidget);
        await tester.tap(find.byTooltip('Add Weave'));
        await tester.pumpAndSettle();

        expect(find.text('Add a Weave'), findsOneWidget);
        expect(find.widgetWithText(ListTile, 'Create a Weave'), findsOneWidget);
        expect(find.widgetWithText(ListTile, 'Import a Weave'), findsOneWidget);
      },
    );

    testWidgets(
      'focuses on scheduled practices instead of prominent creation actions',
      (tester) async {
        await launchApp(tester);
        await importDraft(
          tester,
          title: 'Thoughtful communication',
          threadTitle: 'Listen first',
          instruction: 'Listen fully before preparing a response.',
        );
        await startWeave(tester, 'Thoughtful communication');
        await importDraft(
          tester,
          title: 'Giving better feedback',
          threadTitle: 'Be specific',
          instruction: 'Describe the concrete behavior you observed.',
        );
        await startWeave(tester, 'Giving better feedback');

        // Both Weaves remind at 08:00, so starting the second one notes the
        // overlap (the detail-page start path).
        expect(find.textContaining('will also come from'), findsOneWidget);

        // Rebuilding the application forces Today to load the Weaves and
        // Threads from persistent storage rather than retaining widget state.
        await restartApp(tester);

        final communicationCard = find.ancestor(
          of: find.text('Thoughtful communication'),
          matching: find.byType(Card),
        );
        final feedbackCard = find.ancestor(
          of: find.text('Giving better feedback'),
          matching: find.byType(Card),
        );
        expect(communicationCard, findsOneWidget);
        expect(feedbackCard, findsOneWidget);
        expect(
          find.descendant(
            of: communicationCard,
            matching: find.text('Listen first'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: feedbackCard, matching: find.text('Be specific')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: communicationCard, matching: find.text('08:00')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: feedbackCard, matching: find.text('08:00')),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(FilledButton, 'Create a Weave'),
          findsNothing,
        );
        expect(
          find.widgetWithText(OutlinedButton, 'Import a Weave'),
          findsNothing,
        );
        expect(find.byTooltip('Add Weave'), findsOneWidget);

        // Leave no Active Weaves for the following empty-state scenario.
        await pauseWeave(tester, 'Thoughtful communication');
        await pauseWeave(tester, 'Giving better feedback');
      },
    );

    testWidgets('offers View Weaves when Weaves exist but none are active', (
      tester,
    ) async {
      await launchApp(tester);
      await importDraft(
        tester,
        title: 'A future practice',
        threadTitle: 'Future Thread',
        instruction: 'Review this before starting the Weave.',
      );
      await restartApp(tester);

      expect(find.text('No active Weaves'), findsOneWidget);
      expect(find.text('View Weaves'), findsOneWidget);

      await tester.tap(find.text('View Weaves'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );
      expect(find.text('A future practice'), findsOneWidget);
    });

    testWidgets('shows a neutral empty state when nothing is scheduled today', (
      tester,
    ) async {
      await launchApp(tester);
      await importDraft(
        tester,
        title: 'Starts tomorrow',
        threadTitle: 'Tomorrow only',
        instruction: 'This practice should not appear today.',
        startOffsetDays: 1,
        recurrence: 'once',
      );
      await startWeave(tester, 'Starts tomorrow');
      await restartApp(tester);

      expect(find.text('Nothing is scheduled today'), findsOneWidget);
      expect(
        find.text('There are no practices on your schedule for today.'),
        findsOneWidget,
      );
      expect(find.textContaining('fail', findRichText: true), findsNothing);
      expect(find.text('Tomorrow only'), findsNothing);
    });
  });
}
