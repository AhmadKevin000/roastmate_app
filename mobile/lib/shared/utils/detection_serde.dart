import 'dart:convert';
import 'dart:ui';

import '../models/bean_detection.dart';
import 'defect_class_mapping.dart';

/// Payload jsonb deteksi — array objek, siap dikirim ke RPC.
List<Map<String, Object>> detectionsToCloudPayload(
  List<BeanDetection> detections,
) {
  return <Map<String, Object>>[
    for (final item in detections)
      <String, Object>{
        'x1': item.normalizedRect.left,
        'y1': item.normalizedRect.top,
        'x2': item.normalizedRect.right,
        'y2': item.normalizedRect.bottom,
        'c': item.confidence,
        'd': detectionCodeForDefect(item.classLabel),
      },
  ];
}

/// Serialisasi deteksi per-biji ke format jsonb ringkas:
/// `{"x1":..,"y1":..,"x2":..,"y2":..,"c":..,"d":"quaker"}`.
///
/// Kunci pendek menghemat ~40% ukuran payload. `d` lowercase (format kita).
String encodeDetections(List<BeanDetection> detections) =>
    jsonEncode(detectionsToCloudPayload(detections));

/// Decode jsonb deteksi. `null`, string kosong, dan list kosong → `[]`.
/// Baris lama tanpa kolom detections juga aman.
List<BeanDetection> decodeDetections(Object? raw) {
  if (raw == null) return const [];
  final decoded = raw is String ? jsonDecode(raw) : raw;
  if (decoded is! List) return const [];

  return <BeanDetection>[
    for (final entry in decoded)
      if (entry is Map) ...[
        BeanDetection(
          classLabel:
              defectClassFromDetectionCode((entry['d'] as String?) ?? 'normal'),
          normalizedRect: Rect.fromLTWH(
            (entry['x1'] as num?)?.toDouble() ?? 0,
            (entry['y1'] as num?)?.toDouble() ?? 0,
            ((entry['x2'] as num?)?.toDouble() ?? 0) -
                ((entry['x1'] as num?)?.toDouble() ?? 0),
            ((entry['y2'] as num?)?.toDouble() ?? 0) -
                ((entry['y1'] as num?)?.toDouble() ?? 0),
          ),
          confidence: (entry['c'] as num?)?.toDouble() ?? 0,
        ),
      ],
  ];
}
