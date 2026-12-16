/// Kompatibilitas import: repository analisis sekarang cloud-first.
///
/// Implementasi, mapper, dan helper tanggal tinggal di berkas masing-masing;
/// berkas ini hanya facade agar pemanggil lama tidak perlu diubah satu
/// per satu. Tidak ada logika di sini.
library;

export 'analysis_cloud_repository.dart';
export '../../domain/entities/analysis_history_item.dart';
export '../mappers/analysis_cloud_mapper.dart'
    show formatHistoryDate, relativeTimeLabel, profileName;
