// Uji F10 — menghapus teks pencarian pada riwayat.
//
// Regresi: dulu `_onSearchChanged('')` hanya mengosongkan query tanpa memuat
// ulang daftar, jadi riwayat tampak "hilang" sepulang dari mode pencarian.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pbl_sem5/features/analysis/data/sources/analysis_repository.dart';
import 'package:pbl_sem5/features/analysis/data/sources/mock_analysis_history.dart';
import 'package:pbl_sem5/features/analysis/presentation/views/analysis_history_screen.dart';
import 'package:pbl_sem5/features/analysis/presentation/widgets/history_card.dart';

import '../../helpers/fake_cloud_data_client.dart';

FakeCloudDataClient _cloudWithRows() {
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
  return cloud;
}

Widget _app(AnalysisRepository repo) => ProviderScope(
      overrides: [analysisRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: AnalysisHistoryScreen()),
    );

void main() {
  testWidgets('hapus teks pencarian → seluruh daftar kembali', (tester) async {
    final repo = AnalysisRepository(_cloudWithRows());

    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();
    expect(find.byType(HistoryCard), findsNWidgets(2));

    await tester.enterText(find.byType(TextField), 'Gayo');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byType(HistoryCard), findsOneWidget);

    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();

    expect(find.byType(HistoryCard), findsNWidgets(2));
    expect(find.text('Gayo Natural Anaerob'), findsOneWidget);
    expect(find.text('Temanggung Fine Robusta'), findsOneWidget);
  });

  testWidgets('ketik lalu kosongkan sebelum debounce → tidak ada RPC search',
      (tester) async {
    final cloud = _cloudWithRows();
    final repo = AnalysisRepository(cloud);

    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Gayo');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), '');
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      cloud.rpcCalls.where((call) => call['name'] == 'search_analyses'),
      isEmpty,
    );
    expect(find.byType(HistoryCard), findsNWidgets(2));
  });

  testWidgets(
      'clear search tidak unmount search field / reload baseline penuh',
      (tester) async {
    final cloud = _cloudWithRows();
    final repo = AnalysisRepository(cloud);

    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Gayo');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byType(HistoryCard), findsOneWidget);

    final statsCallsBefore = cloud.rpcCalls
        .where((call) => call['name'] == 'user_stats')
        .length;

    await tester.enterText(find.byType(TextField), '');
    await tester.pump();

    expect(find.byType(TextField), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(HistoryCard), findsNWidgets(2));
    expect(
      cloud.rpcCalls.where((call) => call['name'] == 'user_stats').length,
      statsCallsBefore,
    );
    final editable = tester.widget<EditableText>(find.byType(EditableText));
    expect(editable.focusNode.hasFocus, isTrue);
  });

  testWidgets(
      'respons baseline lama tidak menimpa hasil search baru setelah clear',
      (tester) async {
    final repo = _ControlledRepo(mockAnalysisHistory);

    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();
    expect(find.byType(HistoryCard), findsWidgets);

    // Cari Gayo, lalu ganti filter saat query masih aktif. Filter baru membuat
    // cache baseline "Semua" tidak cocok, sehingga clear memicu load baseline.
    await tester.enterText(find.byType(TextField), 'Gayo');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byType(HistoryCard), findsOneWidget);

    await tester.tap(find.textContaining('Robusta ('));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '');
    await tester.pump();

    // Baseline load tertunda; header/search tetap mounted.
    expect(find.byType(TextField), findsOneWidget);
    final gate = repo.pendingHistory;
    expect(gate, isNotNull);

    // User langsung mengetik query baru; hasil search selesai lebih dulu.
    await tester.enterText(find.byType(TextField), 'Temanggung');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('Temanggung Fine Robusta'), findsOneWidget);

    // Respons baseline lama datang belakangan — harus diabaikan.
    gate!.complete();
    await tester.pumpAndSettle();

    expect(find.text('Temanggung Fine Robusta'), findsOneWidget);
    expect(find.text('Mandheling Honey Anaerob'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}

class _ControlledRepo implements AnalysisRepository {
  _ControlledRepo(this.initial);

  final List<AnalysisHistoryItem> initial;
  int historyCalls = 0;
  Completer<void>? pendingHistory;

  @override
  Future<List<AnalysisHistoryItem>> getHistory({
    String? species,
    int? limit,
    int? offset,
  }) async {
    historyCalls++;
    if (historyCalls > 1) {
      final gate = pendingHistory ??= Completer<void>();
      await gate.future;
    }
    return initial
        .where((item) => species == null || item.species == species)
        .toList();
  }

  @override
  Future<HistoryCounts> getCounts() async => const HistoryCounts.empty();

  @override
  Future<List<AnalysisHistoryItem>> search({
    String? query,
    String? species,
  }) async {
    final q = (query ?? '').toLowerCase();
    return initial
        .where((item) =>
            item.batchName.toLowerCase().contains(q) &&
            (species == null || item.species == species))
        .toList();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
        '${invocation.memberName} tidak dipakai di test ini',
      );
}