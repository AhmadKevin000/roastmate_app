/// Exception alur analisis yang dilempar lintas isolate.
///
/// Dipisah dari `inference_pipeline.dart` supaya `inference_isolate.dart`
/// bisa melempar exception ini tanpa circular import.
library;

/// Tidak ada biji yang terdeteksi pada foto.
///
/// Dipakai untuk 0 biji **dan** jumlah di bawah [kMinBeansForAnalysis].
/// Pesan sengaja diseragamkan: user tidak perlu tahu bedanya 0 dan 4 biji,
/// yang penting diarahkan memotret ulang lebih dekat.
class NoBeansDetectedException implements Exception {
  const NoBeansDetectedException([this.detectedCount = 0]);

  /// Jumlah biji yang sempat terdeteksi. Hanya untuk log/diagnostik.
  final int detectedCount;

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
