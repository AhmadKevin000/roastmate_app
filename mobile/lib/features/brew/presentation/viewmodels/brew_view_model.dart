import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../data/repositories/brewing_repository_impl.dart';
import '../../domain/entities/brew_recipe.dart';
import '../../domain/entities/coffee_species_preset.dart';
import '../../domain/repositories/brewing_repository.dart';
import '../../../analysis/data/sources/cloud_data_client.dart';

/// Provider instance repository brewing.
final brewingRepositoryProvider = Provider<BrewingRepository>((ref) {
  return BrewingRepositoryImpl(cloudClient: ref.read(cloudDataClientProvider));
});

/// State katalog seduh (metode + resep + resep user + pencarian + filter).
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
    this.searchQuery = '',
    this.ownership = 'all',
    this.speciesFilter,
    this.roastFilter,
  });

  BrewCatalogState copyWith({
    bool? isLoading,
    List<BrewMethod>? methods,
    List<BrewRecipe>? recipes,
    List<BrewRecipe>? userRecipes,
    String? errorMessage,
    bool clearError = false,
    String? searchQuery,
    String? ownership,
    String? speciesFilter,
    String? roastFilter,
  }) {
    return BrewCatalogState(
      isLoading: isLoading ?? this.isLoading,
      methods: methods ?? this.methods,
      recipes: recipes ?? this.recipes,
      userRecipes: userRecipes ?? this.userRecipes,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      searchQuery: searchQuery ?? this.searchQuery,
      ownership: ownership ?? this.ownership,
      speciesFilter: speciesFilter ?? this.speciesFilter,
      roastFilter: roastFilter ?? this.roastFilter,
    );
  }

  bool get isEmpty => methods.isEmpty && userRecipes.isEmpty;

  String get normalizedQuery => searchQuery.trim().toLowerCase();

  bool get hasSearchQuery => normalizedQuery.isNotEmpty;

  /// true bila ada filter species/roast/ownership aktif (selain default).
  bool get hasActiveFilters =>
      ownership != 'all' || speciesFilter != null || roastFilter != null;

  /// Apakah resep cocok dengan filter species + roast (roast konteks
  /// "Light/Medium" cocok dengan chip "Medium").
  static bool matchesRecipe(BrewRecipe recipe, String? species, String? roast) {
    if (species != null && recipe.species != species) return false;
    if (roast != null) {
      final contexts = recipe.roastContext.split('/');
      if (!contexts.any((c) => c.trim() == roast)) return false;
    }
    return true;
  }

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

  /// Filter chip (F11). `ownership`: 'all' | 'mine'.
  static const Object _unset = Object();

  /// Mengubah filter tanpa menyentuh nilai yang tidak diberikan.
  /// Dipakai `resetFilters` untuk menghapus filter dengan meneruskan `null`.
  BrewCatalogState copyWithFilter({
    String? ownership,
    Object? speciesFilter = _unset,
    Object? roastFilter = _unset,
  }) {
    return BrewCatalogState(
      isLoading: isLoading,
      methods: methods,
      recipes: recipes,
      userRecipes: userRecipes,
      errorMessage: errorMessage,
      searchQuery: searchQuery,
      ownership: ownership ?? this.ownership,
      speciesFilter: speciesFilter == _unset
          ? this.speciesFilter
          : speciesFilter as String?,
      roastFilter: roastFilter == _unset
          ? this.roastFilter
          : roastFilter as String?,
    );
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

  /// Metode KB yang lolos pencarian + filter chip.
  /// Metode dianggap cocok bila resep default-nya cocok.
  List<BrewMethod> get filteredMethods {
    if (ownership == 'mine') return const [];
    final q = normalizedQuery;
    return [
      for (final method in methods)
        if (_methodMatchesQuery(method, q) && _methodMatchesChips(method))
          method,
    ];
  }

  /// true bila metode lolos filter chip species/roast/ownership.
  bool _methodMatchesChips(BrewMethod method) {
    final recipe = recipeForMethod(method.methodId);
    return recipe != null && matchesRecipe(recipe, speciesFilter, roastFilter);
  }

  /// Daftar resep kustom user yang lolos pencarian + filter chip.
  List<BrewRecipe> get filteredUserRecipes {
    final q = normalizedQuery;
    return [
      for (final recipe in userRecipes)
        if (_recipeMatchesQuery(
              recipe,
              recipe.methodId == null ? null : methodById(recipe.methodId!),
              q,
            ) &&
            matchesRecipe(recipe, speciesFilter, roastFilter))
          recipe,
    ];
  }

  /// true bila pencarian aktif dan hasilnya kosong.
  bool get isSearchEmpty =>
      hasSearchQuery && filteredMethods.isEmpty && filteredUserRecipes.isEmpty;

  /// true bila semua bagian hasil filter kosong.
  bool get isFilterEmpty =>
      filteredMethods.isEmpty && filteredUserRecipes.isEmpty;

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
        option.searchAliases.any(
          (alias) => alias.contains(q) || q.contains(alias) && q.length >= 4,
        )) {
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

  BrewViewModel(this._repository)
    : super(const BrewCatalogState(isLoading: true)) {
    load();
  }

  Future<void> load() async {
    final currentQuery = state.searchQuery;
    final currentOwnership = state.ownership;
    final currentSpecies = state.speciesFilter;
    final currentRoast = state.roastFilter;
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
        ownership: currentOwnership,
        speciesFilter: currentSpecies,
        roastFilter: currentRoast,
      );
    } catch (e) {
      state = BrewCatalogState(
        isLoading: false,
        errorMessage: userMessage(e),
        searchQuery: currentQuery,
        ownership: currentOwnership,
        speciesFilter: currentSpecies,
        roastFilter: currentRoast,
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
final brewRecipeForMethodProvider = Provider.family<BrewRecipe?, String>((
  ref,
  id,
) {
  return ref.watch(brewCatalogProvider).displayedRecipeForMethod(id);
});

/// Resep user berdasarkan id (untuk Detail Resep Kamu) — baca DB langsung
/// (di luar state katalog & reseed KB).
final brewUserRecipeByIdProvider = FutureProvider.autoDispose
    .family<BrewRecipe?, String>((ref, id) async {
      final repo = ref.watch(brewingRepositoryProvider);
      return repo.getUserRecipeById(id);
    });

/// Resep user yang relevan untuk hasil analisis (D-A): species harus sama,
/// resep dengan `roastContext` persis cocok diurutkan lebih dulu.
/// Maksimal 3 kartu; kosong = kartu tidak dirender.
final userRecipeSuggestionsProvider = FutureProvider.autoDispose
    .family<List<BrewRecipe>, ({String species, String roast})>((ref, query) async {
      final repo = ref.watch(brewingRepositoryProvider);
      final recipes = await repo.getUserRecipes();
      final matches = recipes
          .where((recipe) => recipe.species == query.species)
          .toList();

      // Urutan: roast persis cocok dulu, sisanya menyusul (urutan asli
      // dipertahankan — tidak bergantung pada stabilitas sort).
      final exact = matches.where(
        (recipe) => recipe.roastContext == query.roast,
      );
      final others = matches.where(
        (recipe) => recipe.roastContext != query.roast,
      );
      return <BrewRecipe>[...exact, ...others].take(3).toList();
    });
