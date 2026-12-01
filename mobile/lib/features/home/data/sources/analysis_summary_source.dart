import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/supabase_service.dart';
import '../../../analysis/data/sources/cloud_data_client.dart';

/// Jumlah kartu "Analisis Terakhir" di Beranda.
const int kHomeRecentLimit = 3;

/// Potret agregat analisis untuk Beranda (tipe primitif, mudah dites).
class AnalysisSummarySnapshot {
  const AnalysisSummarySnapshot({
    required this.totalAnalyses,
    required this.averageScore,
    required this.speciesCounts,
    required this.recentRows,
  });

  final int totalAnalyses;
  final double? averageScore;
  final Map<String, int> speciesCounts;

  /// Baris terbaru: `uuid`, `name`, `created_at`, `species`, `visible_beans`,
  /// `quality_score`, `image_path`, `personal_rating`.
  final List<Map<String, Object?>> recentRows;
}

abstract interface class AnalysisSummarySource {
  Future<AnalysisSummarySnapshot> fetchSummary({int recentLimit});
}

/// Agregasi Beranda diambil dari RPC `user_stats` — bukan SQLite.
class CloudAnalysisSummarySource implements AnalysisSummarySource {
  CloudAnalysisSummarySource(this._client);

  final CloudDataClient _client;

  @override
  Future<AnalysisSummarySnapshot> fetchSummary({
    int recentLimit = kHomeRecentLimit,
  }) async {
    final stats = await _client.callRpc('user_stats', const <String, Object?>{});
    final map = stats is Map ? stats : <Object?, Object?>{};
    final total = (map['total_scans'] as num?)?.toInt() ?? 0;
    if (total == 0) {
      return const AnalysisSummarySnapshot(
        totalAnalyses: 0,
        averageScore: null,
        speciesCounts: <String, int>{},
        recentRows: <Map<String, Object?>>[],
      );
    }

    final recentRows = await _client.selectRows(
      'analyses',
      columns: const <String>[
        'uuid',
        'name',
        'created_at',
        'species',
        'visible_beans',
        'quality_score',
        'image_path',
        'personal_rating',
      ],
      orderBy: 'created_at',
      limit: recentLimit,
    );

    final rawSpecies = map['species_counts'];
    return AnalysisSummarySnapshot(
      totalAnalyses: total,
      averageScore: (map['avg_score'] as num?)?.toDouble(),
      speciesCounts: rawSpecies is Map
          ? <String, int>{
              for (final entry in rawSpecies.entries)
                entry.key.toString(): (entry.value as num).toInt(),
            }
          : <String, int>{},
      recentRows: recentRows,
    );
  }
}

final analysisSummarySourceProvider = Provider<AnalysisSummarySource>((ref) {
  final service = ref.watch(supabaseServiceProvider);
  if (service.client == null) {
    throw StateError('Supabase belum terinisialisasi — Beranda tidak tersedia.');
  }
  return CloudAnalysisSummarySource(ref.read(cloudDataClientProvider));
});
