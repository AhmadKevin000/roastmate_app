import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show StateNotifier;

import '../../../../features/analysis/data/sources/analysis_cloud_repository.dart';
import '../../../../shared/models/analysis_result.dart';
import '../../domain/entities/analysis_detail.dart';

/// State layar Detail Inspeksi: loading → content, atau error.
@immutable
class ResultState {
  const ResultState.loading() : loading = true, content = null, error = null;

  const ResultState.content(AnalysisDetail detail)
    : loading = false,
      content = detail,
      error = null;

  const ResultState.error(String message)
    : loading = false,
      content = null,
      error = message;

  final bool loading;
  final AnalysisDetail? content;
  final String? error;
}

/// Muat detail analisis dari Supabase per [analysisId] (uuid).
///
/// - [analysisId] null (route `draft`) → pakai [fallback] dari alur scan.
/// - Cloud gagal dan [fallback] ada → fallback dipakai, bukan error (AC-04).
class ResultViewModel extends StateNotifier<ResultState> {
  ResultViewModel({
    required this.analysisId,
    this.fallback,
    AnalysisRepository? repository,
  }) : _repository = repository,
       super(const ResultState.loading());

  final String? analysisId;
  final InspectionResult? fallback;
  final AnalysisRepository? _repository;

  ResultState get viewState => state;

  Future<void> load() async {
    if (analysisId == null || _repository == null) {
      final fb = fallback;
      state = fb == null
          ? const ResultState.error('Analisis tidak ditemukan')
          : ResultState.content(_detailFromFallback(fb));
      return;
    }

    try {
      final detail = await _repository.getDetail(analysisId!);
      state = detail == null
          ? const ResultState.error('Analisis tidak ditemukan')
          : ResultState.content(detail);
    } catch (_) {
      final fb = fallback;
      state = fb == null
          ? const ResultState.error('Gagal memuat detail inspeksi')
          : ResultState.content(_detailFromFallback(fb));
    }
  }

  /// Ganti nama batch: simpan ke cloud (bila sudah tersimpan) lalu perbarui
  /// tampilan. Draft (belum ada uuid) hanya mengubah state lokal.
  Future<bool> renameBatch(String name) async {
    final detail = state.content;
    final trimmed = name.trim();
    if (detail == null || trimmed.isEmpty) return false;

    final renamedResult = detail.displayResult.copyWith(batchName: trimmed);
    final optimisticDetail = AnalysisDetail(
      analysisId: detail.analysisId,
      result: renamedResult,
      imagePath: detail.imagePath,
      recommendation: detail.recommendation,
      alternatives: detail.alternatives,
      summaryText: buildAnalysisSummary(renamedResult),
      personalRating: detail.personalRating,
      personalRatingNote: detail.personalRatingNote,
    );
    state = ResultState.content(optimisticDetail);

    final repo = _repository;
    final id = analysisId;
    if (repo != null && id != null && id != 'draft') {
      try {
        await repo.renameBatch(id, trimmed);
      } catch (_) {
        if (mounted && state.content?.displayResult.batchName == trimmed) {
          state = ResultState.content(detail);
        }
        return false;
      }
    }
    return true;
  }

  AnalysisDetail _detailFromFallback(InspectionResult result) {
    return AnalysisDetail(
      analysisId: result.analysisId ?? 'draft',
      result: result,
      imagePath: result.imagePath,
      recommendation: result.recommendation,
      alternatives: result.alternatives,
      summaryText: result.summaryText,
    );
  }
}
