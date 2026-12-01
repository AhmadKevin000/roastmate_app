// Uji F11 — Chip filter katalog resep:
// - matchesRecipe: species + roast konteks ("Light/Medium" cocok "Medium")
// - filteredMethods / filteredUserRecipes / ownership
// - reset filters di ViewModel

import 'package:flutter_test/flutter_test.dart';

import 'package:pbl_sem5/features/brew/domain/entities/brew_recipe.dart';
import 'package:pbl_sem5/features/brew/presentation/viewmodels/brew_view_model.dart';

BrewRecipe _recipe({
  required String id,
  String? methodId,
  String species = 'Arabica',
  String roastContext = 'Medium',
  bool isDefault = false,
}) {
  return BrewRecipe(
    recipeId: id,
    methodId: methodId,
    species: species,
    qualityProfile: 'Medium',
    roastContext: roastContext,
    source: isDefault ? 'KB' : 'USER',
    isDefault: isDefault,
  );
}

BrewMethod _method(String id) => BrewMethod(
      methodId: id,
      methodName: 'Metode $id',
      methodType: 'pour_over',
      subtitle: '',
      description: '',
    );

BrewCatalogState _state({
  List<BrewRecipe>? recipes,
  List<BrewRecipe>? userRecipes,
  String ownership = 'all',
  String? species,
  String? roast,
}) {
  final kbRecipes = recipes ?? const [];
  final methods = <BrewMethod>{
    for (final r in kbRecipes)
      if (r.methodId != null) _method(r.methodId!),
  }.toList();
  return BrewCatalogState(
    methods: methods,
    recipes: kbRecipes,
    userRecipes: userRecipes ?? const [],
    ownership: ownership,
    speciesFilter: species,
    roastFilter: roast,
  );
}

void main() {
  test('matchesRecipe: roast konteks gabungan cocok chip individual', () {
    final recipe = _recipe(id: 'r1', roastContext: 'Light/Medium');
    expect(BrewCatalogState.matchesRecipe(recipe, null, 'Light'), isTrue);
    expect(BrewCatalogState.matchesRecipe(recipe, null, 'Medium'), isTrue);
    expect(BrewCatalogState.matchesRecipe(recipe, null, 'Dark'), isFalse);
  });

  test('matchesRecipe: species harus persis', () {
    final recipe = _recipe(id: 'r1', species: 'Arabica');
    expect(BrewCatalogState.matchesRecipe(recipe, 'Arabica', null), isTrue);
    expect(BrewCatalogState.matchesRecipe(recipe, 'Robusta', null), isFalse);
  });

  test('tanpa filter → semua metode & resep user tampil', () {
    final state = _state(
      recipes: [_recipe(id: 'r1', methodId: 'M001', isDefault: true)],
      userRecipes: [_recipe(id: 'u1', species: 'Robusta')],
    );
    expect(state.filteredMethods, hasLength(1));
    expect(state.filteredUserRecipes, hasLength(1));
  });

  test('filter species Arabica → hanya metode arabica', () {
    final state = _state(
      recipes: [
        _recipe(id: 'r1', methodId: 'M001', species: 'Arabica', isDefault: true),
        _recipe(id: 'r2', methodId: 'M002', species: 'Robusta', isDefault: true),
      ],
      species: 'Arabica',
    );
    expect(state.filteredMethods.single.methodId, 'M001');
  });

  test('kombinasi Milikku + Dark → hanya resep user dark', () {
    final state = _state(
      recipes: [
        _recipe(id: 'r1', methodId: 'M001', roastContext: 'Dark', isDefault: true),
      ],
      userRecipes: [
        _recipe(id: 'u1', roastContext: 'Dark'),
        _recipe(id: 'u2', roastContext: 'Light'),
      ],
      ownership: 'mine',
      roast: 'Dark',
    );
    // Metode KB disembunyikan saat ownership "Milikku".
    expect(state.filteredMethods, isEmpty);
    expect(state.filteredUserRecipes.single.recipeId, 'u1');
    expect(state.hasActiveFilters, isTrue);
  });

  test('kombinasi tanpa hasil → isFilterEmpty true', () {
    final state = _state(
      recipes: [_recipe(id: 'r1', methodId: 'M001', isDefault: true)],
      species: 'Mixed',
      roast: 'Dark',
    );
    expect(state.isFilterEmpty, isTrue);
    expect(state.hasActiveFilters, isTrue);
  });

  test('copyWithFilter: set species lalu reset', () {
    var state = _state();
    expect(state.hasActiveFilters, isFalse);

    state = state.copyWithFilter(speciesFilter: 'Robusta');
    expect(state.speciesFilter, 'Robusta');
    expect(state.hasActiveFilters, isTrue);

    state = state.copyWithFilter(
      ownership: 'all',
      speciesFilter: null,
      roastFilter: null,
    );
    expect(state.hasActiveFilters, isFalse);
  });
}
