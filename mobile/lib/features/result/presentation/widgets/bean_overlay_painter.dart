import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/roastmate_colors.dart';
import '../../../../shared/models/analysis_result.dart';

/// Overlay bounding box di atas foto analisis.
///
/// [imageSize] adalah ukuran intrinsik gambar. Karena foto dirender dengan
/// `BoxFit.cover`, painter ikut menghitung crop tengah supaya koordinat 0..1
/// tetap jatuh tepat di atas biji. Selama ukuran gambar belum diketahui,
/// painter tidak menggambar apa pun.
class BeanOverlayPainter extends CustomPainter {
  BeanOverlayPainter(this.detections, {this.imageSize});

  final List<BeanDetection> detections;
  final Size? imageSize;

  @override
  void paint(Canvas canvas, Size size) {
    final intrinsic = imageSize;
    if (intrinsic == null ||
        intrinsic.width <= 0 ||
        intrinsic.height <= 0) {
      return;
    }

    final unit = size.shortestSide / 250;

    for (final det in detections) {
      final rect = clampRect(
        mapCoverRect(det.normalizedRect, size, intrinsic),
        size,
      );
      if (rect.isEmpty) continue;

      final color =
          RoastmateColors.defect[det.classLabel.name] ?? RoastmateColors.primary;

      if (det.classLabel == DefectClass.normal) {
        final paint = Paint()
          ..color = color.withValues(alpha: 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0 * unit;
        canvas.drawRect(rect, paint);
        continue;
      }

      final boxPaint = Paint()
        ..color = color.withValues(alpha: 0.3)
        ..style = PaintingStyle.fill;
      canvas.drawRect(rect, boxPaint);

      final strokePaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 * unit;
      canvas.drawRect(rect, strokePaint);

      final textPainter = TextPainter(
        text: TextSpan(
          text: _labelName(det.classLabel),
          style: TextStyle(
            color: Colors.white,
            fontSize: 8 * unit,
            fontWeight: FontWeight.bold,
            fontFamily: 'Inter',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final labelRect = labelRectFor(
        rect,
        Size(textPainter.width + 4 * unit, textPainter.height + 4 * unit),
        size,
      );
      canvas.drawRect(labelRect, Paint()..color = color);
      textPainter.paint(
        canvas,
        Offset(labelRect.left + 2 * unit, labelRect.top + 2 * unit),
      );
    }
  }

  /// Petakan rect ternormalisasi ke canvas dengan transformasi `BoxFit.cover`.
  static Rect mapCoverRect(Rect normalized, Size canvas, Size image) {
    if (image.width <= 0 || image.height <= 0) return Rect.zero;
    final scale = math.max(
      canvas.width / image.width,
      canvas.height / image.height,
    );
    final drawnWidth = image.width * scale;
    final drawnHeight = image.height * scale;
    final dx = (canvas.width - drawnWidth) / 2;
    final dy = (canvas.height - drawnHeight) / 2;

    return Rect.fromLTWH(
      dx + normalized.left * drawnWidth,
      dy + normalized.top * drawnHeight,
      normalized.width * drawnWidth,
      normalized.height * drawnHeight,
    );
  }

  /// Potong rect agar tidak meluber keluar canvas.
  static Rect clampRect(Rect rect, Size size) {
    final bounds = Offset.zero & size;
    final clamped = rect.intersect(bounds);
    return clamped.isEmpty ? Rect.zero : clamped;
  }

  /// Label di bawah bbox; pindah ke atas bila tidak muat di tepi bawah.
  static Rect labelRectFor(Rect box, Size labelSize, Size canvas) {
    final top = box.bottom + labelSize.height > canvas.height
        ? box.top - labelSize.height
        : box.bottom;
    final left = box.left + labelSize.width > canvas.width
        ? canvas.width - labelSize.width
        : box.left;
    return Rect.fromLTWH(left, top, labelSize.width, labelSize.height);
  }

  String _labelName(DefectClass c) {
    switch (c) {
      case DefectClass.normal:
        return 'Normal';
      case DefectClass.quaker:
        return 'Quaker';
      case DefectClass.broken:
        return 'Broken';
      case DefectClass.severe:
        return 'Severe';
    }
  }

  @override
  bool shouldRepaint(covariant BeanOverlayPainter oldDelegate) {
    if (oldDelegate.imageSize != imageSize) return true;
    if (oldDelegate.detections.length != detections.length) return true;
    for (var i = 0; i < detections.length; i++) {
      final a = detections[i];
      final b = oldDelegate.detections[i];
      if (a.classLabel != b.classLabel ||
          a.normalizedRect != b.normalizedRect ||
          a.confidence != b.confidence) {
        return true;
      }
    }
    return false;
  }
}
