// Uji StatsSection F9: tiga state (loading/error/data) + parsing ProfileStats.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:pbl_sem5/features/profile/data/profile_repository.dart';
import 'package:pbl_sem5/features/profile/presentation/widgets/stats_section.dart';

class _LoadingRepo implements ProfileRepository {
  @override
  SupabaseClient? call() => null;

  @override
  Future<String?> loadDisplayName() async => null;

  @override
  Future<void> updateDisplayName(String name) async {}

  @override
  Future<ProfileStats> loadStats() => Completer<ProfileStats>().future;
}

class _FakeRepo implements ProfileRepository {
  _FakeRepo({this.stats, this.error});

  final ProfileStats? stats;
  final Object? error;

  @override
  SupabaseClient? call() => null;

  @override
  Future<String?> loadDisplayName() async => null;

  @override
  Future<void> updateDisplayName(String name) async {}

  @override
  Future<ProfileStats> loadStats() async {
    final err = error;
    if (err != null) throw err;
    return stats!;
  }
}

Widget _app(ProfileRepository repo) =>
    MaterialApp(home: Scaffold(body: StatsSection(repository: repo)));

void main() {
  test('ProfileStats.fromJson memetakan field kanonik', () {
    final stats = ProfileStats.fromJson(<String, dynamic>{
      'total_scans': 12,
      'total_recipes': 3,
      'avg_score': 84,
      'species_counts': <String, dynamic>{'Arabica': 8, 'Robusta': 4},
      'last_scan_at': '2026-03-12T10:24:00',
    });

    expect(stats.totalScans, 12);
    expect(stats.totalRecipes, 3);
    expect(stats.avgScore, 84);
    expect(stats.speciesCounts, <String, int>{'Arabica': 8, 'Robusta': 4});
    expect(stats.lastScanAt, '2026-03-12T10:24:00');
  });

  testWidgets('loading → spinner, tanpa angka', (tester) async {
    final repo = _FakeRepo();
    await tester.pumpWidget(_app(_LoadingRepo()));
    // repositori langsung selesai; state loading hanya sesaat.
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('error → pesan butuh koneksi, bukan crash', (tester) async {
    await tester.pumpWidget(
      _app(_FakeRepo(error: StateError('offline'))),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('butuh koneksi internet'), findsOneWidget);
    expect(find.byIcon(Icons.refresh), findsOneWidget);
  });

  testWidgets('data → total scan, resep, dan skor tampil', (tester) async {
    await tester.pumpWidget(
      _app(
        _FakeRepo(
          stats: const ProfileStats(
            totalScans: 12,
            totalRecipes: 3,
            avgScore: 84,
            speciesCounts: {'Arabica': 8, 'Robusta': 4},
            lastScanAt: '2026-03-12T10:24:00',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('12'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('84/100'), findsOneWidget);
    expect(find.text('Arabica'), findsOneWidget);
    expect(find.text('Robusta'), findsOneWidget);
    expect(find.textContaining('Scan terakhir'), findsOneWidget);
  });
}
