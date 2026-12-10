import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../analysis/data/sources/analysis_cloud_repository.dart';
import 'scan_queue.dart';
import 'scan_upload_service.dart';

/// Simpan payload scan ke cloud. Gagal → masuk antrean, tidak melempar.
class ScanSaveService {
  ScanSaveService(this._repository, this._queue, [this._uploadService]);

  final AnalysisRepository _repository;
  final ScanQueue _queue;
  final ScanUploadService? _uploadService;

  /// Kirim sekarang; null berarti gagal dan sudah masuk antrean.
  Future<String?> save(QueuedScan entry) async {
    try {
      await _repository.savePayload(entry.payload);
      await _queue.remove(entry.uuid);
      return entry.uuid;
    } catch (e) {
      debugPrint('[ScanSave] gagal, masuk antrean: $e');
      await _queue.enqueue(entry);
      return null;
    }
  }

  /// Retry saat app dibuka / setelah login. Upload ulang foto bila pertama
  /// kali gagal, lalu kirim payload terbaru. Best-effort.
  Future<int> retryPending() async {
    final uploader = _uploadService;
    return _queue.retryAll((entry) async {
      final path = entry.localImagePath;
      if (uploader != null &&
          path != null &&
          path.isNotEmpty &&
          entry.payload['p_image_path'] == null) {
        final url = await uploader.upload(path);
        if (url != null) {
          entry.payload['p_image_path'] = url;
        }
      }
      await _repository.savePayload(entry.payload);
    });
  }
}

final scanQueueProvider = FutureProvider<ScanQueue>((ref) async {
  return ScanQueue.create();
});

final scanSaveServiceProvider = FutureProvider<ScanSaveService>((ref) async {
  return ScanSaveService(
    ref.read(analysisRepositoryProvider),
    await ref.read(scanQueueProvider.future),
    ref.read(scanUploadServiceProvider),
  );
});
