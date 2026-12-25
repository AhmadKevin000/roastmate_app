// Uji seed KB Plan E: 5 metode, 20 resep, versi 1.4, dan data AeroPress /
// Moka Pot / Tubruk-Low sesuai `brewing_knowledge.json`.

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart'
    show Database, databaseFactory, inMemoryDatabasePath, openDatabase;
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;

import 'package:pbl_sem5/core/database/knowledge_base_seeder.dart';
import 'package:pbl_sem5/core/database/schema.dart';
import 'package:pbl_sem5/features/brew/data/repositories/brewing_repository_impl.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late Database db;

  setUp(() async {
    databaseFactory = databaseFactoryFfi;
    db = await openDatabase(
      inMemoryDatabasePath,
      version: kSchemaVersion,
      onConfigure: (d) => d.execute('PRAGMA foreign_keys = ON'),
      onCreate: (d, _) async {
        for (final stmt in kCreateTableStatements) {
          await d.execute(stmt);
        }
        for (final stmt in kCreateIndexStatements) {
          await d.execute(stmt);
        }
      },
    );
    await KnowledgeBaseSeeder(db).seedIfEmpty();
  });

  tearDown(() async {
    await db.close();
  });

  test('KB terisi 5 metode, 20 resep, 13 tool, versi 1.4', () async {
    final repo = BrewingRepositoryImpl(database: db);

    expect(await repo.getMethods(), hasLength(5));
    expect(await repo.getAllTools(), hasLength(13));

    final recipeCount = await db.rawQuery('SELECT COUNT(*) AS c FROM brew_recipes');
    expect(recipeCount.single['c'], 20);

    final meta = await db.query(
      'meta',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [kMetaKbVersion],
    );
    expect(meta.single['value'], '1.4');
  });

  test('semua source resep memakai registri BR001–BR005', () async {
    final rows = await db.query('brew_recipes', columns: ['recipe_id', 'source']);
    expect(rows, hasLength(20));
    const allowed = {'BR001', 'BR002', 'BR003', 'BR004', 'BR005'};
    for (final row in rows) {
      expect(
        allowed.contains(row['source']),
        isTrue,
        reason: '${row['recipe_id']} memakai source tidak dikenal: '
            '${row['source']}',
      );
    }
  });

  test('AeroPress & Moka Pot punya resep default katalog', () async {
    final repo = BrewingRepositoryImpl(database: db);

    final aeropress = await repo.getMethodById('M004');
    expect(aeropress, isNotNull);
    expect(aeropress!.methodType, 'hybrid');

    final aeroRecipe = await repo.getDefaultRecipe('M004');
    expect(aeroRecipe, isNotNull);
    expect(aeroRecipe!.doseG, 11.0);
    expect(aeroRecipe.temperatureC, 100);

    final moka = await repo.getMethodById('M005');
    expect(moka, isNotNull);
    expect(moka!.methodType, 'pressure');

    final mokaRecipe = await repo.getDefaultRecipe('M005');
    expect(mokaRecipe, isNotNull);
    expect(mokaRecipe!.doseG, 18.0);
    expect(mokaRecipe.waterVolumeMl, 150);
  });

  test('resep Tubruk Robusta berprofil Low (Plan E)', () async {
    final rows = await db.query(
      'brew_recipes',
      columns: ['quality_profile'],
      where: 'recipe_id IN (?, ?)',
      whereArgs: ['R003', 'R008'],
    );
    expect(rows, hasLength(2));
    expect(rows.every((r) => r['quality_profile'] == 'Low'), isTrue);
  });
}