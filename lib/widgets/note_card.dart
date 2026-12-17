import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../app_scope.dart';
import '../data/note.dart';
import '../services/transcriber.dart';

class NoteCard extends StatelessWidget {
  const NoteCard({super.key, required this.note, this.showDate = false, this.onTapDate});

  final Note note;

  /// Show the date as well as the time (used in search results).
  final bool showDate;
  final VoidCallback? onTapDate;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final time = DateFormat.jm().format(note.createdAt);
    final when = showDate ? '${DateFormat.yMMMEd().format(note.createdAt)} · $time' : time;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTapDate ?? () => _edit(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.schedule, size: 16, color: theme.colorScheme.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '$when  ·  ${formatDuration(note.duration)}',
                      style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary),
                    ),
                  ),
                  ListenableBuilder(
                    listenable: scope.playback,
                    builder: (context, _) {
                      final playing = scope.playback.isPlaying(note.id);
                      return IconButton(
                        tooltip: playing ? 'Pause' : 'Play recording',
                        icon: Icon(playing ? Icons.pause_circle : Icons.play_circle_outline),
                        onPressed: () => scope.playback.toggle(note.id!, scope.repo.audioPathOf(note)),
                      );
                    },
                  ),
                  PopupMenuButton<String>(
                    onSelected: (v) => switch (v) {
                      'edit' => _edit(context),
                      'copy' => _copy(context),
                      'retry' => scope.transcriber.retry(note),
                      'delete' => _delete(context),
                      _ => null,
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'edit', child: Text('Edit text')),
                      if ((note.transcript ?? '').isNotEmpty)
                        const PopupMenuItem(value: 'copy', child: Text('Copy text')),
                      const PopupMenuItem(value: 'retry', child: Text('Transcribe again')),
                      const PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: _TranscriptText(note: note),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: note.transcript ?? ''));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied')));
    }
  }

  Future<void> _edit(BuildContext context) async {
    final scope = AppScope.of(context);
    final controller = TextEditingController(text: note.transcript ?? '');
    final text = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Note from ${DateFormat.jm().format(note.createdAt)}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: null,
          minLines: 3,
          keyboardType: TextInputType.multiline,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    controller.dispose();
    if (text != null) await scope.repo.setTranscript(note.id!, text, NoteStatus.done);
  }

  Future<void> _delete(BuildContext context) async {
    final scope = AppScope.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this note?'),
        content: const Text('The recording and its text will be removed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) {
      if (scope.playback.currentId == note.id) await scope.playback.stop();
      await scope.repo.delete(note);
    }
  }
}

class _TranscriptText extends StatelessWidget {
  const _TranscriptText({required this.note});

  final Note note;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontStyle: FontStyle.italic,
    );

    return ListenableBuilder(
      listenable: scope.transcriber,
      builder: (context, _) {
        final t = scope.transcriber;
        if (t.inProgress.contains(note.id)) {
          return Row(children: [
            const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 10),
            Text('Transcribing…', style: muted),
          ]);
        }
        switch (note.status) {
          case NoteStatus.done:
            final text = note.transcript ?? '';
            if (text.isEmpty) return Text('(No speech detected)', style: muted);
            return SelectableText(text, style: theme.textTheme.bodyLarge);
          case NoteStatus.failed:
            return Text('Transcription failed. Use ⋮ › Transcribe again, or play the recording.', style: muted);
          case NoteStatus.pending:
            return Text(
              t.state == ModelState.ready
                  ? 'Waiting to transcribe…'
                  : 'Will be transcribed once the speech model is downloaded.',
              style: muted,
            );
        }
      },
    );
  }
}
