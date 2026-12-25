// Widget test halaman Panduan Rekomendasi Seduh (20 resep KB + referensi).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:pbl_sem5/features/brew/domain/entities/brew_recipe.dart';
import 'package:pbl_sem5/features/brew/domain/entities/brew_tool.dart';
import 'package:pbl_sem5/features/brew/domain/repositories/brewing_repository.dart';
import 'package:pbl_sem5/features/brew/presentation/viewmodels/brew_view_model.dart';
import 'package:pbl_sem5/features/brew/presentation/views/recommendation_guide_screen.dart';
import 'package:pbl_sem5/features/brew/presentation/widgets/recommendation_rule_card.dart';

class _FakeBrewingRepository implements BrewingRepository {
  _FakeBrewingRepository({
    required this.methods,
    required this.recipes,
  });

  final List<BrewMethod> methods;
  final List<BrewRecipe> recipes;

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
  Future<List<BrewTool>> getAllTools() async => const [];

  @override
  Future<BrewRecipe?> getUserRecipeById(String recipeId) async => null;

  @override
  Future<List<BrewRecipe>> getUserRecipes() async => const [];

  @override
  Future<void> insertUserRecipe(BrewRecipe recipe) async {}

  @override
  Future<void> deleteUserRecipe(String recipeId) async {}

  @override
  Future<void> updateUserRecipe(BrewRecipe recipe) async {}
}

const _methodDefs = <(String, String, String)>[
  ('M001', 'V60 / Pour Over', 'Metode Drip Perkusi Manual'),
  ('M002', 'French Press', 'Ekstraksi Immersion Rendam Total'),
  ('M003', 'Kopi Tubruk Tradisional', 'Warisan Seduh Nusantara'),
  ('M004', 'AeroPress', 'Hybrid Immersion & Pressure'),
  ('M005', 'Moka Pot', 'Tekanan Uap Stovetop'),
];

// (recipeId, methodId, species, quality, roast, source) — sama dengan KB 1.4.
const _recipeDefs = <(String, String, String, String, String, String)>[
  ('R001', 'M001', 'Arabica', 'High', 'Light/Medium', 'BR001'),
  ('R002', 'M002', 'Arabica', 'Medium', 'Medium/Dark', 'BR001'),
  ('R003', 'M003', 'Robusta', 'Low', 'Dark', 'BR003'),
  ('R004', 'M001', 'Arabica', 'High', 'Light', 'BR004'),
  ('R005', 'M001', 'Arabica', 'High', 'Medium', 'BR005'),
  ('R006', 'M002', 'Arabica', 'Medium', 'Dark', 'BR001'),
  ('R007', 'M002', 'Robusta', 'Medium', 'Light', 'BR001'),
  ('R008', 'M003', 'Robusta', 'Low', 'Medium', 'BR003'),
  ('R009', 'M002', 'Liberika', 'Medium', 'Light', 'BR001'),
  ('R010', 'M003', 'Liberika', 'Low', 'Medium', 'BR003'),
  ('R011', 'M003', 'Liberika', 'Low', 'Dark', 'BR003'),
  ('R012', 'M001', 'Mixed', 'High', 'Light', 'BR004'),
  ('R013', 'M002', 'Mixed', 'Medium', 'Medium', 'BR001'),
  ('R014', 'M003', 'Mixed', 'Low', 'Dark', 'BR003'),
  ('R015', 'M004', 'Arabica', 'High', 'Light', 'BR005'),
  ('R016', 'M005', 'Robusta', 'Medium', 'Dark', 'BR005'),
  ('R017', 'M005', 'Robusta', 'Medium', 'Medium', 'BR005'),
  ('R018', 'M002', 'Liberika', 'Medium', 'Medium', 'BR001'),
  ('R019', 'M005', 'Liberika', 'Medium', 'Dark', 'BR005'),
  ('R020', 'M002', 'Mixed', 'Medium', 'Dark', 'BR001'),
];

_FakeBrewingRepository _kbRepository() {
  final methods = [
    for (final m in _methodDefs)
      BrewMethod(
        methodId: m.$1,
        methodName: m.$2,
        methodType: 'pour_over',
        subtitle: m.$3,
        description: m.$3,
      ),
  ];
  final recipes = [
    for (final r in _recipeDefs)
      BrewRecipe(
        recipeId: r.$1,
        methodId: r.$2,
        species: r.$3,
        qualityProfile: r.$4,
        roastContext: r.$5,
        doseG: 15,
        waterVolumeMl: 225,
        grindSize: 'Medium-Fine',
        temperatureC: 92,
        brewingTimeS: 165,
        source: r.$6,
        isDefault: true,
      ),
  ];
  return _FakeBrewingRepository(methods: methods, recipes: recipes);
}

Widget _app(BrewingRepository repo) => ProviderScope(
  overrides: [brewingRepositoryProvider.overrideWithValue(repo)],
  child: MaterialApp.router(
    routerConfig: GoRouter(
      initialLocation: '/guide',
      routes: <RouteBase>[
        GoRoute(
          path: '/guide',
          builder: (context, state) => const RecommendationGuideScreen(),
        ),
        GoRoute(
          path: '/brewing/:methodId',
          builder: (context, state) =>
              Text('Detail ${state.pathParameters['methodId']}'),
        ),
        GoRoute(
          path: '/profile',
          builder: (context, state) => const Text('Profil'),
        ),
      ],
    ),
  ),
);

void main() {
  testWidgets('menampilkan 20 kartu kombinasi + referensi author', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_kbRepository()));
    await tester.pumpAndSettle();

    expect(find.byType(RecommendationRuleCard), findsNWidgets(20));
    expect(find.text('20 dari 20 kombinasi'), findsOneWidget);
    expect(find.textContaining('andmos/Coffee'), findsWidgets);
    expect(find.textContaining('Specialty Atlas'), findsWidgets);
  });

  testWidgets('filter jenis, roast, dan kualitas mempersempit daftar', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_kbRepository()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('guide_filter_species_Liberika')));
    await tester.pumpAndSettle();
    expect(find.byType(RecommendationRuleCard), findsNWidgets(5));

    await tester.tap(find.byKey(const ValueKey('guide_filter_roast_Medium')));
    await tester.pumpAndSettle();
    expect(find.byType(RecommendationRuleCard), findsNWidgets(2));

    await tester.tap(find.byKey(const ValueKey('guide_filter_quality_Medium')));
    await tester.pumpAndSettle();
    // Liberika + roast Medium + kualitas Medium → R018 saja (R010 Low).
    expect(find.byType(RecommendationRuleCard), findsOneWidget);
    expect(find.byKey(const ValueKey('guide_card_R018')), findsOneWidget);

    // Ganti kualitas ke Low → R010 (Liberika Medium roast, Low).
    await tester.tap(find.byKey(const ValueKey('guide_filter_quality_Low')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('guide_card_R010')), findsOneWidget);

    // Tambah roast Light → tidak ada Liberika Light berprofil Low.
    await tester.tap(find.byKey(const ValueKey('guide_filter_roast_Light')));
    await tester.pumpAndSettle();
    expect(find.byType(RecommendationRuleCard), findsNothing);
    expect(find.text('Tidak ada kombinasi dengan filter ini'), findsOneWidget);

    await tester.tap(find.text('Reset filter'));
    await tester.pumpAndSettle();
    expect(find.byType(RecommendationRuleCard), findsNWidgets(20));
  });

  testWidgets('source tak dikenal → fallback tanpa tombol referensi', (
    tester,
  ) async {
    final repo = _FakeBrewingRepository(
      methods: const [
        BrewMethod(
          methodId: 'M001',
          methodName: 'V60 / Pour Over',
          methodType: 'pour_over',
          subtitle: 'Drip',
          description: 'Drip',
        ),
      ],
      recipes: const [
        BrewRecipe(
          recipeId: 'R001',
          methodId: 'M001',
          species: 'Arabica',
          qualityProfile: 'High',
          roastContext: 'Light',
          source: 'BR999',
          isDefault: true,
        ),
      ],
    );

    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();

    expect(find.textContaining('Sumber belum tercatat'), findsOneWidget);
    expect(find.text('Buka referensi'), findsNothing);
  });

  testWidgets('tap kartu membuka Detail Resep /brewing/:methodId', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_kbRepository()));
    await tester.pumpAndSettle();

    final card = find.byKey(const ValueKey('guide_card_R001'));
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();

    // R001 → M001 (V60 / Pour Over).
    expect(find.text('Detail M001'), findsOneWidget);
  });
}
