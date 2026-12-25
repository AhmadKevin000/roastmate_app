// Uji parsing `species_distribution` (toleran: Map, string JSON sekali,
// double-encoded, null/rusak) dan payload `p_species_dist` di RPC.

import 'package:flutter_test/flutter_test.dart';

import 'package:pbl_sem5/features/analysis/data/mappers/analysis_cloud_mapper.dart';
import 'package:pbl_sem5/shared/models/analysis_result.dart';

Map<String, Object?> _row(Object? speciesDistribution) =>
    <String, Object?>{
      'uuid': 'uuid-1',
      'batch_label': 'Batch #001',
      'batch_name': 'Blend Test',
      'species': 'Mixed',
      'roast': 'Medium',
      'model_version': 'Model CV v2.4',
      'visible_beans': 28,
      'species_distribution': speciesDistribution,
    };

void main() {
  test('species_distribution: Map, string JSON, double-encoded', () {
    const expected = {'Arabica': 0.5, 'Robusta': 0.35, 'Liberika': 0.15};
    final defects = <DefectClass, int>{
      DefectClass.normal: 28,
      DefectClass.quaker: 0,
      DefectClass.broken: 0,
      DefectClass.severe: 0,
    };

    final fromMap = analysisRowToResult(_row(expected), defects, null);
    expect(fromMap.speciesDistribution, expected);

    final fromString = analysisRowToResult(
      _row('{"Arabica":0.5,"Robusta":0.35,"Liberika":0.15}'),
      defects,
      null,
    );
    expect(fromString.speciesDistribution, expected);

    final fromDoubleEncoded = analysisRowToResult(
      _row('"{\\"Arabica\\":0.5,\\"Robusta\\":0.35,\\"Liberika\\":0.15}"'),
      defects,
      null,
    );
    expect(fromDoubleEncoded.speciesDistribution, expected);
  });

  test('species_distribution: null/kosong/rusak → null', () {
    final defects = <DefectClass, int>{
      DefectClass.normal: 28,
      DefectClass.quaker: 0,
      DefectClass.broken: 0,
      DefectClass.severe: 0,
    };
    expect(analysisRowToResult(_row(null), defects, null).speciesDistribution,
        isNull);
    expect(analysisRowToResult(_row(''), defects, null).speciesDistribution,
        isNull);
    expect(
      analysisRowToResult(_row('{rusak'), defects, null).speciesDistribution,
      isNull,
    );
  });
}
