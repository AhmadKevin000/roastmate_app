// Uji orkestrasi capture → cloud: template → RecommendationResolver →
// `save_analysis` (analyses + analysis_defects + recommendations). Foto
// di-upload lebih dulu; URL-nya ikut payload, bukan di-update belakangan.

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart'
    show Database, databaseFactory, inMemoryDatabasePath, openDatabase;
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;

import 'package:pbl_sem5/core/database/knowledge_base_seeder.dart';
import 'package:pbl_sem5/core/database/schema.dart';
import 'package:pbl_sem5/features/analysis/data/sources/analysis_repository.dart';
import 'package:pbl_sem5/features/analysis/data/sources/analysis_template_source.dart';
import 'package:pbl_sem5/features/analysis/data/sources/reason_template_source.dart';
import 'package:pbl_sem5/features/analysis/data/sources/recommendation_resolver.dart';
import 'package:pbl_sem5/features/analysis/domain/analysis_result_builder.dart';
import 'package:pbl_sem5/features/brew/data/repositories/brewing_repository_impl.dart';
import 'package:pbl_sem5/shared/enums/quality_profile.dart';
import '../helpers/fake_cloud_data_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late Database db;
  late FakeCloudDataClient cloud;
  late AnalysisRepository repo;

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
    await KnowledgeBaseSeeder(db).seedIfEmpty();
    cloud = FakeCloudDataClient();
    repo = AnalysisRepository(cloud, databaseOpener: () async => db);
  });

  tearDown(() async {
    await db.close();
  });

  test('capture template menyimpan kolom AC-01 + defects + rekomendasi',
      () async {
    final source = AnalysisTemplateSource();
    final template = source.pick(await source.loadAll(), Random(7));
    final batchLabel = await repo.nextBatchLabel();
    final result = buildResultFromTemplate(template, 'Gayo Natural', batchLabel);

    final resolver = RecommendationResolver(
      BrewingRepositoryImpl(database: db),
      ReasonTemplateSource(),
    );
    final recommendation = await resolver.resolve(
      species: template.species,
      roast: template.roast,
      quality: profileName(result.qualityProfile),
    );
    expect(recommendation, isNotNull,
        reason: 'KB harus punya resep default untuk ${template.species}|${template.roast}');

    const secureUrl =
        'https://res.cloudinary.com/demo/image/upload/v1/capture.jpg';
    final analysisId = await repo.insertResult(
      result,
      createdAt: DateTime(2025, 1, 1),
      imagePath: secureUrl,
      recommendation: recommendation,
    );

    final row = cloud.tables['analyses']!.single;
    expect(row['uuid'], analysisId);
    expect(row['name'], 'Gayo Natural');
    expect(row['batch_name'], 'Gayo Natural');
    expect(row['batch_label'], batchLabel);
    expect(row['species'], template.species);
    expect(row['roast'], template.roast);
    expect(row['model_version'], 'template-v1');
    expect(row['visible_beans'], template.visibleBeans);
    expect(row['quality_score'], result.qualityScore);
    expect(
      row['quality_profile'],
      switch (result.qualityProfile) {
        QualityProfile.high => 'High',
        QualityProfile.medium => 'Medium',
        QualityProfile.low => 'Low',
      },
    );
    expect((row['defect_rate'] as num).toDouble(),
        closeTo(result.defectRate, 1e-9));
    expect(row['image_path'], secureUrl);
    expect(row['roast_confidence'], template.roastConfidence);
    expect(row['shape_uniformity'], template.shapeUniformity);
    expect(row['size_uniformity'], template.sizeUniformity);
    expect(row['roast_uniformity'], template.roastUniformity);

    final defectRows = cloud.tables['analysis_defects']!
        .where((r) => r['analysis_uuid'] == analysisId)
        .toList();
    expect(defectRows.length, lessThanOrEqualTo(4));
    expect(
      defectRows.fold<int>(0, (s, r) => s + (r['count'] as int)),
      template.visibleBeans,
    );
    for (final row in defectRows) {
      expect(
        row['defect_class'],
        isIn(['Normal', 'Quaker', 'Broken', 'Severe']),
      );
    }

    final recRow = cloud.tables['recommendations']!.single;
    expect(recRow['analysis_uuid'], analysisId);
    expect(recRow['primary_recipe_id'], recommendation!.recipeId);
    expect((recRow['reason'] as String).trim(), isNotEmpty);
  });

  test('nextBatchLabel mengikuti jumlah baris cloud', () async {
    expect(await repo.nextBatchLabel(), 'Batch #001');

    final source = AnalysisTemplateSource();
    final template = source.pick(await source.loadAll(), Random(1));
    await repo.insertResult(
      buildResultFromTemplate(template, 'A', 'Batch #001'),
      createdAt: DateTime(2025, 1, 1),
    );
    expect(await repo.nextBatchLabel(), 'Batch #002');
  });
}
