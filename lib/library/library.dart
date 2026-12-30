import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import '../models/track.dart';

const audioExt = {'.mp3', '.wav', '.flac', '.m4a'};

class Library {
  Library(this.temp, {this.settle = const Duration(seconds: 5), this.cache});
  final Directory temp; // app-private
  final Duration settle; // skip files that may still be copying
  final HashCache? cache;
  String? folder;
  List<Track> tracks = [];

  Future<List<Track>> scan() async {
    final dir = folder;
    if (dir == null) return tracks = [];
    final found = <Track>[];
    await for (final f in Directory(dir).list(recursive: true, followLinks: false)) {
      if (f is! File || !audioExt.contains(p.extension(f.path).toLowerCase())) continue;
      final s = await f.stat();
      if (DateTime.now().difference(s.modified) < settle) continue;
      final key = '${f.path}|${s.size}|${s.modified.millisecondsSinceEpoch}';
      var hash = await cache?.get(key);
      if (hash == null) {
        hash = (await sha256.bind(f.openRead()).first).toString();
        await cache?.put(key, hash);
      }
      found.add(Track(f.path, p.basename(f.path), hash));
    }
    found.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return tracks = found;
  }

  File get _marker => File(p.join(temp.path, 'copying'));

  /// Removes a half-written file left by a crash.
  Future<void> recover() async {
    if (!await _marker.exists()) return;
    final f = File(await _marker.readAsString());
    if (await f.exists()) await f.delete();
    await _marker.delete();
  }

  /// Saves a stream only if its SHA-256 matches. Never overwrites.
  Future<void> receive(String name, String hash, Stream<List<int>> data) async {
    final part = File(p.join(temp.path, '$hash.part'));
    try {
      final out = part.openWrite();
      try {
        await out.addStream(data);
      } finally {
        await out.close();
      }
      if ((await sha256.bind(part.openRead()).first).toString() != hash) {
        throw const FileSystemException('Verification failed');
      }
      final safe = p.posix.basename(name.replaceAll('\\', '/')).replaceAll(RegExp(r'[<>:"|?*\x00-\x1f]'), '_');
      final ext = p.extension(safe).toLowerCase();
      if (!audioExt.contains(ext)) throw const FileSystemException('Not audio');
      final stem = p.basenameWithoutExtension(safe);
      var target = File(p.join(folder!, safe));
      for (var i = 1; await target.exists(); i++) {
        target = File(p.join(folder!, '$stem ($i)$ext'));
      }
      await _marker.writeAsString(target.path, flush: true);
      try {
        await part.copy(target.path);
      } catch (_) {
        if (await target.exists()) await target.delete();
        rethrow;
      }
      await _marker.delete();
    } finally {
      if (await part.exists()) await part.delete();
    }
  }
}

abstract class HashCache {
  Future<String?> get(String key);
  Future<void> put(String key, String hash);
}
