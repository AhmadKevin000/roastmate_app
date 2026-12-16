/// Exception alur analisis yang dilempar lintas isolate.
///
/// Dipisah dari `inference_pipeline.dart` supaya `inference_isolate.dart`
/// bisa melempar exception ini tanpa circular import.
library;

import 'image_quality.dart';

/// Tidak ada biji yang terdeteksi pada foto.
class NoBeansDetectedException implements Exception {
  const NoBeansDetectedException();

  @override
  String toString() =>
      'Tidak ada biji kopi yang terdeteksi. Dekatkan kamera dan coba lagi.';
}

/// Foto ditolak quality gate (blur / gelap / clipping).
class LowQualityImageException implements Exception {
  const LowQualityImageException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Jumlah biji di bawah ambang [kMinBeansForAnalysis].
class TooFewBeansException implements Exception {
  const TooFewBeansException(this.count);

  final int count;

  @override
  String toString() =>
      'Sample terlalu sedikit. Cobalah memotret lebih '
      'banyak biji kopi dalam satu foto.';
}
