// Uji penilaian pribadi: nilai awal tampil di kartu dan penulisan bintang +
// catatan meng-update `analyses` di cloud lewat ViewModel.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pbl_sem5/features/analysis/data/sources/analysis_repository.dart';
import 'package:pbl_sem5/features/result/presentation/viewmodels/personal_rating_view_model.dart';
import 'package:pbl_sem5/features/result/presentation/widgets/personal_rating_card.dart';
import '../../helpers/fake_cloud_data_client.dart';

const String _analysisId = 'uuid-1';

FakeCloudDataClient _cloudWithAnalysis() {
  final cloud = FakeCloudDataClient();
  cloud.tables['analyses']!.add(<String, dynamic>{
    'uuid': _analysisId,
    'user_id': cloud.userId,
    'created_at': '2026-01-01T00:00:00Z',
    'batch_label': 'Batch #042',
    'batch_name': 'Mandheling Honey Anaerob',
    'species': 'Arabica',
    'roast': 'Light',
    'visible_beans': 20,
    'quality_score': 86,
    'quality_profile': 'High',
  });
  return cloud;
}

Widget _host(
  FakeCloudDataClient cloud, {
  int? initialStars,
  String? initialNote,
}) {
  return ProviderScope(
    overrides: [
      personalRatingProvider.overrideWith(
        (ref) => PersonalRatingViewModel(
          repositoryOpener: () => AnalysisRepository(cloud),
        ),
      ),
    ],
    child: MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: PersonalRatingCard(
            ratingKey: 'Batch #042',
            analysisId: _analysisId,
            initialStars: initialStars,
            initialNote: initialNote,
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('nilai awal tampil dan catatan terisi', (tester) async {
    final cloud = _cloudWithAnalysis();
    await tester.pumpWidget(
      _host(cloud, initialStars: 3, initialNote: 'manis'),
    );
    await tester.pumpAndSettle();

    expect(find.text('3/5'), findsOneWidget);
    expect(find.byIcon(Icons.star_rounded), findsNWidgets(3));
    expect(find.text('manis'), findsOneWidget);
  });

  test('persist menulis bintang + catatan ke analyses cloud', () async {
    final cloud = _cloudWithAnalysis();
    final vm = PersonalRatingViewModel(
      repositoryOpener: () => AnalysisRepository(cloud),
    );
    vm.setStars('Batch #042', 5);
    vm.setNote('Batch #042', '  body tebal  ');

    expect(await vm.persist('Batch #042', _analysisId), isTrue);

    final row = cloud.tables['analyses']!.single;
    expect(row['personal_rating'], 5);
    expect(row['personal_rating_note'], 'body tebal');
  });

  test('persist tanpa bintang → false dan cloud tidak berubah', () async {
    final cloud = _cloudWithAnalysis();
    final vm = PersonalRatingViewModel(
      repositoryOpener: () => AnalysisRepository(cloud),
    );

    expect(await vm.persist('Batch #042', _analysisId), isFalse);

    final row = cloud.tables['analyses']!.single;
    expect(row['personal_rating'], isNull);
  });

  test('kegagalan repository dikembalikan sebagai false', () async {
    final vm = PersonalRatingViewModel(
      repositoryOpener: () => throw StateError('cloud tidak tersedia'),
    );
    vm.setStars('Batch #042', 3);

    expect(await vm.persist('Batch #042', _analysisId), isFalse);
  });
}
