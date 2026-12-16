// Uji `ReasonTemplateSource` — 12 key base `Species|Roast` + 5 key
// `Species|Roast|Low` (Plan E), non-empty, dan fallback aman.

import 'package:flutter_test/flutter_test.dart';

import 'package:pbl_sem5/features/analysis/data/sources/reason_template_source.dart';

const Set<String> _expectedKeys = {
  'Arabica|Light',
  'Arabica|Medium',
  'Arabica|Dark',
  'Robusta|Light',
  'Robusta|Medium',
  'Robusta|Dark',
  'Liberika|Light',
  'Liberika|Medium',
  'Liberika|Dark',
  'Mixed|Light',
  'Mixed|Medium',
  'Mixed|Dark',
  'Robusta|Medium|Low',
  'Robusta|Dark|Low',
  'Liberika|Medium|Low',
  'Liberika|Dark|Low',
  'Mixed|Dark|Low',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ReasonTemplateSource', () {
    test('memuat 12 key base + 5 key Low, semua non-empty', () async {
      final reasons = await ReasonTemplateSource().loadAll();
      expect(reasons.keys.toSet(), _expectedKeys);
      for (final text in reasons.values) {
        expect(text.trim(), isNotEmpty);
      }
    });

    test('reasonFor mengembalikan teks sesuai konteks key', () async {
      final text = await ReasonTemplateSource().reasonFor('Arabica', 'Light');
      expect(text, contains('Arabica'));
      expect(text, contains('Light'));
    });

    test('reasonFor memakai key Low bila tersedia (Tubruk)', () async {
      final text = await ReasonTemplateSource()
          .reasonFor('Robusta', 'Dark', quality: 'Low');
      expect(text.toLowerCase(), contains('tubruk'));
    });

    test('reasonFor fallback ke key base bila key Low tidak ada', () async {
      final base = await ReasonTemplateSource().reasonFor('Arabica', 'Light');
      final low = await ReasonTemplateSource()
          .reasonFor('Arabica', 'Light', quality: 'Low');
      expect(low, base);
    });

    test('reasonFor jatuh ke fallback non-kosong untuk key tak dikenal',
        () async {
      final text = await ReasonTemplateSource().reasonFor('Xyz', 'Medium');
      expect(text.trim(), isNotEmpty);
    });
  });
}