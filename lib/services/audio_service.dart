import 'package:audioplayers/audioplayers.dart';

class AudioService {
  final AudioPlayer _player = AudioPlayer();

  Future<void> playChime() async {
    try {
      await _player.stop();
      await _player.play(AssetSource('audio/chime.wav'), volume: 0.85);
    } catch (_) {
      // Ses cihazı yoksa uygulama akışı bozulmasın.
    }
  }

  Future<void> dispose() => _player.dispose();
}
