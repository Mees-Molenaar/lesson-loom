import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:lesson_loom/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('History page', () {
    Future<void> launchApp(WidgetTester tester) async {
      app.main();
      await tester.pumpAndSettle();
    }

    Future<void> restartApp(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await launchApp(tester);
    }

    Future<void> openPrimaryDestination(
      WidgetTester tester,
      String label,
    ) async {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    Future<void> openHistory(WidgetTester tester) async {
      await openPrimaryDestination(tester, 'History');
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        2,
      );
    }

    Future<void> importDraft(
      WidgetTester tester,
      Map<String, Object?> configuration,
    ) async {
      final prominentImport = find.widgetWithText(
        OutlinedButton,
        'Import a Weave',
      );
      if (prominentImport.evaluate().isNotEmpty) {
        await tester.tap(prominentImport);
      } else {
        await tester.tap(find.byTooltip('Add Weave'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ListTile, 'Import a Weave'));
      }
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('import-json-field')),
        jsonEncode(configuration),
      );
      await tester.tap(find.byKey(const ValueKey('review-import-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirm-import-button')));
      await tester.pumpAndSettle();
    }

    Future<void> selectDate(WidgetTester tester, DateTime date) async {
      await tester.tap(find.byKey(const ValueKey('start-date-field')));
      await tester.pumpAndSettle();

      final today = DateUtils.dateOnly(DateTime.now());
      final monthDifference =
          (date.year - today.year) * 12 + date.month - today.month;
      final monthButtonTooltip = monthDifference < 0
          ? 'Previous month'
          : 'Next month';
      for (var index = 0; index < monthDifference.abs(); index++) {
        await tester.tap(find.byTooltip(monthButtonTooltip));
        await tester.pumpAndSettle();
      }

      final datePicker = find.byType(DatePickerDialog);
      await tester.tap(
        find
            .descendant(
              of: datePicker,
              matching: find.text(date.day.toString()),
            )
            .last,
      );
      await tester.tap(find.widgetWithText(TextButton, 'OK'));
      await tester.pumpAndSettle();
    }

    Future<void> startWeave(
      WidgetTester tester, {
      required String title,
      required DateTime startDate,
    }) async {
      await openPrimaryDestination(tester, 'Weaves');
      await tester.tap(find.text(title));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Start'));
      await tester.pumpAndSettle();
      await selectDate(tester, startDate);
      await tester.tap(find.widgetWithText(FilledButton, 'Start Weave'));
      await tester.pumpAndSettle();
      await openPrimaryDestination(tester, 'Today');
    }

    Future<void> importAndStart(
      WidgetTester tester,
      Map<String, Object?> configuration, {
      required DateTime startDate,
    }) async {
      await importDraft(tester, configuration);
      final weave = configuration['weave']! as Map<String, Object?>;
      await startWeave(
        tester,
        title: weave['title']! as String,
        startDate: startDate,
      );
    }

    Future<void> openQuestion(WidgetTester tester, String question) async {
      await tester.tap(find.text(question).first);
      await tester.pumpAndSettle();
    }

    Future<void> saveResponse(
      WidgetTester tester, {
      required String questionId,
      required String response,
    }) async {
      await tester.enterText(
        find.byKey(ValueKey('response-field-$questionId')),
        response,
      );
      await tester.tap(find.byKey(const ValueKey('save-response-button')));
      await tester.pumpAndSettle();
    }

    Future<void> answerFromHistory(
      WidgetTester tester, {
      required String question,
      required String questionId,
      required String response,
    }) async {
      await openQuestion(tester, question);
      await saveResponse(tester, questionId: questionId, response: response);
      expect(find.byType(AlertDialog), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }

    Future<void> openHistoryFilters(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Filter history'));
      await tester.pumpAndSettle();
      expect(find.text('Filter history'), findsOneWidget);
    }

    Future<void> applyHistoryFilters(
      WidgetTester tester, {
      required String weaveId,
      String? threadId,
    }) async {
      await tester.tap(find.byKey(ValueKey('history-weave-filter-$weaveId')));
      await tester.pumpAndSettle();
      if (threadId != null) {
        await tester.tap(
          find.byKey(ValueKey('history-thread-filter-$threadId')),
        );
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byKey(const ValueKey('apply-history-filters')));
      await tester.pumpAndSettle();
    }

    testWidgets('is the third primary navigation destination', (tester) async {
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

      await openHistory(tester);
    });

    testWidgets('shows an empty state when no history exists', (tester) async {
      await launchApp(tester);
      await openHistory(tester);

      expect(find.text('No history yet'), findsOneWidget);
      expect(
        find.text('Past questions and reflections will appear here.'),
        findsOneWidget,
      );
      expect(find.widgetWithText(FilledButton, 'Create a Weave'), findsNothing);
      expect(
        find.widgetWithText(OutlinedButton, 'Import a Weave'),
        findsNothing,
      );
    });

    testWidgets('shows answered and unanswered past questions', (tester) async {
      const answeredQuestion = 'What did you notice while listening?';
      const unansweredQuestion = 'What would you try next time?';
      const response = 'I noticed that pausing made the conversation calmer.';
      final yesterday = _daysAgo(1);

      await launchApp(tester);
      await importAndStart(
        tester,
        _configuration(
          weaveId: 'history-status-weave',
          title: 'History status practice',
          threads: [
            _thread(
              id: 'history-status-thread',
              title: 'Listen before responding',
              instruction: 'Pause and listen before preparing a response.',
              questions: [
                _question('answered-status-question', answeredQuestion),
                _question('unanswered-status-question', unansweredQuestion),
              ],
            ),
          ],
        ),
        startDate: yesterday,
      );
      await openHistory(tester);
      await answerFromHistory(
        tester,
        question: answeredQuestion,
        questionId: 'answered-status-question',
        response: response,
      );

      final answeredCard = _cardContaining(answeredQuestion);
      final unansweredCard = _cardContaining(unansweredQuestion);
      expect(
        find.descendant(of: answeredCard, matching: find.text('Answered')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: answeredCard, matching: find.text(response)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: unansweredCard, matching: find.text('Unanswered')),
        findsOneWidget,
      );
    });

    testWidgets('does not include questions scheduled for today', (
      tester,
    ) async {
      const pastQuestion = 'What happened during yesterday’s practice?';
      const todayQuestion = 'What are you noticing today?';
      final yesterday = _daysAgo(1);

      await launchApp(tester);
      await importAndStart(
        tester,
        _configuration(
          weaveId: 'history-day-boundary-weave',
          title: 'History day boundary',
          threads: [
            _thread(
              id: 'past-only-thread',
              title: 'Yesterday only',
              instruction: 'Reflect on the previous day.',
              recurrence: 'once',
              questions: [_question('past-only-question', pastQuestion)],
            ),
            _thread(
              id: 'today-only-thread',
              title: 'Today only',
              instruction: 'Reflect on the current day.',
              startOffsetDays: 1,
              recurrence: 'once',
              questions: [_question('today-only-question', todayQuestion)],
            ),
          ],
        ),
        startDate: yesterday,
      );
      await restartApp(tester);
      await openHistory(tester);

      expect(find.text(pastQuestion), findsOneWidget);
      expect(find.text(todayQuestion), findsNothing);
      expect(
        find.byKey(ValueKey('history-date-${_dateKey(DateTime.now())}')),
        findsNothing,
      );
    });

    testWidgets('groups occurrences in reverse chronological order', (
      tester,
    ) async {
      const morningFirst = 'Morning question one';
      const morningSecond = 'Morning question two';
      const eveningQuestion = 'Evening question';
      const secondThreadQuestion = 'Second Thread question';
      const secondWeaveQuestion = 'Question from another Weave';
      final twoDaysAgo = _daysAgo(2);
      final yesterday = _daysAgo(1);

      await launchApp(tester);
      await importAndStart(
        tester,
        _configuration(
          weaveId: 'history-ordering-weave',
          title: 'History ordering Weave',
          threads: [
            _thread(
              id: 'first-configured-thread',
              title: 'First configured Thread',
              instruction: 'This Thread is configured first.',
              notifications: [
                _notification(
                  id: 'evening-notification',
                  time: '20:00',
                  message: 'Evening reflection',
                  questions: [_question('evening-question', eveningQuestion)],
                ),
                _notification(
                  id: 'morning-notification',
                  time: '08:00',
                  message: 'Morning reflection',
                  questions: [
                    _question('morning-first', morningFirst),
                    _question('morning-second', morningSecond),
                  ],
                ),
              ],
            ),
            _thread(
              id: 'second-configured-thread',
              title: 'Second configured Thread',
              instruction: 'This Thread is configured second.',
              questions: [
                _question('second-thread-question', secondThreadQuestion),
              ],
            ),
          ],
        ),
        startDate: twoDaysAgo,
      );
      await importAndStart(
        tester,
        _configuration(
          weaveId: 'second-history-ordering-weave',
          title: 'Another History Weave',
          threads: [
            _thread(
              id: 'another-history-thread',
              title: 'Another grouped Thread',
              instruction: 'Keep this occurrence in its own Weave group.',
              questions: [
                _question('another-weave-question', secondWeaveQuestion),
              ],
            ),
          ],
        ),
        startDate: yesterday,
      );
      await restartApp(tester);
      await openHistory(tester);

      final yesterdaySection = find.byKey(
        ValueKey('history-date-${_dateKey(yesterday)}'),
      );
      final olderSection = find.byKey(
        ValueKey('history-date-${_dateKey(twoDaysAgo)}'),
      );
      expect(yesterdaySection, findsOneWidget);
      expect(olderSection, findsOneWidget);
      expect(
        tester.getTopLeft(yesterdaySection).dy,
        lessThan(tester.getTopLeft(olderSection).dy),
      );
      expect(
        find.descendant(
          of: yesterdaySection,
          matching: find.text(_formattedDate(tester, yesterday)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: yesterdaySection,
          matching: find.text('History ordering Weave'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: yesterdaySection,
          matching: find.text('Another History Weave'),
        ),
        findsOneWidget,
      );
      _expectTopToBottom(tester, yesterdaySection, [
        morningFirst,
        morningSecond,
        eveningQuestion,
        secondThreadQuestion,
      ]);
    });

    testWidgets('opens the selected historical question in its occurrence', (
      tester,
    ) async {
      const question = 'Where did a deliberate pause help?';
      final yesterday = _daysAgo(1);

      await launchApp(tester);
      await importAndStart(
        tester,
        _configuration(
          weaveId: 'open-occurrence-weave',
          title: 'Open occurrence Weave',
          threads: [
            _thread(
              id: 'open-occurrence-thread',
              title: 'Deliberate pause',
              instruction: 'Take one breath before responding.',
              recurrence: 'once',
              questions: [_question('focused-question', question)],
            ),
          ],
        ),
        startDate: yesterday,
      );
      await openHistory(tester);
      await openQuestion(tester, question);

      expect(find.text('Thread occurrence'), findsOneWidget);
      expect(find.text('Deliberate pause'), findsOneWidget);
      expect(find.text('Take one breath before responding.'), findsOneWidget);
      expect(find.text(_formattedDate(tester, yesterday)), findsOneWidget);
      expect(find.text(question), findsOneWidget);
      final responseField = tester.widget<TextField>(
        find.byKey(const ValueKey('response-field-focused-question')),
      );
      expect(responseField.focusNode?.hasFocus, isTrue);
    });

    testWidgets('allows an unanswered past question to be answered', (
      tester,
    ) async {
      const question = 'What changed when you asked a follow-up question?';
      const response = 'The other person added an important detail.';

      await launchApp(tester);
      await importAndStart(
        tester,
        _configuration(
          weaveId: 'late-answer-weave',
          title: 'Late answer Weave',
          threads: [
            _thread(
              id: 'late-answer-thread',
              title: 'Ask a follow-up',
              instruction: 'Ask one curious follow-up question.',
              recurrence: 'once',
              questions: [_question('late-answer-question', question)],
            ),
          ],
        ),
        startDate: _daysAgo(1),
      );
      await openHistory(tester);

      expect(
        find.descendant(
          of: _cardContaining(question),
          matching: find.text('Unanswered'),
        ),
        findsOneWidget,
      );
      await answerFromHistory(
        tester,
        question: question,
        questionId: 'late-answer-question',
        response: response,
      );

      final card = _cardContaining(question);
      expect(
        find.descendant(of: card, matching: find.text('Answered')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text(response)),
        findsOneWidget,
      );
    });

    testWidgets('confirms before replacing an existing response', (
      tester,
    ) async {
      const question = 'How did you make the feedback more concrete?';
      const originalResponse = 'I named the behavior I observed.';
      const replacementResponse = 'I included a specific example as well.';

      await launchApp(tester);
      await importAndStart(
        tester,
        _configuration(
          weaveId: 'replace-response-weave',
          title: 'Replace response Weave',
          threads: [
            _thread(
              id: 'replace-response-thread',
              title: 'Give concrete feedback',
              instruction: 'Describe observable behavior.',
              recurrence: 'once',
              questions: [_question('replace-response-question', question)],
            ),
          ],
        ),
        startDate: _daysAgo(1),
      );
      await openHistory(tester);
      await answerFromHistory(
        tester,
        question: question,
        questionId: 'replace-response-question',
        response: originalResponse,
      );

      await openQuestion(tester, question);
      await saveResponse(
        tester,
        questionId: 'replace-response-question',
        response: replacementResponse,
      );
      expect(find.text('Replace existing response?'), findsOneWidget);
      expect(find.text(originalResponse), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Keep existing'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: _cardContaining(question),
          matching: find.text(originalResponse),
        ),
        findsOneWidget,
      );
      expect(find.text(replacementResponse), findsNothing);

      await openQuestion(tester, question);
      await saveResponse(
        tester,
        questionId: 'replace-response-question',
        response: replacementResponse,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Replace response'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: _cardContaining(question),
          matching: find.text(replacementResponse),
        ),
        findsOneWidget,
      );
      expect(find.text(originalResponse), findsNothing);
    });

    testWidgets('confirms before deleting an existing response', (
      tester,
    ) async {
      const question = 'What assumption did you check?';
      const response = 'I asked what outcome they expected.';

      await launchApp(tester);
      await importAndStart(
        tester,
        _configuration(
          weaveId: 'delete-response-weave',
          title: 'Delete response Weave',
          threads: [
            _thread(
              id: 'delete-response-thread',
              title: 'Check assumptions',
              instruction: 'Ask rather than assuming.',
              recurrence: 'once',
              questions: [_question('delete-response-question', question)],
            ),
          ],
        ),
        startDate: _daysAgo(1),
      );
      await openHistory(tester);
      await answerFromHistory(
        tester,
        question: question,
        questionId: 'delete-response-question',
        response: response,
      );

      await openQuestion(tester, question);
      await tester.tap(find.byTooltip('Delete response'));
      await tester.pumpAndSettle();
      expect(find.text('Delete response?'), findsOneWidget);
      expect(find.text('This action cannot be undone.'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();
      expect(find.text(response), findsOneWidget);

      await tester.tap(find.byTooltip('Delete response'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete response'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      final card = _cardContaining(question);
      expect(card, findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.text('Unanswered')),
        findsOneWidget,
      );
      expect(find.text(response), findsNothing);
    });

    testWidgets('filters by Weave and then by one of its Threads', (
      tester,
    ) async {
      const selectedQuestion = 'Selected Thread history question';
      const siblingQuestion = 'Sibling Thread history question';
      const otherWeaveQuestion = 'Other Weave history question';

      await launchApp(tester);
      await importAndStart(
        tester,
        _configuration(
          weaveId: 'filter-target-weave',
          title: 'Filter target Weave',
          threads: [
            _thread(
              id: 'filter-target-thread',
              title: 'Filter target Thread',
              instruction: 'This is the selected Thread.',
              recurrence: 'once',
              questions: [
                _question('filter-target-question', selectedQuestion),
              ],
            ),
            _thread(
              id: 'filter-sibling-thread',
              title: 'Filter sibling Thread',
              instruction: 'This is another Thread in the selected Weave.',
              recurrence: 'once',
              questions: [
                _question('filter-sibling-question', siblingQuestion),
              ],
            ),
          ],
        ),
        startDate: _daysAgo(1),
      );
      await importAndStart(
        tester,
        _configuration(
          weaveId: 'filter-other-weave',
          title: 'Filter other Weave',
          threads: [
            _thread(
              id: 'filter-other-thread',
              title: 'Filter other Thread',
              instruction: 'This belongs to another Weave.',
              recurrence: 'once',
              questions: [
                _question('filter-other-question', otherWeaveQuestion),
              ],
            ),
          ],
        ),
        startDate: _daysAgo(1),
      );
      await openHistory(tester);
      await openHistoryFilters(tester);
      await applyHistoryFilters(
        tester,
        weaveId: 'filter-target-weave',
        threadId: 'filter-target-thread',
      );

      expect(find.text(selectedQuestion), findsOneWidget);
      expect(find.text(siblingQuestion), findsNothing);
      expect(find.text(otherWeaveQuestion), findsNothing);
      expect(
        find.widgetWithText(InputChip, 'Filter target Weave'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(InputChip, 'Filter target Thread'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('clear-history-filters')));
      await tester.pumpAndSettle();
      expect(find.text(selectedQuestion), findsOneWidget);
      expect(find.text(siblingQuestion), findsOneWidget);
      expect(find.text(otherWeaveQuestion), findsOneWidget);
      expect(find.byType(InputChip), findsNothing);
    });

    testWidgets('includes archived Weaves that have historical entries', (
      tester,
    ) async {
      const question = 'What remains useful from this archived practice?';

      await launchApp(tester);
      await importAndStart(
        tester,
        _configuration(
          weaveId: 'archived-history-weave',
          title: 'Archived History Weave',
          threads: [
            _thread(
              id: 'archived-history-thread',
              title: 'Archived History Thread',
              instruction: 'Keep historical context after archiving.',
              questions: [_question('archived-history-question', question)],
            ),
          ],
        ),
        startDate: _daysAgo(1),
      );
      await openPrimaryDestination(tester, 'Weaves');
      final weaveCard = _cardContaining('Archived History Weave');
      await tester.tap(
        find.descendant(
          of: weaveCard,
          matching: find.byTooltip('More actions'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Archive').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirm-archive-button')));
      await tester.pumpAndSettle();
      await restartApp(tester);
      await openHistory(tester);

      expect(find.text('Archived History Weave'), findsWidgets);
      expect(find.text(question), findsOneWidget);
      await openHistoryFilters(tester);
      expect(
        find.byKey(
          const ValueKey('history-weave-filter-archived-history-weave'),
        ),
        findsOneWidget,
      );
      expect(find.text('Archived History Weave'), findsWidgets);
    });

    testWidgets('preserves historical authored-content snapshots', (
      tester,
    ) async {
      const originalInstruction = 'Name the feeling before offering advice.';
      const originalQuestion = 'When did naming a feeling help?';
      const editedInstruction = 'Ask which feeling is present before advising.';
      const editedQuestion = 'Which feeling did you ask about?';

      await launchApp(tester);
      await importAndStart(
        tester,
        _configuration(
          weaveId: 'snapshot-history-weave',
          title: 'Snapshot History Weave',
          threads: [
            _thread(
              id: 'snapshot-history-thread',
              title: 'Acknowledge feelings',
              instruction: originalInstruction,
              questions: [
                _question('snapshot-history-question', originalQuestion),
              ],
            ),
          ],
        ),
        startDate: _daysAgo(1),
      );
      await openPrimaryDestination(tester, 'Weaves');
      final weaveCard = _cardContaining('Snapshot History Weave');
      await tester.tap(
        find.descendant(
          of: weaveCard,
          matching: find.byTooltip('More actions'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pause').last);
      await tester.pumpAndSettle();

      final pausedCard = _cardContaining('Snapshot History Weave');
      await tester.tap(
        find.descendant(
          of: pausedCard,
          matching: find.byTooltip('More actions'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(
          const ValueKey('thread-instruction-field-snapshot-history-thread'),
        ),
        editedInstruction,
      );
      await tester.enterText(
        find.byKey(
          const ValueKey('question-text-field-snapshot-history-question'),
        ),
        editedQuestion,
      );
      await tester.tap(find.byKey(const ValueKey('save-weave-button')));
      await tester.pumpAndSettle();
      await openHistory(tester);

      expect(find.text(originalInstruction), findsOneWidget);
      expect(find.text(originalQuestion), findsOneWidget);
      expect(find.text(editedInstruction), findsNothing);
      expect(find.text(editedQuestion), findsNothing);
    });

    testWidgets('shows a clear action when filters have no results', (
      tester,
    ) async {
      const pastQuestion = 'A past question that should be restored';
      const todayQuestion = 'A current question with no History result';

      await launchApp(tester);
      await importAndStart(
        tester,
        _configuration(
          weaveId: 'empty-filter-weave',
          title: 'Empty filter Weave',
          threads: [
            _thread(
              id: 'empty-filter-past-thread',
              title: 'Past result Thread',
              instruction: 'This Thread has a historical occurrence.',
              recurrence: 'once',
              questions: [
                _question('empty-filter-past-question', pastQuestion),
              ],
            ),
            _thread(
              id: 'empty-filter-today-thread',
              title: 'No result Thread',
              instruction: 'This Thread only occurs today.',
              startOffsetDays: 1,
              recurrence: 'once',
              questions: [
                _question('empty-filter-today-question', todayQuestion),
              ],
            ),
          ],
        ),
        startDate: _daysAgo(1),
      );
      await openHistory(tester);
      expect(find.text(pastQuestion), findsOneWidget);
      await openHistoryFilters(tester);
      await applyHistoryFilters(
        tester,
        weaveId: 'empty-filter-weave',
        threadId: 'empty-filter-today-thread',
      );

      expect(find.text('No history matches these filters'), findsOneWidget);
      expect(find.text(pastQuestion), findsNothing);
      expect(find.text('Clear filters'), findsOneWidget);
      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();

      expect(find.text(pastQuestion), findsOneWidget);
      expect(find.text('No history matches these filters'), findsNothing);
    });
  });
}

Map<String, Object?> _configuration({
  required String weaveId,
  required String title,
  required List<Map<String, Object?>> threads,
}) {
  return {
    'format': 'lesson-loom',
    'version': 1,
    'weave': {'id': weaveId, 'title': title, 'threads': threads},
  };
}

Map<String, Object?> _thread({
  required String id,
  required String title,
  required String instruction,
  int startOffsetDays = 0,
  String recurrence = 'daily',
  List<Map<String, Object?>>? questions,
  List<Map<String, Object?>>? notifications,
}) {
  return {
    'id': id,
    'title': title,
    'instruction': instruction,
    'schedule': {
      'startOffsetDays': startOffsetDays,
      'recurrence': {'type': recurrence},
      if (recurrence != 'once') 'end': {'type': 'never'},
    },
    'notifications':
        notifications ??
        [
          _notification(
            id: '$id-notification',
            time: '08:00',
            message: instruction,
            questions: questions ?? const [],
          ),
        ],
  };
}

Map<String, Object?> _notification({
  required String id,
  required String time,
  required String message,
  required List<Map<String, Object?>> questions,
}) {
  return {'id': id, 'time': time, 'message': message, 'questions': questions};
}

Map<String, Object?> _question(String id, String text) {
  return {'id': id, 'text': text};
}

DateTime _daysAgo(int days) {
  return DateUtils.dateOnly(DateTime.now()).subtract(Duration(days: days));
}

String _dateKey(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

String _formattedDate(WidgetTester tester, DateTime date) {
  final context = tester.element(find.byType(Scaffold).first);
  return MaterialLocalizations.of(context).formatFullDate(date);
}

Finder _cardContaining(String text) {
  return find.ancestor(of: find.text(text), matching: find.byType(Card)).first;
}

void _expectTopToBottom(
  WidgetTester tester,
  Finder scope,
  List<String> labels,
) {
  final positions = labels.map((label) {
    final finder = find.descendant(of: scope, matching: find.text(label)).first;
    expect(finder, findsOneWidget);
    return tester.getTopLeft(finder).dy;
  }).toList();

  for (var index = 1; index < positions.length; index++) {
    expect(positions[index], greaterThan(positions[index - 1]));
  }
}
