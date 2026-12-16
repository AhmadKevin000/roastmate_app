import '../../../brew/domain/entities/brew_recipe.dart';
import '../../../brew/domain/repositories/brewing_repository.dart';
import 'analysis_repository.dart';
import 'reason_template_source.dart';

/// Menyatukan pemilihan resep knowledge base + template `reason` menjadi
/// [RecommendationRef] siap disimpan ke tabel `recommendations`.
///
/// Ini satu-satunya tempat keputusan "metode + resep mana" diambil (Plan 1
/// item 2, Plan E) — alur scan cukup memanggil [resolve] lalu meneruskan
/// hasilnya ke `AnalysisRepository.insertResult`.
///
/// Aturan pemilihan (3 dimensi species × roast × quality):
/// 1. Kandidat hanya resep dengan species sama.
/// 2. Tubruk ([kTubrukMethodId]) **hanya** untuk kualitas `Low` — biji cacat
///    tinggi paling toleran diseduh tubruk, sedangkan biji bagus layak
///    metode yang menonjolkan karakter.
/// 3. Urutan skor: jarak roast terdekat → kecocokan quality → prioritas
///    metode → `recipe_id` (deterministik).
class RecommendationResolver {
  const RecommendationResolver(this._repo, this._reasons);

  final BrewingRepository _repo;
  final ReasonTemplateSource _reasons;

  /// Metode tubruk — dikunci untuk kualitas `Low`.
  static const String kTubrukMethodId = 'M003';

  /// Peringkat roast untuk menghitung jarak (`Green` tidak menerima
  /// rekomendasi, tapi tetap punya nilai agar skor tidak melempar).
  static const Map<String, double> _roastRank = <String, double>{
    'Green': 0,
    'Light': 1,
    'Light/Medium': 1.5,
    'Medium': 2,
    'Medium/Dark': 2.5,
    'Dark': 3,
  };

  /// Prioritas metode saat jarak roast & quality seri (angka kecil menang).
  static const Map<String, int> _methodPriority = <String, int>{
    'M004': 1,
    'M001': 2,
    'M005': 3,
    'M002': 4,
    'M003': 5,
  };

  /// Cari referensi rekomendasi untuk [species] × [roast] × [quality]
  /// (`High` · `Medium` · `Low`).
  ///
  /// Return null bila KB tidak punya resep untuk species itu (UI memakai
  /// fallback tanpa rekomendasi).
  Future<RecommendationRef?> resolve({
    required String species,
    required String roast,
    required String quality,
  }) async {
    // AC-04: green bean belum disangrai → tidak menerima rekomendasi seduh.
    if (roast == 'Green') return null;

    final ranked = await _rank(species: species, roast: roast, quality: quality);
    if (ranked.isEmpty) return null;

    final primary = ranked.first.recipe;
    final alternative = _firstDifferentMethod(ranked, primary.methodId);

    return RecommendationRef(
      // Resep KB: `method_id` NOT NULL di DDL — tak mungkin null.
      methodId: primary.methodId!,
      recipeId: primary.recipeId,
      alternativeMethodId: alternative?.methodId,
      reason: await _reasons.reasonFor(species, roast, quality: quality),
    );
  }

  /// Seluruh kandidat resep species [species], sudah terurut dari yang
  /// paling cocok. Tubruk dibuang kecuali [quality] `Low`.
  Future<List<_RankedRecipe>> _rank({
    required String species,
    required String roast,
    required String quality,
  }) async {
    final targetRank = _roastRank[roast] ?? 99;
    final tubrukAllowed = quality == 'Low';
    final ranked = <_RankedRecipe>[];

    for (final method in await _repo.getMethods()) {
      final methodId = method.methodId;
      if (methodId == kTubrukMethodId && !tubrukAllowed) continue;

      for (final recipe in await _repo.getRecipesForMethod(methodId)) {
        if (recipe.species != species || recipe.methodId == null) continue;
        ranked.add(
          _RankedRecipe(
            recipe: recipe,
            roastDistance:
                (targetRank - (_roastRank[recipe.roastContext] ?? 99)).abs(),
            qualityPenalty: recipe.qualityProfile == quality ? 0 : 1,
          ),
        );
      }
    }

    ranked.sort((a, b) {
      final byRoast = a.roastDistance.compareTo(b.roastDistance);
      if (byRoast != 0) return byRoast;
      final byQuality = a.qualityPenalty.compareTo(b.qualityPenalty);
      if (byQuality != 0) return byQuality;
      final byMethod = a.methodPriority.compareTo(b.methodPriority);
      if (byMethod != 0) return byMethod;
      return a.recipe.recipeId.compareTo(b.recipe.recipeId);
    });
    return ranked;
  }

  /// Kandidat terbaik dengan metode berbeda dari [primaryMethodId] — dipakai
  /// sebagai metode alternatif pada kartu hasil.
  BrewRecipe? _firstDifferentMethod(
    List<_RankedRecipe> ranked,
    String? primaryMethodId,
  ) {
    for (final candidate in ranked) {
      if (candidate.recipe.methodId != primaryMethodId) {
        return candidate.recipe;
      }
    }
    return null;
  }
}

class _RankedRecipe {
  const _RankedRecipe({
    required this.recipe,
    required this.roastDistance,
    required this.qualityPenalty,
  });

  final BrewRecipe recipe;
  final double roastDistance;
  final int qualityPenalty;

  int get methodPriority =>
      RecommendationResolver._methodPriority[recipe.methodId] ?? 9;
}