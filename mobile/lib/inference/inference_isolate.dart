/// Pipeline inference yang berjalan di **background isolate**.
///
/// Isolate dibuat sekali dan dipakai ulang untuk semua scan. Interpreter TFLite
/// dimuat sekali, buffer input/output dipakai ulang, dan crop 224 dibuat sekali
/// lalu dipakai tiga classifier. Ini menekan puncak RAM dan
/// menghindari `Isolate.run` per scan.
///
/// Semua parameter masuk dan hasil keluar berupa Map/List primitif agar aman
/// dikirim antar isolate.
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter_litert/flutter_litert.dart';
import 'package:image/image.dart' as img;

import 'image_decode.dart';
import 'image_ops.dart';
import 'image_quality.dart';
import 'inference_exceptions.dart';
import 'model_labels.dart';
import 'yolo_postprocess.dart';

/// Batas jumlah biji yang diproses (jaga latensi & RAM).
///
/// 80 adalah default aman. Naikkan hanya setelah benchmark device menunjukkan
/// p95 masih di bawah 400 ms.
const int kMaxBeans = 80;

/// Sisi minimum crop di gambar asli sebelum di-upscale ke 224.
const int kMinSourceSide = 24;

/// Foto didecode ke sisi terpanjang ini sebelum masuk isolate.
const int kDecodeMaxSide = 1600;

/// Ambang detector v9 (eval terbaik: conf 0.35 / iou 0.45).
const double kDetectorConfidence = 0.35;
const double kDetectorIou = 0.45;

/// Gate verifier lama. Verifier pending; jangan dipakai di produksi.
const double kVerifierCoffeeMin = 0.60;

/// Cross-class suppression detector-only.
///
/// Box `coffee_bean` dibuang kalau bertumpuk dengan box `other` yang
/// confident. Nonaktif: eval v9 detector-only belum membuktikan suppression
/// menurunkan FP tanpa memotong recall.
const bool kOtherSuppressionEnabled = false;
const double kOtherSuppressionIou = 0.60;
const double kOtherSuppressionConf = 0.35;

/// Jumlah thread TFLite per interpreter.
const int kInferenceThreads = 2;

/// Hasil mentah satu biji (Map agar aman lintas isolate).
class RawBeanData {
  const RawBeanData({
    required this.box,
    required this.detectConfidence,
    required this.speciesProbs,
    required this.roastProbs,
    required this.defectProbs,
  });

  final List<double> box; // [x1,y1,x2,y2] ternormalisasi
  final double detectConfidence;
  final List<double> speciesProbs;
  final List<double> roastProbs;
  final List<double> defectProbs;
}

/// Jalankan pipeline penuh di worker isolate yang dipakai ulang.
///
/// Mengembalikan daftar [RawBeanData]. Melempar [NoBeansDetectedException]
/// bila 0–4 biji terdeteksi, dan [LowQualityImageException] bila foto
/// ditolak quality gate.
Future<List<RawBeanData>> runInferenceInIsolate({
  required String imagePath,
  required String detectorPath,
  required String speciesPath,
  required String roastPath,
  required String defectPath,
  String? verifierPath,
}) async {
  final models = _ModelSet(
    detector: detectorPath,
    species: speciesPath,
    roast: roastPath,
    defect: defectPath,
    verifier: verifierPath,
  );
  final worker = await _InferenceWorker.obtain(models);
  final image = await decodeDownscaledImage(imagePath, maxSide: kDecodeMaxSide);
  return worker.analyze(image);
}

/// Tutup worker dan bebaskan semua interpreter.
///
/// Panggil saat app dispose/logout, bukan setiap selesai scan.
Future<void> disposeInferenceWorker() async {
  final worker = _InferenceWorker._instance;
  _InferenceWorker._instance = null;
  await worker?.dispose();
}

/// Siapkan worker (muat model + warmup) tanpa menjalankan analisis.
///
/// Dipakai prewarm saat app start agar scan pertama tidak menanggung biaya
/// salin/hash model dan inisialisasi interpreter.
Future<void> warmUpInferenceWorker({
  required String detectorPath,
  required String speciesPath,
  required String roastPath,
  required String defectPath,
  String? verifierPath,
}) async {
  await _InferenceWorker.obtain(
    _ModelSet(
      detector: detectorPath,
      species: speciesPath,
      roast: roastPath,
      defect: defectPath,
      verifier: verifierPath,
    ),
  );
}

class _ModelSet {
  const _ModelSet({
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
  final String? verifier;

  bool sameAs(_ModelSet other) =>
      detector == other.detector &&
      species == other.species &&
      roast == other.roast &&
      defect == other.defect &&
      verifier == other.verifier;
}

class _InferenceWorker {
  _InferenceWorker._(
    this._isolate,
    this._send,
    this._responses,
    this._errors,
    this._pending,
    this._models,
  );

  static _InferenceWorker? _instance;

  final Isolate _isolate;
  final SendPort _send;
  final ReceivePort _responses;
  final ReceivePort _errors;
  final Map<int, Completer<List<RawBeanData>>> _pending;
  final _ModelSet _models;

  int _nextId = 1;
  bool _disposed = false;

  static Future<_InferenceWorker> obtain(_ModelSet models) async {
    final existing = _instance;
    if (existing != null &&
        !existing._disposed &&
        existing._models.sameAs(models)) {
      return existing;
    }
    if (existing != null) await existing.dispose();
    final worker = await _spawn(models);
    _instance = worker;
    return worker;
  }

  static Future<_InferenceWorker> _spawn(_ModelSet models) async {
    final bootstrap = ReceivePort();
    final responses = ReceivePort();
    final errors = ReceivePort();
    final pending = <int, Completer<List<RawBeanData>>>{};

    final isolate = await Isolate.spawn(
      _workerEntry,
      <String, Object?>{
        'bootstrap': bootstrap.sendPort,
        'responses': responses.sendPort,
        'detector': models.detector,
        'species': models.species,
        'roast': models.roast,
        'defect': models.defect,
        'verifier': models.verifier,
      },
      onExit: responses.sendPort,
      onError: errors.sendPort,
      errorsAreFatal: true,
    );

    final Object? ready;
    try {
      ready = await bootstrap.first.timeout(const Duration(seconds: 90));
    } on Object {
      bootstrap.close();
      responses.close();
      errors.close();
      isolate.kill(priority: Isolate.immediate);
      rethrow;
    }
    bootstrap.close();

    if (ready is! SendPort) {
      responses.close();
      errors.close();
      isolate.kill(priority: Isolate.immediate);
      final message = ready is Map ? ready['error'] : ready;
      throw StateError('Gagal memuat model inference: $message');
    }

    final worker = _InferenceWorker._(
      isolate,
      ready,
      responses,
      errors,
      pending,
      models,
    );
    worker._listen();
    return worker;
  }

  void _listen() {
    _responses.listen(
      (raw) {
        if (raw == null) {
          _markDead();
          _failAll(StateError('Worker inference berhenti.'));
          return;
        }
        if (raw is! Map) return;
        final id = raw['id'];
        if (id is! int) return;
        final completer = _pending.remove(id);
        if (completer == null) return;

        if (raw['op'] == 'result') {
          final beans = <RawBeanData>[];
          for (final item in (raw['beans'] as List)) {
            final map = item as Map;
            beans.add(
              RawBeanData(
                box: _doubles(map['box']),
                detectConfidence: (map['detectConfidence'] as num).toDouble(),
                speciesProbs: _doubles(map['speciesProbs']),
                roastProbs: _doubles(map['roastProbs']),
                defectProbs: _doubles(map['defectProbs']),
              ),
            );
          }
          completer.complete(beans);
          return;
        }

        final code = raw['code'];
        if (code == 'no_beans') {
          completer.completeError(
            NoBeansDetectedException((raw['count'] as num?)?.toInt() ?? 0),
          );
        } else if (code == 'low_quality') {
          completer.completeError(
            LowQualityImageException(
              raw['message'] as String? ?? 'Foto tidak layak dianalisis.',
            ),
          );
        } else {
          completer.completeError(
            StateError(raw['message']?.toString() ?? 'Inference gagal.'),
          );
        }
      },
      onError: (Object error) {
        _markDead();
        _failAll(StateError('Worker error: $error'));
      },
      onDone: () {
        _markDead();
        _failAll(StateError('Worker inference berhenti.'));
      },
    );

    _errors.listen((raw) {
      _markDead();
      _failAll(StateError('Worker inference error: $raw'));
    });
  }

  Future<List<RawBeanData>> analyze(DecodedImageData image) {
    if (_disposed) {
      return Future<List<RawBeanData>>.error(
        StateError('Worker inference sudah ditutup.'),
      );
    }

    final id = _nextId++;
    final completer = Completer<List<RawBeanData>>();
    _pending[id] = completer;
    _send.send(<String, Object?>{
      'op': 'analyze',
      'id': id,
      // Zero-copy: TransferableTypedData memindahkan kepemilikan buffer ke
      // worker tanpa menyalin beberapa MB di UI thread.
      'rgba': TransferableTypedData.fromList(<Uint8List>[image.rgba]),
      'width': image.width,
      'height': image.height,
    });
    return completer.future;
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _failAll(StateError('Worker inference ditutup.'));
    try {
      _send.send(const <String, Object?>{'op': 'shutdown'});
    } on Object {
      // Port mungkin sudah tertutup.
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
    _isolate.kill(priority: Isolate.immediate);
    _responses.close();
    _errors.close();
  }

  void _markDead() {
    _disposed = true;
    if (identical(_instance, this)) _instance = null;
  }

  void _failAll(Object error) {
    final pending = List<Completer<List<RawBeanData>>>.from(_pending.values);
    _pending.clear();
    for (final completer in pending) {
      if (!completer.isCompleted) completer.completeError(error);
    }
  }
}

List<double> _doubles(Object? value) => <double>[
  for (final v in (value as List)) (v as num).toDouble(),
];

// =====================================================================
// Worker isolate
// =====================================================================

Future<void> _workerEntry(Map<String, Object?> init) async {
  final bootstrap = init['bootstrap'] as SendPort;
  final responses = init['responses'] as SendPort;
  final commands = ReceivePort();

  final _WorkerEngine engine;
  try {
    engine = _WorkerEngine(
      detectorPath: init['detector'] as String,
      speciesPath: init['species'] as String,
      roastPath: init['roast'] as String,
      defectPath: init['defect'] as String,
      verifierPath: init['verifier'] as String?,
    );
  } on Object catch (error) {
    bootstrap.send(<String, Object?>{'error': error.toString()});
    commands.close();
    return;
  }

  bootstrap.send(commands.sendPort);

  await for (final raw in commands) {
    if (raw is! Map) continue;
    final op = raw['op'];
    if (op == 'shutdown') break;
    if (op != 'analyze') continue;

    final id = raw['id'] as int;
    try {
      final rgba = (raw['rgba'] as TransferableTypedData)
          .materialize()
          .asUint8List();
      final beans = await engine.analyze(
        rgba: rgba,
        width: raw['width'] as int,
        height: raw['height'] as int,
      );
      responses.send(<String, Object?>{
        'op': 'result',
        'id': id,
        'beans': <Map<String, Object?>>[
          for (final bean in beans)
            <String, Object?>{
              'box': bean.box,
              'detectConfidence': bean.detectConfidence,
              'speciesProbs': bean.speciesProbs,
              'roastProbs': bean.roastProbs,
              'defectProbs': bean.defectProbs,
            },
        ],
      });
    } on NoBeansDetectedException catch (error) {
      responses.send(<String, Object?>{
        'op': 'error',
        'id': id,
        'code': 'no_beans',
        'count': error.detectedCount,
      });
    } on LowQualityImageException catch (error) {
      responses.send(<String, Object?>{
        'op': 'error',
        'id': id,
        'code': 'low_quality',
        'message': error.message,
      });
    } on Object catch (error) {
      responses.send(<String, Object?>{
        'op': 'error',
        'id': id,
        'code': 'inference',
        'message': error.toString(),
      });
    }
  }

  engine.dispose();
  commands.close();
}

class _DetectorHandle {
  _DetectorHandle(
    this.interpreter, {
    required this.channels,
    required this.anchors,
  }) : out = Uint8List(interpreter.getOutputTensor(0).numBytes());

  final Interpreter interpreter;
  final int channels;
  final int anchors;
  final Uint8List out;

  void dispose() => interpreter.close();
}

class _ClassifierHandle {
  _ClassifierHandle(this.interpreter, {required this.classCount})
    : out = Uint8List(interpreter.getOutputTensor(0).numBytes());

  final Interpreter interpreter;
  final int classCount;
  final Uint8List out;

  void dispose() => interpreter.close();
}

class _WorkerEngine {
  _WorkerEngine({
    required String detectorPath,
    required String speciesPath,
    required String roastPath,
    required String defectPath,
    String? verifierPath,
  }) {
    _detector = _loadDetector(detectorPath);
    _species = _loadClassifier(speciesPath, kSpeciesLabels.length);
    _roast = _loadClassifier(roastPath, kRoastLabels.length);
    _defect = _loadClassifier(defectPath, kDefectLabels.length);
    _verifier = verifierPath == null
        ? null
        : _loadClassifier(verifierPath, kVerifierLabels.length);
    _warmup();
  }

  late final _DetectorHandle _detector;
  late final _ClassifierHandle _species;
  late final _ClassifierHandle _roast;
  late final _ClassifierHandle _defect;
  late final _ClassifierHandle? _verifier;

  final Float32List _detectorInput = Float32List(640 * 640 * 3);
  final Float32List _classifierInput = Float32List(224 * 224 * 3);

  void _warmup() {
    // Delegate/first-run init dibayar sekali, bukan di scan pertama user.
    _detector.interpreter.run(_detectorInput.buffer, _detector.out.buffer);
    _species.interpreter.run(_classifierInput.buffer, _species.out.buffer);
    _roast.interpreter.run(_classifierInput.buffer, _roast.out.buffer);
    _defect.interpreter.run(_classifierInput.buffer, _defect.out.buffer);
    final verifier = _verifier;
    if (verifier != null) {
      verifier.interpreter.run(_classifierInput.buffer, verifier.out.buffer);
    }
  }

  Future<List<RawBeanData>> analyze({
    required Uint8List rgba,
    required int width,
    required int height,
  }) async {
    final total = Stopwatch()..start();
    final decoded = img.Image.fromBytes(
      width: width,
      height: height,
      bytes: rgba.buffer,
      bytesOffset: rgba.offsetInBytes,
      numChannels: 4,
      order: img.ChannelOrder.rgba,
    );
    // Dipakai langsung sebagai RGBA: `package:image` menangani 4 kanal, dan
    // `getBytes(order: rgb)` di tahap preprocessing melakukan konversi lokal.
    // `convert(numChannels: 3)` dulu menyalin beberapa MB tiap scan.
    final source = decoded;

    final quality = checkImageQuality(source);
    if (!quality.ok) {
      throw LowQualityImageException(
        quality.reason ?? 'Kualitas foto terlalu rendah.',
      );
    }

    final detectWatch = Stopwatch()..start();
    final boxes = _detect(source);
    detectWatch.stop();
    if (boxes.length < kMinBeansForAnalysis) {
      throw NoBeansDetectedException(boxes.length);
    }

    final limited = boxes.length > kMaxBeans
        ? boxes.sublist(0, kMaxBeans)
        : boxes;

    // Crop sekali; 3 classifier memakai gambar yang sama.
    final crops = List<img.Image?>.filled(limited.length, null);
    for (var i = 0; i < limited.length; i++) {
      final box = limited[i];
      crops[i] = cropNormalized(
        source,
        box.x1,
        box.y1,
        box.x2,
        box.y2,
        minSourceSide: kMinSourceSide,
      );
    }

    final verifyWatch = Stopwatch()..start();
    final accepted = <int>[];
    for (var i = 0; i < crops.length; i++) {
      final crop = crops[i];
      if (crop == null) continue;
      final verifier = _verifier;
      if (verifier != null) {
        final pCoffee = _verifierCoffee(verifier, crop);
        if (pCoffee < kVerifierCoffeeMin) continue;
      }
      accepted.add(i);
    }
    verifyWatch.stop();

    if (accepted.length < kMinBeansForAnalysis) {
      throw NoBeansDetectedException(accepted.length);
    }

    final classifyWatch = Stopwatch()..start();
    final species = _classify(_species, crops, accepted);
    final roast = _classify(_roast, crops, accepted);
    final defect = _classify(_defect, crops, accepted);
    classifyWatch.stop();

    final result = <RawBeanData>[];
    for (var k = 0; k < accepted.length; k++) {
      final speciesProbs = species[k];
      final roastProbs = roast[k];
      final defectProbs = defect[k];
      if (speciesProbs == null || roastProbs == null || defectProbs == null) {
        continue;
      }
      final i = accepted[k];
      final box = limited[i];
      result.add(
        RawBeanData(
          box: <double>[box.x1, box.y1, box.x2, box.y2],
          detectConfidence: box.confidence,
          speciesProbs: speciesProbs,
          roastProbs: roastProbs,
          defectProbs: defectProbs,
        ),
      );
    }

    if (result.length < kMinBeansForAnalysis) {
      throw NoBeansDetectedException(result.length);
    }

    if (kDebugMode) {
      final rssMb = ProcessInfo.currentRss ~/ (1024 * 1024);
      debugPrint(
        '[Inference] boxes=${boxes.length} accepted=${accepted.length} '
        'detector=${detectWatch.elapsedMilliseconds}ms '
        'filter=${verifyWatch.elapsedMilliseconds}ms '
        'classifier=${classifyWatch.elapsedMilliseconds}ms '
        'total=${total.elapsedMilliseconds}ms rss=${rssMb}MB',
      );
    }
    return result;
  }

  List<RawDetection> _detect(img.Image source) {
    final letterboxed = letterbox(source, size: 640);
    fillDetectorInput(letterboxed.image, _detectorInput);
    _detector.interpreter.run(_detectorInput.buffer, _detector.out.buffer);

    final raw = _detector.out.buffer.asFloat32List(
      0,
      _detector.out.lengthInBytes ~/ 4,
    );
    final candidates = decodeYoloOutput(
      raw,
      anchors: _detector.anchors,
      classCount: _detector.channels - 4,
      confidenceThreshold: kDetectorConfidence,
      keepOtherClasses: kOtherSuppressionEnabled,
    );
    final kept = nonMaxSuppression(
      candidates,
      iouThreshold: kDetectorIou,
      maxDetections: kOtherSuppressionEnabled ? kMaxBeans * 2 : kMaxBeans,
    );
    final coffee = kOtherSuppressionEnabled
        ? suppressCoffeeOverOther(
            kept,
            otherConfidence: kOtherSuppressionConf,
            iouThreshold: kOtherSuppressionIou,
          )
        : kept.where((d) => d.classId == 0).toList(growable: false);
    final limited = coffee.length > kMaxBeans
        ? coffee.sublist(0, kMaxBeans)
        : coffee;
    return toOriginalNormalized(
      limited,
      scale: letterboxed.scale,
      padX: letterboxed.padX,
      padY: letterboxed.padY,
      imageWidth: source.width,
      imageHeight: source.height,
    );
  }

  double _verifierCoffee(_ClassifierHandle verifier, img.Image crop) {
    fillClassifierInput(crop, _classifierInput);
    verifier.interpreter.run(_classifierInput.buffer, verifier.out.buffer);
    final probs = verifier.out.buffer.asFloat32List(
      0,
      verifier.out.lengthInBytes ~/ 4,
    );
    final index = kVerifierCoffeeIndex;
    return index < probs.length ? probs[index] : 0;
  }

  List<List<double>?> _classify(
    _ClassifierHandle handle,
    List<img.Image?> crops,
    List<int> indices,
  ) {
    final results = <List<double>?>[];
    for (final i in indices) {
      final crop = crops[i];
      if (crop == null) {
        results.add(null);
        continue;
      }
      fillClassifierInput(crop, _classifierInput);
      handle.interpreter.run(_classifierInput.buffer, handle.out.buffer);
      final probs = handle.out.buffer.asFloat32List(
        0,
        handle.out.lengthInBytes ~/ 4,
      );
      results.add(List<double>.from(probs.take(handle.classCount)));
    }
    return results;
  }

  _DetectorHandle _loadDetector(String path) {
    final interpreter = Interpreter.fromFile(
      File(path),
      options: InterpreterOptions()..threads = kInferenceThreads,
    );
    try {
      final inputShape = interpreter.getInputTensor(0).shape;
      if (inputShape.length != 4 ||
          inputShape[0] != 1 ||
          inputShape[1] != 640 ||
          inputShape[2] != 640 ||
          inputShape[3] != 3) {
        throw StateError(
          'Input detector tidak sesuai: $inputShape, '
          'diharapkan [1, 640, 640, 3]',
        );
      }
      final outputShape = interpreter.getOutputTensor(0).shape;
      if (outputShape.length != 3 ||
          outputShape[0] != 1 ||
          outputShape[1] < 5 ||
          outputShape[2] <= 0) {
        throw StateError(
          'Output detector tidak sesuai: $outputShape, '
          'diharapkan [1, 5|6, 8400]',
        );
      }
      return _DetectorHandle(
        interpreter,
        channels: outputShape[1],
        anchors: outputShape[2],
      );
    } on Object {
      interpreter.close();
      rethrow;
    }
  }

  _ClassifierHandle _loadClassifier(String path, int expectedCount) {
    final interpreter = Interpreter.fromFile(
      File(path),
      options: InterpreterOptions()..threads = kInferenceThreads,
    );
    try {
      final inputShape = interpreter.getInputTensor(0).shape;
      if (inputShape.length != 4 ||
          inputShape[0] != 1 ||
          inputShape[1] != 224 ||
          inputShape[2] != 224 ||
          inputShape[3] != 3) {
        throw StateError(
          'Input classifier tidak sesuai: $inputShape, '
          'diharapkan [1, 224, 224, 3]',
        );
      }
      final outputShape = interpreter.getOutputTensor(0).shape;
      final classCount = outputShape.last;
      if (classCount != expectedCount) {
        throw StateError(
          'Jumlah kelas model tidak sesuai: $classCount, '
          'diharapkan $expectedCount ($path). '
          'Probabilitas tidak boleh dipotong diam-diam.',
        );
      }
      return _ClassifierHandle(interpreter, classCount: classCount);
    } on Object {
      interpreter.close();
      rethrow;
    }
  }

  void dispose() {
    _detector.dispose();
    _species.dispose();
    _roast.dispose();
    _defect.dispose();
    _verifier?.dispose();
  }
}
