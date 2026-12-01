import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/brewing_repository_impl.dart';
import '../../domain/entities/brew_recipe.dart';
import '../../domain/repositories/brewing_repository.dart';
import '../../../analysis/data/sources/cloud_data_client.dart';

/// Provider instance repository brewing.
final brewingRepositoryProvider = Provider<BrewingRepository>((ref) {
  return BrewingRepositoryImpl(
    cloudClient: ref.read(cloudDataClientProvider),
  );
});

/// State katalog seduh (metode + resep + resep user + filter F11).
@immutable
class BrewCatalogState {
  final bool isLoading;
  final List<BrewMethod> methods;
  final List<BrewRecipe> recipes;

  /// Resep buatan user (tabel `user_brew_recipes`), terbaru dulu.
  final List<BrewRecipe> userRecipes;
  final String? errorMessage;

  /// Filter chip (F11). `ownership`: 'all' | 'mine'.
  final String ownership;

  /// null = semua species.
  final String? speciesFilter;

  /// null = semua roast.
  final String? roastFilter;

  const BrewCatalogState({
    this.isLoading = false,
    this.methods = const [],
    this.recipes = const [],
    this.userRecipes = const [],
    this.errorMessage,
    this.ownership = 'all',
    this.speciesFilter,
    this.roastFilter,
  });

  bool get isEmpty => methods.isEmpty;

  /// true bila ada filter species/roast/ownership aktif (selain default).
  bool get hasActiveFilters =>
      ownership != 'all' || speciesFilter != null || roastFilter != null;

  /// Apakah resep cocok dengan filter species + roast (roast konteks
  /// "Light/Medium" cocok dengan chip "Medium").
  static bool matchesRecipe(
    BrewRecipe recipe,
    String? species,
    String? roast,
  ) {
    if (species != null && recipe.species != species) return false;
    if (roast != null) {
      final contexts = recipe.roastContext.split('/');
      if (!contexts.any((c) => c.trim() == roast)) return false;
    }
    return true;
  }

  /// Metode KB yang lolos filter — hanya saat ownership "Semua".
  /// Metode dianggap cocok bila resep default-nya cocok.
  List<BrewMethod> get filteredMethods {
    if (ownership == 'mine') return const [];
    return methods.where((method) {
      final recipe = recipeForMethod(method.methodId);
      return recipe != null &&
          matchesRecipe(recipe, speciesFilter, roastFilter);
    }).toList();
  }

  /// Resep user yang lolos filter species + roast.
  List<BrewRecipe> get filteredUserRecipes {
    return userRecipes
        .where((r) => matchesRecipe(r, speciesFilter, roastFilter))
        .toList();
  }

  /// true bila semua bagian hasil filter kosong.
  bool get isFilterEmpty =>
      filteredMethods.isEmpty && filteredUserRecipes.isEmpty;

  BrewMethod? methodById(String methodId) {
    for (final method in methods) {
      if (method.methodId == methodId) return method;
    }
    return null;
  }

  /// Resep untuk sebuah metode; utamakan resep umum (`isDefault`).
  BrewRecipe? recipeForMethod(String methodId) {
    for (final recipe in recipes) {
      if (recipe.methodId == methodId && recipe.isDefault) return recipe;
    }
    for (final recipe in recipes) {
      if (recipe.methodId == methodId) return recipe;
    }
    return null;
  }

  BrewCatalogState copyWithFilter({
    String? ownership,
    String? speciesFilter,
    String? roastFilter,
  }) {
    return BrewCatalogState(
      isLoading: isLoading,
      methods: methods,
      recipes: recipes,
      userRecipes: userRecipes,
      errorMessage: errorMessage,
      ownership: ownership ?? this.ownership,
      speciesFilter: speciesFilter,
      roastFilter: roastFilter,
    );
  }
}

/// ViewModel katalog seduh (MVVM).
///
/// Memuat data dari SQLite via [BrewingRepository].
class BrewViewModel extends StateNotifier<BrewCatalogState> {
  final BrewingRepository _repository;

  BrewViewModel(this._repository)
      : super(const BrewCatalogState(isLoading: true)) {
    load();
  }

  Future<void> load() async {
    state = const BrewCatalogState(isLoading: true);
    try {
      final methods = await _repository.getMethods();
      final List<BrewRecipe> allRecipes = [];
      for (final m in methods) {
        final recipes = await _repository.getRecipesForMethod(m.methodId);
        allRecipes.addAll(recipes);
      }
      final userRecipes = await _repository.getUserRecipes();

      state = BrewCatalogState(
        isLoading: false,
        methods: methods,
        recipes: allRecipes,
        userRecipes: userRecipes,
      );
    } catch (e) {
      state = BrewCatalogState(
        isLoading: false,
        errorMessage: 'Gagal memuat katalog seduh: $e',
      );
    }
  }

  /// Menyimpan resep user baru, lalu memuat ulang katalog.
  Future<void> addRecipe(BrewRecipe recipe) async {
    await _repository.insertUserRecipe(recipe);
    await load();
  }

  /// Menghapus resep user, lalu memuat ulang katalog.
  Future<void> removeRecipe(String recipeId) async {
    await _repository.deleteUserRecipe(recipeId);
    await load();
  }

  /// Memperbarui resep user yang sudah ada, lalu memuat ulang katalog.
  Future<void> updateRecipe(BrewRecipe recipe) async {
    await _repository.updateUserRecipe(recipe);
    await load();
  }

  // ---- Filter chip (F11) — state di provider agar tidak reset saat pindah tab.

  void setOwnership(String ownership) {
    state = state.copyWithFilter(ownership: ownership);
  }

  void setSpeciesFilter(String? species) {
    state = state.copyWithFilter(speciesFilter: species);
  }

  void setRoastFilter(String? roast) {
    state = state.copyWithFilter(roastFilter: roast);
  }

  void resetFilters() {
    state = state.copyWithFilter(
      ownership: 'all',
      speciesFilter: null,
      roastFilter: null,
    );
  }
}

/// Provider katalog seduh.
final brewCatalogProvider =
    StateNotifierProvider<BrewViewModel, BrewCatalogState>((ref) {
  final repo = ref.watch(brewingRepositoryProvider);
  return BrewViewModel(repo);
});

/// Metode berdasarkan id (untuk Detail Resep).
final brewMethodByIdProvider = Provider.family<BrewMethod?, String>((ref, id) {
  return ref.watch(brewCatalogProvider).methodById(id);
});

/// Resep berdasarkan id metode (untuk Detail Resep).
final brewRecipeForMethodProvider =
    Provider.family<BrewRecipe?, String>((ref, id) {
  return ref.watch(brewCatalogProvider).recipeForMethod(id);
});

/// Resep user berdasarkan id (untuk Detail Resep Kamu) — baca DB langsung
/// (di luar state katalog & reseed KB).
final brewUserRecipeByIdProvider =
    FutureProvider.autoDispose.family<BrewRecipe?, String>((ref, id) async {
  final repo = ref.watch(brewingRepositoryProvider);
  return repo.getUserRecipeById(id);
});
