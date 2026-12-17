import 'dart:async';

import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../data/note.dart';
import '../data/notes_repository.dart';
import '../widgets/note_card.dart';

/// Searches the text of every note. Pops with the chosen note's day.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  List<Note> _results = const [];
  String _query = '';

  late NotesRepository _repo;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _repo = AppScope.of(context).repo;
    _repo.removeListener(_refresh);
    _repo.addListener(_refresh); // Edits and deletes show up in the results.
  }

  @override
  void dispose() {
    _repo.removeListener(_refresh);
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _refresh() => _onChanged(_controller.text);

  void _onChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () async {
      final results = await _repo.search(q);
      if (mounted) {
        setState(() {
          _query = q.trim();
          _results = results;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _controller,
          autofocus: true,
          onChanged: _onChanged,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(hintText: 'Search all notes', border: InputBorder.none),
        ),
      ),
      body: _query.isEmpty
          ? const SizedBox.shrink()
          : _results.isEmpty
              ? Center(child: Text('No notes mention "$_query"', style: theme.textTheme.bodyLarge))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: _results.length,
                  itemBuilder: (context, i) {
                    final note = _results[i];
                    return NoteCard(
                      key: ValueKey(note.id),
                      note: note,
                      showDate: true,
                      onTapDate: () => Navigator.pop(context, dateOnly(note.createdAt)),
                    );
                  },
                ),
    );
  }
}
