// Uji F10 — Pencarian riwayat:
// - repository.search → RPC `search_analyses` (nama/species/roast/tanggal)
// - kombinasi query + chip species
// - debounce: 5 ketikan cepat → 1 RPC call
// - empty state: hasil kosong vs offline

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pbl_sem5/features/analysis/data/sources/analysis_repository.dart';
import 'package:pbl_sem5/features/analysis/presentation/views/analysis_history_screen.dart';
import 'package:pbl_sem5/features/analysis/presentation/widgets/history_empty_state.dart';

import '../../helpers/fake_cloud_data_client.dart';

AnalysisRepository _repoWithRows() {
  final cloud = FakeCloudDataClient();
  cloud.tables['analyses'] = [
    {
      'uuid': 'uuid-1',
      'user_id': 'user-test',
      'created_at': '2026-03-12T10:24:00',
      'name': 'Gayo Natural Anaerob',
      'batch_name': 'Gayo Natural Anaerob',
      'batch_label': 'Batch #001',
      'species': 'Arabica',
      'roast': 'Medium',
      'quality_score': 88,
      'visible_beans': 32,
      'defect_rate': 0.12,
    },
    {
      'uuid': 'uuid-2',
      'user_id': 'user-test',
      'created_at': '2026-03-14T08:00:00',
      'name': 'Temanggung Fine Robusta',
      'batch_name': 'Temanggung Fine Robusta',
      'batch_label': 'Batch #002',
      'species': 'Robusta',
      'roast': 'Dark',
      'quality_score': 71,
      'visible_beans': 28,
      'defect_rate': 0.30,
    },
  ];
  return AnalysisRepository(cloud, databaseOpener: () => throw UnsupportedError('no db'));
}

void main() {
  test('cari nama batch → hasil cocok', () async {
    final repo = _repoWithRows();
    final result = await repo.search(query: 'Gayo');
    expect(result, hasLength(1));
    expect(result.first.batchName, 'Gayo Natural Anaerob');
  });

  test('cari "arabica" → cocok ke species', () async {
    final repo = _repoWithRows();
    final result = await repo.search(query: 'arabica');
    expect(result, hasLength(1));
    expect(result.first.species, 'Arabica');
  });

  test('cari "medium" → cocok ke roast', () async {
    final repo = _repoWithRows();
    final result = await repo.search(query: 'medium');
    expect(result, hasLength(1));
    expect(result.first.batchName, 'Gayo Natural Anaerob');
  });

  test('cari "12 Mar" → cocok ke tanggal terformat', () async {
    final repo = _repoWithRows();
    final result = await repo.search(query: '12 Mar');
    expect(result, hasLength(1));
    expect(result.first.detail.analysisId, 'uuid-1');
  });

  test('query + chip species digabung di RPC', () async {
    final repo = _repoWithRows();
    final result = await repo.search(query: 'a', species: 'Robusta');
    // "a" cocok ke dua baris, tapi filter species mempersempit.
    expect(result, hasLength(1));
    expect(result.first.species, 'Robusta');
  });

  test('query kosong → semua baris', () async {
    final repo = _repoWithRows();
    final result = await repo.search();
    expect(result, hasLength(2));
  });

  testWidgets('debounce: 5 ketikan cepat → 1 RPC call', (tester) async {
    final cloud = FakeCloudDataClient();
    final repo = AnalysisRepository(cloud);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [analysisRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(home: AnalysisHistoryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final rpcBefore = cloud.rpcCalls
        .where((c) => c['name'] == 'search_analyses')
        .length;

    await tester.enterText(find.byType(TextField), 'G');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), 'Ga');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), 'Gay');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), 'Gayo');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), 'Gayo N');
    // Belum lewat 300 ms sejak ketikan terakhir — belum ada RPC.
    await tester.pump(const Duration(milliseconds: 200));
    var rpcMid = cloud.rpcCalls
        .where((c) => c['name'] == 'search_analyses')
        .length;
    expect(rpcMid, rpcBefore);

    // Lewat 300 ms → satu RPC.
    await tester.pump(const Duration(milliseconds: 200));
    rpcMid = cloud.rpcCalls
        .where((c) => c['name'] == 'search_analyses')
        .length;
    expect(rpcMid, rpcBefore + 1);
  });

  testWidgets('hasil kosong → pesan "Tidak ada hasil untuk ..."',
      (tester) async {
    final cloud = FakeCloudDataClient();
    final repo = AnalysisRepository(cloud);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [analysisRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(home: AnalysisHistoryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'zzz-tidak-ada');
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      find.text("Tidak ada hasil untuk 'zzz-tidak-ada'"),
      findsOneWidget,
    );
    expect(find.byType(HistoryEmptyState), findsOneWidget);
  });

  testWidgets('RPC gagal → pesan "Tidak ada koneksi"', (tester) async {
    final cloud = FakeCloudDataClient()..rpcOverrides['search_analyses'] = null;
    // Override null bukan error — pakai repo yang selalu lempar.
    final failing = _FailingRepo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [analysisRepositoryProvider.overrideWithValue(failing)],
        child: const MaterialApp(home: AnalysisHistoryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'abc');
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Tidak ada koneksi'), findsOneWidget);
  });
}

class _FailingRepo implements AnalysisRepository {
  @override
  Future<List<AnalysisHistoryItem>> search({
    String? query,
    String? species,
  }) async {
    throw StateError('offline');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
        '${invocation.memberName} tidak dipakai di test ini',
      );
}
