// Uji roundtrip `AnalysisRepository` cloud: insert (save_analysis) → baca
// kembali → bandingkan field per field. KB lokal tetap dipakai untuk join
// rekomendasi; tabel dinamis hanya ada di fake cloud.

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart'
    show Database, databaseFactory, inMemoryDatabasePath, openDatabase;
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;

import 'package:pbl_sem5/core/database/knowledge_base_seeder.dart';
import 'package:pbl_sem5/core/database/schema.dart';
import 'package:pbl_sem5/features/analysis/data/sources/analysis_repository.dart';
import 'package:pbl_sem5/shared/models/analysis_result.dart';
import 'package:pbl_sem5/shared/utils/detection_serde.dart';
import '../helpers/fake_cloud_data_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  setUpAll(() {
    databaseFactory = databaseFactoryFfi;
  });

  late Database db;
  late FakeCloudDataClient cloud;
  late AnalysisRepository repo;

  final fixture = InspectionResult(
    batchLabel: 'Batch #042',
    batchName: 'Mandheling Honey Anaerob',
    analyzedAgo: 'Dipindai 12 menit yang lalu',
    qualityScore: 86,
    visibleBeans: 28,
    defectCounts: const {
      DefectClass.normal: 26,
      DefectClass.quaker: 1,
      DefectClass.broken: 1,
    },
    species: 'Arabica',
    roast: 'Light',
    summaryText: 'ringkasan tidak disimpan',
    alternatives: const [],
    detections: const [],
    modelVersion: 'Model CV v2.4',
    shapeUniformity: 0.88,
    sizeUniformity: 0.84,
    roastUniformity: 0.81,
    roastConfidence: 0.91,
    roastDistribution: const {'Light': 0.8, 'Medium': 0.18, 'Dark': 0.02},
    speciesDistribution: const {
      'Arabica': 0.9,
      'Liberika': 0.05,
      'Robusta': 0.05,
    },
  );

  setUp(() async {
    db = await openDatabase(
      inMemoryDatabasePath,
      version: kSchemaVersion,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        final batch = db.batch();
        for (final stmt in kCreateTableStatements) {
          batch.execute(stmt);
        }
        for (final stmt in kCreateIndexStatements) {
          batch.execute(stmt);
        }
        await batch.commit(noResult: true);
        await db.insert('meta', <String, Object?>{
          'key': kMetaSchemaVersion,
          'value': version.toString(),
        });
      },
    );
    await KnowledgeBaseSeeder(db).seedIfEmpty();
    cloud = FakeCloudDataClient();
    repo = AnalysisRepository(
      cloud,
      databaseOpener: () async => db,
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('AnalysisRepository', () {
    test('insert lalu getHistory mengembalikan field yang sama', () async {
      final createdAt = DateTime(2025, 3, 12, 10, 24);
      const imageUrl =
          'https://res.cloudinary.com/demo/image/upload/batch_042.jpg';
      final id = await repo.insertResult(
        fixture,
        createdAt: createdAt,
        imagePath: imageUrl,
      );
      expect(id, matches(RegExp(r'^[0-9a-f-]{36}$')));

      final history = await repo.getHistory();
      expect(history, hasLength(1));

      final item = history.first;
      expect(item.detail.batchLabel, 'Batch #042');
      expect(item.detail.batchName, 'Mandheling Honey Anaerob');
      expect(item.detail.species, 'Arabica');
      expect(item.detail.roast, 'Light');
      expect(item.detail.qualityScore, 86);
      expect(item.detail.visibleBeans, 28);
      expect(item.detail.modelVersion, 'Model CV v2.4');
      expect(item.imagePath, imageUrl);
      expect(item.detail.analysisId, id);

      expect(item.defectCounts[DefectClass.normal], 26);
      expect(item.defectCounts[DefectClass.quaker], 1);
      expect(item.defectCounts[DefectClass.broken], 1);
      expect(item.defectCounts[DefectClass.severe], 0);

      expect(item.detail.grade, IndicativeGrade.specialty);
      expect(item.detail.defectRate, closeTo(1.0 / 28, 1e-9));
      expect(item.detail.shapeUniformity, 0.88);
      expect(item.detail.sizeUniformity, 0.84);
      expect(item.detail.roastUniformity, 0.81);
      expect(item.detail.roastConfidence, 0.91);
      expect(
        item.detail.roastDistribution,
        {'Light': 0.8, 'Medium': 0.18, 'Dark': 0.02},
      );
      expect(item.detail.speciesDistribution, {
        'Arabica': 0.9,
        'Liberika': 0.05,
        'Robusta': 0.05,
      });

      // payload RPC memakai format kanonik.
      final call = cloud.rpcCalls.singleWhere((c) => c['name'] == 'save_analysis');
      expect(call['p_roast_dist'], isA<String>());
      expect(call['p_species_dist'], isA<String>());
      expect(call['p_detections'], isA<List>());
      expect((call['p_defects'] as List).first['defect_class'], 'Normal');
    });

    test('buildSavePayload: species_distribution null → p_species_dist null',
        () {
      final result = InspectionResult(
        batchLabel: 'Batch #001',
        batchName: 'Tanpa Sebaran',
        analyzedAgo: '-',
        qualityScore: 80,
        visibleBeans: 10,
        defectCounts: const {DefectClass.normal: 10},
        species: 'Mixed',
        roast: 'Medium',
        summaryText: '',
        alternatives: const [],
        detections: const [],
        modelVersion: '-',
      );
      final payload = repo.buildSavePayload(
        result,
        createdAt: DateTime(2025, 3, 12),
        uuid: 'uuid-x',
      );
      expect(payload['p_species_dist'], isNull);
    });

    test('detections roundtrip lossless (kunci pendek, d lowercase)', () async {
      final detections = <BeanDetection>[
        BeanDetection(
          classLabel: DefectClass.quaker,
          normalizedRect: const Rect.fromLTWH(0.125, 0.25, 0.0625, 0.125),
          confidence: 0.875,
        ),
      ];
      final encoded = encodeDetections(detections);
      expect(encoded, contains('"d":"quaker"'));
      expect(encoded, isNot(contains('defect_class')));
      final decoded = decodeDetections(encoded);
      expect(decoded, hasLength(1));
      expect(decoded.single.classLabel, DefectClass.quaker);
      expect(decoded.single.normalizedRect, detections.single.normalizedRect);
      expect(decoded.single.confidence, 0.875);
    });

    test('getHistory urut terbaru dulu & filter species bekerja', () async {
      await repo.insertResult(fixture, createdAt: DateTime(2025, 3, 12));
      await repo.insertResult(
        InspectionResult(
          batchLabel: 'Batch #041',
          batchName: 'Gayo Washed Grade 1',
          analyzedAgo: '-',
          qualityScore: 90,
          visibleBeans: 34,
          defectCounts: const {DefectClass.normal: 33, DefectClass.broken: 1},
          species: 'Arabica',
          roast: 'Light',
          summaryText: '',
          alternatives: const [],
          detections: const [],
          modelVersion: 'Model CV v2.4',
        ),
        createdAt: DateTime(2025, 3, 11),
      );
      await repo.insertResult(
        InspectionResult(
          batchLabel: 'Batch #040',
          batchName: 'Temanggung Fine Robusta',
          analyzedAgo: '-',
          qualityScore: 82,
          visibleBeans: 30,
          defectCounts: const {
            DefectClass.normal: 26,
            DefectClass.severe: 4,
          },
          species: 'Robusta',
          roast: 'Dark',
          summaryText: '',
          alternatives: const [],
          detections: const [],
          modelVersion: 'Model CV v2.4',
        ),
        createdAt: DateTime(2025, 3, 10),
      );

      final all = await repo.getHistory();
      expect(all, hasLength(3));
      expect(all.first.detail.batchLabel, 'Batch #042');
      expect(all.last.detail.batchLabel, 'Batch #040');

      final robusta = await repo.getHistory(species: 'Robusta');
      expect(robusta, hasLength(1));
      expect(robusta.first.detail.species, 'Robusta');

      final mixed = await repo.getHistory(species: 'Mixed');
      expect(mixed, isEmpty);
    });

    test('getById & deleteAnalysis bekerja', () async {
      final id = await repo.insertResult(
        fixture,
        createdAt: DateTime(2025, 3, 12),
      );

      final item = await repo.getById(id);
      expect(item, isNotNull);
      expect(item!.detail.batchName, 'Mandheling Honey Anaerob');

      await repo.deleteAnalysis(id);
      expect(await repo.getById(id), isNull);
      expect(await repo.getHistory(), isEmpty);
    });

    test('deleteAnalysis menghapus defects & recommendations', () async {
      final id = await repo.insertResult(
        fixture,
        createdAt: DateTime(2025, 3, 12),
        recommendation: const RecommendationRef(
          methodId: 'M001',
          recipeId: 'R004',
          reason: 'uji cascade',
        ),
      );

      int count(String table) => cloud.tables[table]!
          .where((row) => row['analysis_uuid'] == id)
          .length;
      expect(count('analysis_defects'), greaterThan(0));
      expect(count('recommendations'), 1);

      await repo.deleteAnalysis(id);

      expect(count('analysis_defects'), 0);
      expect(count('recommendations'), 0);
    });

    test('tanpa user login, insert ditolak', () async {
      cloud.userId = null;
      await expectLater(
        repo.insertResult(fixture, createdAt: DateTime(2025, 3, 12)),
        throwsStateError,
      );
    });

    test('formatHistoryDate mengikuti gaya mockup', () {
      final label = formatHistoryDate(DateTime(2025, 3, 12, 10, 24));
      expect(label, contains('12 Mar 2025'));
      expect(label, contains('10:24'));
      expect(label, contains('WIB'));
    });

    test('relativeTimeLabel menghasilkan label relatif', () {
      final now = DateTime(2025, 3, 12, 10, 36);
      expect(
        relativeTimeLabel(now.subtract(const Duration(minutes: 12)), now: now),
        'Dipindai 12 menit yang lalu',
      );
      expect(
        relativeTimeLabel(now.subtract(const Duration(days: 1)), now: now),
        'Dipindai kemarin',
      );
      expect(
        relativeTimeLabel(now.subtract(const Duration(days: 4)), now: now),
        'Dipindai 4 hari yang lalu',
      );
    });
  });

  group('getDetail', () {
    const imageUrl =
        'https://res.cloudinary.com/demo/image/upload/batch_042.jpg';

    test('membaca baris + defect + foto + rekomendasi join KB (R004)',
        () async {
      final id = await repo.insertResult(
        fixture,
        createdAt: DateTime(2025, 3, 12, 10, 24),
        imagePath: imageUrl,
        recommendation: const RecommendationRef(
          methodId: 'M001',
          recipeId: 'R004',
          alternativeMethodId: 'M002',
          reason:
              'Skor Specialty dengan defect rendah — V60 mengoptimalkan clarity.',
        ),
      );

      final detail = await repo.getDetail(id);
      expect(detail, isNotNull);
      expect(detail!.analysisId, id);

      expect(detail.result.batchName, 'Mandheling Honey Anaerob');
      expect(detail.result.species, 'Arabica');
      expect(detail.result.roast, 'Light');
      expect(detail.result.qualityScore, 86);
      expect(detail.result.visibleBeans, 28);
      expect(detail.result.defectCounts[DefectClass.quaker], 1);
      expect(detail.result.defectCounts[DefectClass.broken], 1);
      expect(detail.result.shapeUniformity, 0.88);
      expect(detail.result.defectRate, closeTo(1.0 / 28, 1e-9));
      expect(detail.result.analysisId, id);
      expect(detail.imagePath, imageUrl);

      expect(detail.summaryText, contains('Mandheling Honey Anaerob'));
      expect(detail.summaryText, contains('Arabica, Light'));
      expect(detail.summaryText, isNot(contains('biji')));
      expect(detail.summaryText, contains('skor 86/100 (High)'));
      expect(detail.summaryText, contains('Defect dominan: Quaker'));

      final rec = detail.recommendation;
      expect(rec, isNotNull);
      expect(rec!.methodTitle, 'V60 / Pour Over — Metode Drip Perkusi Manual');
      expect(rec.reasonText, contains('V60 mengoptimalkan clarity'));
      expect(rec.ratio, '1:16');
      expect(rec.ratioSub, '15g : 240ml air');
      expect(rec.tempC, '93°C');
      expect(rec.grind, 'Medium-Fine');
      expect(rec.targetTime, '02:50');

      expect(detail.alternatives, hasLength(1));
      final alt = detail.alternatives.single;
      expect(alt.title, 'French Press — Ekstraksi Immersion Rendam Total');
      expect(alt.ratio, '1:14');
      expect(alt.grind, 'Coarse');
      expect(alt.targetTime, '04:00');
    });

    test('id tak dikenal → null', () async {
      expect(await repo.getDetail('uuid-tidak-ada'), isNull);
    });

    test('tanpa recommendations → detail tetap ada, rekomendasi null',
        () async {
      final id = await repo.insertResult(
        fixture,
        createdAt: DateTime(2025, 3, 12),
      );

      final detail = await repo.getDetail(id);
      expect(detail, isNotNull);
      expect(detail!.recommendation, isNull);
      expect(detail.alternatives, isEmpty);
      expect(detail.imagePath, isNull);
      expect(detail.summaryText, contains('skor 86/100'));
    });
  });

  group('Penilaian pribadi (v8, D-31)', () {
    test('savePersonalRating tersimpan & terbaca di history + detail', () async {
      final id = await repo.insertResult(
        fixture,
        createdAt: DateTime(2025, 3, 12),
      );
      expect((await repo.getHistory()).first.personalRating, isNull);

      await repo.savePersonalRating(id, stars: 4, note: '  Aroma kuat  ');

      final item = (await repo.getHistory()).first;
      expect(item.personalRating, 4);
      expect(item.personalRatingNote, 'Aroma kuat');

      final detail = await repo.getDetail(id);
      expect(detail!.personalRating, 4);
      expect(detail.personalRatingNote, 'Aroma kuat');
    });

    test('catatan kosong/spasi disimpan sebagai NULL', () async {
      final id = await repo.insertResult(
        fixture,
        createdAt: DateTime(2025, 3, 12),
      );
      await repo.savePersonalRating(id, stars: 5, note: '   ');

      final detail = await repo.getDetail(id);
      expect(detail!.personalRating, 5);
      expect(detail.personalRatingNote, isNull);
    });

    test('bintang di luar 1–5 ditolak sebelum menulis cloud', () async {
      final id = await repo.insertResult(
        fixture,
        createdAt: DateTime(2025, 3, 12),
      );
      expect(
        () => repo.savePersonalRating(id, stars: 0),
        throwsArgumentError,
      );
      expect(
        () => repo.savePersonalRating(id, stars: 6),
        throwsArgumentError,
      );
      expect((await repo.getDetail(id))!.personalRating, isNull);
    });

    test('menimpa penilaian lama (satu nilai per analisis)', () async {
      final id = await repo.insertResult(
        fixture,
        createdAt: DateTime(2025, 3, 12),
      );
      await repo.savePersonalRating(id, stars: 2, note: 'asam');
      await repo.savePersonalRating(id, stars: 5, note: null);

      final history = await repo.getHistory();
      expect(history, hasLength(1));
      expect(history.first.personalRating, 5);
      expect(history.first.personalRatingNote, isNull);
    });
  });
}
