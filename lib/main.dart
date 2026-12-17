import 'dart:async';

import 'package:flutter/material.dart';

import 'app_scope.dart';
import 'data/notes_repository.dart';
import 'screens/home_screen.dart';
import 'screens/locked_session_screen.dart';
import 'services/launch_channel.dart';
import 'services/playback.dart';
import 'services/transcriber.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final launch = LaunchChannel();
  // Decide before the first frame whether we're over the lock screen, so notes
  // are never drawn there, not even for one frame.
  final quickRecord = await launch.consumeQuickRecord();
  final overLockScreen = quickRecord && await launch.isLocked();

  final repo = await NotesRepository.open();
  final transcriber = Transcriber(repo);
  final requests = RecordRequests();
  if (quickRecord && !overLockScreen) requests.request();

  runApp(AppScope(
    repo: repo,
    transcriber: transcriber,
    launch: launch,
    playback: Playback(),
    recordRequests: requests,
    child: DayNotesApp(startOverLockScreen: overLockScreen),
  ));

  unawaited(transcriber.init());
}

ThemeData _theme(Brightness brightness) => ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo, brightness: brightness),
      useMaterial3: true,
    );

class DayNotesApp extends StatefulWidget {
  const DayNotesApp({super.key, required this.startOverLockScreen});

  final bool startOverLockScreen;

  @override
  State<DayNotesApp> createState() => _DayNotesAppState();
}

class _DayNotesAppState extends State<DayNotesApp> {
  late bool _overLockScreen = widget.startOverLockScreen;
  int _session = 0;

  /// Covers the notes whenever the app is in the background, so they can't
  /// show in the app switcher or flash over the lock screen when the
  /// "Quick Note" shortcut brings the app back.
  bool _covered = false;

  late final AppLifecycleListener _lifecycle;
  late AppScope _scope;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () => setState(() => _covered = true),
      onShow: _onShow,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scope = AppScope.of(context);
    _scope.launch.onQuickRecord = _onQuickRecord;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _onShow() async {
    if (!await _scope.launch.isLocked()) {
      // Phone is unlocked: it's safe to show notes.
      setState(() {
        _overLockScreen = false;
        _covered = false;
      });
      unawaited(_scope.transcriber.processPending());
    }
  }

  Future<void> _onQuickRecord() async {
    if (await _scope.launch.isLocked()) {
      setState(() {
        _overLockScreen = true;
        _session++;
      });
    } else {
      setState(() {
        _overLockScreen = false;
        _covered = false;
      });
      _scope.recordRequests.request();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_overLockScreen) {
      return MaterialApp(
        key: const ValueKey('locked'),
        debugShowCheckedModeBanner: false,
        title: 'Day Notes',
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        home: LockedSessionScreen(
          key: ValueKey(_session),
          onUnlocked: () => setState(() {
            _overLockScreen = false;
            _covered = false;
          }),
        ),
      );
    }

    return Stack(
      textDirection: TextDirection.ltr,
      children: [
        MaterialApp(
          key: const ValueKey('main'),
          debugShowCheckedModeBanner: false,
          title: 'Day Notes',
          theme: _theme(Brightness.light),
          darkTheme: _theme(Brightness.dark),
          home: const HomeScreen(),
        ),
        if (_covered)
          Positioned.fill(
            child: ColoredBox(
              color: MediaQuery.platformBrightnessOf(context) == Brightness.dark ? Colors.black : Colors.white,
            ),
          ),
      ],
    );
  }
}
