import 'package:flutter/widgets.dart';

import 'data/notes_repository.dart';
import 'services/launch_channel.dart';
import 'services/playback.dart';
import 'services/transcriber.dart';

/// Requests to open the recorder, e.g. from the "Quick Note" shortcut while
/// the phone is unlocked. Kept pending until the home screen takes it.
class RecordRequests extends ChangeNotifier {
  bool _pending = false;

  void request() {
    _pending = true;
    notifyListeners();
  }

  bool take() {
    final p = _pending;
    _pending = false;
    return p;
  }
}

/// Gives every screen access to the app's services.
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.repo,
    required this.transcriber,
    required this.launch,
    required this.playback,
    required this.recordRequests,
    required super.child,
  });

  final NotesRepository repo;
  final Transcriber transcriber;
  final LaunchChannel launch;
  final Playback playback;
  final RecordRequests recordRequests;

  static AppScope of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!;

  @override
  bool updateShouldNotify(AppScope oldWidget) => false;
}
