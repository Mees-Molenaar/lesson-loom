import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../blocs/weave_book_bloc.dart';
import '../models/weave.dart';
import '../models/weave_codec.dart';
import '../prompts/import_prompt.dart';
import '../theme/loom_status.dart';
import '../theme/loom_tokens.dart';
import '../widgets/loom/loom_card.dart';
import '../widgets/loom/loom_dialog.dart';

/// Page that reads a `lesson-loom` import document from a text field, shows a
/// review of the parsed weave, and saves it as a draft on confirmation.
class ImportPage extends StatefulWidget {
  const ImportPage({super.key});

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
        _review = WeaveCodec.parseImport(_source);
      } on FormatException catch (error) {
        _problem = 'This import could not be read: ${error.message}';
      }
    });
  }

  void _confirm() {
    if (_review == null) return;
    context.read<WeaveBookBloc>().add(WeaveImported(_source));
    Navigator.of(context).pop();
  }

  /// Shows the LLM instructions the user can copy into any LLM conversation
  /// to generate an import document.
  void _showInstructions() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => LoomDialog(
        icon: Icons.auto_awesome,
        title: 'Generate this with an LLM',
        content: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: SelectableText(
              importInstructions,
              style: Theme.of(dialogContext).textTheme.bodyMedium,
            ),
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('close-import-instructions'),
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
          TextButton.icon(
            key: const ValueKey('copy-import-prompt-button'),
            onPressed: () {
              Clipboard.setData(const ClipboardData(text: importInstructions));
              Navigator.of(dialogContext).pop();
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  const SnackBar(content: Text('Copied to clipboard')),
                );
            },
            icon: const Icon(Icons.copy),
            label: const Text('Copy prompt'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final review = _review;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Import a Weave'),
        actions: [
          IconButton(
            key: const ValueKey('import-info-button'),
            icon: const Icon(Icons.info_outline),
            tooltip: 'How to generate this JSON with an LLM',
            onPressed: _showInstructions,
          ),
        ],
      ),
      body: review == null ? _inputView() : _reviewView(review),
    );
  }

  Widget _inputView() {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(Loom.space16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Paste a Lesson Loom import document (JSON).',
            style: textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: Loom.space12),
          // Flexible keeps the field within the body even when the keyboard
          // is up: long documents wrap up to maxLines, and beyond the
          // available height the field scrolls instead of overflowing.
          Flexible(
            child: TextField(
              key: const ValueKey('import-json-field'),
              controller: _controller,
              maxLines: 12,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              decoration: const InputDecoration(
                hintText: '{ "format": "lesson-loom", "version": 1, ... }',
              ),
            ),
          ),
          const SizedBox(height: Loom.space12),
          if (_problem != null) ...[
            Row(
              children: [
                Icon(Icons.error_outline, size: 16, color: scheme.error),
                const SizedBox(width: Loom.space4),
                Expanded(
                  child: Text(_problem!, style: TextStyle(color: scheme.error)),
                ),
              ],
            ),
            const SizedBox(height: Loom.space12),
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
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(Loom.space16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Importing a weave titled:',
            style: textTheme.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: Loom.space4),
          Text(
            weave.title,
            style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: Loom.space16),
          Text(
            '${weave.threads.length} thread(s):',
            style: textTheme.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: Loom.space8),
          LoomCard(
            margin: EdgeInsets.zero,
            padding: const EdgeInsets.symmetric(vertical: Loom.space4),
            child: Column(
              children: [
                for (final thread in weave.threads)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Loom.space16,
                      vertical: Loom.space10,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.check_circle,
                          size: 20,
                          color: WeaveStatus.active.tone(scheme).color,
                        ),
                        const SizedBox(width: Loom.space10),
                        Expanded(child: Text(thread.title)),
                      ],
                    ),
                  )
              ],
            ),
          ),
          const SizedBox(height: Loom.space16),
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
