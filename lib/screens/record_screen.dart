import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:record/record.dart';

import '../app_scope.dart';
import '../data/note.dart';

/// Starts recording as soon as it opens.
///
/// The note is saved when the user taps "Save", presses back, or the screen
/// goes away (e.g. the power button). [onFinished] receives the saved note,
/// or null if it was discarded.
class RecordScreen extends StatefulWidget {
  const RecordScreen({super.key, required this.onFinished, this.overLockScreen = false});

  final void Function(Note? saved) onFinished;
  final bool overLockScreen;

  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

enum _Phase { starting, recording, saving, error }

class _RecordScreenState extends State<RecordScreen> {
  static const _minDuration = Duration(milliseconds: 800);

  final AudioRecorder _recorder = AudioRecorder();
  late final AppLifecycleListener _lifecycle;

  _Phase _phase = _Phase.starting;
  String? _error;
  String? _path;
  DateTime? _startedAt;
  Duration _elapsed = Duration.zero;
  double _level = 0;
  Timer? _ticker;
  StreamSubscription<Amplitude>? _ampSub;

  // Cached so it is still usable in dispose().
  late AppScope _scope;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scope = AppScope.of(context);
  }

  @override
  void initState() {
    super.initState();
    // Leaving the screen (power button, home, notification) saves the note.
    _lifecycle = AppLifecycleListener(onHide: () => _stop(save: true));
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    try {
      if (!await _recorder.hasPermission()) {
        _fail(widget.overLockScreen
            ? 'Microphone access is needed. Unlock your phone and open Day Notes once to allow it.'
            : 'Microphone access is needed to record notes. Allow it in Settings > Apps > Day Notes > Permissions.');
        return;
      }
      final startedAt = DateTime.now();
      final path = _scope.repo.newAudioPath(startedAt);
      // 16 kHz mono WAV is exactly what Whisper wants, so no conversion is needed.
      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.wav, sampleRate: 16000, numChannels: 1),
        path: path,
      );
      if (!mounted) return;
      _path = path;
      _startedAt = startedAt;
      unawaited(_scope.launch.setKeepScreenOn(true));
      HapticFeedback.mediumImpact();
      _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
        setState(() => _elapsed = DateTime.now().difference(startedAt));
      });
      _ampSub = _recorder.onAmplitudeChanged(const Duration(milliseconds: 100)).listen((a) {
        // dBFS (-160..0) -> 0..1, treating -50 dB as silence.
        setState(() => _level = ((a.current + 50) / 50).clamp(0.0, 1.0));
      });
      setState(() => _phase = _Phase.recording);
    } catch (e) {
      _fail('Could not start recording: $e');
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _phase = _Phase.error;
      _error = message;
    });
  }

  Future<void> _stop({required bool save}) async {
    if (_phase != _Phase.recording) return;
    setState(() => _phase = _Phase.saving);
    _ticker?.cancel();
    await _ampSub?.cancel();
    unawaited(_scope.launch.setKeepScreenOn(false));

    final scope = _scope;
    try {
      if (!save) {
        await _recorder.cancel();
        widget.onFinished(null);
        return;
      }
      final path = await _recorder.stop() ?? _path;
      final duration = DateTime.now().difference(_startedAt!);
      if (path == null || duration < _minDuration) {
        if (path != null) await _deleteQuietly(path);
        widget.onFinished(null);
        return;
      }
      final note = await scope.repo.insert(Note(
        createdAt: _startedAt!,
        duration: duration,
        audioFile: p.basename(path),
      ));
      HapticFeedback.lightImpact();
      unawaited(scope.transcriber.processPending());
      widget.onFinished(note);
    } catch (e) {
      _fail('Could not save the recording: $e');
    }
  }

  Future<void> _deleteQuietly(String path) async {
    try {
      await File(path).delete();
    } catch (_) {}
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _ticker?.cancel();
    _ampSub?.cancel();
    if (_phase == _Phase.recording) {
      // Removed mid-recording (rare): still keep what was said.
      final scope = _scope;
      final startedAt = _startedAt!;
      _recorder.stop().then((path) async {
        if (path == null) return;
        await scope.repo.insert(Note(
          createdAt: startedAt,
          duration: DateTime.now().difference(startedAt),
          audioFile: p.basename(path),
        ));
        unawaited(scope.transcriber.processPending());
      }).whenComplete(_recorder.dispose);
      unawaited(scope.launch.setKeepScreenOn(false));
    } else {
      _recorder.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final recording = _phase == _Phase.recording;

    return PopScope(
      canPop: !recording,
      // Back while recording = save, never lose a note by accident.
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _stop(save: true);
      },
      child: Scaffold(
        backgroundColor: scheme.surfaceContainerLowest,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: switch (_phase) {
              _Phase.error => _ErrorView(
                  message: _error ?? 'Something went wrong.',
                  onClose: () => widget.onFinished(null),
                ),
              _ => Column(
                  children: [
                    const Spacer(),
                    Text(
                      switch (_phase) {
                        _Phase.starting => 'Starting…',
                        _Phase.saving => 'Saving…',
                        _ => 'Listening',
                      },
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 32),
                    _LevelOrb(level: recording ? _level : 0, active: recording),
                    const SizedBox(height: 32),
                    Text(
                      formatDuration(_elapsed),
                      style: Theme.of(context).textTheme.displayMedium?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                    const Spacer(),
                    SizedBox(
                      width: double.infinity,
                      height: 72,
                      child: FilledButton.icon(
                        onPressed: recording ? () => _stop(save: true) : null,
                        icon: const Icon(Icons.stop_rounded, size: 32),
                        label: const Text('Save note', style: TextStyle(fontSize: 20)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: recording ? () => _stop(save: false) : null,
                      child: const Text('Discard'),
                    ),
                    if (widget.overLockScreen)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Tip: pressing the power button also saves.',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ),
                  ],
                ),
            },
          ),
        ),
      ),
    );
  }
}

class _LevelOrb extends StatelessWidget {
  const _LevelOrb({required this.level, required this.active});

  final double level;
  final bool active;

  @override
  Widget build(BuildContext context) {
    const red = Color(0xFFE53935);
    final size = 140 + 60 * level;
    return SizedBox(
      width: 220,
      height: 220,
      child: Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active ? red.withValues(alpha: 0.18) : Colors.grey.withValues(alpha: 0.15),
          ),
          child: Center(
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(shape: BoxShape.circle, color: active ? red : Colors.grey),
              child: const Icon(Icons.mic, color: Colors.white, size: 56),
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onClose});

  final String message;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.mic_off, size: 64, color: Theme.of(context).colorScheme.error),
          const SizedBox(height: 16),
          Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 24),
          FilledButton(onPressed: onClose, child: const Text('Close')),
        ],
      ),
    );
  }
}
