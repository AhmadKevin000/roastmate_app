/// Decode foto ke RGBA dengan batas ukuran, sebelum masuk isolate inference.
///
/// `package:image` selalu men-decode JPEG resolusi penuh. Foto 12 MP butuh
/// ~48 MB RGBA; beberapa scan berturut-turut membuat puncak RAM Android
/// melewati batas. `dart:ui` bisa men-decode langsung ke ukuran target.
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// Foto yang sudah diperkecil, siap dikirim ke isolate.
class DecodedImageData {
  const DecodedImageData({
    required this.rgba,
    required this.width,
    required this.height,
  });

  final Uint8List rgba;
  final int width;
  final int height;
}

/// Decode [path] dengan sisi terpanjang maksimal [maxSide].
///
/// Melempar [FormatException] bila file bukan gambar yang bisa dibaca.
Future<DecodedImageData> decodeDownscaledImage(
  String path, {
  int maxSide = 1600,
}) async {
  final bytes = await File(path).readAsBytes();
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  final descriptor = await ui.ImageDescriptor.encoded(buffer);

  try {
    final longest = math.max(descriptor.width, descriptor.height);
    final scale = longest > maxSide ? maxSide / longest : 1.0;
    final targetWidth = math.max(1, (descriptor.width * scale).round());
    final targetHeight = math.max(1, (descriptor.height * scale).round());

    final codec = await descriptor.instantiateCodec(
      targetWidth: targetWidth,
      targetHeight: targetHeight,
    );
    try {
      final frame = await codec.getNextFrame();
      final image = frame.image;
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (data == null) {
          throw const FormatException('Foto tidak bisa dibaca.');
        }
        return DecodedImageData(
          rgba: data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          width: image.width,
          height: image.height,
        );
      } finally {
        image.dispose();
      }
    } finally {
      codec.dispose();
    }
  } finally {
    descriptor.dispose();
    buffer.dispose();
  }
}
