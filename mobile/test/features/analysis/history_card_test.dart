// Uji kartu riwayat: jumlah biji terlihat tidak lagi ditampilkan.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pbl_sem5/features/analysis/data/sources/mock_analysis_history.dart';
import 'package:pbl_sem5/features/analysis/presentation/widgets/history_card.dart';

void main() {
  testWidgets('HistoryCard tidak menampilkan teks "biji terlihat"', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HistoryCard(item: mockAnalysisHistory.first),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('biji terlihat'), findsNothing);
    // Rekap defect tetap tampil.
    expect(find.textContaining('defect'), findsWidgets);
  });
}
