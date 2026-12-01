import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:pbl_sem5/inference/image_quality.dart';

void main() {
  group('checkImageQuality', () {
    test('foto tajam (kotak-kotak) → ok', () {
      // Kontras 60..190: tajam (variance tinggi) TANPA clipping
      // (tidak ada piksel < 10 atau > 245).
      final image = img.Image(width: 640, height: 480, numChannels: 3);
      for (var y = 0; y < image.height; y++) {
        for (var x = 0; x < image.width; x++) {
          final v = (x ~/ 2 + y ~/ 2).isEven ? 190 : 60;
          image.setPixelRgb(x, y, v, v, v);
        }
      }

      final report = checkImageQuality(image);
      expect(report.ok, isTrue);
      expect(report.reason, isNull);
      expect(report.sharpness, greaterThan(kMinSharpness));
    });

    test('foto blur (warna solid) → ditolak, reason blur', () {
      final image = img.Image(width: 640, height: 480, numChannels: 3);
      img.fill(image, color: img.ColorRgb8(120, 120, 120));

      final report = checkImageQuality(image);
      expect(report.ok, isFalse);
      expect(report.reason, contains('blur'));
    });

    test('foto gelap (RGB 5,5,5) → ditolak, reason gelap', () {
      final image = img.Image(width: 640, height: 480, numChannels: 3);
      img.fill(image, color: img.ColorRgb8(5, 5, 5));

      final report = checkImageQuality(image);
      expect(report.ok, isFalse);
      expect(report.reason, contains('gelap'));
      expect(report.meanLuminance, lessThan(kMinMeanLuminance));
    });

    test('pemeriksaan urut: gelap dideteksi sebelum blur', () {
      // Gelap sekaligus blur → reason harus "gelap" (urutan pemeriksaan).
      final image = img.Image(width: 640, height: 480, numChannels: 3);
      img.fill(image, color: img.ColorRgb8(5, 5, 5));

      final report = checkImageQuality(image);
      expect(report.reason, contains('gelap'));
      expect(report.reason, isNot(contains('blur')));
    });

    test('clipping (45% piksel ekstrem) → clippedRatio > 0.40', () {
      // Pola: blok 2 px hitam/putih di 90% kolom kanan, sisanya mid-gray
      // aman → ±45% piksel di luar rentang 10..245.
      final image = img.Image(width: 640, height: 480, numChannels: 3);
      img.fill(image, color: img.ColorRgb8(128, 128, 128));
      for (var y = 0; y < image.height; y++) {
        for (var x = (image.width * 0.1).round(); x < image.width; x++) {
          final white = (x ~/ 2 + y ~/ 2).isEven;
          image.setPixelRgb(
            x,
            y,
            white ? 255 : 0,
            white ? 255 : 0,
            white ? 255 : 0,
          );
        }
      }

      final report = checkImageQuality(image);
      expect(report.clippedRatio, greaterThan(kMaxClippedRatio));
      expect(report.meanLuminance, greaterThanOrEqualTo(kMinMeanLuminance));
      expect(report.reason, contains('terang'));
    });

    test('foto besar 4000×3000 → ok dan selesai < 500 ms', () {
      // Downscale ke 512: 4000×3000 → 512×384. Laplacian menghitung gradien
      // antar-piksel SETELAH downscale, jadi pola harus punya frekuensi
      // tinggi pada SKALA 512 — checkerboard 2 px hasil downscale `average`
      // dari checkerboard ~13 px (4000/512 ≈ 7.8) jadi bukan kontras penuh,
      // tapi masih harus melewati kMinSharpness.
      final random = math.Random(42);
      final image = img.Image(width: 4000, height: 3000, numChannels: 3);
      for (var y = 0; y < image.height; y++) {
        for (var x = 0; x < image.width; x++) {
          final base = (x ~/ 8 + y ~/ 8).isEven ? 190 : 60;
          final v = (base + random.nextInt(30) - 15).clamp(0, 255);
          image.setPixelRgb(x, y, v, v, v);
        }
      }

      final sw = Stopwatch()..start();
      final report = checkImageQuality(image);
      sw.stop();

      expect(report.ok, isTrue);
      expect(sw.elapsed.inMilliseconds, lessThan(500));
    });
  });
}
