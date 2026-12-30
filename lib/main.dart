import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:nsd/nsd.dart' as nsd;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'library/library.dart';
import 'player/player.dart';
import 'storage/store.dart';
import 'sync/sync.dart';
import 'ui/home.dart';

const type = '_syncwave._tcp';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isAndroid) await [Permission.audio, Permission.storage].request();
  final dir = await getApplicationSupportDirectory();
  final store = await Store.open(dir.path);
  final library = Library(dir, cache: store)..folder = await store.get('folder');
  await library.recover();
  var key = await store.get('key');
  if (key == null) {
    final r = Random.secure();
    key = List.generate(16, (_) => r.nextInt(16).toRadixString(16)).join();
    await store.put('key', key);
  }
  final status = ValueNotifier('Starting…');
  final sync = Sync(library, key, (s) => status.value = s);
  final version = ValueNotifier(0);

  Future<void> refresh() async {
    try {
      await library.scan();
      version.value++;
    } catch (_) {
      status.value = 'Cannot read the music folder';
    }
  }

  Future<void> pick() async {
    final path = await FilePicker.platform.getDirectoryPath();
    if (path == null) return;
    library.folder = path;
    await store.put('folder', path);
    await refresh();
  }

  Future<void> pair(BuildContext context) async {
    final field = TextEditingController(text: sync.key);
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Pairing code'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('On the phone, enter the code shown on the PC.'),
          TextField(controller: field),
        ]),
        actions: [
          TextButton(
              onPressed: () async {
                final v = field.text.trim().toLowerCase();
                if (v.length < 16) return;
                sync.key = v;
                await store.put('key', v);
                if (c.mounted) Navigator.pop(c);
              },
              child: const Text('Save')),
        ],
      ),
    );
  }

  runApp(MaterialApp(
    title: 'SYNCWAVE',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal, brightness: Brightness.dark)),
    home: ValueListenableBuilder(
      valueListenable: version,
      builder: (_, __, ___) => Home(library, player, status, pick: pick, pair: pair),
    ),
  ));
  await refresh();

  try {
    if (Platform.isWindows) {
      await sync.serve();
      await nsd.register(const nsd.Service(name: 'SYNCWAVE', type: type, port: 47800));
      status.value = 'Waiting for phone';
      Timer.periodic(const Duration(seconds: 10), (_) => refresh());
    } else {
      final found = await nsd.startDiscovery(type, ipLookupType: nsd.IpLookupType.v4);
      status.value = 'Looking for PC';
      var busy = false;
      Timer.periodic(const Duration(seconds: 10), (_) async {
        if (busy) return;
        busy = true;
        if (found.services.isEmpty) status.value = 'PC not found';
        for (final s in List.of(found.services)) {
          final a = s.addresses;
          if (a != null && a.isNotEmpty && s.port != null) await sync.run(a.first.address, s.port!);
        }
        await refresh();
        busy = false;
      });
    }
  } catch (e) {
    status.value = 'Sync unavailable: $e';
  }
}

final player = Player();
