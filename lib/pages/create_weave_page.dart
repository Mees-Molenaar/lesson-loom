import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../blocs/weave_book_bloc.dart';
import '../models/date_util.dart';
import '../models/weave.dart';
import '../theme/loom_tokens.dart';

/// Minimal page for starting a new weave: a title and a default first thread.
/// The result is saved as a draft.
class CreateWeavePage extends StatefulWidget {
  const CreateWeavePage({super.key});

  @override
  State<CreateWeavePage> createState() => _CreateWeavePageState();
}

class _CreateWeavePageState extends State<CreateWeavePage> {
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller.text = '';
    // The Create button's enabled state depends on the title, so rebuild
    // the page whenever the title changes.
    _controller.addListener(_rebuild);
  }

  @override
  void dispose() {
    _controller.removeListener(_rebuild);
    _controller.dispose();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  bool get _canCreate => _controller.text.trim().isNotEmpty;

  void _create() {
    final title = _controller.text.trim();
    if (title.isEmpty) return;
    final weave = Weave(
      id: generateId('weave'),
      title: title,
      status: WeaveStatus.draft,
      threads: [
        Thread(
          id: generateId('thread'),
          title: 'First practice',
          instruction: 'Describe what to practice.',
          schedule: const Schedule(startOffsetDays: 0),
        ),
      ],
    );
    context.read<WeaveBookBloc>().add(WeaveSaved(weave));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Create a Weave')),
      body: Padding(
        padding: const EdgeInsets.all(Loom.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Name this weave.',
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: Loom.space12),
            TextField(
              controller: _controller,
              decoration: const InputDecoration(labelText: 'Weave title'),
            ),
            const SizedBox(height: Loom.space12),
            FilledButton(
              onPressed: _canCreate ? _create : null,
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
  }
}
