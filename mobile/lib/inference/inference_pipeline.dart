/// API publik pipeline inference on-device.
///
/// Alur (`docs/ARCHITECTURE_MOBILE.md` §8):
/// foto → **quality gate** → deteksi biji → crop persegi →
/// klasifikasi (species/roast/defect) → agregasi batch. Inference berjalan di
/// worker isolate yang dipakai ulang; interpreter dimuat sekali dan ditutup
/// saat dispose. Model diverifikasi SHA-256 saat first copy.
///
/// Shape Analysis masih interim (geometri bbox) — lihat
/// `batch_aggregation.dart`.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'batch_aggregation.dart';
import 'inference_exceptions.dart';
import 'inference_isolate.dart';
import 'model_asset_cache.dart';
import 'model_hashes.dart';

export 'inference_exceptions.dart';

/// Versi pipeline yang disimpan di `analyses.model_version`.
final String kModelVersion = modelVersionFromHashes();

/// Foto gagal dianalisis (format rusak / model error).
class InferenceException implements Exception {
  const InferenceException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Pipeline inference on-device.
///
/// Satu instance menahan satu worker isolate. Panggilan [analyze] saat scan
/// sebelumnya masih berjalan mengembalikan future yang sama (single-flight),
/// supaya double-tap tidak membuat dua inferensi paralel.
class InferencePipeline {
  InferencePipeline();

  Future<BatchSummary>? _running;

  /// Analisis satu foto dan kembalikan ringkasan batch.
  ///
  /// Melempar [NoBeansDetectedException] bila 0–4 biji terdeteksi,
  /// [LowQualityImageException] bila foto ditolak quality gate, dan
  /// [InferenceException] untuk kegagalan lain.
  Future<BatchSummary> analyze(String imagePath) {
    final running = _running;
    if (running != null) return running;

    final future = _analyze(imagePath);
    _running = future;
    future.then<void>((_) => _clear(future), onError: (_) => _clear(future));
    return future;
  }

  Future<BatchSummary> _analyze(String imagePath) async {
    final ModelPaths paths;
    try {
      paths = await ModelAssetCache.instance.ensure();
    } catch (e) {
      throw InferenceException('Model gagal disiapkan: $e');
    }

    final List<RawBeanData> beans;
    try {
      beans = await runInferenceInIsolate(
        imagePath: imagePath,
        detectorPath: paths.detector,
        speciesPath: paths.species,
        roastPath: paths.roast,
        defectPath: paths.defect,
        // Detector-only: verifier pending dan tidak pernah dimuat.
        verifierPath: null,
      );
    } on LowQualityImageException {
      rethrow;
    } on NoBeansDetectedException {
      rethrow;
    } catch (e) {
      throw InferenceException('Analisis gagal: $e');
    }

    if (beans.isEmpty) throw const NoBeansDetectedException();

    return aggregateBatch(<BeanPrediction>[
      for (final bean in beans)
        BeanPrediction(
          x1: bean.box[0],
          y1: bean.box[1],
          x2: bean.box[2],
          y2: bean.box[3],
          detectConfidence: bean.detectConfidence,
          speciesProbs: bean.speciesProbs,
          roastProbs: bean.roastProbs,
          defectProbs: bean.defectProbs,
        ),
    ]);
  }

  void _clear(Future<BatchSummary> future) {
    if (identical(_running, future)) _running = null;
  }

  /// Tutup worker isolate. Panggil saat provider dispose/logout.
  Future<void> dispose() async {
    _running = null;
    await disposeInferenceWorker();
  }
}

/// Provider pipeline (dapat di-override di test).
final inferencePipelineProvider = Provider<InferencePipeline>((ref) {
  final pipeline = InferencePipeline();
  ref.onDispose(() {
    pipeline.dispose();
  });
  return pipeline;
});
