// Uji antrean scan offline F7: persist payload, batas 20 entri, dan retry
// maksimal 3 kali sebelum entri berhenti dicoba.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pbl_sem5/features/analysis/data/sources/analysis_cloud_repository.dart';
import 'package:pbl_sem5/features/scan/data/scan_queue.dart';
import 'package:pbl_sem5/features/scan/data/scan_save_service.dart';
import '../helpers/fake_cloud_data_client.dart';

QueuedScan _entry(int i) => QueuedScan(
      uuid: 'uuid-$i',
      payload: <String, Object?>{'p_uuid': 'uuid-$i', 'p_name': 'Batch $i'},
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ScanQueue queue;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    queue = await ScanQueue.create();
  });

  test('enqueue lalu readAll mengembalikan payload utuh', () async {
    await queue.enqueue(_entry(1));

    final entries = queue.readAll();
    expect(entries, hasLength(1));
    expect(entries.single.uuid, 'uuid-1');
    expect(entries.single.payload['p_name'], 'Batch 1');
    expect(entries.single.attempts, 0);
  });

  test('antrean penuh membuang entri tertua', () async {
    for (var i = 0; i < ScanQueue.maxEntries + 2; i++) {
      await queue.enqueue(_entry(i));
    }

    final entries = queue.readAll();
    expect(entries, hasLength(ScanQueue.maxEntries));
    expect(entries.first.uuid, 'uuid-2');
    expect(entries.last.uuid, 'uuid-21');
  });

  test('retry sukses menghapus entri', () async {
    await queue.enqueue(_entry(1));
    await queue.enqueue(_entry(2));

    final sent = await queue.retryAll((_) async {});

    expect(sent, 2);
    expect(queue.readAll(), isEmpty);
  });

  test('retry gagal menaikkan attempts dan berhenti di 3', () async {
    await queue.enqueue(_entry(1));

    for (var i = 0; i < 5; i++) {
      await queue.retryAll((_) async => throw StateError('offline'));
    }

    final entry = queue.readAll().single;
    expect(entry.attempts, ScanQueue.maxAttempts);
    expect(entry.uuid, 'uuid-1');
  });

  test('ScanSaveService: sukses langsung tidak masuk antrean', () async {
    final cloud = FakeCloudDataClient();
    final service = ScanSaveService(
      AnalysisRepository(cloud),
      queue,
    );

    final saved = await service.save(_entry(1));

    expect(saved, 'uuid-1');
    expect(queue.readAll(), isEmpty);
    expect(cloud.tables['analyses'], hasLength(1));
  });

  test('ScanSaveService: gagal cloud masuk antrean', () async {
    final cloud = FakeCloudDataClient(userId: null);
    final service = ScanSaveService(
      AnalysisRepository(cloud),
      queue,
    );

    final saved = await service.save(_entry(1));

    expect(saved, isNull);
    expect(queue.readAll().single.uuid, 'uuid-1');
  });
}
