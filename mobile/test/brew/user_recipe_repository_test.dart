// Test CRUD resep user (`user_brew_recipes`) terhadap fake cloud. KB lokal
// in-memory tetap dipakai untuk validasi `method_id`.

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:pbl_sem5/core/database/schema.dart';
import 'package:pbl_sem5/features/brew/data/repositories/brewing_repository_impl.dart';
import 'package:pbl_sem5/features/brew/domain/entities/brew_recipe.dart';
import '../helpers/fake_cloud_data_client.dart';

/// Database in-memory skema terkini + satu metode KB agar FK `method_id`
/// bisa lolos.
Future<Database> openRecipeDatabase() async {
  return databaseFactoryFfi.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(
      version: kSchemaVersion,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        for (final stmt in kCreateTableStatements) {
          await db.execute(stmt);
        }
        for (final stmt in kCreateIndexStatements) {
          await db.execute(stmt);
        }
        await db.insert('brew_methods', {
          'method_id': 'M001',
          'method_name': 'V60 / Pour Over',
          'method_type': 'pour_over',
        });
      },
    ),
  );
}

BrewRecipe fixtureRecipe({String name = 'Resep Uji'}) => BrewRecipe(
      recipeId: '',
      name: name,
      methodId: 'M001',
      methodName: 'V60 / Pour Over',
      species: 'Arabica',
      qualityProfile: 'High',
      roastContext: 'Light',
      doseG: 15,
      waterVolumeMl: 240,
      grindSize: 'Medium-Fine',
      temperatureC: 93,
      brewingTimeS: 170,
      notes: 'Catatan uji',
      source: 'USER',
      videoUrl: 'https://www.youtube.com/watch?v=abc123',
      steps: const [
        BrewStep(
          stepNo: 1,
          phase: BrewStepPhase.brew,
          title: 'Bloom',
          description: 'Tuang 30 ml, tunggu 30 detik',
          targetTime: '00:00 - 00:30',
        ),
        BrewStep(
          stepNo: 2,
          phase: BrewStepPhase.brew,
          title: 'Pour',
          description: 'Tuang spiral sampai 240 ml',
        ),
      ],
    );

void main() {
  sqfliteFfiInit();

  late Database db;
  late FakeCloudDataClient cloud;
  late BrewingRepositoryImpl repo;

  setUp(() async {
    db = await openRecipeDatabase();
    cloud = FakeCloudDataClient();
    repo = BrewingRepositoryImpl(database: db, cloudClient: cloud);
  });

  tearDown(() async {
    await db.close();
  });

  test('insert → getUserRecipes memuat resep (roundtrip, source USER)',
      () async {
    await repo.insertUserRecipe(fixtureRecipe());

    final recipes = await repo.getUserRecipes();
    expect(recipes, hasLength(1));
    final r = recipes.single;
    expect(r.recipeId, startsWith('U'));
    expect(r.name, 'Resep Uji');
    expect(r.methodId, 'M001');
    expect(r.methodName, 'V60 / Pour Over');
    expect(r.videoUrl, 'https://www.youtube.com/watch?v=abc123');
    expect(r.species, 'Arabica');
    expect(r.qualityProfile, 'High');
    expect(r.roastContext, 'Light');
    expect(r.doseG, 15);
    expect(r.waterVolumeMl, 240);
    expect(r.grindSize, 'Medium-Fine');
    expect(r.temperatureC, 93);
    expect(r.brewingTimeS, 170);
    expect(r.notes, 'Catatan uji');
    expect(r.source, 'USER');
    expect(r.isDefault, isFalse, reason: 'resep user bukan default KB');
    // v6: langkah seduh tersimpan (stepNo, phase, title, desc, targetTime).
    expect(r.steps, hasLength(2));
    expect(r.steps[0].title, 'Bloom');
    expect(r.steps[0].description, 'Tuang 30 ml, tunggu 30 detik');
    expect(r.steps[0].targetTime, '00:00 - 00:30');
    expect(r.steps[0].phase, BrewStepPhase.brew);
    expect(r.steps[1].targetTime, isNull);
  });

  test('insert methodId null (metode "Lainnya") → tersimpan utuh', () async {
    await repo.insertUserRecipe(BrewRecipe(
      recipeId: '',
      name: 'Resep AeroPress',
      methodId: null,
      methodName: 'AeroPress Homemade',
      species: 'Robusta',
      qualityProfile: 'Medium',
      roastContext: 'Medium/Dark',
      source: 'USER',
    ));

    final r = (await repo.getUserRecipes()).single;
    expect(r.methodId, isNull);
    expect(r.methodName, 'AeroPress Homemade');
    expect(r.steps, isEmpty);
    expect(r.videoUrl, isNull);
  });

  test('dua insert → urutan created_at DESC (terbaru dulu)', () async {
    await repo.insertUserRecipe(fixtureRecipe(name: 'Resep A'));
    // Jeda agar timestamp ISO (presisi ms) pasti berbeda.
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await repo.insertUserRecipe(fixtureRecipe(name: 'Resep B'));

    final names = (await repo.getUserRecipes()).map((r) => r.name).toList();
    expect(names, ['Resep B', 'Resep A']);
  });

  test('delete → resep hilang', () async {
    await repo.insertUserRecipe(fixtureRecipe());
    final id = (await repo.getUserRecipes()).single.recipeId;

    await repo.deleteUserRecipe(id);

    expect(await repo.getUserRecipes(), isEmpty);
  });

  test('delete id tak dikenal → no-op tanpa error', () async {
    await repo.insertUserRecipe(fixtureRecipe());

    await repo.deleteUserRecipe('U_TIDAK_ADA');

    expect(await repo.getUserRecipes(), hasLength(1));
  });

  test('getUserRecipeById → resep sesuai id / null bila tak ada', () async {
    await repo.insertUserRecipe(fixtureRecipe());
    final id = (await repo.getUserRecipes()).single.recipeId;

    final found = await repo.getUserRecipeById(id);
    expect(found, isNotNull);
    expect(found!.name, 'Resep Uji');
    expect(await repo.getUserRecipeById('U_TIDAK_ADA'), isNull);
  });

  test('insert method_id tidak ada di KB → throw (FK)', () async {
    await expectLater(
      repo.insertUserRecipe(BrewRecipe(
        recipeId: '',
        name: 'Resep FK',
        methodId: 'M999',
        species: 'Arabica',
        qualityProfile: 'High',
        roastContext: 'Light',
        source: 'USER',
      )),
      throwsA(isA<Exception>()),
    );
    expect(await repo.getUserRecipes(), isEmpty);
  });

  test('ingredients dikirim sebagai List (jsonb) & roundtrip', () async {
    await repo.insertUserRecipe(BrewRecipe(
      recipeId: '',
      name: 'Kopi Susu',
      methodId: 'M001',
      methodName: 'V60 / Pour Over',
      species: 'Arabica',
      qualityProfile: 'High',
      roastContext: 'Light',
      source: 'USER',
      ingredients: const [
        RecipeIngredient(name: 'Susu UHT', amount: 150, unit: 'ml'),
        RecipeIngredient(name: 'Gula Aren', amount: 1.5, unit: 'sdm'),
        RecipeIngredient(name: 'Kayu Manis'),
      ],
    ));

    final raw = cloud.tables['user_brew_recipes']!.single['ingredients'];
    expect(raw, isA<List>(), reason: 'jsonb → List mentah, bukan jsonEncode');
    expect((raw as List).first, {
      'name': 'Susu UHT',
      'amount': 150.0,
      'unit': 'ml',
    });

    final saved = (await repo.getUserRecipes()).single;
    expect(saved.ingredients, hasLength(3));
    expect(saved.ingredients[0].name, 'Susu UHT');
    expect(saved.ingredients[1].label, 'Gula Aren 1.5 sdm');
    expect(saved.ingredients[2].amount, isNull);
    expect(saved.ingredients[2].unit, isNull);
  });

  test('tanpa bahan → kolom ingredients tetap [] (bukan null)', () async {
    await repo.insertUserRecipe(fixtureRecipe());

    final raw = cloud.tables['user_brew_recipes']!.single['ingredients'];
    expect(raw, isA<List>());
    expect(raw as List, isEmpty);
    expect((await repo.getUserRecipes()).single.ingredients, isEmpty);
  });

  test('data lama: ingredients String JSON / null tetap terbaca', () async {
    cloud.tables['user_brew_recipes'] = [
      {
        'recipe_id': 'U-legacy',
        'name': 'Legacy JSON',
        'method_id': 'M001',
        'method_name': 'V60 / Pour Over',
        'species': 'Arabica',
        'quality_profile': 'High',
        'roast_context': 'Light',
        'steps': null,
        'ingredients': '[{"name":"Susu","amount":100,"unit":"ml"}]',
        'created_at': '2026-03-12T10:00:00',
      },
      {
        'recipe_id': 'U-null',
        'name': 'Legacy Null',
        'method_id': 'M001',
        'method_name': 'V60 / Pour Over',
        'species': 'Robusta',
        'quality_profile': 'Medium',
        'roast_context': 'Dark',
        'steps': null,
        'ingredients': null,
        'created_at': '2026-03-11T10:00:00',
      },
    ];

    final recipes = await repo.getUserRecipes();
    expect(recipes, hasLength(2));
    expect(recipes[0].ingredients.single.label, 'Susu 100 ml');
    expect(recipes[1].ingredients, isEmpty);
  });
}
