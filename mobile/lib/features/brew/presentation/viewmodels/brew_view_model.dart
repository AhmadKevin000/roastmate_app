import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/brewing_repository_impl.dart';
import '../../domain/entities/brew_recipe.dart';
import '../../domain/entities/coffee_species_preset.dart';
import '../../domain/repositories/brewing_repository.dart';
import '../../../sync/data/sync_coordinator.dart';

/// Provider instance repository brewing.
final brewingRepositoryProvider = Provider<BrewingRepository>((ref) {
  return BrewingRepositoryImpl();
});

/// State katalog seduh (metode + resep + resep user + query pencarian).
@immutable
class BrewCatalogState {
  final bool isLoading;
  final List<BrewMethod> methods;
  final List<BrewRecipe> recipes;

  /// Resep buatan user (tabel `user_brew_recipes`), terbaru dulu.
  final List<BrewRecipe> userRecipes;
  final String? errorMessage;

  /// Kata kunci pencarian real-time (case-insensitive) di halaman Resep.
  final String searchQuery;

  const BrewCatalogState({
    this.isLoading = false,
    this.methods = const [],
    this.recipes = const [],
    this.userRecipes = const [],
    this.errorMessage,
    this.searchQuery = '',
  });

  BrewCatalogState copyWith({
    bool? isLoading,
    List<BrewMethod>? methods,
    List<BrewRecipe>? recipes,
    List<BrewRecipe>? userRecipes,
    String? errorMessage,
    bool clearError = false,
    String? searchQuery,
  }) {
    return BrewCatalogState(
      isLoading: isLoading ?? this.isLoading,
      methods: methods ?? this.methods,
      recipes: recipes ?? this.recipes,
      userRecipes: userRecipes ?? this.userRecipes,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }

  bool get isEmpty => methods.isEmpty && userRecipes.isEmpty;

  String get normalizedQuery => searchQuery.trim().toLowerCase();

  bool get hasSearchQuery => normalizedQuery.isNotEmpty;

  BrewMethod? methodById(String methodId) {
    for (final method in methods) {
      if (method.methodId == methodId) return method;
    }
    return null;
  }

  /// Seluruh resep bawaan yang terkait dengan [methodId].
  List<BrewRecipe> recipesForMethod(String methodId) {
    return recipes.where((r) => r.methodId == methodId).toList();
  }

  /// Daftar unik varietas/spesies yang tersedia pada resep bawaan [methodId].
  List<String> speciesForMethod(String methodId) {
    final seen = <String>{};
    final result = <String>[];
    for (final r in recipesForMethod(methodId)) {
      if (seen.add(r.species)) {
        result.add(r.species);
      }
    }
    return result;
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

  /// Resep yang ditampilkan pada kartu metode: saat mencari, utamakan
  /// varian resep yang cocok dengan [searchQuery] (mis. `Liberika`).
  BrewRecipe? displayedRecipeForMethod(String methodId) {
    if (!hasSearchQuery) return recipeForMethod(methodId);
    final methodRecipes = recipesForMethod(methodId);
    final q = normalizedQuery;

    final matched = <BrewRecipe>[
      for (final recipe in methodRecipes)
        if (_recipeMatchesQuery(recipe, null, q)) recipe,
    ];

    if (matched.isNotEmpty) {
      for (final r in matched) {
        if (r.isDefault) return r;
      }
      return matched.first;
    }
    return recipeForMethod(methodId);
  }

  /// Daftar metode bawaan yang lolos kata kunci pencarian.
  List<BrewMethod> get filteredMethods {
    if (!hasSearchQuery) return methods;
    final q = normalizedQuery;
    return [
      for (final method in methods)
        if (_methodMatchesQuery(method, q)) method,
    ];
  }

  /// Daftar resep kustom user yang lolos kata kunci pencarian.
  List<BrewRecipe> get filteredUserRecipes {
    if (!hasSearchQuery) return userRecipes;
    final q = normalizedQuery;
    return [
      for (final recipe in userRecipes)
        if (_recipeMatchesQuery(
          recipe,
          recipe.methodId == null ? null : methodById(recipe.methodId!),
          q,
        ))
          recipe,
    ];
  }

  bool get isSearchEmpty =>
      hasSearchQuery && filteredMethods.isEmpty && filteredUserRecipes.isEmpty;

  bool _methodMatchesQuery(BrewMethod method, String q) {
    if (_containsQuery(method.methodName, q) ||
        _containsQuery(method.subtitle, q) ||
        _containsQuery(method.description, q) ||
        _containsQuery(method.methodType, q)) {
      return true;
    }
    for (final recipe in recipesForMethod(method.methodId)) {
      if (_recipeMatchesQuery(recipe, method, q)) return true;
    }
    return false;
  }

  bool _recipeMatchesQuery(BrewRecipe recipe, BrewMethod? method, String q) {
    if (_containsQuery(recipe.name, q) ||
        _containsQuery(recipe.methodName, q) ||
        _containsQuery(method?.methodName, q) ||
        _containsQuery(method?.subtitle, q) ||
        _containsQuery(method?.description, q) ||
        _containsQuery(recipe.species, q) ||
        _containsQuery(recipe.roastContext, q) ||
        _containsQuery(recipe.qualityProfile, q) ||
        _containsQuery(recipe.grindSize, q) ||
        _containsQuery(recipe.flavorProfile, q) ||
        _containsQuery(recipe.notes, q)) {
      return true;
    }

    final option = speciesOptionOf(recipe.species);
    if (_containsQuery(option.formLabel, q) ||
        _containsQuery(option.badgeLabel, q) ||
        option.searchAliases.any((alias) => alias.contains(q) || q.contains(alias) && q.length >= 4)) {
      return true;
    }

    for (final step in recipe.steps) {
      if (_containsQuery(step.title, q) ||
          _containsQuery(step.description, q) ||
          _containsQuery(step.callout, q)) {
        return true;
      }
    }
    return false;
  }

  static bool _containsQuery(String? field, String q) {
    if (field == null || field.isEmpty) return false;
    return field.toLowerCase().contains(q);
  }
}

/// ViewModel katalog seduh (MVVM).
///
/// Memuat data dari SQLite via [BrewingRepository].
class BrewViewModel extends StateNotifier<BrewCatalogState> {
  final BrewingRepository _repository;
  final SyncCoordinator? _syncCoordinator;

  BrewViewModel(this._repository, {SyncCoordinator? syncCoordinator})
    : _syncCoordinator = syncCoordinator,
      super(const BrewCatalogState(isLoading: true)) {
    load();
  }

  Future<void> load() async {
    final currentQuery = state.searchQuery;
    state = state.copyWith(isLoading: true, clearError: true);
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
        searchQuery: currentQuery,
      );
    } catch (e) {
      state = BrewCatalogState(
        isLoading: false,
        errorMessage: 'Gagal memuat katalog seduh: $e',
        searchQuery: currentQuery,
      );
    }
  }

  /// Memperbarui kata kunci pencarian real-time di halaman Resep.
  void setSearchQuery(String query) {
    if (state.searchQuery == query) return;
    state = state.copyWith(searchQuery: query);
  }

  /// Menghapus kata kunci pencarian aktif.
  void clearSearchQuery() {
    if (state.searchQuery.isEmpty) return;
    state = state.copyWith(searchQuery: '');
  }

  /// Menyimpan resep user baru, lalu memuat ulang katalog.
  Future<void> addRecipe(BrewRecipe recipe) async {
    await _repository.insertUserRecipe(recipe);
    _syncCoordinator?.scheduleSync();
    await load();
  }

  /// Menghapus resep user, lalu memuat ulang katalog.
  Future<void> removeRecipe(String recipeId) async {
    await _repository.deleteUserRecipe(recipeId);
    _syncCoordinator?.scheduleSync();
    await load();
  }

  /// Memperbarui resep user yang sudah ada, lalu memuat ulang katalog.
  Future<void> updateRecipe(BrewRecipe recipe) async {
    await _repository.updateUserRecipe(recipe);
    await load();
  }
}

/// Provider katalog seduh.
final brewCatalogProvider =
    StateNotifierProvider<BrewViewModel, BrewCatalogState>((ref) {
  final repo = ref.watch(brewingRepositoryProvider);
  return BrewViewModel(
    repo,
    syncCoordinator: ref.read(syncCoordinatorProvider),
  );
});

/// Metode berdasarkan id (untuk Detail Resep).
final brewMethodByIdProvider = Provider.family<BrewMethod?, String>((ref, id) {
  return ref.watch(brewCatalogProvider).methodById(id);
});

/// Resep berdasarkan id metode (untuk Detail Resep).
final brewRecipeForMethodProvider =
    Provider.family<BrewRecipe?, String>((ref, id) {
  return ref.watch(brewCatalogProvider).displayedRecipeForMethod(id);
});

/// Resep user berdasarkan id (untuk Detail Resep Kamu) — baca DB langsung
/// (di luar state katalog & reseed KB).
final brewUserRecipeByIdProvider =
    FutureProvider.autoDispose.family<BrewRecipe?, String>((ref, id) async {
  final repo = ref.watch(brewingRepositoryProvider);
  return repo.getUserRecipeById(id);
});
