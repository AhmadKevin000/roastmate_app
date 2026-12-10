import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Satu scan yang gagal dikirim ke cloud. Payload RPC disimpan utuh supaya
/// retry tidak perlu mengulang inference.
@immutable
class QueuedScan {
  const QueuedScan({
    required this.uuid,
    required this.payload,
    this.localImagePath,
    this.attempts = 0,
  });

  final String uuid;
  final Map<String, Object?> payload;
  final String? localImagePath;
  final int attempts;

  Map<String, Object?> toJson() => <String, Object?>{
        'uuid': uuid,
        'payload': payload,
        'localImagePath': localImagePath,
        'attempts': attempts,
      };

  factory QueuedScan.fromJson(Map<String, dynamic> json) => QueuedScan(
        uuid: json['uuid'] as String,
        payload: Map<String, Object?>.from(json['payload'] as Map),
        localImagePath: json['localImagePath'] as String?,
        attempts: (json['attempts'] as num?)?.toInt() ?? 0,
      );
}

/// Antrean scan offline berbasis SharedPreferences.
///
/// Batas 20 entri; yang tertua dibuang dengan peringatan. Retry berhenti
/// setelah 3 kali gagal tetapi entri tetap disimpan (tidak ada data hilang).
class ScanQueue {
  ScanQueue(this._prefs);

  static const String storageKey = 'scan_queue_v1';
  static const int maxEntries = 20;
  static const int maxAttempts = 3;

  final SharedPreferences _prefs;

  static Future<ScanQueue> create() async =>
      ScanQueue(await SharedPreferences.getInstance());

  List<QueuedScan> readAll() {
    final raw = _prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(QueuedScan.fromJson)
          .toList();
    } on FormatException {
      return const [];
    }
  }

  Future<void> enqueue(QueuedScan entry) async {
    final entries = [...readAll(), entry];
    if (entries.length > maxEntries) {
      final dropped = entries.length - maxEntries;
      debugPrint('[ScanQueue] antrean penuh — buang $dropped entri tertua.');
      entries.removeRange(0, dropped);
    }
    await _write(entries);
  }

  Future<void> remove(String uuid) async {
    final entries = readAll().where((e) => e.uuid != uuid).toList();
    await _write(entries);
  }

  /// Coba kirim ulang semua entri. Entri dihapus hanya saat [send] sukses.
  /// Mengembalikan jumlah entri yang berhasil dikirim.
  Future<int> retryAll(
    Future<void> Function(QueuedScan entry) send,
  ) async {
    var sent = 0;
    for (final entry in readAll()) {
      if (entry.attempts >= maxAttempts) continue;
      try {
        await send(entry);
        await remove(entry.uuid);
        sent++;
      } catch (e) {
        debugPrint('[ScanQueue] retry ${entry.uuid} gagal: $e');
        await _replace(entry, entry.attempts + 1);
      }
    }
    return sent;
  }

  Future<void> _replace(QueuedScan entry, int attempts) async {
    final entries = readAll().map(
      (e) => e.uuid == entry.uuid
          ? QueuedScan(
              uuid: e.uuid,
              payload: e.payload,
              localImagePath: e.localImagePath,
              attempts: attempts,
            )
          : e,
    );
    await _write(entries.toList());
  }

  Future<void> _write(List<QueuedScan> entries) async {
    await _prefs.setString(
      storageKey,
      jsonEncode(entries.map((e) => e.toJson()).toList()),
    );
  }
}
