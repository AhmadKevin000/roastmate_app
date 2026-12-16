// Uji pagination riwayat analisis (A): halaman 30 baris, sisa dimuat saat
// scroll, chip species memfilter di server, dan angka header/chip berasal
// dari `user_stats` (bukan item yang sudah dimuat).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pbl_sem5/features/analysis/data/sources/analysis_repository.dart';
import 'package:pbl_sem5/features/analysis/presentation/views/analysis_history_screen.dart';

import '../../helpers/fake_cloud_data_client.dart';

FakeCloudDataClient _cloudWithRows(int count) {
  final cloud = FakeCloudDataClient();
  cloud.tables['analyses'] = [
    for (int i = 1; i <= count; i++)
      {
        'uuid': 'uuid-${i.toString().padLeft(2, '0')}',
        'user_id': 'user-test',
        // Terbaru dulu: baris 01 paling baru.
        'created_at':
            '2026-03-${(count - i + 1).toString().padLeft(2, '0')}T10:00:00',
        'batch_name': 'Batch ${i.toString().padLeft(2, '0')}',
        'batch_label': 'Batch #${i.toString().padLeft(3, '0')}',
        'species': i.isEven ? 'Arabica' : 'Robusta',
        'roast': i.isEven ? 'Medium' : 'Dark',
        'quality_score': 80,
        'visible_beans': 30,
        'defect_rate': 0.1,
      },
  ];
  return cloud;
}

Widget _app(AnalysisRepository repo) => ProviderScope(
      overrides: [analysisRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: AnalysisHistoryScreen()),
    );

void main() {
  test('getHistory memakai limit/offset per halaman', () async {
    final repo = AnalysisRepository(_cloudWithRows(45));

    final page1 = await repo.getHistory(limit: 30);
    final page2 = await repo.getHistory(limit: 30, offset: 30);
    final page3 = await repo.getHistory(limit: 30, offset: 45);

    expect(page1, hasLength(30));
    expect(page2, hasLength(15));
    expect(page3, isEmpty);
    expect(page1.first.detail.analysisId, 'uuid-01');
    expect(page2.first.detail.analysisId, 'uuid-31');
  });

  test('getCounts mengambil total & sebaran species dari user_stats', () async {
    final repo = AnalysisRepository(_cloudWithRows(45));

    final counts = await repo.getCounts();

    expect(counts.total, 45);
    expect(counts.countFor('Arabica'), 22);
    expect(counts.countFor('Robusta'), 23);
  });

  testWidgets('halaman kedua dimuat saat scroll mendekati bawah',
      (tester) async {
    await tester.pumpWidget(_app(AnalysisRepository(_cloudWithRows(45))));
    await tester.pumpAndSettle();

    // Angka header dari user_stats, bukan 30 item yang baru dimuat.
    expect(find.textContaining('Total 45 penilaian'), findsOneWidget);
    expect(find.text('Batch 01'), findsOneWidget);
    expect(find.text('Batch 45'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Batch 45'),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Batch 45'), findsOneWidget);
  });

  testWidgets('chip species memfilter lewat server (pagination reset)',
      (tester) async {
    await tester.pumpWidget(_app(AnalysisRepository(_cloudWithRows(45))));
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Robusta ('));
    await tester.pumpAndSettle();

    // Robusta = baris ganjil; Arabica (baris genap) tidak boleh muncul.
    expect(find.text('Batch 01'), findsOneWidget);
    expect(find.text('Batch 02'), findsNothing);
  });
}