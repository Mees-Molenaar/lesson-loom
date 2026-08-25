import 'package:flutter/material.dart';

import '../models/weave.dart';
import '../services/weave_store.dart';

/// Page that reads a `lesson-loom` import document from a text field, shows a
/// review of the parsed weave, and saves it as a draft on confirmation.
class ImportPage extends StatefulWidget {
  const ImportPage({super.key, required this.store});

  final WeaveStore store;

  @override
  State<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends State<ImportPage> {
  final _controller = TextEditingController();

  /// The raw import text the user is working with.
  String _source = '';

  /// The weave parsed from [_source], while the review view is showing.
  Weave? _review;

  /// A message describing why the latest review attempt could not parse.
  String? _problem;

  @override
  void initState() {
    super.initState();
    _controller.text = _source;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _showReview() {
    setState(() {
      _review = null;
      _problem = null;
      _source = _controller.text;
      try {
        _review = parseWeaveImport(_source);
      } on FormatException catch (error) {
        _problem = 'This import could not be read: ${error.message}';
      }
    });
  }

  void _confirm() {
    if (_review == null) return;
    widget.store.importWeaveDraft(_source);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final review = _review;
    return Scaffold(
      appBar: AppBar(title: const Text('Import a Weave')),
      body: review == null ? _inputView() : _reviewView(review),
    );
  }

  Widget _inputView() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Paste a Lesson Loom import document (JSON).'),
          const SizedBox(height: 12),
          // Flexible keeps the field within the body even when the keyboard
          // is up: long documents wrap up to maxLines, and beyond the
          // available height the field scrolls instead of overflowing.
          Flexible(
            child: TextField(
              key: const ValueKey('import-json-field'),
              controller: _controller,
              maxLines: 12,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: '{ "format": "lesson-loom", "version": 1, ... }',
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_problem != null) ...[
            Text(_problem!, style: TextStyle(color: Colors.red.shade700)),
            const SizedBox(height: 12),
          ],
          FilledButton(
            key: const ValueKey('review-import-button'),
            onPressed: _showReview,
            child: const Text('Review import'),
          ),
        ],
      ),
    );
  }

  Widget _reviewView(Weave weave) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Importing a weave titled:',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
          Text(weave.title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Text(
            '${weave.threads.length} thread(s):',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
          for (final thread in weave.threads)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(thread.title),
            ),
          const SizedBox(height: 16),
          FilledButton(
            key: const ValueKey('confirm-import-button'),
            onPressed: _confirm,
            child: const Text('Confirm import'),
          ),
        ],
      ),
    );
  }
}
