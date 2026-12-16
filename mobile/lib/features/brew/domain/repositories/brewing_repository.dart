import '../entities/brew_recipe.dart';
import '../entities/brew_tool.dart';

abstract class BrewingRepository {
  /// Mengambil semua metode seduh beserta daftar alat terkait.
  Future<List<BrewMethod>> getMethods();

  /// Mengambil detail satu metode seduh berdasarkan ID.
  Future<BrewMethod?> getMethodById(String methodId);

  /// Mengambil seluruh resep untuk suatu metode seduh.
  Future<List<BrewRecipe>> getRecipesForMethod(String methodId);

  /// Mengambil resep spesifik berdasarkan ID.
  Future<BrewRecipe?> getRecipeById(String recipeId);

  /// Mengambil resep default untuk suatu metode seduh.
  Future<BrewRecipe?> getDefaultRecipe(String methodId);

  /// Mengambil master seluruh alat seduh.
  Future<List<BrewTool>> getAllTools();

  /// Mengambil resep buatan user berdasarkan id (null bila tidak ada).
  Future<BrewRecipe?> getUserRecipeById(String recipeId);

  /// Mengambil resep buatan user (tabel `user_brew_recipes`), terbaru dulu.
  Future<List<BrewRecipe>> getUserRecipes();

  /// Menyimpan resep buatan user. `recipe_id` di-generate `U<epoch-micros>`,
  /// `created_at` = now. `methodId` boleh `null` (metode "Lainnya" di luar
  /// KB) — bila diisi harus merujuk ke `brew_methods` (FK).
  Future<void> insertUserRecipe(BrewRecipe recipe);

  /// Menghapus resep user berdasarkan id (no-op bila tidak ada).
  Future<void> deleteUserRecipe(String recipeId);

  /// Memperbarui resep user yang sudah ada. `updated_at` di-set ke now.
  Future<void> updateUserRecipe(BrewRecipe recipe);
}
