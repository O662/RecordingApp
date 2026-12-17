import 'package:intl/intl.dart';

enum NoteStatus {
  /// Audio saved, waiting to be transcribed.
  pending,

  /// Transcript available (may be empty if no speech was detected).
  done,

  /// Transcription failed; the audio is still kept and can be retried.
  failed,
}

/// One voice note.
class Note {
  const Note({
    this.id,
    required this.createdAt,
    required this.duration,
    required this.audioFile,
    this.transcript,
    this.status = NoteStatus.pending,
  });

  final int? id;

  /// When recording started (local time).
  final DateTime createdAt;
  final Duration duration;

  /// File name of the recording inside the app's recordings folder.
  final String audioFile;
  final String? transcript;
  final NoteStatus status;

  String get dayKey => dayKeyOf(createdAt);

  Note copyWith({int? id, String? transcript, NoteStatus? status}) => Note(
        id: id ?? this.id,
        createdAt: createdAt,
        duration: duration,
        audioFile: audioFile,
        transcript: transcript ?? this.transcript,
        status: status ?? this.status,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'created_at': createdAt.millisecondsSinceEpoch,
        'day': dayKey,
        'duration_ms': duration.inMilliseconds,
        'audio_file': audioFile,
        'transcript': transcript,
        'status': status.name,
      };

  factory Note.fromMap(Map<String, Object?> m) => Note(
        id: m['id'] as int,
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
        duration: Duration(milliseconds: m['duration_ms'] as int),
        audioFile: m['audio_file'] as String,
        transcript: m['transcript'] as String?,
        status: NoteStatus.values.firstWhere(
          (s) => s.name == m['status'],
          orElse: () => NoteStatus.pending,
        ),
      );
}

final _dayKeyFormat = DateFormat('yyyy-MM-dd');

/// Key used to group notes into day pages, e.g. "2026-12-16".
String dayKeyOf(DateTime t) => _dayKeyFormat.format(t);

DateTime dateFromDayKey(String key) => _dayKeyFormat.parse(key);

DateTime dateOnly(DateTime t) => DateTime(t.year, t.month, t.day);

/// Whole calendar days from [from] to [to]; safe across daylight saving changes.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(to.year, to.month, to.day)
    .difference(DateTime.utc(from.year, from.month, from.day))
    .inDays;

String formatDuration(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

String friendlyDayTitle(DateTime day, {DateTime? now}) {
  final diff = daysBetween(day, now ?? DateTime.now());
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return DateFormat('EEEE').format(day);
}
