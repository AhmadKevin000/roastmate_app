// Uji pemetaan nama metode pada rekomendasi → `methodId` katalog (Plan E:
// AeroPress & Moka Pot ditambahkan).

import 'package:flutter_test/flutter_test.dart';

import 'package:pbl_sem5/features/brew/data/sources/method_lookup.dart';

void main() {
  test('metode baru dikenali dari judul rekomendasi', () {
    expect(resolveMethodId('AeroPress — Tekanan + Immersion, Clean & Tea-like'),
        'M004');
    expect(resolveMethodId('Moka Pot — Ekstraksi Tekanan Stovetop'), 'M005');
  });

  test('metode lama tetap dikenali', () {
    expect(resolveMethodId('V60 / Pour Over — Metode Drip Perkusi Manual'),
        'M001');
    expect(resolveMethodId('French Press — Ekstraksi Immersion Rendam Total'),
        'M002');
    expect(
        resolveMethodId('Kopi Tubruk Tradisional — Warisan Seduh Nusantara'),
        'M003');
  });

  test('nama tak dikenal mengembalikan null', () {
    expect(resolveMethodId('Cold Brew — 12 Jam'), isNull);
  });
}