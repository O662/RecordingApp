import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'note.dart';

class DaySummary {
  const DaySummary(this.dayKey, this.count);
  final String dayKey;
  final int count;
  DateTime get date => dateFromDayKey(dayKey);
}

/// Stores notes in SQLite and recordings as WAV files in the app's private
/// storage. Notifies listeners whenever anything changes.
class NotesRepository extends ChangeNotifier {
  NotesRepository._(this._db, this.audioDir);

  final Database _db;
  final Directory audioDir;

  static Future<NotesRepository> open() async {
    final dbPath = p.join(await getDatabasesPath(), 'day_notes.db');
    final db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE notes(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            created_at INTEGER NOT NULL,
            day TEXT NOT NULL,
            duration_ms INTEGER NOT NULL,
            audio_file TEXT NOT NULL,
            transcript TEXT,
            status TEXT NOT NULL
          )''');
        await db.execute('CREATE INDEX idx_notes_day ON notes(day)');
      },
    );
    final docs = await getApplicationDocumentsDirectory();
    final audioDir = Directory(p.join(docs.path, 'recordings'));
    await audioDir.create(recursive: true);
    return NotesRepository._(db, audioDir);
  }

  String newAudioPath(DateTime startedAt) =>
      p.join(audioDir.path, 'note_${startedAt.millisecondsSinceEpoch}.wav');

  String audioPathOf(Note note) => p.join(audioDir.path, note.audioFile);

  Future<Note> insert(Note note) async {
    final id = await _db.insert('notes', note.toMap());
    notifyListeners();
    return note.copyWith(id: id);
  }

  Future<List<Note>> notesForDay(String dayKey) async {
    final rows = await _db.query(
      'notes',
      where: 'day = ?',
      whereArgs: [dayKey],
      orderBy: 'created_at ASC',
    );
    return rows.map(Note.fromMap).toList();
  }

  /// Every day that has at least one note, newest first.
  Future<List<DaySummary>> days() async {
    final rows = await _db.rawQuery(
      'SELECT day, COUNT(*) AS count FROM notes GROUP BY day ORDER BY day DESC',
    );
    return rows.map((r) => DaySummary(r['day'] as String, r['count'] as int)).toList();
  }

  Future<List<Note>> search(String query) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final escaped = q.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');
    final rows = await _db.query(
      'notes',
      where: r"transcript LIKE ? ESCAPE '\'",
      whereArgs: ['%$escaped%'],
      orderBy: 'created_at DESC',
      limit: 200,
    );
    return rows.map(Note.fromMap).toList();
  }

  Future<List<Note>> pendingNotes() async {
    final rows = await _db.query(
      'notes',
      where: 'status = ?',
      whereArgs: [NoteStatus.pending.name],
      orderBy: 'created_at ASC',
    );
    return rows.map(Note.fromMap).toList();
  }

  Future<void> setTranscript(int id, String? transcript, NoteStatus status) async {
    await _db.update(
      'notes',
      {'transcript': transcript, 'status': status.name},
      where: 'id = ?',
      whereArgs: [id],
    );
    notifyListeners();
  }

  Future<void> delete(Note note) async {
    await _db.delete('notes', where: 'id = ?', whereArgs: [note.id]);
    final f = File(audioPathOf(note));
    if (await f.exists()) await f.delete();
    notifyListeners();
  }
}
