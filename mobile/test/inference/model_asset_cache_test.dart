import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pbl_sem5/inference/model_asset_cache.dart';
import 'package:pbl_sem5/inference/model_hashes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('model_cache_test');
    ModelAssetCache.pathResolver = null;
  });

  tearDown(() async {
    ModelAssetCache.pathResolver = null;
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  Future<File> writeModel(String name, List<int> bytes) =>
      File('${dir.path}/$name').writeAsBytes(bytes);

  test('modelVersionFromHashes memakai 6 char hash artefak', () {
    final version = modelVersionFromHashes();
    expect(version, contains(kModelSha256['bean_detection.tflite']!.substring(0, 6)));
    expect(version, contains('mobilenetv3-fp32@'));
  });

  test('semua hash artefak 64 karakter hex', () {
    for (final entry in kModelSha256.entries) {
      expect(entry.value, hasLength(64), reason: entry.key);
      expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(entry.value), isTrue);
    }
  });

  test('pathResolver menolak file dengan hash salah', () async {
    final file = await writeModel('bean_detection.tflite', <int>[1, 2, 3]);
    ModelAssetCache.pathResolver = (_) => file.path;

    expect(
      ModelAssetCache.instance.ensure(),
      throwsA(isA<StateError>().having(
        (e) => e.toString(),
        'message',
        contains('Inference dibatalkan'),
      )),
    );
  });

  test('hash tidak sesuai konstanta → error jelas, tidak lanjut inference',
      () async {
    final file = await writeModel('bean_detection.tflite', <int>[1, 2, 3]);
    ModelAssetCache.pathResolver = (_) => file.path;

    expect(
      ModelAssetCache.instance.ensure(),
      throwsA(isA<StateError>().having(
        (e) => e.toString(),
        'message',
        contains('Inference dibatalkan'),
      )),
    );
  });

  test('file model hilang → error, bukan diam-diam pakai path usang', () async {
    ModelAssetCache.pathResolver = (_) => '${dir.path}/tidak_ada.tflite';

    expect(
      ModelAssetCache.instance.ensure(),
      throwsA(isA<StateError>()),
    );
  });
}
