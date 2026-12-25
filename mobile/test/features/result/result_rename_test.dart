// Uji rename batch di Detail Inspeksi: perubahan nama + ringkasan harus
// langsung tampil (optimistik) sebelum request cloud selesai, dan rollback
// bila penyimpanan cloud gagal.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:pbl_sem5/features/analysis/data/sources/analysis_cloud_repository.dart';
import 'package:pbl_sem5/features/result/data/sources/mock_inspection_source.dart';
import 'package:pbl_sem5/features/result/presentation/viewmodels/result_view_model.dart';

import '../../helpers/fake_cloud_data_client.dart';

class _DelayedCloud extends FakeCloudDataClient {
  final Completer<void> updateGate = Completer<void>();
  Object? updateError;

  @override
  Future<void> updateRows(
    String table,
    Map<String, Object?> values, {
    required String column,
    required Object value,
  }) async {
    await updateGate.future;
    if (updateError != null) throw updateError!;
    await super.updateRows(
      table,
      values,
      column: column,
      value: value,
    );
  }
}

_DelayedCloud _cloudWithAnalysis() {
  final cloud = _DelayedCloud();
  cloud.tables['analyses']!.add(<String, dynamic>{
    'uuid': 'uuid-1',
    'user_id': cloud.userId,
    'created_at': '2026-01-01T00:00:00Z',
    'name': 'Kopi Tanpa Nama',
    'batch_name': 'Kopi Tanpa Nama',
    'batch_label': 'Batch #042',
    'species': 'Arabica',
    'roast': 'Light',
    'visible_beans': 20,
    'quality_score': 86,
  });
  return cloud;
}

void main() {
  test('rename langsung update batchName + summary sebelum cloud selesai',
      () async {
    final cloud = _cloudWithAnalysis();
    final vm = ResultViewModel(
      analysisId: 'uuid-1',
      repository: AnalysisRepository(cloud),
    );
    await vm.load();

    expect(
      vm.viewState.content!.displayResult.batchName,
      'Kopi Tanpa Nama',
    );

    final future = vm.renameBatch('  Gayo Natural  ');

    // Sebelum updateGate selesai: UI state sudah nama baru.
    expect(
      vm.viewState.content!.displayResult.batchName,
      'Gayo Natural',
    );
    final optimisticSummary =
        vm.viewState.content!.displayResult.summaryText;
    expect(optimisticSummary, contains('Gayo Natural'));
    expect(optimisticSummary, isNot(contains('Kopi Tanpa Nama')));
    expect(cloud.tables['analyses']!.single['name'], 'Kopi Tanpa Nama');

    cloud.updateGate.complete();
    expect(await future, isTrue);

    expect(cloud.tables['analyses']!.single['name'], 'Gayo Natural');
    expect(
      vm.viewState.content!.displayResult.batchName,
      'Gayo Natural',
    );
    expect(
      vm.viewState.content!.displayResult.summaryText,
      contains('Gayo Natural'),
    );
    vm.dispose();
  });

  test('rename rollback nama + summary bila cloud gagal', () async {
    final cloud = _cloudWithAnalysis();
    final vm = ResultViewModel(
      analysisId: 'uuid-1',
      repository: AnalysisRepository(cloud),
    );
    await vm.load();

    final future = vm.renameBatch('Gayo Natural');
    expect(
      vm.viewState.content!.displayResult.batchName,
      'Gayo Natural',
    );

    cloud.updateError = StateError('offline');
    cloud.updateGate.complete();
    expect(await future, isFalse);

    expect(
      vm.viewState.content!.displayResult.batchName,
      'Kopi Tanpa Nama',
    );
    final summary = vm.viewState.content!.displayResult.summaryText;
    expect(summary, contains('Kopi Tanpa Nama'));
    expect(summary, isNot(contains('Gayo Natural')));
    expect(cloud.tables['analyses']!.single['name'], 'Kopi Tanpa Nama');
    vm.dispose();
  });

  test('rename draft (fallback) hanya ubah state lokal', () async {
    final vm = ResultViewModel(
      analysisId: null,
      fallback: mockInspectionResult,
    );
    await vm.load();

    expect(await vm.renameBatch('Gayo Natural'), isTrue);
    expect(
      vm.viewState.content!.displayResult.batchName,
      'Gayo Natural',
    );
    expect(
      vm.viewState.content!.displayResult.summaryText,
      contains('Gayo Natural'),
    );
    vm.dispose();
  });

  test('nama kosong ditolak tanpa mengubah state', () async {
    final cloud = _cloudWithAnalysis();
    final vm = ResultViewModel(
      analysisId: 'uuid-1',
      repository: AnalysisRepository(cloud),
    );
    await vm.load();

    expect(await vm.renameBatch('   '), isFalse);
    expect(
      vm.viewState.content!.displayResult.batchName,
      'Kopi Tanpa Nama',
    );
    vm.dispose();
  });
}
