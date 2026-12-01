// Uji agregasi Beranda dari cloud (RPC `user_stats` + select terbaru),
// memakai fake client — tanpa Supabase dan tanpa SQLite.

import 'package:flutter_test/flutter_test.dart';

import 'package:pbl_sem5/features/home/data/sources/analysis_summary_source.dart';
import '../../../helpers/fake_cloud_data_client.dart';

void _insertAnalysis(
  FakeCloudDataClient cloud, {
  String? name = 'Batch A',
  String createdAt = '2026-03-12T10:24:00',
  String? species = 'Arabica',
  int? visibleBeans = 24,
  int? qualityScore = 82,
}) {
  cloud.tables['analyses']!.add(<String, dynamic>{
    'uuid': cloud.nextUuid(),
    'created_at': createdAt,
    'name': name,
    'species': species,
    'visible_beans': visibleBeans,
    'quality_score': qualityScore,
  });
}

void main() {
  late FakeCloudDataClient cloud;
  late CloudAnalysisSummarySource source;

  setUp(() {
    cloud = FakeCloudDataClient();
    source = CloudAnalysisSummarySource(cloud);
  });

  test('cloud kosong: total 0, rata-rata null, kartu terakhir kosong', () async {
    final snapshot = await source.fetchSummary();

    expect(snapshot.totalAnalyses, 0);
    expect(snapshot.averageScore, isNull);
    expect(snapshot.speciesCounts, isEmpty);
    expect(snapshot.recentRows, isEmpty);
  });

  test('menghitung total, rata-rata skor, dan komposisi species', () async {
    _insertAnalysis(cloud, species: 'Arabica', qualityScore: 88);
    _insertAnalysis(cloud, species: 'Arabica', qualityScore: 74);
    _insertAnalysis(cloud, species: 'Robusta', qualityScore: 60);
    _insertAnalysis(cloud, species: 'Mixed', qualityScore: 82);

    final snapshot = await source.fetchSummary();

    expect(snapshot.totalAnalyses, 4);
    expect(snapshot.averageScore, closeTo(76.0, 0.0001));
    expect(snapshot.speciesCounts, <String, int>{
      'Arabica': 2,
      'Robusta': 1,
      'Mixed': 1,
    });
  });

  test('species NULL tidak dihitung ke komposisi', () async {
    _insertAnalysis(cloud, species: 'Arabica');
    _insertAnalysis(cloud, species: null);

    final snapshot = await source.fetchSummary();

    expect(snapshot.totalAnalyses, 2);
    expect(snapshot.speciesCounts, <String, int>{'Arabica': 1});
  });

  test('rata-rata mengabaikan skor NULL, bukan menghitungnya 0', () async {
    _insertAnalysis(cloud, qualityScore: 90);
    _insertAnalysis(cloud, qualityScore: null);

    final snapshot = await source.fetchSummary();

    expect(snapshot.totalAnalyses, 2);
    expect(snapshot.averageScore, 90);
  });

  test('kartu terakhir terurut terbaru dan dibatasi recentLimit', () async {
    _insertAnalysis(cloud, name: 'Paling lama', createdAt: '2026-03-01T08:00:00');
    _insertAnalysis(cloud, name: 'Terbaru', createdAt: '2026-03-20T09:30:00');
    _insertAnalysis(cloud, name: 'Tengah', createdAt: '2026-03-10T14:00:00');

    final snapshot = await source.fetchSummary(recentLimit: 2);

    expect(snapshot.recentRows, hasLength(2));
    expect(
      snapshot.recentRows.map((row) => row['name']),
      <String>['Terbaru', 'Tengah'],
    );
    expect(snapshot.recentRows.first['created_at'], '2026-03-20T09:30:00');
    expect(snapshot.totalAnalyses, 3);
  });
}
