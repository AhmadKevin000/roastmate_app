import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// Path asset template `reason` rekomendasi (key `Species|Roast[|Quality]`).
const String kReasonTemplateAsset = 'assets/knowledge/reason_templates.json';

/// Sumber teks `reason` rekomendasi per konteks species × roast × quality.
///
/// Pengganti sementara narasi dari engine ML/LLM: teks statis naratif
/// Indonesia yang nyambung dengan konteks hasil analisis (keputusan desain,
/// `docs/plans` — Plan 1 item 2). Key `Species|Roast|Quality` hanya dipakai
/// bila metode yang terpilih berbeda dari teks base (mis. Tubruk untuk
/// kualitas `Low`); selebihnya fallback ke `Species|Roast`.
class ReasonTemplateSource {
  const ReasonTemplateSource();

  /// Muat seluruh peta key → teks.
  Future<Map<String, String>> loadAll() async {
    final raw = await rootBundle.loadString(kReasonTemplateAsset);
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final reasons = data['reasons'] as Map<String, dynamic>;
    return <String, String>{
      for (final e in reasons.entries) e.key: e.value as String,
    };
  }

  /// Teks `reason` untuk konteks [species] × [roast] × [quality].
  ///
  /// Urutan lookup: `Species|Roast|Quality` → `Species|Roast` → fallback
  /// generik.
  Future<String> reasonFor(
    String species,
    String roast, {
    String? quality,
  }) async {
    final reasons = await loadAll();
    return (quality == null ? null : reasons['$species|$roast|$quality']) ??
        reasons['$species|$roast'] ??
        'Biji $species (${roast.toLowerCase()} roast) paling aman diseduh dengan '
            'parameter tengah: rasio 1:15, suhu 92 °C, gilingan medium. Haluskan '
            'gilingan bila cup terasa tipis, kasarkan bila terlalu pahit.';
  }
}