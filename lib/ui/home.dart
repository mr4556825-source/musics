import 'package:flutter/material.dart';
import '../library/library.dart';
import '../player/player.dart';

class Home extends StatelessWidget {
  const Home(this.library, this.player, this.status, {super.key, required this.pick, required this.pair});
  final Library library;
  final Player player;
  final ValueNotifier<String> status;
  final VoidCallback pick;
  final void Function(BuildContext) pair;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('SYNCWAVE'), actions: [
          IconButton(onPressed: () => pair(context), icon: const Icon(Icons.link), tooltip: 'Pair'),
          IconButton(onPressed: pick, icon: const Icon(Icons.folder_open), tooltip: 'Music folder'),
        ]),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(children: [
                ValueListenableBuilder(
                    valueListenable: status,
                    builder: (_, String s, __) => Text(s, style: Theme.of(context).textTheme.bodySmall)),
                Expanded(
                  child: StreamBuilder(
                    stream: player.audio.currentIndexStream,
                    builder: (_, __) => ListView.builder(
                      itemCount: library.tracks.length,
                      itemBuilder: (_, i) {
                        final t = library.tracks[i];
                        return ListTile(
                          title: Text(t.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                          selected: t.path == player.current?.path,
                          onTap: () => player.start(library.tracks, i),
                        );
                      },
                    ),
                  ),
                ),
                StreamBuilder(
                  stream: player.audio.positionStream,
                  builder: (_, __) {
                    final total = player.audio.duration?.inMilliseconds ?? 0;
                    final pos = player.audio.position.inMilliseconds.clamp(0, total);
                    return Column(children: [
                      Text(player.current?.name ?? 'Nothing playing', maxLines: 1),
                      Slider(
                        value: pos.toDouble(),
                        max: total == 0 ? 1 : total.toDouble(),
                        onChanged: (v) => player.audio.seek(Duration(milliseconds: v.round())),
                      ),
                    ]);
                  },
                ),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  IconButton(onPressed: player.audio.seekToPrevious, icon: const Icon(Icons.skip_previous)),
                  StreamBuilder(
                    stream: player.audio.playingStream,
                    builder: (_, __) => IconButton.filled(
                      iconSize: 40,
                      onPressed: () => player.audio.playing ? player.audio.pause() : player.audio.play(),
                      icon: Icon(player.audio.playing ? Icons.pause : Icons.play_arrow),
                    ),
                  ),
                  IconButton(onPressed: player.audio.seekToNext, icon: const Icon(Icons.skip_next)),
                ]),
                const SizedBox(height: 12),
              ]),
            ),
          ),
        ),
      );
}
