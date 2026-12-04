import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// Plays crisp local UI feedback SFX (correct, wrong, complete, chest) + haptics.
class SfxService {
  static final AudioPlayer _player = AudioPlayer();

  static Future<void> _play(String assetPath) async {
    try {
      await _player.stop();
      await _player.play(AssetSource(assetPath));
    } catch (_) {}
  }

  static Future<void> correct() async {
    HapticFeedback.lightImpact();
    await _play('sfx/correct.wav');
  }

  static Future<void> wrong() async {
    HapticFeedback.vibrate();
    await _play('sfx/wrong.wav');
  }

  static Future<void> complete() async {
    HapticFeedback.mediumImpact();
    await _play('sfx/complete.wav');
  }

  static Future<void> chest() async {
    HapticFeedback.mediumImpact();
    await _play('sfx/chest.wav');
  }
}
