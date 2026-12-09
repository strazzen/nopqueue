import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'models.dart';
import 'strings.dart';

/// Plays the calls one after the other: highlight on screen, chime, then the voice (repeated as
/// configured). Without a text-to-speech engine for the language, the TV shows and chimes only.
/// Each call stays highlighted at least [minShow], so a burst of calls is still readable.
class Announcer {
  Announcer({required this.onShow});

  /// Called when a call becomes the highlighted one.
  final void Function(BoardCall call) onShow;

  static const minShow = Duration(seconds: 6);
  final FlutterTts _tts = FlutterTts();
  final AudioPlayer _player = AudioPlayer();
  final List<BoardCall> _queue = [];
  DeviceSettings _settings = DeviceSettings.fallback;
  String? _configuredLanguage;
  bool _running = false;
  bool _disposed = false;

  /// True when the TV has a speech engine for the configured language.
  bool voiceAvailable = false;

  Future<void> configure(DeviceSettings settings) async {
    _settings = settings;
    if (_configuredLanguage == settings.voiceLanguage) return;
    _configuredLanguage = settings.voiceLanguage;
    try {
      await _tts.awaitSpeakCompletion(true);
      final available = await _tts.isLanguageAvailable(settings.voiceLanguage);
      voiceAvailable = available == true || available == 1;
      if (voiceAvailable) {
        await _tts.setLanguage(settings.voiceLanguage);
        await _tts.setSpeechRate(0.45); // slower than default: read across a waiting room
        await _tts.setVolume(1.0);
      }
    } catch (e) {
      voiceAvailable = false;
      debugPrint('TTS not available: $e');
    }
    await _player.setReleaseMode(ReleaseMode.stop);
  }

  void enqueue(BoardCall call) {
    if (_queue.any((c) => c.key == call.key)) return;
    _queue.add(call);
    if (!_running) unawaited(_run());
  }

  Future<void> test(BoardCall sample) async {
    enqueue(sample);
  }

  Future<void> _run() async {
    _running = true;
    while (_queue.isNotEmpty && !_disposed) {
      final call = _queue.removeAt(0);
      onShow(call);
      final shown = Stopwatch()..start();
      try {
        if (_settings.chimeEnabled) await _chime();
        if (_settings.voiceEnabled && voiceAvailable) {
          final text = BoardStrings.of(_settings.voiceLanguage).announcement(call.number, call.counterName);
          for (var i = 0; i < _settings.voiceRepeat; i++) {
            await _tts.speak(text).timeout(const Duration(seconds: 15), onTimeout: () => null);
            if (i < _settings.voiceRepeat - 1) await Future<void>.delayed(const Duration(milliseconds: 900));
          }
        }
      } catch (e) {
        debugPrint('Announcement failed: $e');
      }
      final rest = minShow - shown.elapsed;
      if (rest > Duration.zero && _queue.isNotEmpty) await Future<void>.delayed(rest);
    }
    _running = false;
  }

  Future<void> _chime() async {
    final done = _player.onPlayerComplete.first;
    await _player.play(AssetSource('sounds/chime.wav'));
    await done.timeout(const Duration(seconds: 4), onTimeout: () {});
  }

  Future<void> dispose() async {
    _disposed = true;
    await _tts.stop();
    await _player.dispose();
  }
}
