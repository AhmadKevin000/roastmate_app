/// Operasi gambar untuk pipeline inference (pure Dart, `package:image`).
///
/// Kontrak preprocessing (`docs/ARCHITECTURE_ML.md` §4):
/// - Detector: letterbox 640×640, **RGB, 0..1** (YOLO).
/// - Classifier: crop + margin 10% → resize **224 bilinear**, **RGB, 0..255**
///   (normalisasi ImageNet ada di dalam model — jangan dinormalisasi di sini).
library;

import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Nilai padding letterbox (abu-abu YOLO standar).
const int kLetterboxPadValue = 114;

/// Hasil letterbox: gambar persegi + transformasi balik ke koordinat asli.
class LetterboxResult {
  const LetterboxResult({
    required this.image,
    required this.scale,
    required this.padX,
    required this.padY,
  });

  final img.Image image;
  final double scale;
  final double padX;
  final double padY;
}

/// Letterbox [src] ke kanvas persegi [size] tanpa mengubah rasio aspek.
LetterboxResult letterbox(img.Image src, {int size = 640}) {
  final scale = _min(size / src.width, size / src.height);
  final newWidth = (src.width * scale).round().clamp(1, size);
  final newHeight = (src.height * scale).round().clamp(1, size);
  final padX = ((size - newWidth) / 2).round();
  final padY = ((size - newHeight) / 2).round();

  final canvas = img.Image(width: size, height: size, numChannels: 3);
  img.fill(canvas, color: img.ColorRgb8(114, 114, 114));
  final resized = img.copyResize(
    src,
    width: newWidth,
    height: newHeight,
    interpolation: img.Interpolation.linear,
  );
  img.compositeImage(canvas, resized, dstX: padX, dstY: padY);

  return LetterboxResult(
    image: canvas,
    scale: scale,
    padX: padX.toDouble(),
    padY: padY.toDouble(),
  );
}

/// Tensor input detector: NHWC, RGB, rentang **0..1**.
Float32List toDetectorInput(img.Image image) {
  final out = Float32List(image.width * image.height * 3);
  fillDetectorInput(image, out);
  return out;
}

/// Isi [out] dengan tensor detector tanpa alokasi baru.
void fillDetectorInput(img.Image image, Float32List out) {
  final bytes = image.getBytes(order: img.ChannelOrder.rgb);
  if (out.length != bytes.length) {
    throw ArgumentError(
      'Buffer detector ${out.length} != ${bytes.length} byte gambar.',
    );
  }
  for (var i = 0; i < bytes.length; i++) {
    out[i] = bytes[i] / 255.0;
  }
}

/// Tensor input classifier: NHWC, RGB, rentang **0..255** (tanpa normalisasi).
Float32List toClassifierInput(img.Image image) {
  final out = Float32List(image.width * image.height * 3);
  fillClassifierInput(image, out);
  return out;
}

/// Isi [out] dengan tensor classifier tanpa alokasi baru.
void fillClassifierInput(img.Image image, Float32List out) {
  final bytes = image.getBytes(order: img.ChannelOrder.rgb);
  if (out.length != bytes.length) {
    throw ArgumentError(
      'Buffer classifier ${out.length} != ${bytes.length} byte gambar.',
    );
  }
  for (var i = 0; i < bytes.length; i++) {
    out[i] = bytes[i].toDouble();
  }
}

/// Crop **persegi** di tengah bbox (kontrak training 224×224), dengan
/// margin relatif terhadap sisi terpanjang. Mengembalikan `null` bila sisi
/// crop di gambar asli < [minSourceSide] — biji terlalu kecil tidak boleh
/// di-upscale menjadi klasifikasi noise yang percaya diri.
img.Image? cropNormalized(
  img.Image src,
  double x1,
  double y1,
  double x2,
  double y2, {
  double margin = 0.10,
  int outputSize = 224,
  int minSourceSide = 24,
}) {
  final cx = ((x1 + x2) / 2) * src.width;
  final cy = ((y1 + y2) / 2) * src.height;
  final boxW = (x2 - x1).abs().clamp(0.0, 1.0) * src.width;
  final boxH = (y2 - y1).abs().clamp(0.0, 1.0) * src.height;
  final longest = boxW > boxH ? boxW : boxH;

  // Sisi persegi = sisi terpanjang + margin 10% di kedua arah.
  var side = longest * (1 + 2 * margin);
  final maxSide = src.width < src.height ? src.width : src.height;
  if (side > maxSide) side = maxSide.toDouble();
  if (side < minSourceSide) return null;

  final cropSide = side.round();
  var left = (cx - cropSide / 2).round().clamp(0, src.width - cropSide);
  var top = (cy - cropSide / 2).round().clamp(0, src.height - cropSide);

  final cropped = img.copyCrop(
    src,
    x: left,
    y: top,
    width: cropSide,
    height: cropSide,
  );

  return img.copyResize(
    cropped,
    width: outputSize,
    height: outputSize,
    interpolation: img.Interpolation.linear,
  );
}

double _min(double a, double b) => a < b ? a : b;
