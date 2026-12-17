import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../data/note.dart';
import '../data/notes_repository.dart';
import '../widgets/note_card.dart';

/// All notes for one calendar day, oldest first, reloading when notes change.
class DayPage extends StatefulWidget {
  const DayPage({super.key, required this.date});

  final DateTime date;

  @override
  State<DayPage> createState() => _DayPageState();
}

class _DayPageState extends State<DayPage> {
  late NotesRepository _repo;
  List<Note>? _notes;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _repo = AppScope.of(context).repo;
    _repo.removeListener(_load);
    _repo.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    _repo.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final notes = await _repo.notesForDay(dayKeyOf(widget.date));
    if (mounted) setState(() => _notes = notes);
  }

  @override
  Widget build(BuildContext context) {
    final notes = _notes;
    if (notes == null) return const Center(child: CircularProgressIndicator());
    if (notes.isEmpty) {
      final theme = Theme.of(context);
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.notes, size: 56, color: theme.colorScheme.outline),
              const SizedBox(height: 12),
              Text('No notes on this day', style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                'Swipe left or right to move between days.',
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(top: 4, bottom: 96),
      itemCount: notes.length,
      itemBuilder: (context, i) => NoteCard(key: ValueKey(notes[i].id), note: notes[i]),
    );
  }
}
