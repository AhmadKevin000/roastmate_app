import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:pbl_sem5/core/database/schema.dart';
import 'package:pbl_sem5/features/brew/data/repositories/brewing_repository_impl.dart';
import 'package:pbl_sem5/features/brew/domain/entities/brew_recipe.dart';
import 'package:pbl_sem5/features/brew/domain/entities/brew_tool.dart';
import 'package:pbl_sem5/features/brew/domain/repositories/brewing_repository.dart';
import 'package:pbl_sem5/features/brew/presentation/viewmodels/brew_view_model.dart';
import 'package:pbl_sem5/features/brew/presentation/views/brew_catalog_screen.dart';
import 'package:pbl_sem5/features/brew/presentation/views/user_recipe_detail_screen.dart';
import 'package:pbl_sem5/features/brew/presentation/views/user_recipe_form_screen.dart';
import 'package:pbl_sem5/features/brew/presentation/widgets/brew_method_card.dart';

import '../../helpers/fake_cloud_data_client.dart';

class _TestBrewingRepository implements BrewingRepository {
  _TestBrewingRepository({
    required this.methods,
    required this.recipes,
    required this.userRecipes,
  });

  final List<BrewMethod> methods;
  final List<BrewRecipe> recipes;
  final List<BrewRecipe> userRecipes;

  @override
  Future<List<BrewMethod>> getMethods() async => methods;

  @override
  Future<BrewMethod?> getMethodById(String methodId) async {
    for (final m in methods) {
      if (m.methodId == methodId) return m;
    }
    return null;
  }

  @override
  Future<List<BrewRecipe>> getRecipesForMethod(String methodId) async {
    return recipes.where((r) => r.methodId == methodId).toList();
  }

  @override
  Future<BrewRecipe?> getRecipeById(String recipeId) async {
    for (final r in recipes) {
      if (r.recipeId == recipeId) return r;
    }
    return null;
  }

  @override
  Future<BrewRecipe?> getDefaultRecipe(String methodId) async {
    for (final r in recipes) {
      if (r.methodId == methodId && r.isDefault) return r;
    }
    return null;
  }

  @override
  Future<BrewRecipe?> findDefaultRecipe({
    required String species,
    required String roastContext,
  }) async => null;

  @override
  Future<List<BrewTool>> getAllTools() async => const [];

  @override
  Future<BrewRecipe?> getUserRecipeById(String recipeId) async {
    for (final r in userRecipes) {
      if (r.recipeId == recipeId) return r;
    }
    return null;
  }

  @override
  Future<List<BrewRecipe>> getUserRecipes() async => userRecipes;

  @override
  Future<void> insertUserRecipe(BrewRecipe recipe) async {}

  @override
  Future<void> deleteUserRecipe(String recipeId) async {}

  @override
  Future<void> updateUserRecipe(BrewRecipe recipe) async {}
}

final _sampleMethods = const [
  BrewMethod(
    methodId: 'M001',
    methodName: 'V60 / Pour Over',
    methodType: 'pour_over',
    subtitle: 'Metode Drip Perkusi Manual',
    description: 'Menonjolkan keasaman bersih dan aroma buah.',
  ),
  BrewMethod(
    methodId: 'M002',
    methodName: 'French Press',
    methodType: 'immersion',
    subtitle: 'Ekstraksi Immersion Rendam Total',
    description: 'Body tebal dan rasa cokelat kaya.',
  ),
];

final _sampleRecipes = const [
  BrewRecipe(
    recipeId: 'R001',
    methodId: 'M001',
    species: 'Arabica',
    qualityProfile: 'High',
    roastContext: 'Light/Medium',
    doseG: 15,
    waterVolumeMl: 225,
    grindSize: 'Medium-Fine',
    temperatureC: 92,
    brewingTimeS: 165,
    source: 'BR001',
    isDefault: true,
    notes: 'Clean acidity untuk Arabica.',
  ),
  BrewRecipe(
    recipeId: 'R002',
    methodId: 'M002',
    species: 'Arabica',
    qualityProfile: 'Medium',
    roastContext: 'Medium/Dark',
    doseG: 18,
    waterVolumeMl: 252,
    grindSize: 'Coarse',
    temperatureC: 94,
    brewingTimeS: 240,
    source: 'BR002',
    isDefault: true,
    notes: 'Body tebal Arabica.',
  ),
  BrewRecipe(
    recipeId: 'R009',
    methodId: 'M002',
    species: 'Liberika',
    qualityProfile: 'Medium',
    roastContext: 'Light',
    doseG: 18,
    waterVolumeMl: 250,
    grindSize: 'Medium-Coarse',
    temperatureC: 94,
    brewingTimeS: 200,
    source: 'BR009',
    isDefault: true,
    notes: 'Aroma nangka khas Liberika.',
  ),
];

final _sampleUserRecipes = const [
  BrewRecipe(
    recipeId: 'U1',
    name: 'Liberika Jambi Pagi',
    methodId: 'M002',
    methodName: 'French Press',
    species: 'Liberika',
    qualityProfile: 'High',
    roastContext: 'Medium',
    doseG: 18,
    waterVolumeMl: 250,
    grindSize: 'Medium-Coarse',
    temperatureC: 94,
    brewingTimeS: 200,
    source: 'USER',
    notes: 'Aroma nangka dan karamel hangat.',
  ),
  BrewRecipe(
    recipeId: 'U2',
    name: 'House Espresso Blend',
    methodId: null,
    methodName: 'Moka Pot',
    species: 'Mixed',
    qualityProfile: 'Medium',
    roastContext: 'Dark',
    doseG: 16,
    waterVolumeMl: 160,
    grindSize: 'Fine',
    temperatureC: 95,
    brewingTimeS: 180,
    source: 'USER',
    notes: 'Cokelat pekat untuk susu.',
  ),
];

Widget _buildCatalogApp(BrewingRepository repo) {
  return ProviderScope(
    overrides: [brewingRepositoryProvider.overrideWithValue(repo)],
    child: MaterialApp.router(
      routerConfig: GoRouter(
        initialLocation: '/brewing',
        routes: [
          GoRoute(
            path: '/brewing',
            builder: (context, state) => const BrewCatalogScreen(),
          ),
          GoRoute(
            path: '/brewing/new',
            builder: (context, state) => const UserRecipeFormScreen(),
          ),
          GoRoute(
            path: '/brewing/user/:recipeId',
            builder: (context, state) => UserRecipeDetailScreen(
              recipeId: state.pathParameters['recipeId']!,
            ),
          ),
        ],
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  group('BrewCatalogScreen Search Bar', () {
    testWidgets(
      'memfilter resep bawaan dan kustom secara real-time (case-insensitive)',
      (tester) async {
        final repo = _TestBrewingRepository(
          methods: _sampleMethods,
          recipes: _sampleRecipes,
          userRecipes: _sampleUserRecipes,
        );

        await tester.pumpWidget(_buildCatalogApp(repo));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('brew_search_field')), findsOneWidget);
        expect(find.text('V60 / Pour Over'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(BrewMethodCard),
            matching: find.text('French Press'),
          ),
          findsOneWidget,
        );
        expect(find.text('Liberika Jambi Pagi'), findsOneWidget);
        expect(find.text('House Espresso Blend'), findsOneWidget);

        // Cari varietas 'liberika' (huruf kecil).
        await tester.enterText(
          find.byKey(const ValueKey('brew_search_field')),
          'liberika',
        );
        await tester.pumpAndSettle();

        // V60 tidak punya resep Liberika -> terfilter keluar; French Press punya R009 -> tampil!
        expect(find.text('V60 / Pour Over'), findsNothing);
        expect(
          find.descendant(
            of: find.byType(BrewMethodCard),
            matching: find.text('French Press'),
          ),
          findsOneWidget,
        );
        expect(find.text('Liberika Jambi Pagi'), findsOneWidget);
        expect(find.text('House Espresso Blend'), findsNothing);
        // Tombol clear muncul.
        expect(find.byKey(const ValueKey('brew_search_clear')), findsOneWidget);

        // Ketuk tombol clear -> semua kembali tampil.
        await tester.tap(find.byKey(const ValueKey('brew_search_clear')));
        await tester.pumpAndSettle();

        expect(find.text('V60 / Pour Over'), findsOneWidget);
        expect(find.text('House Espresso Blend'), findsOneWidget);
      },
    );

    testWidgets(
      'pencarian via notes dan alias Blend, serta empty state + reset',
      (tester) async {
        final repo = _TestBrewingRepository(
          methods: _sampleMethods,
          recipes: _sampleRecipes,
          userRecipes: _sampleUserRecipes,
        );

        await tester.pumpWidget(_buildCatalogApp(repo));
        await tester.pumpAndSettle();

        // Cari berdasar notes custom recipe: "karamel"
        await tester.enterText(
          find.byKey(const ValueKey('brew_search_field')),
          'karamel',
        );
        await tester.pumpAndSettle();
        expect(find.text('Liberika Jambi Pagi'), findsOneWidget);
        expect(find.text('House Espresso Blend'), findsNothing);

        // Cari kata kunci yang tidak ada -> empty state informatif tampil.
        await tester.enterText(
          find.byKey(const ValueKey('brew_search_field')),
          'kopi-tidak-ada-xyz',
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('brew_search_empty')), findsOneWidget);
        expect(find.text('Resep tidak ditemukan'), findsOneWidget);
        expect(find.text('Hapus Pencarian'), findsOneWidget);

        await tester.tap(find.text('Hapus Pencarian'));
        await tester.pumpAndSettle();
        expect(find.text('V60 / Pour Over'), findsOneWidget);
        expect(find.text('House Espresso Blend'), findsOneWidget);
      },
    );
  });

  group('Dukungan Khusus Liberika', () {
    testWidgets(
      'form menampilkan chip Liberika & templat parameter rekomendasi',
      (tester) async {
        tester.view.physicalSize = const Size(800, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final repo = _TestBrewingRepository(
          methods: _sampleMethods,
          recipes: _sampleRecipes,
          userRecipes: const [],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [brewingRepositoryProvider.overrideWithValue(repo)],
            child: const MaterialApp(home: UserRecipeFormScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Pastikan chip varietas eksplisit tampil.
        expect(
          find.byKey(const ValueKey('species_chip_Liberika')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('liberika_preset_panel')),
          findsNothing,
        );

        // Pilih Liberika -> panel templat rekomendasi muncul.
        await tester.tap(find.byKey(const ValueKey('species_chip_Liberika')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('liberika_preset_panel')),
          findsOneWidget,
        );
        expect(find.text('Templat Parameter Seduh Liberika'), findsOneWidget);

        // Pilih templat Pour Over 1:16 dan terapkan.
        await tester.tap(
          find.byKey(const ValueKey('apply_liberika_template_btn')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Liberika V60 Aromatik'), findsOneWidget);
        expect(find.text('15'), findsOneWidget);
        expect(find.text('240'), findsOneWidget);
        expect(find.text('93'), findsOneWidget);
        expect(find.text('175'), findsOneWidget);
        expect(find.text('Rasio: 1:16'), findsOneWidget);
      },
    );

    test(
      'SQLite menyimpan dan memuat resep kustom Liberika tanpa ubah skema',
      () async {
        final db = await databaseFactoryFfi.openDatabase(
          inMemoryDatabasePath,
          options: OpenDatabaseOptions(
            version: kSchemaVersion,
            onConfigure: (d) => d.execute('PRAGMA foreign_keys = ON'),
            onCreate: (d, _) async {
              for (final stmt in kCreateTableStatements) {
                await d.execute(stmt);
              }
              for (final stmt in kCreateIndexStatements) {
                await d.execute(stmt);
              }
              await d.insert('brew_methods', {
                'method_id': 'M001',
                'method_name': 'V60 / Pour Over',
                'method_type': 'pour_over',
              });
            },
          ),
        );
        addTearDown(db.close);

        final repo = BrewingRepositoryImpl(
          database: db,
          cloudClient: FakeCloudDataClient(),
        );
        await repo.insertUserRecipe(
          const BrewRecipe(
            recipeId: '',
            name: 'Liberika Kalimantan V60',
            methodId: 'M001',
            methodName: 'V60 / Pour Over',
            species: 'Liberika',
            qualityProfile: 'High',
            roastContext: 'Light/Medium',
            doseG: 15,
            waterVolumeMl: 240,
            grindSize: 'Medium-Coarse',
            temperatureC: 93,
            brewingTimeS: 175,
            source: 'USER',
            notes: 'Aroma nangka bersih.',
          ),
        );

        final stored = await repo.getUserRecipes();
        expect(stored, hasLength(1));
        expect(stored.single.species, 'Liberika');
        expect(stored.single.ratioLabel, '1:16');
      },
    );

    testWidgets('halaman detail resep kustom menampilkan badge Liberika', (
      tester,
    ) async {
      final repo = _TestBrewingRepository(
        methods: _sampleMethods,
        recipes: _sampleRecipes,
        userRecipes: _sampleUserRecipes,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [brewingRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(
            home: UserRecipeDetailScreen(recipeId: 'U1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Liberika Jambi Pagi'), findsOneWidget);
      expect(find.text('Liberika'), findsOneWidget);
      expect(find.byIcon(Icons.eco_outlined), findsOneWidget);
    });
  });
}
