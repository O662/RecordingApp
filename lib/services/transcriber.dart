import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

import '../data/note.dart';
import '../data/notes_repository.dart';

enum ModelState { checking, missing, downloading, ready, error }

/// Transcribes recordings on the phone with Whisper (no audio leaves the device).
///
/// Notes are saved as [NoteStatus.pending] and picked up here one at a time,
/// so recordings made before the model was downloaded, or while the app was
/// closed mid-transcription, are transcribed later automatically.
class Transcriber extends ChangeNotifier {
  Transcriber(this._repo);

  /// English-only "base" model: a good balance of accuracy and speed on phones.
  static const WhisperModel model = WhisperModel.baseEn;

  static int get modelSizeMb => (model.sizeBytes / 1000000).round();

  final NotesRepository _repo;
  final WhisperController _whisper = WhisperController();

  ModelState state = ModelState.checking;
  String? error;

  /// Ids of notes currently being transcribed.
  final Set<int> inProgress = {};
  bool _draining = false;

  Future<void> init() async {
    state = await _modelOnDisk() ? ModelState.ready : ModelState.missing;
    notifyListeners();
    await processPending();
  }

  Future<bool> _modelOnDisk() async {
    final file = File(await _whisper.getPath(model));
    return await file.exists() && await file.length() == model.sizeBytes;
  }

  Future<void> downloadModel() async {
    if (state == ModelState.downloading || state == ModelState.ready) return;
    state = ModelState.downloading;
    error = null;
    notifyListeners();
    try {
      await _whisper.downloadModel(model);
      state = ModelState.ready;
    } catch (e) {
      state = ModelState.error;
      error = e.toString();
    }
    notifyListeners();
    await processPending();
  }

  /// Transcribes every pending note, oldest first. Safe to call often.
  Future<void> processPending() async {
    if (state != ModelState.ready || _draining) return;
    _draining = true;
    try {
      while (true) {
        final pending = await _repo.pendingNotes();
        if (pending.isEmpty) break;
        await _transcribe(pending.first);
      }
    } finally {
      _draining = false;
      await _whisper.releaseModel();
    }
  }

  Future<void> retry(Note note) async {
    await _repo.setTranscript(note.id!, note.transcript, NoteStatus.pending);
    await processPending();
  }

  Future<void> _transcribe(Note note) async {
    final id = note.id!;
    inProgress.add(id);
    notifyListeners();
    try {
      final path = _repo.audioPathOf(note);
      if (!await File(path).exists()) {
        await _repo.setTranscript(id, null, NoteStatus.failed);
        return;
      }
      final result = await _whisper.transcribe(
        model: model,
        audioPath: path,
        lang: 'en',
        // Keeps a misheard phrase from repeating through long recordings.
        maxContext: 0,
        suppressNonSpeechTokens: true,
        // Back-to-back notes reuse the loaded model; released after the queue.
        keepModelLoaded: true,
      );
      if (result == null) {
        await _repo.setTranscript(id, null, NoteStatus.failed);
      } else {
        await _repo.setTranscript(id, cleanTranscript(result.transcription.text), NoteStatus.done);
      }
    } catch (e) {
      debugPrint('Transcription failed for note $id: $e');
      await _repo.setTranscript(id, null, NoteStatus.failed);
    } finally {
      inProgress.remove(id);
      notifyListeners();
    }
  }
}

/// Removes Whisper's non-speech markers such as "[BLANK_AUDIO]" or "(wind)"
/// and tidies whitespace.
String cleanTranscript(String raw) => raw
    .replaceAll(RegExp(r'\[[^\]]*\]'), ' ')
    .replaceAll(RegExp(r'\((?:[^)]*?(?:music|noise|silence|blank|inaudible|wind|static|sound|beep|click)[^)]*)\)', caseSensitive: false), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();
