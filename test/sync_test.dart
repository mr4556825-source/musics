import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:syncwave/library/library.dart';
import 'package:syncwave/sync/sync.dart';

void main() {
  test('two-way sync, no duplicates, bad data rejected, unknown rejected', () async {
    final root = await Directory.systemTemp.createTemp();
    Future<Library> make(String n) async {
      final music = await Directory('${root.path}/$n').create();
      final tmp = await Directory('${root.path}/${n}tmp').create();
      return Library(tmp, settle: Duration.zero)..folder = music.path;
    }

    final pc = await make('pc'), phone = await make('phone');
    await File('${pc.folder}/a.mp3').writeAsString('aaa');
    await File('${phone.folder}/b.mp3').writeAsString('bbb');
    final server = await Sync(pc, 'k' * 16, (_) {}).serve(0);
    final client = Sync(phone, 'k' * 16, (_) {});
    await client.run('127.0.0.1', server.port);
    await client.run('127.0.0.1', server.port);
    expect((await pc.scan()).length, 2);
    expect((await phone.scan()).length, 2);

    await expectLater(phone.receive('c.mp3', '0' * 64, Stream.value([1])), throwsA(anything));
    expect((await phone.scan()).length, 2);

    await File('${pc.folder}/d.mp3').writeAsString('ddd');
    client.key = 'x' * 16;
    await client.run('127.0.0.1', server.port);
    expect((await phone.scan()).length, 2);
    await server.close(force: true);
  });
}
