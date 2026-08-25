import 'package:flutter/material.dart';

import '../models/weave.dart';
import '../services/weave_store.dart';

/// Detail page for one past question inside a thread's occurrence.
///
/// Shows the thread title, instruction, occurrence date, and question text,
/// followed by a response field prefilled with any existing response and a
/// save action.
class HistoryQuestionPage extends StatefulWidget {
  const HistoryQuestionPage({
    super.key,
    required this.store,
    required this.row,
    required this.question,
  });

  /// The shared weave store.
  final WeaveStore store;

  /// The thread occurrence this question belongs to.
  final ThreadOccurrence row;

  /// The question whose response is being edited.
  final QuestionOccurrence question;

  @override
  State<HistoryQuestionPage> createState() => _HistoryQuestionPageState();
}

class _HistoryQuestionPageState extends State<HistoryQuestionPage> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  /// The response currently stored for this question, if any.
  ///
  /// Drives the save-confirmation branch and the delete button's
  /// visibility, so it is updated whenever the store changes.
  String? _currentResponse;

  /// The occurrence day as a date-only [DateTime].
  DateTime get _date => dateFromKey(widget.row.date);

  @override
  void initState() {
    super.initState();
    _currentResponse = widget.store.getResponse(_date, widget.question.id);
    _controller = TextEditingController(text: _currentResponse ?? '');
    _focusNode = FocusNode();
    // The response field takes focus once the page is on screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        FocusScope.of(context).requestFocus(_focusNode);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _saveResponse() {
    final newText = _controller.text;
    // Close the keyboard so the next system back returns to the list.
    FocusScope.of(context).unfocus();
    if (_currentResponse == null) {
      widget.store.setResponse(_date, widget.question.id, newText);
      setState(() => _currentResponse = newText);
      return;
    }
    _confirmReplacement(newText);
  }

  /// Asks whether the stored response should be overwritten with [newText].
  Future<void> _confirmReplacement(String newText) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Replace existing response?'),
        content: Text(_currentResponse ?? ''),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Keep existing'),
          ),
          FilledButton(
            onPressed: () {
              widget.store.setResponse(_date, widget.question.id, newText);
              setState(() => _currentResponse = newText);
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Replace response'),
          ),
        ],
      ),
    );
  }

  /// Asks whether the stored response should be deleted.
  Future<void> _confirmDeletion() {
    // Close the keyboard so the next system back returns to the list.
    FocusScope.of(context).unfocus();
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete response?'),
        content: const Text('This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              widget.store.clearResponse(_date, widget.question.id);
              _controller.clear();
              setState(() => _currentResponse = null);
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Delete response'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Thread occurrence'),
        actions: [
          if (_currentResponse != null)
            IconButton(
              tooltip: 'Delete response',
              icon: const Icon(Icons.delete_outline),
              onPressed: _confirmDeletion,
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.row.threadTitle),
            const SizedBox(height: 8),
            Text(
              widget.row.instruction,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Text(MaterialLocalizations.of(context).formatFullDate(_date)),
            const SizedBox(height: 16),
            Text(widget.question.text),
            const SizedBox(height: 8),
            TextField(
              key: ValueKey('response-field-${widget.question.id}'),
              controller: _controller,
              focusNode: _focusNode,
              decoration: const InputDecoration(
                labelText: 'Your response',
                border: OutlineInputBorder(),
              ),
              maxLines: null,
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const ValueKey('save-response-button'),
              onPressed: _saveResponse,
              child: const Text('Save response'),
            ),
          ],
        ),
      ),
    );
  }
}
