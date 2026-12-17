import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../app_scope.dart';
import '../data/note.dart';
import '../data/notes_repository.dart';

/// Every day that has notes, newest first. Pops with the chosen date.
class DaysScreen extends StatelessWidget {
  const DaysScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).repo;
    return Scaffold(
      appBar: AppBar(title: const Text('All days')),
      body: FutureBuilder<List<DaySummary>>(
        future: repo.days(),
        builder: (context, snap) {
          final days = snap.data;
          if (days == null) return const Center(child: CircularProgressIndicator());
          if (days.isEmpty) return const Center(child: Text('No notes yet'));
          return ListView.separated(
            itemCount: days.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final d = days[i];
              return ListTile(
                leading: const Icon(Icons.calendar_today_outlined),
                title: Text('${friendlyDayTitle(d.date)}, ${DateFormat.yMMMd().format(d.date)}'),
                trailing: Text('${d.count} ${d.count == 1 ? 'note' : 'notes'}'),
                onTap: () => Navigator.pop(context, d.date),
              );
            },
          );
        },
      ),
    );
  }
}
