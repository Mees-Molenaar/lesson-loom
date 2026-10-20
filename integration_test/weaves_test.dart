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

  group('Weaves page', () {
    const addActionDraft = 'Saved from the add action';
    const activeWeave = 'Active communication practice';
    const draftWeave = 'Draft feedback practice';
    const pausedWeave = 'Paused listening practice';
    const finishedWeave = 'Finished mindfulness practice';
    const archivedWeave = 'Archived coaching practice';
    const summaryWeave = 'A week of thoughtful communication';
    const createdWeave = 'Created patience practice';

    const regularWeaves = [
      addActionDraft,
      activeWeave,
      draftWeave,
      pausedWeave,
      finishedWeave,
      summaryWeave,
    ];
    const allSeededWeaves = [...regularWeaves, archivedWeave];

    Map<String, Object?> configuration({
      required String title,
      String? description,
      List<String> threadTitles = const ['Practice Thread'],
    }) {
      return {
        'format': 'lesson-loom',
        'version': 1,
        'weave': {
          'title': title,
          'description': ?description,
          'threads': [
            for (final (index, threadTitle) in threadTitles.indexed)
              {
                'title': threadTitle,
                'instruction': 'Practice ${threadTitle.toLowerCase()}.',
                'schedule': {
                  'startOffsetDays': index,
                  'recurrence': {'type': 'daily'},
                  'end': {'type': 'after_days', 'days': 7},
                },
                'notifications': [
                  {
                    'time': '08:00',
                    'message': 'Remember to practice $threadTitle.',
                    'questions': [],
                  },
                ],
              },
          ],
        },
      };
    }

    Future<void> importDraft(
      WidgetTester tester, {
      required String title,
      String? description,
      List<String> threadTitles = const ['Practice Thread'],
    }) async {
      await importWeaveDraft(
        tester,
        configuration(
          title: title,
          description: description,
          threadTitles: threadTitles,
        ),
        reviewLabels: [title, ...threadTitles],
      );
    }

    Finder cardFor(String title) {
      return find.ancestor(of: find.text(title), matching: find.byType(Card));
    }

    Future<void> openCardActions(WidgetTester tester, String title) async {
      final card = cardFor(title);
      expect(card, findsOneWidget);
      await tester.tap(
        find.descendant(of: card, matching: find.byTooltip('More actions')),
      );
      await tester.pumpAndSettle();
    }

    Future<void> performCardAction(
      WidgetTester tester,
      String title,
      String action,
    ) async {
      await openCardActions(tester, title);
      await tester.tap(find.text(action).last);
      await tester.pumpAndSettle();
    }

    Future<void> startWeave(WidgetTester tester, String title) async {
      await performCardAction(tester, title, 'Start');
      expect(find.text('Start date'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Start Weave'));
      await tester.pumpAndSettle();
    }

    List<String> visibleMenuLabels() {
      final menuItems = find.byType(PopupMenuItem<dynamic>);
      return find
          .descendant(of: menuItems, matching: find.byType(Text))
          .evaluate()
          .map((element) => element.widget)
          .whereType<Text>()
          .map((text) => text.data ?? text.textSpan?.toPlainText() ?? '')
          .where((label) => label.isNotEmpty)
          .toList();
    }

    Future<void> expectCardActions(
      WidgetTester tester,
      String title,
      List<String> expected,
    ) async {
      await openCardActions(tester, title);
      expect(visibleMenuLabels(), orderedEquals(expected));
      await tester.tapAt(const Offset(8, 8));
      await tester.pumpAndSettle();
    }

    testWidgets('is the second primary navigation destination', (tester) async {
      await launchApp(tester);

      final navigationFinder = find.byType(NavigationBar);
      final navigation = tester.widget<NavigationBar>(navigationFinder);
      expect(
        navigation.destinations.cast<NavigationDestination>().map(
          (destination) => destination.label,
        ),
        orderedEquals(['Today', 'Weaves', 'History']),
      );
      expect(navigation.selectedIndex, 0);

      await openPrimaryDestination(tester, 'Weaves');

      expect(tester.widget<NavigationBar>(navigationFinder).selectedIndex, 1);
      expect(find.text('Weaves'), findsWidgets);
    });

    testWidgets('offers Create and Import when no Weaves exist', (
      tester,
    ) async {
      await launchApp(tester);
      await openPrimaryDestination(tester, 'Weaves');

      expect(find.text('No Weaves yet'), findsOneWidget);
      expect(
        find.text('Create or import a Weave to begin practicing your lessons.'),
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
    });

    testWidgets('always provides Create and Import from the add action', (
      tester,
    ) async {
      await launchApp(tester);
      await openPrimaryDestination(tester, 'Weaves');
      await importDraft(tester, title: addActionDraft);
      await restartApp(tester);
      await openPrimaryDestination(tester, 'Weaves');

      expect(find.text(addActionDraft), findsOneWidget);
      expect(find.byTooltip('Add Weave'), findsOneWidget);
      await tester.tap(find.byTooltip('Add Weave'));
      await tester.pumpAndSettle();

      expect(find.text('Add a Weave'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Create a Weave'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Import a Weave'), findsOneWidget);
    });

    testWidgets('enables Create once a title is entered', (tester) async {
      await launchApp(tester);
      await openPrimaryDestination(tester, 'Weaves');

      await tester.tap(find.byTooltip('Add Weave'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Create a Weave'));
      await tester.pumpAndSettle();

      expect(find.text('Create a Weave'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);

      bool createEnabled() {
        final button = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Create'),
        );
        return button.onPressed != null;
      }

      expect(
        createEnabled(),
        isFalse,
        reason: 'Create is disabled while the title is empty',
      );

      await tester.enterText(find.byType(TextField), createdWeave);
      await tester.pumpAndSettle();

      expect(
        createEnabled(),
        isTrue,
        reason: 'Create becomes enabled after a title has been entered',
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Create'));
      await tester.pumpAndSettle();

      expect(find.text('Create a Weave'), findsNothing);
      final card = cardFor(createdWeave);
      expect(card, findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.text('Draft')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('Not started')),
        findsOneWidget,
      );

      // Remove the created weave so later tests see only their seeded data.
      await performCardAction(tester, createdWeave, 'Delete');
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(find.text(createdWeave), findsNothing);
    });

    testWidgets('groups regular Weaves by lifecycle state', (tester) async {
      await launchApp(tester);
      await importDraft(tester, title: activeWeave);
      await openPrimaryDestination(tester, 'Weaves');
      await startWeave(tester, activeWeave);

      await importDraft(tester, title: draftWeave);

      await importDraft(tester, title: pausedWeave);
      await openPrimaryDestination(tester, 'Weaves');
      await startWeave(tester, pausedWeave);
      await performCardAction(tester, pausedWeave, 'Pause');

      await importDraft(tester, title: finishedWeave);
      await openPrimaryDestination(tester, 'Weaves');
      await startWeave(tester, finishedWeave);
      await performCardAction(tester, finishedWeave, 'Finish');

      await importDraft(tester, title: archivedWeave);
      await openPrimaryDestination(tester, 'Weaves');
      await performCardAction(tester, archivedWeave, 'Archive');

      await restartApp(tester);
      await openPrimaryDestination(tester, 'Weaves');

      final pageText = find
          .byType(Text)
          .evaluate()
          .map((element) => element.widget)
          .whereType<Text>()
          .map((text) => text.data ?? text.textSpan?.toPlainText() ?? '')
          .toList();
      final activeIndex = pageText.indexOf('Active');
      final draftIndex = pageText.indexOf('Draft');
      final pausedIndex = pageText.indexOf('Paused');
      final finishedIndex = pageText.indexOf('Finished');
      expect(activeIndex, greaterThanOrEqualTo(0));
      expect(draftIndex, greaterThan(activeIndex));
      expect(pausedIndex, greaterThan(draftIndex));
      expect(finishedIndex, greaterThan(pausedIndex));

      expect(find.text(activeWeave), findsOneWidget);
      expect(find.text(draftWeave), findsOneWidget);
      expect(find.text(pausedWeave), findsOneWidget);
      expect(find.text(finishedWeave), findsOneWidget);
      expect(find.text(archivedWeave), findsNothing);
      expect(find.text('Archived'), findsNothing);
    });

    testWidgets('shows a neutral summary for each Weave', (tester) async {
      await launchApp(tester);
      await importDraft(
        tester,
        title: summaryWeave,
        description: 'Practice listening and responding with care.',
        threadTitles: const ['Listen first', 'Acknowledge feelings'],
      );
      await openPrimaryDestination(tester, 'Weaves');

      final card = cardFor(summaryWeave);
      expect(card, findsOneWidget);
      expect(
        find.descendant(
          of: card,
          matching: find.text('Practice listening and responding with care.'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('Draft')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('2 Threads')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('Not started')),
        findsOneWidget,
      );

      for (final judgmentalTerm in ['score', 'streak', 'fail']) {
        expect(
          find.descendant(
            of: card,
            matching: find.textContaining(judgmentalTerm, findRichText: true),
          ),
          findsNothing,
        );
      }
    });

    testWidgets('opens Weave Detail when a card is tapped', (tester) async {
      await launchApp(tester);
      await importDraft(
        tester,
        title: summaryWeave,
        description: 'Practice listening and responding with care.',
        threadTitles: const ['Listen first', 'Acknowledge feelings'],
      );
      await openPrimaryDestination(tester, 'Weaves');

      await tester.tap(find.text(summaryWeave));
      await tester.pumpAndSettle();

      expect(find.text('Weave Detail'), findsOneWidget);
      expect(find.text(summaryWeave), findsOneWidget);
      expect(find.text('Listen first'), findsOneWidget);
      expect(find.text('Acknowledge feelings'), findsOneWidget);
      expect(
        find.text('08:00 — Remember to practice Listen first.'),
        findsOneWidget,
      );
      expect(
        find.text('08:00 — Remember to practice Acknowledge feelings.'),
        findsOneWidget,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
    });

    testWidgets('shows only lifecycle actions applicable to each state', (
      tester,
    ) async {
      await launchApp(tester);
      await importDraft(tester, title: draftWeave);
      await openPrimaryDestination(tester, 'Weaves');
      await importDraft(tester, title: activeWeave);
      await startWeave(tester, activeWeave);
      await importDraft(tester, title: pausedWeave);
      await startWeave(tester, pausedWeave);
      await performCardAction(tester, pausedWeave, 'Pause');
      await importDraft(tester, title: finishedWeave);
      await startWeave(tester, finishedWeave);
      await performCardAction(tester, finishedWeave, 'Finish');

      await expectCardActions(tester, draftWeave, const [
        'Edit',
        'Start',
        'Export',
        'Archive',
        'Delete',
      ]);
      await expectCardActions(tester, activeWeave, const [
        'Pause',
        'Finish',
        'Export',
        'Archive',
      ]);
      await expectCardActions(tester, pausedWeave, const [
        'Resume',
        'Finish',
        'Edit',
        'Export',
        'Archive',
      ]);
      await expectCardActions(tester, finishedWeave, const [
        'Export',
        'Archive',
      ]);
    });

    testWidgets('warns when the new reminder time overlaps an active Weave', (
      tester,
    ) async {
      await launchApp(tester);
      await importDraft(tester, title: activeWeave);
      await openPrimaryDestination(tester, 'Weaves');
      await startWeave(tester, activeWeave);
      expect(find.textContaining('will also come from'), findsNothing);

      await importDraft(tester, title: draftWeave);
      await startWeave(tester, draftWeave);

      expect(find.textContaining('will also come from'), findsOneWidget);
      expect(find.textContaining('"$activeWeave"'), findsOneWidget);
    });

    testWidgets('opens archived Weaves from the app bar', (tester) async {
      await launchApp(tester);
      for (final title in allSeededWeaves) {
        await importDraft(tester, title: title);
      }
      await openPrimaryDestination(tester, 'Weaves');
      await performCardAction(tester, archivedWeave, 'Archive');

      await tester.tap(find.byTooltip('Archived Weaves'));
      await tester.pumpAndSettle();

      expect(find.text('Archived Weaves'), findsOneWidget);
      expect(find.text(archivedWeave), findsOneWidget);
      for (final title in regularWeaves) {
        expect(find.text(title), findsNothing);
      }
      await tester.pageBack();
      await tester.pumpAndSettle();
    });

    testWidgets('offers archived Weaves when no regular Weaves remain', (
      tester,
    ) async {
      await launchApp(tester);
      for (final title in allSeededWeaves) {
        await importDraft(tester, title: title);
      }
      await openPrimaryDestination(tester, 'Weaves');
      await performCardAction(tester, archivedWeave, 'Archive');
      for (final title in regularWeaves) {
        await performCardAction(tester, title, 'Archive');
      }
      await restartApp(tester);
      await openPrimaryDestination(tester, 'Weaves');

      expect(find.text('No current Weaves'), findsOneWidget);
      expect(
        find.text('Your archived Weaves are still available.'),
        findsOneWidget,
      );
      expect(find.text('View archived Weaves'), findsOneWidget);

      await tester.tap(find.text('View archived Weaves'));
      await tester.pumpAndSettle();
      for (final title in allSeededWeaves) {
        expect(find.text(title), findsOneWidget);
      }
      await tester.pageBack();
      await tester.pumpAndSettle();
    });

    testWidgets('shows an empty state in archived mode', (tester) async {
      await launchApp(tester);
      for (final title in allSeededWeaves) {
        await importDraft(tester, title: title);
      }
      await openPrimaryDestination(tester, 'Weaves');
      for (final title in allSeededWeaves) {
        await performCardAction(tester, title, 'Archive');
      }
      await tester.tap(find.text('View archived Weaves'));
      await tester.pumpAndSettle();

      for (final title in allSeededWeaves) {
        await performCardAction(tester, title, 'Restore');
      }

      expect(find.text('No archived Weaves'), findsOneWidget);
      expect(find.text('Weaves you archive will appear here.'), findsOneWidget);
      expect(find.text('Back to Weaves'), findsOneWidget);

      await tester.tap(find.text('Back to Weaves'));
      await tester.pumpAndSettle();
      expect(find.text(addActionDraft), findsOneWidget);
    });

    testWidgets('provides the applicable actions for an Archived Weave', (
      tester,
    ) async {
      await launchApp(tester);
      await importDraft(tester, title: archivedWeave);
      await openPrimaryDestination(tester, 'Weaves');
      await performCardAction(tester, archivedWeave, 'Archive');
      await tester.tap(find.byTooltip('Archived Weaves'));
      await tester.pumpAndSettle();

      await expectCardActions(tester, archivedWeave, const [
        'Restore',
        'Export',
        'Delete',
      ]);
    });
  });
}
