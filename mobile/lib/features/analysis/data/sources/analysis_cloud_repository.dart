import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/database/app_database.dart';
import '../../../../shared/models/analysis_result.dart';
import '../../../../shared/utils/defect_class_mapping.dart';
import '../../../../shared/utils/detection_serde.dart';
import '../../../result/domain/entities/analysis_detail.dart';
import '../mappers/analysis_cloud_mapper.dart';
import '../../domain/entities/analysis_history_item.dart';
import 'cloud_data_client.dart';

/// Jumlah analisis milik user untuk header + chip filter riwayat.
/// Diambil dari RPC `user_stats`, bukan dari item yang sudah dimuat —
/// supaya angka tetap benar setelah pagination.
class HistoryCounts {
  const HistoryCounts({
    required this.total,
    this.speciesCounts = const <String, int>{},
  });

  const HistoryCounts.empty() : this(total: 0);

  final int total;
  final Map<String, int> speciesCounts;

  int countFor(String species) => speciesCounts[species] ?? 0;
}

/// Referensi rekomendasi yang sudah terikat ke knowledge base.
class RecommendationRef {
  const RecommendationRef({
    required this.methodId,
    this.recipeId,
    this.alternativeMethodId,
    required this.reason,
  });

  final String methodId;
  final String? recipeId;
  final String? alternativeMethodId;
  final String reason;
}

/// Repository riwayat analisis — Supabase sebagai satu-satunya sumber data.
///
/// Signature publik sama dengan repository SQLite lama, kecuali `analysisId`
/// kini `String` (uuid). Cache memori hanya berlaku untuk satu sesi.
class AnalysisRepository {
  AnalysisRepository(this._cloud, {Future<Database> Function()? databaseOpener})
    : _databaseOpener = databaseOpener ?? (() => AppDatabase.instance.database);

  final CloudDataClient _cloud;
  final Future<Database> Function() _databaseOpener;

  final Map<String, AnalysisDetail> _cache = <String, AnalysisDetail>{};

  /// Simpan satu sesi penuh lewat RPC `save_analysis` (3 tabel sekaligus).
  /// Mengembalikan uuid baris `analyses`.
  Future<String> insertResult(
    InspectionResult result, {
    required DateTime createdAt,
    String? imagePath,
    String? annotatedImagePath,
    RecommendationRef? recommendation,
    String? uuid,
  }) async {
    final analysisUuid = uuid ?? const Uuid().v4();
    await savePayload(
      buildSavePayload(
        result,
        createdAt: createdAt,
        imagePath: imagePath,
        recommendation: recommendation,
        uuid: analysisUuid,
      ),
    );
    return analysisUuid;
  }

  /// Payload RPC lengkap. Dipakai alur scan dan antrean offline (F7) supaya
  /// retry tidak perlu mengulang inference atau membangun ulang data.
  Map<String, Object?> buildSavePayload(
    InspectionResult result, {
    required DateTime createdAt,
    String? imagePath,
    RecommendationRef? recommendation,
    required String uuid,
  }) {
    return <String, Object?>{
      'p_uuid': uuid,
      'p_name': result.batchName,
      'p_batch_name': result.batchName,
      'p_batch_label': result.batchLabel,
      'p_model_version': result.modelVersion,
      'p_species': result.species,
      'p_roast': result.roast,
      'p_roast_conf': result.roastConfidence,
      'p_roast_dist': result.roastDistribution == null
          ? null
          : jsonEncode(result.roastDistribution),
      'p_species_dist': result.speciesDistribution == null
          ? null
          : jsonEncode(result.speciesDistribution),
      'p_visible_beans': result.visibleBeans,
      'p_defect_rate': result.defectRate,
      'p_shape_uniform': result.shapeUniformity,
      'p_size_uniform': result.sizeUniformity,
      'p_roast_uniform': result.roastUniformity,
      'p_quality_score': result.qualityScore,
      'p_quality_profile': profileName(result.qualityProfile),
      'p_image_path': imagePath,
      // UTC (akhiran Z) supaya format konsisten antar perangkat — kolom
      // created_at bertipe text; format campuran merusak ORDER BY server.
      'p_created_at': createdAt.toUtc().toIso8601String(),
      'p_detections': detectionsToCloudPayload(result.detections),
      'p_defects': defectsToCloudPayload(
        result.defectCounts,
        visibleBeans: result.visibleBeans,
      ),
      'p_recommendation': recommendation == null
          ? null
          : <String, Object?>{
              'primary_method_id': recommendation.methodId,
              'primary_recipe_id': recommendation.recipeId,
              'alternative_method_id': recommendation.alternativeMethodId,
              'reason': recommendation.reason,
            },
    };
  }

  /// Kirim payload RPC apa adanya. Dipakai ulang oleh antrean offline F7
  /// supaya retry tidak membangun ulang payload dari hasil inference.
  Future<void> savePayload(Map<String, Object?> payload) async {
    await _requireUser();
    await _cloud.callRpc('save_analysis', payload);
    _cache.remove(payload['p_uuid'] as String?);
  }

  /// Label batch berikutnya dari total scan milik user (`user_stats`).
  Future<String> nextBatchLabel() async {
    await _requireUser();
    final stats = await _cloud.callRpc('user_stats', const <String, Object?>{});
    final total = (stats is Map ? stats['total_scans'] : null) as num? ?? 0;
    return 'Batch #${(total.toInt() + 1).toString().padLeft(3, '0')}';
  }

  /// Riwayat milik user, terbaru dulu. Dipaginasi lewat [limit]/[offset]
  /// (halaman 30 baris) supaya riwayat panjang tidak dimuat sekaligus.
  Future<List<AnalysisHistoryItem>> getHistory({
    String? species,
    int limit = 30,
    int offset = 0,
  }) async {
    final rows = await _cloud.selectRows(
      'analyses',
      column: species == null ? null : 'species',
      value: species,
      orderBy: 'created_at',
      limit: limit,
      offset: offset,
    );
    return _toHistory(rows);
  }

  /// Total & sebaran species untuk header/chip riwayat (RPC `user_stats`).
  Future<HistoryCounts> getCounts() async {
    final stats = await _cloud.callRpc('user_stats', const <String, Object?>{});
    if (stats is! Map) return const HistoryCounts.empty();
    final rawSpecies = stats['species_counts'];
    final speciesCounts = <String, int>{};
    if (rawSpecies is Map) {
      rawSpecies.forEach((key, value) {
        if (key is String && value is num) {
          speciesCounts[key] = value.toInt();
        }
      });
    }
    return HistoryCounts(
      total: (stats['total_scans'] as num?)?.toInt() ?? 0,
      speciesCounts: speciesCounts,
    );
  }

  Future<AnalysisHistoryItem?> getById(String id) async {
    final rows = await _cloud.selectRows(
      'analyses',
      column: 'uuid',
      value: id,
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return (await _toHistory(rows)).first;
  }

  /// Detail lengkap: analisis + counts + detections + rekomendasi KB.
  Future<AnalysisDetail?> getDetail(String id) async {
    final cached = _cache[id];
    if (cached != null) return cached;

    final rows = await _cloud.selectRows(
      'analyses',
      column: 'uuid',
      value: id,
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final row = rows.first;
    final defects = await _defects(<String>[id]);
    final createdAt = DateTime.tryParse((row['created_at'] as String?) ?? '');
    final result = analysisRowToResult(
      row,
      defects[id] ?? _emptyCounts(),
      createdAt,
    );
    final rec = await _hydrateRecommendation(id, result.species);

    final detail = AnalysisDetail(
      analysisId: id,
      result: result,
      imagePath: row['image_path'] as String?,
      recommendation: rec.$1,
      alternatives: rec.$2,
      summaryText: buildAnalysisSummary(result),
      personalRating: (row['personal_rating'] as num?)?.toInt(),
      personalRatingNote: row['personal_rating_note'] as String?,
    );
    _cache[id] = detail;
    return detail;
  }

  /// Hapus analisis beserta anaknya. RLS membatasi ke milik user sendiri.
  Future<void> deleteAnalysis(String id) async {
    await _cloud.deleteRows(
      'analysis_defects',
      column: 'analysis_uuid',
      value: id,
    );
    await _cloud.deleteRows(
      'recommendations',
      column: 'analysis_uuid',
      value: id,
    );
    await _cloud.deleteRows('analyses', column: 'uuid', value: id);
    _cache.remove(id);
  }

  /// Ubah nama batch di cloud (diedit dari Detail Inspeksi setelah scan).
  /// Cache detail dibuang supaya pembacaan berikutnya dapat nama terbaru.
  Future<void> renameBatch(String id, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'tidak boleh kosong');
    }
    await _cloud.updateRows(
      'analyses',
      <String, Object?>{'name': trimmed},
      column: 'uuid',
      value: id,
    );
    _cache.remove(id);
  }

  /// Simpan penilaian pribadi (bintang 1–5 + catatan opsional).
  Future<void> savePersonalRating(
    String id, {
    required int stars,
    String? note,
  }) async {
    if (stars < 1 || stars > 5) {
      throw ArgumentError.value(stars, 'stars', 'harus 1–5');
    }
    final trimmed = note?.trim();
    await _cloud.updateRows(
      'analyses',
      <String, Object?>{
        'personal_rating': stars,
        'personal_rating_note': (trimmed == null || trimmed.isEmpty)
            ? null
            : trimmed,
      },
      column: 'uuid',
      value: id,
    );
    _cache.remove(id);
  }

  /// Alias sesuai kontrak F6.
  Future<void> saveRating(String id, {required int stars, String? note}) =>
      savePersonalRating(id, stars: stars, note: note);

  /// Pencarian teks + filter species melalui RPC `search_analyses` (F10).
  Future<List<AnalysisHistoryItem>> search({
    String? query,
    String? species,
  }) async {
    final rows = await _cloud.callRpc('search_analyses', <String, Object?>{
      'p_q': query,
      'p_species': species,
    });
    if (rows is! List) return const [];
    return _toHistory(rows.whereType<Map<String, dynamic>>().toList());
  }

  Future<void> _requireUser() async {
    final userId = _cloud.currentUserId;
    if (userId == null || userId.isEmpty) {
      throw StateError('Harus masuk untuk menyimpan data analisis.');
    }
  }

  Future<List<AnalysisHistoryItem>> _toHistory(
    List<Map<String, dynamic>> rows,
  ) async {
    if (rows.isEmpty) return const [];
    final ids = rows.map((r) => r['uuid'] as String).toList();
    final defects = await _defects(ids);

    final items = <AnalysisHistoryItem>[];
    final times = <String, DateTime?>{};
    for (final row in rows) {
      final id = row['uuid'] as String;
      final createdAt = DateTime.tryParse((row['created_at'] as String?) ?? '');
      times[id] = createdAt;
      items.add(
        AnalysisHistoryItem(
          dateLabel: createdAt == null ? '' : formatHistoryDate(createdAt),
          detail: analysisRowToResult(
            row,
            defects[id] ?? _emptyCounts(),
            createdAt,
          ),
          imagePath: row['image_path'] as String?,
          personalRating: (row['personal_rating'] as num?)?.toInt(),
          personalRatingNote: row['personal_rating_note'] as String?,
        ),
      );
    }
    // created_at bertipe text: baris tanpa tanggal valid ditaruh di belakang.
    items.sort((a, b) {
      final at = times[a.detail.analysisId];
      final bt = times[b.detail.analysisId];
      if (at == null) return bt == null ? 0 : 1;
      if (bt == null) return -1;
      return bt.compareTo(at);
    });
    return items;
  }

  Future<Map<String, Map<DefectClass, int>>> _defects(List<String> ids) async {
    final result = <String, Map<DefectClass, int>>{
      for (final id in ids) id: _emptyCounts(),
    };
    if (ids.isEmpty) return result;
    final rows = await _cloud.selectRows(
      'analysis_defects',
      inColumn: 'analysis_uuid',
      inValues: ids,
    );
    for (final row in rows) {
      final id = row['analysis_uuid'] as String?;
      if (id == null || !result.containsKey(id)) continue;
      final name = row['defect_class'] as String?;
      if (name == null) continue;
      result[id]![defectClassFromCloudName(name)] =
          (row['count'] as num?)?.toInt() ?? 0;
    }
    return result;
  }

  Map<DefectClass, int> _emptyCounts() => <DefectClass, int>{
    for (final c in DefectClass.values) c: 0,
  };

  /// Rekomendasi di cloud menyimpan id; detailnya diambil dari katalog KB
  /// lokal (read-only). Tanpa DB — mis. di test — rekomendasi jadi null.
  Future<(BrewRecommendation?, List<AlternativeMethod>)> _hydrateRecommendation(
    String id,
    String species,
  ) async {
    final rows = await _cloud.selectRows(
      'recommendations',
      column: 'analysis_uuid',
      value: id,
      limit: 1,
    );
    if (rows.isEmpty) return (null, const <AlternativeMethod>[]);

    final rec = rows.first;
    final db = await _databaseOpener();
    final methodRows = await db.query(
      'brew_methods',
      where: 'method_id = ?',
      whereArgs: [rec['primary_method_id']],
      limit: 1,
    );
    final recipeRows = await db.query(
      'brew_recipes',
      where: 'recipe_id = ?',
      whereArgs: [rec['primary_recipe_id']],
      limit: 1,
    );
    if (methodRows.isEmpty || recipeRows.isEmpty)
      return (null, const <AlternativeMethod>[]);

    final primaryMethod = methodRows.first;
    final joined = <String, Object?>{
      ...recipeRows.first,
      'primary_method_name': primaryMethod['method_name'],
      'primary_method_subtitle': primaryMethod['subtitle'],
      'reason': rec['reason'],
    };
    final altId = rec['alternative_method_id'] as String?;
    if (altId != null) {
      final alt = await db.query(
        'brew_methods',
        where: 'method_id = ?',
        whereArgs: [altId],
        limit: 1,
      );
      final altRecipe = await db.query(
        'brew_recipes',
        where: 'method_id = ? AND species = ? AND is_default = 1',
        whereArgs: [altId, species],
        limit: 1,
      );
      if (alt.isNotEmpty) {
        joined['alt_method_name'] = alt.first['method_name'];
        joined['alt_method_subtitle'] = alt.first['subtitle'];
        if (altRecipe.isNotEmpty) {
          joined['a_dose'] = altRecipe.first['dose_g'];
          joined['a_water'] = altRecipe.first['water_volume_ml'];
          joined['a_grind'] = altRecipe.first['grind_size'];
          joined['a_temp'] = altRecipe.first['temperature_c'];
          joined['a_time'] = altRecipe.first['brewing_time_s'];
        }
      }
    }
    return (toBrewRecommendation(joined), [?toAlternativeMethod(joined)]);
  }
}

/// Provider produksi: satu instance per container.
final analysisRepositoryProvider = Provider<AnalysisRepository>((ref) {
  return AnalysisRepository(ref.watch(cloudDataClientProvider));
});
