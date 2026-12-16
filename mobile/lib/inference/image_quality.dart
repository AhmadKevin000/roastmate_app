/// Quality gate foto sebelum masuk detektor (`PRD.md` §134–136).
///
/// Foto blur/gelap/terpotong (clipping) ditolak **sebelum** inference —
/// detektor pada foto tak layak menghasilkan bbox acak dan skor ngawur.
///
/// Fungsi ini **pure dan sinkron** (tidak menyentuh TFLite), sehingga bisa
/// diuji tanpa model. Dijalankan di dalam isolate inference yang sama
/// (keputusan D-03).
library;

import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Ambang kualitas foto. Dikalibrasi ulang setelah 20 sampel foto HP nyata.
const int kQualityWorkingSize = 512; // long edge untuk metrik
const double kMinSharpness = 100.0; // variance of Laplacian, 0..255
const double kMinMeanLuminance = 50.0;
const double kMaxClippedRatio = 0.40; // piksel dengan luminance <10 atau >245
const int kMinBeansForAnalysis =
    5; // 8 Des 2026: dikurangi dari 10 (masukan dosen)

/// Hasil pemeriksaan kualitas satu foto.
class ImageQualityReport {
  const ImageQualityReport({
    required this.sharpness,
    required this.meanLuminance,
    required this.clippedRatio,
    required this.ok,
    this.reason,
  });

  /// Variance of Laplacian pada ukuran kerja [kQualityWorkingSize].
  final double sharpness;

  /// Rata-rata luminance 0..255.
  final double meanLuminance;

  /// Fraksi piksel dengan luminance < 10 atau > 245 (0..1), diukur pada
  /// **area tengah 60%** tempat objek berada — bukan seluruh frame.
  final double clippedRatio;

  final bool ok;

  /// Alasan penolakan, siap tampil (bahasa Indonesia). Null bila `ok`.
  final String? reason;
}

/// Periksa kualitas [source]: gelap → blur → clipping (urutan pemeriksaan).
ImageQualityReport checkImageQuality(img.Image source) {
  // Metrik Laplacian bergantung skala — ukuran kerja wajib dikunci.
  final longEdge = source.width > source.height ? source.width : source.height;
  final work = longEdge > kQualityWorkingSize
      ? img.copyResize(
          source,
          width: (source.width * kQualityWorkingSize / longEdge).round(),
          height: (source.height * kQualityWorkingSize / longEdge).round(),
          interpolation: img.Interpolation.average,
        )
      : source;

  final bytes = work.getBytes(order: img.ChannelOrder.rgb);
  final lum = Float64List(work.width * work.height);
  var sum = 0.0;
  var clipped = 0;
  // Background putih (meja, kertas) sering menyumbang >40% frame. Mengukur
  // clipping di area tengah 60% menghindari penolakan foto yang bijinya
  // normal — bukti: sample_batch.jpg 60% clipping global, tapi 19% di tengah.
  final cx0 = (work.width * 0.2).round();
  final cx1 = (work.width * 0.8).round();
  final cy0 = (work.height * 0.2).round();
  final cy1 = (work.height * 0.8).round();
  var centerCount = 0;
  for (var i = 0, j = 0; i < lum.length; i++, j += 3) {
    final l = 0.299 * bytes[j] + 0.587 * bytes[j + 1] + 0.114 * bytes[j + 2];
    lum[i] = l;
    sum += l;
    final x = i % work.width;
    final y = i ~/ work.width;
    if (x >= cx0 && x < cx1 && y >= cy0 && y < cy1) {
      centerCount++;
      if (l < 10 || l > 245) clipped++;
    }
  }
  final mean = sum / lum.length;
  final clippedRatio = centerCount == 0 ? 0.0 : clipped / centerCount;

  // Sharpness = variance respons Laplacian 4-neighbour pada piksel interior.
  // Sengaja tidak memakai `img.convolution` — implementasi uint8 memotong
  // nilai negatif ke 0 sehingga respons Laplacian hilang.
  var lapSum = 0.0;
  var lapSqSum = 0.0;
  var count = 0;
  for (var y = 1; y < work.height - 1; y++) {
    for (var x = 1; x < work.width - 1; x++) {
      final i = y * work.width + x;
      final r =
          4 * lum[i] -
          lum[i - 1] -
          lum[i + 1] -
          lum[i - work.width] -
          lum[i + work.width];
      lapSum += r;
      lapSqSum += r * r;
      count++;
    }
  }

  final meanLap = count == 0 ? 0.0 : lapSum / count;
  final variance = count == 0 ? 0.0 : lapSqSum / count - meanLap * meanLap;

  if (mean < kMinMeanLuminance) {
    return ImageQualityReport(
      sharpness: variance,
      meanLuminance: mean,
      clippedRatio: clippedRatio,
      ok: false,
      reason: 'Foto terlalu gelap. Ambil foto di tempat yang lebih terang.',
    );
  }
  if (variance < kMinSharpness) {
    return ImageQualityReport(
      sharpness: variance,
      meanLuminance: mean,
      clippedRatio: clippedRatio,
      ok: false,
      reason: 'Foto blur. Tahan kamera dengan stabil dan coba lagi.',
    );
  }
  if (clippedRatio > kMaxClippedRatio) {
    return ImageQualityReport(
      sharpness: variance,
      meanLuminance: mean,
      clippedRatio: clippedRatio,
      ok: false,
      reason:
          'Foto terlalu terang atau terlalu kontras. Hindari cahaya langsung.',
    );
  }

  return ImageQualityReport(
    sharpness: variance,
    meanLuminance: mean,
    clippedRatio: clippedRatio,
    ok: true,
  );
}
