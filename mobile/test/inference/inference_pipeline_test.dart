import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:pbl_sem5/inference/batch_aggregation.dart';
import 'package:pbl_sem5/inference/inference_pipeline.dart';

BatchSummary _summary() => aggregateBatch(const <BeanPrediction>[]);

void main() {
  group('InferencePipeline single-flight', () {
    test('path sama saat masih berjalan → future yang sama', () async {
      final completer = Completer<BatchSummary>();
      final pipeline = InferencePipeline(
        analyzeOverride: (_) => completer.future,
      );

      final first = pipeline.analyze('/a.jpg');
      final second = pipeline.analyze('/a.jpg');

      expect(identical(first, second), isTrue);

      completer.complete(_summary());
      await first;
    });

    test('path berbeda saat masih berjalan → StateError', () async {
      final completer = Completer<BatchSummary>();
      final pipeline = InferencePipeline(
        analyzeOverride: (_) => completer.future,
      );

      final first = pipeline.analyze('/a.jpg');

      await expectLater(pipeline.analyze('/b.jpg'), throwsStateError);

      completer.complete(_summary());
      await first;
    });
  });

  group('InferencePipeline timeout', () {
    test('analisis menggantung → InferenceException, state dilepas', () async {
      var calls = 0;
      final pipeline = InferencePipeline(
        analyzeOverride: (_) {
          calls++;
          // Panggilan pertama menggantung, kedua langsung selesai.
          return calls == 1
              ? Completer<BatchSummary>().future
              : Future<BatchSummary>.value(_summary());
        },
        analyzeTimeout: const Duration(milliseconds: 20),
      );

      await expectLater(
        pipeline.analyze('/a.jpg'),
        throwsA(isA<InferenceException>()),
      );

      final result = await pipeline.analyze('/a.jpg');
      expect(result.visibleBeans, 0);
    });
  });
}
