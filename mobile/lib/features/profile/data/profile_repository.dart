import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/network/supabase_service.dart';

/// Statistik akun dari RPC `user_stats()` — satu snapshot, tanpa cache.
class ProfileStats {
  const ProfileStats({
    required this.totalScans,
    required this.totalRecipes,
    required this.avgScore,
    required this.speciesCounts,
    this.lastScanAt,
  });

  final int totalScans;
  final int totalRecipes;
  final int avgScore;
  final Map<String, int> speciesCounts;
  final String? lastScanAt;

  static ProfileStats fromJson(Map<String, dynamic> json) {
    final rawSpecies = json['species_counts'];
    final species = <String, int>{
      if (rawSpecies is Map)
        for (final entry in rawSpecies.entries)
          entry.key.toString(): (entry.value as num?)?.toInt() ?? 0,
    };
    return ProfileStats(
      totalScans: (json['total_scans'] as num?)?.toInt() ?? 0,
      totalRecipes: (json['total_recipes'] as num?)?.toInt() ?? 0,
      avgScore: (json['avg_score'] as num?)?.toInt() ?? 0,
      speciesCounts: species,
      lastScanAt: json['last_scan_at'] as String?,
    );
  }
}

/// Repository profil: `profiles` + `user_stats()`.
class ProfileRepository {
  ProfileRepository(this._clientFactory);

  /// SupabaseClient pembungkus dari [supabaseServiceProvider] — null bila
  /// Supabase tidak dikonfigurasi.
  final SupabaseClient? Function() _clientFactory;

  /// Nama tampilan user. Fallback: prefix email. Null bila belum login.
  Future<String?> loadDisplayName() async {
    final client = _requireClient();
    final userId = client.auth.currentUser?.id;
    final email = client.auth.currentUser?.email;
    if (userId == null) return null;

    final rows = await client
        .from('profiles')
        .select('display_name')
        .eq('user_id', userId)
        .limit(1);
    final name = rows.isEmpty ? null : rows.first['display_name'] as String?;
    if (name != null && name.trim().isNotEmpty) return name;
    return email?.split('@').first;
  }

  Future<void> updateDisplayName(String name) async {
    final client = _requireClient();
    final userId = client.auth.currentUser?.id;
    if (userId == null) throw StateError('Harus masuk untuk ubah nama.');

    await client.from('profiles').upsert(<String, Object?>{
      'user_id': userId,
      'display_name': name.trim(),
    });
  }

  Future<ProfileStats> loadStats() async {
    final client = _requireClient();
    final raw = await client.rpc('user_stats', params: const {});
    if (raw is! Map) {
      throw StateError('Respons user_stats tidak valid.');
    }
    return ProfileStats.fromJson(Map<String, dynamic>.from(raw));
  }

  SupabaseClient _requireClient() {
    final client = _clientFactory();
    if (client == null) {
      throw StateError('Supabase tidak terkonfigurasi (.env).');
    }
    return client;
  }
}

/// Produksi: client diambil dari [supabaseServiceProvider].
final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(
    () => ref.read(supabaseServiceProvider).client,
  );
});
