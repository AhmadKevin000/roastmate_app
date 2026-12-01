import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/models/personal_rating.dart';
import '../../../analysis/data/sources/analysis_cloud_repository.dart';

/// Pembuka repository penilaian; bisa diganti pada test.
typedef AnalysisRepositoryOpener = AnalysisRepository Function();

/// State personal rating per batch (key = `batchLabel`).
///
/// Nilai disimpan permanen di `analyses.personal_rating` / `_note` di cloud.
/// Map di kelas ini dipakai sebagai state sesi supaya perubahan langsung
/// terlihat di UI (dan tetap berfungsi untuk hasil scan yang belum tersimpan).
class PersonalRatingViewModel
    extends StateNotifier<Map<String, PersonalRating>> {
  PersonalRatingViewModel({AnalysisRepositoryOpener? repositoryOpener})
      : _repositoryOpener = repositoryOpener,
        super(const {});

  final AnalysisRepositoryOpener? _repositoryOpener;

  PersonalRating ratingFor(String key) => state[key] ?? const PersonalRating();

  void setStars(String key, int stars) {
    final current = ratingFor(key);
    state = {...state, key: current.copyWith(stars: stars)};
  }

  void setNote(String key, String note) {
    final current = ratingFor(key);
    state = {...state, key: current.copyWith(note: note)};
  }

  /// Simpan penilaian untuk [key] ke baris `analyses` [analysisId].
  ///
  /// `false` bila belum ada bintang atau penulisan cloud gagal (UI menampilkan
  /// pesan gagal). Tidak melempar exception ke widget.
  Future<bool> persist(String key, String analysisId) async {
    final rating = ratingFor(key);
    final repository = _repositoryOpener;
    if (!rating.hasRating || repository == null) return false;
    try {
      await repository().savePersonalRating(
        analysisId,
        stars: rating.stars,
        note: rating.note,
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}

/// Provider personal rating (state sesi + penulisan cloud).
final personalRatingProvider =
    StateNotifierProvider<PersonalRatingViewModel, Map<String, PersonalRating>>(
  (ref) => PersonalRatingViewModel(
    repositoryOpener: () => ref.read(analysisRepositoryProvider),
  ),
);
