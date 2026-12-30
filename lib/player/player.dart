import 'package:just_audio/just_audio.dart';
import '../models/track.dart';

class Player {
  final audio = AudioPlayer();
  List<Track> queue = [];

  Track? get current {
    final i = audio.currentIndex;
    return i == null || i >= queue.length ? null : queue[i];
  }

  Future<void> start(List<Track> tracks, int index) async {
    queue = List.of(tracks);
    await audio.setAudioSources([for (final t in queue) AudioSource.file(t.path)], initialIndex: index);
    audio.play();
  }
}
