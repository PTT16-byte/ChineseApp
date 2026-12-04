import 'package:audioplayers/audioplayers.dart';
import '../config/api_config.dart';

class AudioService {
  static final AudioPlayer _player = AudioPlayer();

  static Future<void> playPath(String? relativeOrFullUrl, {double rate = 1.0}) async {
    if (relativeOrFullUrl == null || relativeOrFullUrl.isEmpty) return;
    try {
      final url = relativeOrFullUrl.startsWith('http')
          ? relativeOrFullUrl
          : '${await ApiConfig.getBaseUrl()}$relativeOrFullUrl';
      await _player.stop();
      await _player.setPlaybackRate(rate);
      await _player.play(UrlSource(url));
    } catch (_) {
      // Silently ignore when offline or audio unavailable
    }
  }
}
