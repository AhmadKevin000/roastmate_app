/// Cache model TFLite di filesystem agar bisa dibaca dari background isolate.
///
/// Asset Flutter tidak bisa diakses langsung dari isolate non-UI (tidak ada
/// `rootBundle`), sementara inference harus jalan di isolate. Solusi: salin
/// asset ke direktori aplikasi **sekali** (dengan cek ukuran), lalu isolate
/// membaca file biasa. Ini juga menjaga RAM tetap rendah karena interpreter
/// memuat model langsung dari file.
library;

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'model_hashes.dart';

/// Nama file model kanonik (`docs/ARCHITECTURE_MOBILE.md` §7).
class ModelPaths {
  const ModelPaths({
    required this.detector,
    required this.species,
    required this.roast,
    required this.defect,
    this.verifier,
  });

  final String detector;
  final String species;
  final String roast;
  final String defect;

  /// Verifier pending; jalur produksi detector-only dan selalu null.
  final String? verifier;
}

/// Penyalin asset model → file lokal (idempoten, diverifikasi SHA-256).
class ModelAssetCache {
  ModelAssetCache._();

  static final ModelAssetCache instance = ModelAssetCache._();

  /// Path model yang sudah diverifikasi hash-nya, diinject di test.
  @visibleForTesting
  static String Function(String name)? pathResolver;

  /// Nama asset di `pubspec.yaml`.
  static const Map<String, String> assets = <String, String>{
    'bean_detection.tflite': 'assets/models/bean_detection.tflite',
    'species_classifier.tflite': 'assets/models/species_classifier.tflite',
    'roast_classifier.tflite': 'assets/models/roast_classifier.tflite',
    'defect_classifier.tflite': 'assets/models/defect_classifier.tflite',
  };

  /// Verifier opsional. Aktif hanya setelah hash-nya ada di [kModelSha256].
  static const String verifierName = 'coffee_verifier.tflite';
  static const String verifierAsset = 'assets/models/coffee_verifier.tflite';

  ModelPaths? _cached;

  /// Pastikan model wajib tersedia sebagai file; kembalikan path-nya.
  Future<ModelPaths> ensure() async {
    final cached = _cached;
    if (cached != null) return cached;

    final resolver = pathResolver;
    if (resolver != null) {
      // Mode test: pakai file yang disiapkan test, tanpa plugin platform.
      final paths = <String, String>{};
      for (final entry in assets.entries) {
        final name = entry.key;
        final file = File(resolver(name));
        if (!await _hashMatches(file, kModelSha256[name]!)) {
          throw StateError(
            'Model $name has tidak cocok. Inference dibatalkan.',
          );
        }
        paths[name] = file.path;
      }
      return ModelPaths(
        detector: paths['bean_detection.tflite']!,
        species: paths['species_classifier.tflite']!,
        roast: paths['roast_classifier.tflite']!,
        defect: paths['defect_classifier.tflite']!,
        verifier: await _optionalVerifier(File(resolver(verifierName))),
      );
    }

    final dir = Directory(
      p.join((await getApplicationSupportDirectory()).path, 'models'),
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    final paths = <String, String>{};
    for (final entry in assets.entries) {
      final name = entry.key;
      final target = File(p.join(dir.path, name));
      final expectedHash = kModelSha256[name]!;

      final data = await rootBundle.load(entry.value);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final assetHash = sha256.convert(bytes).toString();

      if (!await _hashMatches(target, assetHash)) {
        debugPrint('[ModelCache] Menyalin $name (${bytes.length} bytes)…');
        await target.writeAsBytes(bytes, flush: true);
      }
      if (!await _hashMatches(target, assetHash)) {
        throw StateError(
          'Model $name gagal diverifikasi setelah disalin ulang. '
          'Hash asset: $assetHash. Inference dibatalkan.',
        );
      }
      if (assetHash != expectedHash) {
        throw StateError(
          'Model $name tidak sesuai artefacts training. '
          'Hash: $assetHash, diharapkan: $expectedHash. Inference dibatalkan.',
        );
      }
      paths[name] = target.path;
    }

    final result = ModelPaths(
      detector: paths['bean_detection.tflite']!,
      species: paths['species_classifier.tflite']!,
      roast: paths['roast_classifier.tflite']!,
      defect: paths['defect_classifier.tflite']!,
      verifier: await _copyOptionalVerifier(dir),
    );
    _cached = result;
    return result;
  }

  static Future<String?> _optionalVerifier(File file) async {
    final expected = kModelSha256[verifierName];
    if (expected == null) return null;
    if (!await _hashMatches(file, expected)) {
      throw StateError(
        'Model $verifierName hash tidak cocok. Inference dibatalkan.',
      );
    }
    return file.path;
  }

  static Future<String?> _copyOptionalVerifier(Directory dir) async {
    final expected = kModelSha256[verifierName];
    if (expected == null) return null;

    final target = File(p.join(dir.path, verifierName));
    final ByteData data;
    try {
      data = await rootBundle.load(verifierAsset);
    } catch (_) {
      // Verifier belum dideklarasikan di pubspec. Jangan gagalkan seluruh
      // scan; detektor + classifier tetap berjalan, verifier nonaktif.
      debugPrint('[ModelCache] $verifierAsset belum tersedia; verifier off.');
      return null;
    }
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    final assetHash = sha256.convert(bytes).toString();

    if (!await _hashMatches(target, assetHash)) {
      debugPrint(
        '[ModelCache] Menyalin $verifierName (${bytes.length} bytes)…',
      );
      await target.writeAsBytes(bytes, flush: true);
    }
    if (!await _hashMatches(target, assetHash)) {
      throw StateError(
        'Model $verifierName gagal diverifikasi setelah disalin ulang. '
        'Hash asset: $assetHash. Inference dibatalkan.',
      );
    }
    if (assetHash != expected) {
      throw StateError(
        'Model $verifierName tidak sesuai artefacts training. '
        'Hash: $assetHash, diharapkan: $expected. Inference dibatalkan.',
      );
    }
    return target.path;
  }

  static Future<bool> _hashMatches(File file, String expected) async {
    if (!await file.exists()) return false;
    final digest = sha256.convert(await file.readAsBytes()).toString();
    return digest == expected;
  }
}
