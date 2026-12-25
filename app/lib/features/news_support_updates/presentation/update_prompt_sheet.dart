import 'package:flutter/material.dart' hide Text;
import 'package:hisaab/features/localization/domain/language.dart';
import 'package:hisaab/shared/widgets/tr_text.dart';

/// Offered when the app is opened and a newer version exists (FR-31-37).
class UpdatePromptSheet extends StatelessWidget {
  /// Creates the sheet for [version].
  const UpdatePromptSheet({required this.version, super.key});

  /// The newer version.
  final String version;

  /// Shows the sheet; true when the user chose to update.
  static Future<bool> show(BuildContext context, String version) async =>
      await showModalBottomSheet<bool>(
        context: context,
        showDragHandle: true,
        builder: (_) => UpdatePromptSheet(version: version),
      ) ??
      false;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t('Update {version} available', args: {'version': version}),
                key: const Key('update-prompt-title'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('update-prompt-now'),
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(t('Update now')),
              ),
              TextButton(
                key: const Key('update-prompt-later'),
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(t('Later')),
              ),
            ],
          ),
        ),
      );
}
