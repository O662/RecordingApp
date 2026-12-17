import 'package:day_notes/data/note.dart';
import 'package:day_notes/services/transcriber.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('day helpers', () {
    test('dayKeyOf groups by local calendar day', () {
      expect(dayKeyOf(DateTime(2026, 12, 16, 0, 1)), '2026-12-16');
      expect(dayKeyOf(DateTime(2026, 12, 16, 23, 59)), '2026-12-16');
      expect(dateFromDayKey('2026-03-05'), DateTime(2026, 3, 5));
    });

    test('daysBetween counts calendar days, including across DST', () {
      expect(daysBetween(DateTime(2026, 3, 7, 23), DateTime(2026, 3, 9, 1)), 2);
      expect(daysBetween(DateTime(2026, 12, 16), DateTime(2026, 12, 16, 23)), 0);
      expect(daysBetween(DateTime(2026, 12, 31), DateTime(2027, 1, 1)), 1);
    });

    test('friendlyDayTitle', () {
      final now = DateTime(2026, 12, 16, 9);
      expect(friendlyDayTitle(DateTime(2026, 12, 16), now: now), 'Today');
      expect(friendlyDayTitle(DateTime(2026, 12, 15), now: now), 'Yesterday');
      expect(friendlyDayTitle(DateTime(2026, 12, 14), now: now), 'Monday');
    });

    test('formatDuration', () {
      expect(formatDuration(const Duration(seconds: 5)), '0:05');
      expect(formatDuration(const Duration(minutes: 3, seconds: 42)), '3:42');
    });
  });

  group('note mapping', () {
    test('round trips through a database row', () {
      final note = Note(
        createdAt: DateTime(2026, 12, 16, 14, 30),
        duration: const Duration(seconds: 12),
        audioFile: 'note_1.wav',
        transcript: 'Call the supplier about the pallets',
        status: NoteStatus.done,
      );
      final row = {...note.toMap(), 'id': 7};
      expect(row['day'], '2026-12-16');
      final back = Note.fromMap(row);
      expect(back.id, 7);
      expect(back.createdAt, note.createdAt);
      expect(back.duration, note.duration);
      expect(back.transcript, note.transcript);
      expect(back.status, NoteStatus.done);
    });
  });

  group('cleanTranscript', () {
    test('drops Whisper non-speech markers and extra whitespace', () {
      expect(cleanTranscript(' [BLANK_AUDIO] '), '');
      expect(cleanTranscript(' Order 40 boxes (wind blowing)  for Friday. '), 'Order 40 boxes for Friday.');
      expect(cleanTranscript('Room 12 (the big one) is free'), 'Room 12 (the big one) is free');
    });
  });
}
