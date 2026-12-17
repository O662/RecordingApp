import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../app_scope.dart';
import '../data/note.dart';
import 'record_screen.dart';

/// What the app shows over the lock screen: the recorder, then a confirmation.
/// Saved notes are never shown here; reading them requires unlocking.
class LockedSessionScreen extends StatefulWidget {
  const LockedSessionScreen({super.key, required this.onUnlocked});

  final VoidCallback onUnlocked;

  @override
  State<LockedSessionScreen> createState() => _LockedSessionScreenState();
}

class _LockedSessionScreenState extends State<LockedSessionScreen> {
  int _take = 0;
  bool _finished = false;
  Note? _saved;

  @override
  Widget build(BuildContext context) {
    if (!_finished) {
      return RecordScreen(
        key: ValueKey(_take),
        overLockScreen: true,
        onFinished: (note) => setState(() {
          _finished = true;
          _saved = note;
        }),
      );
    }

    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final saved = _saved;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),
              Icon(
                saved != null ? Icons.check_circle : Icons.delete_outline,
                size: 96,
                color: saved != null ? Colors.green : theme.colorScheme.outline,
              ),
              const SizedBox(height: 16),
              Text(
                saved != null ? 'Saved at ${DateFormat.jm().format(saved.createdAt)}' : 'Nothing saved',
                style: theme.textTheme.headlineSmall,
              ),
              if (saved != null) ...[
                const SizedBox(height: 8),
                Text(
                  'It will be turned into text in the background.',
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton.icon(
                  onPressed: () => scope.launch.lockAgain(),
                  icon: const Icon(Icons.lock_outline),
                  label: const Text('Done'),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: OutlinedButton.icon(
                  onPressed: () => setState(() {
                    _take++;
                    _finished = false;
                    _saved = null;
                  }),
                  icon: const Icon(Icons.mic),
                  label: const Text('Record another'),
                ),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: () async {
                  if (await scope.launch.requestUnlock()) widget.onUnlocked();
                },
                child: const Text('Unlock to see my notes'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
