import 'dart:io';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite/sqflite.dart' as mobile;
import 'package:path/path.dart' as p;
import '../library/library.dart';

class Store implements HashCache {
  Store._(this.db);
  final Database db;

  static Future<Store> open(String dir) async {
    final factory = Platform.isWindows ? databaseFactoryFfi : mobile.databaseFactory;
    if (Platform.isWindows) sqfliteFfiInit();
    final db = await factory.openDatabase(p.join(dir, 'syncwave.db'),
        options: OpenDatabaseOptions(
            version: 1,
            onCreate: (d, _) => d.execute('CREATE TABLE kv(k TEXT PRIMARY KEY, v TEXT)')));
    return Store._(db);
  }

  @override
  Future<String?> get(String key) async {
    final r = await db.query('kv', where: 'k = ?', whereArgs: [key]);
    return r.isEmpty ? null : r.first['v'] as String;
  }

  @override
  Future<void> put(String key, String value) => db.insert('kv', {'k': key, 'v': value},
      conflictAlgorithm: ConflictAlgorithm.replace);
}
