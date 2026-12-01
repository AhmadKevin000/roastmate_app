// Spesifikasi skema SQLite v10: katalog seduh saja. Enam tabel dinamis pindah
// ke Supabase; DDL lokal tidak boleh lagi memuatnya.

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:pbl_sem5/core/database/schema.dart';

void main() {
  sqfliteFfiInit();
  setUpAll(() => databaseFactory = databaseFactoryFfi);

  late Database db;

  setUp(() async {
    db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: kSchemaVersion,
        onCreate: (db, _) async {
          for (final stmt in kCreateTableStatements) {
            await db.execute(stmt);
          }
          for (final stmt in kCreateIndexStatements) {
            await db.execute(stmt);
          }
        },
      ),
    );
  });

  tearDown(() async => db.close());

  test('versi skema 10', () {
    expect(kSchemaVersion, 10);
  });

  test('DDL memuat tepat 5 tabel katalog', () {
    final names = kCreateTableStatements
        .map((sql) => RegExp(r'CREATE TABLE (\w+)').firstMatch(sql)!.group(1))
        .toList();
    expect(names, <String>[
      'brew_methods',
      'brew_tools',
      'brew_method_tools',
      'brew_recipes',
      'meta',
    ]);
  });

  test('tabel dinamis cloud tidak ada di SQLite', () async {
    final names = (await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' ORDER BY name",
    )).map((row) => row['name'] as String).toList();

    expect(names, contains('brew_recipes'));
    for (final table in kCloudOnlyTables) {
      expect(names, isNot(contains(table)));
    }
    expect(names, isNot(contains('analyses')));
    expect(names, isNot(contains('user_brew_recipes')));
  });

  test('index katalog sesuai daftar kanonik', () {
    expect(kCreateIndexStatements, hasLength(3));
    expect(
      kCreateIndexStatements.join('\n'),
      allOf(
        contains('idx_recipes_method'),
        contains('idx_recipes_lookup'),
        contains('idx_method_tools_tool'),
      ),
    );
  });

  test('species katalog menerima Liberika dan menolak nilai asing', () async {
    await db.insert('brew_methods', <String, Object?>{
      'method_id': 'M001',
      'method_name': 'V60',
      'method_type': 'pour_over',
    });
    await db.insert('brew_recipes', <String, Object?>{
      'recipe_id': 'R001',
      'method_id': 'M001',
      'species': 'Liberika',
      'quality_profile': 'High',
      'roast_context': 'Light',
      'source': 'KB',
      'is_default': 1,
    });

    expect(
      db.insert('brew_recipes', <String, Object?>{
        'recipe_id': 'R002',
        'method_id': 'M001',
        'species': 'Unknown',
        'quality_profile': 'High',
        'roast_context': 'Light',
        'source': 'KB',
      }),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('CHECK quality_profile / roast_context tetap berlaku', () async {
    await db.insert('brew_methods', <String, Object?>{
      'method_id': 'M001',
      'method_name': 'V60',
      'method_type': 'pour_over',
    });
    const base = <String, Object?>{
      'recipe_id': 'R001',
      'method_id': 'M001',
      'species': 'Arabica',
      'quality_profile': 'Medium',
      'roast_context': 'Medium',
      'source': 'KB',
    };
    await db.insert('brew_recipes', base);

    expect(
      db.insert('brew_recipes', <String, Object?>{
        ...base,
        'recipe_id': 'R002',
        'quality_profile': 'Very High',
      }),
      throwsA(isA<DatabaseException>()),
    );
    expect(
      db.insert('brew_recipes', <String, Object?>{
        ...base,
        'recipe_id': 'R003',
        'roast_context': 'Extra Dark',
      }),
      throwsA(isA<DatabaseException>()),
    );
  });
}
