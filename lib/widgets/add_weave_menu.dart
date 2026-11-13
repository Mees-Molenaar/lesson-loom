import 'package:flutter/material.dart';

import '../widgets/loom/loom_dialog.dart';

/// AppBar action offering the two ways to add a weave.
///
/// Renders an [IconButton] with the tooltip 'Add Weave' that opens a dialog
/// titled 'Add a Weave' with one [ListTile] per option.
class AddWeaveMenu extends StatelessWidget {
  const AddWeaveMenu({
    super.key,
    required this.onCreate,
    required this.onImport,
  });

  /// Pushes (or otherwise opens) the create-weave flow.
  final VoidCallback onCreate;

  /// Pushes (or otherwise opens) the import-weave flow.
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Add Weave',
      icon: const Icon(Icons.add),
      onPressed: () {
        showDialog<void>(
          context: context,
          builder: (dialogContext) => LoomDialog(
            icon: Icons.add,
            title: 'Add a Weave',
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.add_circle_outline),
                  title: const Text('Create a Weave'),
                  subtitle: const Text('Start from a blank draft'),
                  onTap: () {
                    Navigator.of(dialogContext).pop();
                    onCreate();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.file_upload_outlined),
                  title: const Text('Import a Weave'),
                  subtitle: const Text('Paste a lesson-loom document'),
                  onTap: () {
                    Navigator.of(dialogContext).pop();
                    onImport();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
