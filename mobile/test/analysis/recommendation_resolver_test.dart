// Uji `RecommendationResolver` — 36 kombinasi species × roast × quality
// menghasilkan `RecommendationRef` valid (resep KB + reason template +
// alternatif metode), insert `recommendations` lolos, dan aturan Plan E:
// Tubruk hanya untuk kualitas `Low`.

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart'
    show Database, databaseFactory, inMemoryDatabasePath, openDatabase;
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;

import 'package:pbl_sem5/core/database/knowledge_base_seeder.dart';
import 'package:pbl_sem5/core/database/schema.dart';
import 'package:pbl_sem5/features/analysis/data/sources/analysis_repository.dart';
import 'package:pbl_sem5/features/analysis/data/sources/reason_template_source.dart';
import 'package:pbl_sem5/features/analysis/data/sources/recommendation_resolver.dart';
import 'package:pbl_sem5/features/brew/data/repositories/brewing_repository_impl.dart';
import 'package:pbl_sem5/shared/models/analysis_result.dart';
import '../helpers/fake_cloud_data_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late Database db;
  late FakeCloudDataClient cloud;
  late RecommendationResolver resolver;
  late AnalysisRepository analysisRepo;

  // Fixture hasil analisis sederhana (konteks species × roast-nya diabaikan
  // oleh resolver; yang penting baris analyses sah).
  final fixture = InspectionResult(
    batchLabel: 'Batch #T',
    batchName: 'Template Test',
    analyzedAgo: '-',
    qualityScore: 80,
    visibleBeans: 20,
    defectCounts: const {DefectClass.normal: 18, DefectClass.quaker: 2},
    species: 'Arabica',
    roast: 'Light',
    summaryText: '',
    alternatives: const [],
    detections: const [],
    modelVersion: 'Template v1.0',
  );

  const speciesList = ['Arabica', 'Robusta', 'Liberika', 'Mixed'];
  const roastList = ['Light', 'Medium', 'Dark'];
  const qualityList = ['High', 'Medium', 'Low'];

  setUp(() async {
    databaseFactory = databaseFactoryFfi;
    db = await openDatabase(
      inMemoryDatabasePath,
      version: kSchemaVersion,
      onConfigure: (d) => d.execute('PRAGMA foreign_keys = ON'),
      onCreate: (d, _) async {
        for (final stmt in kCreateTableStatements) {
          await d.execute(stmt);
        }
        for (final stmt in kCreateIndexStatements) {
          await d.execute(stmt);
        }
      },
    );
    // Seed KB dari asset nyata (20 resep — Plan E).
    await KnowledgeBaseSeeder(db).seedIfEmpty();

    final brew = BrewingRepositoryImpl(database: db);
    resolver = RecommendationResolver(brew, ReasonTemplateSource());
    cloud = FakeCloudDataClient();
    analysisRepo = AnalysisRepository(cloud);
  });

  tearDown(() async {
    await db.close();
  });

  test('36 kombinasi species × roast × quality → ref valid & insert lolos FK',
      () async {
    for (final species in speciesList) {
      for (final roast in roastList) {
        for (final quality in qualityList) {
          final label = '$species|$roast|$quality';
          final ref = await resolver.resolve(
            species: species,
            roast: roast,
            quality: quality,
          );
          expect(ref, isNotNull, reason: label);

          // recipeId harus merujuk resep yang benar-benar ada di KB.
          final recipeRows = await db.query(
            'brew_recipes',
            where: 'recipe_id = ?',
            whereArgs: [ref!.recipeId],
          );
          expect(recipeRows, hasLength(1), reason: label);
          expect(
            recipeRows.single['species'] as String,
            species,
            reason: label,
          );

          // reason dari template — non-kosong (termasuk fallback tanpa key).
          expect(ref.reason.trim(), isNotEmpty, reason: label);

          // Insert rekomendasi: FK primary_method_id/primary_recipe_id lolos.
          final analysisId = await analysisRepo.insertResult(
            fixture,
            createdAt: DateTime(2025, 1, 1),
            recommendation: ref,
          );
          final recRows = cloud.tables['recommendations']!
              .where((row) => row['analysis_uuid'] == analysisId)
              .toList();
          expect(recRows, hasLength(1), reason: label);
        }
      }
    }
  });

  test('Tubruk hanya untuk kualitas Low', () async {
    // Kombinasi yang punya resep Tubruk di KB (Plan E).
    const tubrukCombos = <String>{
      'Robusta|Medium',
      'Robusta|Dark',
      'Liberika|Medium',
      'Liberika|Dark',
      'Mixed|Dark',
    };

    for (final species in speciesList) {
      for (final roast in roastList) {
        for (final quality in qualityList) {
          final label = '$species|$roast|$quality';
          final ref = await resolver.resolve(
            species: species,
            roast: roast,
            quality: quality,
          );
          if (quality != 'Low') {
            expect(ref!.methodId, isNot('M003'), reason: label);
          } else if (tubrukCombos.contains('$species|$roast')) {
            expect(ref!.methodId, 'M003', reason: label);
          } else {
            expect(ref!.methodId, isNot('M003'), reason: label);
          }
        }
      }
    }
  });

  test('matriks rekomendasi Plan E (quality High) konsisten', () async {
    const expected = <String, String>{
      'Arabica|Light': 'R015',
      'Arabica|Medium': 'R005',
      'Arabica|Dark': 'R006',
      'Robusta|Light': 'R007',
      'Robusta|Medium': 'R017',
      'Robusta|Dark': 'R016',
      'Liberika|Light': 'R009',
      'Liberika|Medium': 'R018',
      'Liberika|Dark': 'R019',
      'Mixed|Light': 'R012',
      'Mixed|Medium': 'R013',
      'Mixed|Dark': 'R020',
    };

    for (final entry in expected.entries) {
      final parts = entry.key.split('|');
      final ref = await resolver.resolve(
        species: parts[0],
        roast: parts[1],
        quality: 'High',
      );
      expect(ref!.recipeId, entry.value, reason: entry.key);
    }
  });

  test('matriks rekomendasi Plan E (quality Low) memakai Tubruk', () async {
    const expected = <String, String>{
      'Arabica|Light': 'R015',
      'Arabica|Medium': 'R005',
      'Arabica|Dark': 'R006',
      'Robusta|Light': 'R007',
      'Robusta|Medium': 'R008',
      'Robusta|Dark': 'R003',
      'Liberika|Medium': 'R010',
      'Liberika|Dark': 'R011',
      'Mixed|Dark': 'R014',
    };

    for (final entry in expected.entries) {
      final parts = entry.key.split('|');
      final ref = await resolver.resolve(
        species: parts[0],
        roast: parts[1],
        quality: 'Low',
      );
      expect(ref!.recipeId, entry.value, reason: entry.key);
    }
  });

  test('alternatif selalu metode berbeda & ikut gate kualitas', () async {
    final aero = await resolver.resolve(
      species: 'Arabica',
      roast: 'Light',
      quality: 'High',
    );
    expect(aero!.methodId, 'M004');
    expect(aero.alternativeMethodId, 'M001');

    final tubruk = await resolver.resolve(
      species: 'Robusta',
      roast: 'Dark',
      quality: 'Low',
    );
    expect(tubruk!.methodId, 'M003');
    expect(tubruk.alternativeMethodId, 'M005');

    final moka = await resolver.resolve(
      species: 'Robusta',
      roast: 'Dark',
      quality: 'Medium',
    );
    expect(moka!.methodId, 'M005');
    expect(moka.alternativeMethodId, isNot('M003'));
  });

  test('roast Green tidak menerima rekomendasi (AC-04)', () async {
    for (final species in speciesList) {
      final ref = await resolver.resolve(
        species: species,
        roast: 'Green',
        quality: 'High',
      );
      expect(ref, isNull, reason: species);
    }
  });
}