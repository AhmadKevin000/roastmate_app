// Uji F10 — menghapus teks pencarian pada riwayat.
//
// Regresi: dulu `_onSearchChanged('')` hanya mengosongkan query tanpa memuat
// ulang daftar, jadi riwayat tampak "hilang" sepulang dari mode pencarian.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pbl_sem5/features/analysis/data/sources/analysis_repository.dart';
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
}