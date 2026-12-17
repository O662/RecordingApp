import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

/// One shared player so only one note plays at a time.
class Playback extends ChangeNotifier {
  Playback() {
    _player.playerStateStream.listen((s) {
      if (s.processingState == ProcessingState.completed) {
        _player.stop();
        currentId = null;
        playing = false;
      } else {
        playing = s.playing;
      }
      notifyListeners();
    });
  }

  final AudioPlayer _player = AudioPlayer();

  int? currentId;
  bool playing = false;

  bool isPlaying(int? noteId) => playing && noteId != null && currentId == noteId;

  Future<void> toggle(int noteId, String path) async {
    if (isPlaying(noteId)) {
      await _player.pause();
      return;
    }
    try {
      if (currentId != noteId) {
        currentId = noteId;
        await _player.setFilePath(path);
      }
      // Not awaited: play() completes only when playback ends.
      _player.play();
    } catch (e) {
      debugPrint('Playback failed: $e');
      currentId = null;
    }
    notifyListeners();
  }

  Future<void> stop() async {
    await _player.stop();
    currentId = null;
    notifyListeners();
  }
}
