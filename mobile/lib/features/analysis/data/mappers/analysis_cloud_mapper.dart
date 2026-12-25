import 'dart:convert';

import '../../../../shared/models/analysis_result.dart';
import '../../../../shared/utils/defect_class_mapping.dart';
import '../../../../shared/utils/detection_serde.dart';

/// Baris `analyses` (Supabase) + baris `analysis_defects` → model domain.
///
/// `created_at` dari cloud bertipe **text**. [createdAt] sudah di-parse caller;
/// null → label waktu kosong (baris rusak tetap tampil, tidak crash).
InspectionResult analysisRowToResult(
  Map<String, Object?> row,
  Map<DefectClass, int> defects,
  DateTime? createdAt,
) {
  return InspectionResult(
    batchLabel: (row['batch_label'] as String?) ?? '-',
    batchName:
        (row['name'] as String?) ??
        (row['batch_name'] as String?) ??
        'Tanpa nama',
    analyzedAgo: createdAt == null ? '' : relativeTimeLabel(createdAt),
    qualityScore: (row['quality_score'] as num?)?.toInt() ?? 0,
    visibleBeans: (row['visible_beans'] as num?)?.toInt() ?? 0,
    defectCounts: defects,
    species: (row['species'] as String?) ?? 'Mixed',
    roast: (row['roast'] as String?) ?? 'Green',
    summaryText: '',
    alternatives: const [],
    detections: decodeDetections(row['detections']),
    modelVersion: (row['model_version'] as String?) ?? '-',
    analysisId: row['uuid'] as String?,
    imagePath: row['image_path'] as String?,
    shapeUniformity: (row['shape_uniformity'] as num?)?.toDouble() ?? 0,
    sizeUniformity: (row['size_uniformity'] as num?)?.toDouble() ?? 0,
    roastUniformity: (row['roast_uniformity'] as num?)?.toDouble() ?? 0,
    roastConfidence: (row['roast_confidence'] as num?)?.toDouble(),
    roastDistribution: _parseDistribution(row['roast_distribution']),
    speciesDistribution: _parseDistribution(row['species_distribution']),
    storedDefectRate: (row['defect_rate'] as num?)?.toDouble(),
  );
}

/// Sebaran bisa tiba sebagai Map (jsonb), string JSON sekali, atau string
/// JSON di dalam string (double-encoded dari data lama); null/rusak → null.
Map<String, double>? _parseDistribution(Object? raw) {
  try {
    Object? decoded = raw;
    if (decoded is String && decoded.isNotEmpty) decoded = jsonDecode(decoded);
    if (decoded is String && decoded.isNotEmpty) decoded = jsonDecode(decoded);
    if (decoded is Map) {
      return <String, double>{
        for (final entry in decoded.entries)
          entry.key as String: (entry.value as num).toDouble(),
      };
    }
  } on FormatException {
    return null;
  }
  return null;
}

/// Payload `p_defects` untuk RPC `save_analysis`.
///
/// **Title Case** sesuai CHECK `analysis_defects.defect_class`. Baris dengan
/// `count: 0` ikut dikirim; bila kosong, kirim empat kelas dengan nol.
List<Map<String, Object>> defectsToCloudPayload(
  Map<DefectClass, int> counts, {
  int visibleBeans = 0,
}) {
  final source = <DefectClass, int>{for (final c in DefectClass.values) c: 0};
  for (final entry in counts.entries) {
    source[entry.key] = entry.value;
  }
  // Hasil inference sering hanya memuat kelas defect (tanpa Normal).
  // Lengkapi Normal agar Σcount == visible_beans (AC-03).
  final defects = source.entries
      .where((e) => e.key != DefectClass.normal)
      .fold<int>(0, (sum, e) => sum + e.value);
  source[DefectClass.normal] = visibleBeans - defects < 0
      ? 0
      : visibleBeans - defects;
  return <Map<String, Object>>[
    for (final entry in source.entries)
      <String, Object>{
        'defect_class': defectClassNameForCloud(entry.key),
        'count': entry.value,
      },
  ];
}

/// Baris `analysis_defects` cloud → counts lengkap empat kelas.
Map<DefectClass, int> defectsFromCloudRows(List<Map<String, dynamic>> rows) {
  final counts = <DefectClass, int>{for (final c in DefectClass.values) c: 0};
  for (final row in rows) {
    final name = row['defect_class'] as String?;
    if (name == null) continue;
    counts[defectClassFromCloudName(name)] =
        (row['count'] as num?)?.toInt() ?? 0;
  }
  return counts;
}

String profileName(QualityProfile profile) => switch (profile) {
  QualityProfile.high => 'High',
  QualityProfile.medium => 'Medium',
  QualityProfile.low => 'Low',
};

const List<String> _monthAbbrev = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

/// Format tanggal riwayat gaya mockup: `12 Mar 2025, 10:24 WIB`.
String formatHistoryDate(DateTime createdAt) {
  final local = createdAt.toLocal();
  final zone = local.timeZoneOffset.inHours == 7
      ? 'WIB'
      : local.timeZoneOffset.inHours == 8
      ? 'WITA'
      : local.timeZoneOffset.inHours == 9
      ? 'WIT'
      : 'UTC+${local.timeZoneOffset.inHours}';
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  return '${local.day} ${_monthAbbrev[local.month - 1]} ${local.year}, '
      '$hh:$mm $zone';
}

/// Label relatif gaya mockup: `Dipindai 12 menit yang lalu`.
String relativeTimeLabel(DateTime createdAt, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).difference(createdAt.toLocal());
  if (diff.inMinutes < 1) return 'Dipindai baru saja';
  if (diff.inMinutes < 60) return 'Dipindai ${diff.inMinutes} menit yang lalu';
  if (diff.inHours < 24) return 'Dipindai ${diff.inHours} jam yang lalu';
  final days = diff.inDays;
  if (days == 1) return 'Dipindai kemarin';
  if (days < 7) return 'Dipindai $days hari yang lalu';
  final weeks = days ~/ 7;
  if (weeks < 5) return 'Dipindai $weeks minggu yang lalu';
  final months = days ~/ 30;
  if (months < 12) return 'Dipindai $months bulan yang lalu';
  return 'Dipindai ${days ~/ 365} tahun yang lalu';
}
