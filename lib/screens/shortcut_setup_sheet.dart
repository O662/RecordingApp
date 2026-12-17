import 'package:flutter/material.dart';

import '../app_scope.dart';

/// Explains the ways to start a note from the locked phone.
Future<void> showShortcutSetupSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _ShortcutSetupSheet(),
    );

class _ShortcutSetupSheet extends StatelessWidget {
  const _ShortcutSetupSheet();

  Future<void> _addTile(BuildContext context) async {
    final result = await AppScope.of(context).launch.addQuickTile();
    if (!context.mounted) return;
    final message = switch (result) {
      'added' => 'Tile added. Swipe down from the lock screen and tap Quick Note.',
      'already' => 'The Quick Note tile is already in your Quick Settings.',
      'declined' => 'Tile not added.',
      _ => 'Couldn\'t add it automatically. Swipe down twice, tap ✎ (edit), and drag "Quick Note" in.',
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Record from the lock screen', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Pick any of these. Notes are never shown while the phone is locked.',
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            const _Option(
              icon: Icons.grid_view_rounded,
              title: 'Quick Settings tile',
              steps: 'On the lock screen, swipe down and tap "Quick Note".',
            ),
            Padding(
              padding: const EdgeInsets.only(left: 40, top: 8),
              child: FilledButton.icon(
                onPressed: () => _addTile(context),
                icon: const Icon(Icons.add),
                label: const Text('Add tile'),
              ),
            ),
            const SizedBox(height: 20),
            const _Option(
              icon: Icons.lock_outline,
              title: 'Lock screen shortcut',
              steps: 'Long-press the lock screen (or Settings › Wallpaper and style › tap the lock screen) '
                  '› tap a shortcut in a bottom corner › choose "Quick Note" (red mic) from the apps list, '
                  'not "Day Notes". Then swipe that corner to record.',
            ),
            const SizedBox(height: 20),
            const _Option(
              icon: Icons.smartphone,
              title: 'Side button double press',
              steps: 'Settings › Advanced features › Side button › Double press › Open app › "Quick Note". '
                  'Double-press to record, press once to save.',
            ),
          ],
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({required this.icon, required this.title, required this.steps});

  final IconData icon;
  final String title;
  final String steps;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: theme.colorScheme.primary),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleMedium),
              const SizedBox(height: 2),
              Text(steps, style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }
}
