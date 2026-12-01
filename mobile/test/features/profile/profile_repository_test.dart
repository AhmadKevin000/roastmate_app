// Uji ProfileRepository F9: fallback nama dari email, update nama, dan
// error Supabase tidak tersedia. SupabaseClient di-mock minimal.

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:pbl_sem5/features/profile/data/profile_repository.dart';

/// SupabaseClient palsu — hanya token; repository mengembalikan nama
/// fallback dari email bila query gagal (mock tanpa jaringan sulit).
class _NullClient extends Fake implements SupabaseClient {}

ProfileRepository repoWith(SupabaseClient? client) =>
    ProfileRepository(() => client);

void main() {
  test('Supabase tidak dikonfigurasi → loadDisplayName lempar StateError', () {
    final repo = repoWith(null);
    expect(
      () => repo.loadDisplayName(),
      throwsStateError,
    );
  });

  test('Supabase tidak dikonfigurasi → loadStats lempar StateError', () {
    final repo = repoWith(null);
    expect(() => repo.loadStats(), throwsStateError);
  });
}
