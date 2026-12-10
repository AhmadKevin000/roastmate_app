import '../../domain/entities/home_summary.dart';
import '../sources/analysis_summary_source.dart';

/// Akses data Beranda: memetakan potret agregat SQLite ke entity domain.
///
/// Belum ada operasi tulis. Penulisan riwayat dilakukan oleh alur scan
/// (belum terintegrasi), sehingga Beranda hanya membaca.
class HomeRepository {
  HomeRepository(this._source);

  final AnalysisSummarySource _source;

  Future<HomeSummary> loadSummary({int recentLimit = kHomeRecentLimit}) async {
    final snapshot = await _source.fetchSummary(recentLimit: recentLimit);

    return HomeSummary(
      totalAnalyses: snapshot.totalAnalyses,
      averageScore: snapshot.averageScore ?? 0,
      speciesCounts: Map<String, int>.unmodifiable(snapshot.speciesCounts),
      recentAnalyses: List<HomeAnalysisSummary>.unmodifiable(
        snapshot.recentRows.map(_toSummary),
      ),
    );
  }

  HomeAnalysisSummary _toSummary(Map<String, Object?> row) {
    // created_at TEXT berformat campuran — parse bisa gagal pada baris lama.
    // Jangan lempar: Beranda tetap tampil, tanggal tidak ditampilkan.
    final rawDate = row['created_at'] as String?;
    final createdAt = rawDate == null ? null : DateTime.tryParse(rawDate);

    final rawName = (row['name'] as String?)?.trim();

    return HomeAnalysisSummary(
      id: (row['uuid'] as String?) ?? '',
      // Fallback tampilan; baris ditulis oleh aplikasi sendiri.
      name: (rawName == null || rawName.isEmpty) ? 'Batch tanpa nama' : rawName,
      createdAt: createdAt,
      species: (row['species'] as String?) ?? SpeciesLabels.unknown,
      visibleBeans: (row['visible_beans'] as num?)?.toInt() ?? 0,
      qualityScore: (row['quality_score'] as num?)?.toInt() ?? 0,
      imagePath: row['image_path'] as String?,
      personalRating: (row['personal_rating'] as num?)?.toInt(),
    );
  }
}
