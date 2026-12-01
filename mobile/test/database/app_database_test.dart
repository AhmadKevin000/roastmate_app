// Integrasi `AppDatabase` v10: buka database nyata, seed KB idempoten, dan
// upgrade v9 → v10 membuang tabel dinamis (data dev lama tidak dimigrasi).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;

import 'package:pbl_sem5/core/database/app_database.dart';
import 'package:pbl_sem5/core/database/schema.dart';

Future<Set<String>> _tableNames(Database db) async {
  final rows = await db.rawQuery(
    "SELECT name FROM sqlite_master WHERE type='table' "
    "AND name NOT LIKE 'sqlite_%'",
  );
  return rows.map((r) => r['name'] as String).toSet();
}

Future<Set<String>> _indexNames(Database db) async {
  final rows = await db.rawQuery(
    "SELECT name FROM sqlite_master WHERE type='index' "
    "AND name NOT LIKE 'sqlite_%'",
  );
  return rows.map((r) => r['name'] as String).toSet();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  setUpAll(() => databaseFactory = databaseFactoryFfi);

  Future<String> dbPath() async =>
      p.join(await getDatabasesPath(), kDatabaseName);

  Future<void> reset() async {
    await AppDatabase.instance.close();
    final file = File(await dbPath());
    if (file.existsSync()) file.deleteSync();
  }

  setUp(reset);
  tearDown(reset);

  test('onCreate membentuk katalog + meta (v10)', () async {
    final db = await AppDatabase.instance.database;

    expect(await _tableNames(db), <String>{
      'brew_methods',
      'brew_tools',
      'brew_method_tools',
      'brew_recipes',
      'meta',
    });
    expect(await _indexNames(db), <String>{
      'idx_recipes_method',
      'idx_recipes_lookup',
      'idx_method_tools_tool',
    });

    final meta = await db.query('meta');
    final values = {for (final r in meta) r['key'] as String: r['value'] as String};
    expect(values[kMetaSchemaVersion], '10');
    expect(values[kMetaKbVersion], isNotNull);
  });

  test('seeder KB idempoten', () async {
    final db = await AppDatabase.instance.database;
    final first = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM brew_recipes'),
    );
    expect(first, greaterThan(0));

    await AppDatabase.instance.close();
    final reopened = await AppDatabase.instance.database;
    final second = Sqflite.firstIntValue(
      await reopened.rawQuery('SELECT COUNT(*) FROM brew_recipes'),
    );
    expect(second, first);
  });

  test('upgrade v9 → v10 membuang tabel dinamis', () async {
    final legacy = await databaseFactory.openDatabase(
      await dbPath(),
      options: OpenDatabaseOptions(
        version: 9,
        onCreate: (db, _) async {
          for (final stmt in kCreateTableStatements) {
            await db.execute(stmt);
          }
          await db.execute('''
            CREATE TABLE analyses (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT
            )
          ''');
          await db.execute('''
            CREATE TABLE user_brew_recipes (
              recipe_id TEXT PRIMARY KEY,
              name TEXT
            )
          ''');
          await db.execute('''
            CREATE TABLE sync_deletes (uuid TEXT PRIMARY KEY)
          ''');
          await db.insert('meta', <String, Object?>{
            'key': kMetaSchemaVersion,
            'value': '9',
          });
        },
      ),
    );
    await legacy.close();

    final db = await AppDatabase.instance.database;
    final names = await _tableNames(db);
    expect(names, isNot(contains('analyses')));
    expect(names, isNot(contains('user_brew_recipes')));
    expect(names, isNot(contains('sync_deletes')));
    expect(names, contains('brew_recipes'));
  });
}
