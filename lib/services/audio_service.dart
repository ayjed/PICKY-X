import 'dart:async';

import 'package:flutter/services.dart';
import 'local_preferences_service.dart';

/// Service managing offline sound effects and haptic feedback.
class AudioService {
  final LocalPreferencesService _prefsService;

  AudioService(this._prefsService);

  bool get isSoundEnabled => _prefsService.isSoundEnabled;

  /// Card flip audio and light haptic feedback
  Future<void> playFlip() async {
    try {
      await HapticFeedback.selectionClick();
    } catch (_) {
      // Haptics unavailable on device, ignore
    }
  }

  /// Match found audio and positive haptic feedback
  Future<void> playMatch() async {
    try {
      await HapticFeedback.mediumImpact();
    } catch (_) {
      // Haptics unavailable on device, ignore
    }
  }

  int _pattern = 0;
  Timer? _delay;
  Completer<void>? _pending;

  /// Stop queued pulses and let any awaiting game callback check its session.
  void cancelFeedback() {
    _pattern++;
    _delay?.cancel();
    _delay = null;
    _pending?.complete();
    _pending = null;
  }

  Future<void> _playPattern(
    Duration gap,
    List<Future<void> Function()> pulses,
  ) async {
    cancelFeedback();
    final pattern = _pattern;
    try {
      for (var i = 0; i < pulses.length; i++) {
        if (i > 0) {
          final pending = Completer<void>();
          _pending = pending;
          _delay = Timer(gap, () {
            _pending = null;
            _delay = null;
            pending.complete();
          });
          await pending.future;
          if (pattern != _pattern) return;
        }
        await pulses[i]();
        if (pattern != _pattern) return;
      }
    } catch (_) {
      // Haptics unavailable on device, ignore
    }
  }

  Future<void> playMismatch() => _playPattern(
        const Duration(milliseconds: 100),
        [HapticFeedback.lightImpact, HapticFeedback.lightImpact],
      );

  Future<void> playWin() => _playPattern(
        const Duration(milliseconds: 150),
        [
          HapticFeedback.heavyImpact,
          HapticFeedback.mediumImpact,
          HapticFeedback.heavyImpact,
        ],
      );
}
