import 'package:flutter_test/flutter_test.dart';

import 'package:pbl_sem5/features/brew/data/sources/brew_source_registry.dart';

void main() {
  test('registri memuat BR001–BR005 dengan author + URL valid', () {
    expect(brewSourceRegistry.keys.toSet(), {
      'BR001',
      'BR002',
      'BR003',
      'BR004',
      'BR005',
    });

    for (final code in brewSourceRegistry.keys) {
      final ref = brewSourceFor(code);
      expect(ref, isNotNull);
      expect(ref!.code, code);
      expect(ref.author.trim(), isNotEmpty);
      final uri = Uri.tryParse(ref.url);
      expect(uri, isNotNull);
      expect(uri!.hasScheme && uri.host.isNotEmpty, isTrue);
    }

    expect(brewSourceFor('BR001')!.author, 'andmos/Coffee');
    expect(brewSourceFor('BR005')!.url, 'https://specialtyatlas.com/brew/recipes/');
  });

  test('kode asing → null', () {
    expect(brewSourceFor('BR999'), isNull);
    expect(brewSourceFor(''), isNull);
  });
}
