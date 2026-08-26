import 'package:flutter/material.dart';

import '../models/weave.dart';
import '../services/weave_store.dart';

/// Minimal page for starting a new weave: a title and a default first thread.
/// The result is saved as a draft.
class CreateWeavePage extends StatefulWidget {
  const CreateWeavePage({super.key, required this.store});

  final WeaveStore store;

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
    widget.store.saveWeave(weave);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create a Weave')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Name this weave.'),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Weave title',
              ),
            ),
            const SizedBox(height: 12),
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
