// Uji kartu "Resep kamu juga cocok" di Detail Inspeksi (D-A).
//
// Kartu hanya menampilkan resep user dengan species yang sama, urut roast
// cocok lebih dulu, maksimal 3. Tanpa resep / gagal muat → kartu hilang
// tanpa mengganggu halaman.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pbl_sem5/features/brew/domain/entities/brew_recipe.dart';
import 'package:pbl_sem5/features/brew/domain/repositories/brewing_repository.dart';
import 'package:pbl_sem5/features/brew/presentation/viewmodels/brew_view_model.dart';
import 'package:pbl_sem5/features/result/presentation/widgets/user_recipe_suggestion_card.dart';
import 'package:pbl_sem5/shared/models/analysis_result.dart';

class _FakeBrewingRepository implements BrewingRepository {
  _FakeBrewingRepository(this.recipes, {this.error});

  final List<BrewRecipe> recipes;
  final Object? error;

  @override
  Future<List<BrewRecipe>> getUserRecipes() async {
    if (error != null) throw error!;
    return recipes;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
        '${invocation.memberName} tidak dipakai di test ini',
      );
}

BrewRecipe _recipe(
  String id,
  String name, {
  String species = 'Arabica',
  String roast = 'Light',
}) => BrewRecipe(
  recipeId: id,
  name: name,
  methodId: 'M001',
  methodName: 'V60 / Pour Over',
  species: species,
  qualityProfile: 'High',
  roastContext: roast,
  doseG: 15,
  waterVolumeMl: 240,
  source: 'USER',
);

InspectionResult _result({String species = 'Arabica', String roast = 'Light'}) =>
    InspectionResult(
      batchLabel: 'Batch #001',
      batchName: 'Gayo Natural',
      analyzedAgo: 'baru saja',
      qualityScore: 86,
      visibleBeans: 30,
      defectCounts: const {DefectClass.normal: 30},
      species: species,
      roast: roast,
      summaryText: '',
      alternatives: const [],
      detections: const [],
      modelVersion: 'Model CV v2.4',
    );

Widget _app(InspectionResult result, List<BrewRecipe> recipes, {Object? error}) {
  return ProviderScope(
    overrides: [
      brewingRepositoryProvider.overrideWithValue(
        _FakeBrewingRepository(recipes, error: error),
      ),
    ],
    child: MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: UserRecipeSuggestionCard(result: result),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('species cocok tampil, roast cocok lebih dulu, maks 3',
      (tester) async {
    final recipes = [
      _recipe('U1', 'Arabica Dark', roast: 'Dark'),
      _recipe('U2', 'Robusta Light', species: 'Robusta'),
      _recipe('U3', 'Arabica Light A'),
      _recipe('U4', 'Arabica Light B'),
      _recipe('U5', 'Arabica Light C'),
    ];

    await tester.pumpWidget(_app(_result(), recipes));
    await tester.pumpAndSettle();

    expect(find.text('Resep kamu juga cocok'), findsOneWidget);
    // Species sama = 4 resep, dipotong jadi 3.
    expect(find.text('Robusta Light'), findsNothing);
    expect(find.text('Arabica Light A'), findsOneWidget);
    expect(find.text('Arabica Light B'), findsOneWidget);
    expect(find.text('Arabica Light C'), findsOneWidget);
    expect(find.text('Arabica Dark'), findsNothing);
  });

  testWidgets('tidak ada species cocok → kartu tidak dirender',
      (tester) async {
    await tester.pumpWidget(
      _app(_result(), [_recipe('U1', 'Robusta Dark', species: 'Robusta')]),
    );
    await tester.pumpAndSettle();

    expect(find.text('Resep kamu juga cocok'), findsNothing);
  });

  testWidgets('gagal muat → kartu hilang, halaman tidak error',
      (tester) async {
    await tester.pumpWidget(
      _app(_result(), const [], error: StateError('offline')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Resep kamu juga cocok'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('roast cocok didahulukan saat daftar > 3', (tester) async {
    final recipes = [
      _recipe('U1', 'Dark Satu', roast: 'Dark'),
      _recipe('U2', 'Dark Dua', roast: 'Dark'),
      _recipe('U3', 'Dark Tiga', roast: 'Dark'),
      _recipe('U4', 'Light Cocok'),
    ];

    await tester.pumpWidget(_app(_result(), recipes));
    await tester.pumpAndSettle();

    expect(find.text('Light Cocok'), findsOneWidget);
    expect(find.text('Dark Satu'), findsOneWidget);
    expect(find.text('Dark Dua'), findsOneWidget);
    // Slot ke-4 sudah penuh → Dark Tiga tidak tampil.
    expect(find.text('Dark Tiga'), findsNothing);
  });
}