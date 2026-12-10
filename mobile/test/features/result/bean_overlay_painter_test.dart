// Uji matematika overlay: transformasi BoxFit.cover, clamp, label tepi,
// dan shouldRepaint tanpa render widget.

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:pbl_sem5/features/result/presentation/widgets/bean_overlay_painter.dart';
import 'package:pbl_sem5/shared/enums/defect_class.dart';
import 'package:pbl_sem5/shared/models/bean_detection.dart';

BeanDetection _det({
  DefectClass label = DefectClass.quaker,
  Rect rect = const Rect.fromLTWH(0.1, 0.2, 0.3, 0.4),
}) {
  return BeanDetection(
    classLabel: label,
    normalizedRect: rect,
    confidence: 0.9,
  );
}

void main() {
  const canvas = Size(340, 252);

  test('cover 3:2 di canvas 1.35 memotong horizontal (dx < 0, dy = 0)', () {
    final mapped = BeanOverlayPainter.mapCoverRect(
      const Rect.fromLTWH(0, 0, 1, 1),
      canvas,
      const Size(450, 300),
    );

    expect(mapped.left, closeTo(-19, 0.001));
    expect(mapped.top, closeTo(0, 0.001));
    expect(mapped.width, closeTo(378, 0.001));
    expect(mapped.height, closeTo(252, 0.001));
  });

  test('cover 4:3 di canvas 1.35 memotong vertikal (dx = 0, dy < 0)', () {
    final mapped = BeanOverlayPainter.mapCoverRect(
      const Rect.fromLTWH(0, 0, 1, 1),
      canvas,
      const Size(400, 300),
    );

    expect(mapped.left, closeTo(0, 0.001));
    expect(mapped.top, closeTo(-1.5, 0.001));
  });

  test('clamp memotong bbox yang melewati tepi canvas', () {
    final rect = Rect.fromLTWH(0.95 * 340, 0.95 * 252, 0.1 * 340, 0.1 * 252);
    final clamped = BeanOverlayPainter.clampRect(rect, canvas);

    expect(clamped.right, lessThanOrEqualTo(canvas.width));
    expect(clamped.bottom, lessThanOrEqualTo(canvas.height));
    expect(clamped.left, greaterThanOrEqualTo(0));
    expect(clamped.top, greaterThanOrEqualTo(0));
  });

  test('bbox di luar canvas sepenuhnya menjadi Rect.zero', () {
    final clamped = BeanOverlayPainter.clampRect(
      const Rect.fromLTWH(400, 300, 20, 20),
      canvas,
    );
    expect(clamped, Rect.zero);
  });

  test('label pindah ke atas bbox saat menyentuh tepi bawah', () {
    final label = BeanOverlayPainter.labelRectFor(
      Rect.fromLTWH(10, 240, 50, 12),
      const Size(30, 12),
      canvas,
    );

    expect(label.top, closeTo(228, 0.001));
  });

  test('label tetap di bawah saat masih muat', () {
    final label = BeanOverlayPainter.labelRectFor(
      Rect.fromLTWH(10, 100, 50, 12),
      const Size(30, 12),
      canvas,
    );

    expect(label.top, closeTo(112, 0.001));
  });

  test('shouldRepaint hanya saat detections atau imageSize berubah', () {
    final detections = <BeanDetection>[_det()];
    final painter = BeanOverlayPainter(
      detections,
      imageSize: const Size(400, 300),
    );

    expect(
      painter.shouldRepaint(
        BeanOverlayPainter(detections, imageSize: const Size(400, 300)),
      ),
      isFalse,
    );
    expect(
      painter.shouldRepaint(
        BeanOverlayPainter(detections, imageSize: const Size(300, 400)),
      ),
      isTrue,
    );
    expect(
      painter.shouldRepaint(
        BeanOverlayPainter(
          <BeanDetection>[_det(rect: const Rect.fromLTWH(0, 0, 0.1, 0.1))],
          imageSize: const Size(400, 300),
        ),
      ),
      isTrue,
    );
  });
}
