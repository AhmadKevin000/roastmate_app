import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/auth/session_guard.dart';
import '../../../../core/network/cloud_call_guard.dart';
import '../../../../core/network/supabase_service.dart';

/// Lapisan tipis di atas Supabase. Satu-satunya tempat yang tahu API Postgrest
/// — repository dan test hanya bergantung pada kontrak ini.
abstract interface class CloudDataClient {
  String? get currentUserId;

  Future<List<Map<String, dynamic>>> selectRows(
    String table, {
    List<String>? columns,
    String? column,
    Object? value,
    List<String>? inValues,
    String? inColumn,
    String? orderBy,
    bool descending = true,
    int? limit,
    /// Offset pagination (0-based). Butuh [limit] agar batas halaman jelas;
    /// tanpa [limit] dipakai 50 baris per halaman.
    int? offset,
  });

  Future<void> insertRow(String table, Map<String, Object?> values);

  Future<void> updateRows(
    String table,
    Map<String, Object?> values, {
    required String column,
    required Object value,
  });

  Future<void> deleteRows(
    String table, {
    required String column,
    required Object value,
  });

  Future<dynamic> callRpc(String name, Map<String, Object?> params);
}

/// Implementasi produksi.
class SupabaseCloudDataClient implements CloudDataClient {
  SupabaseCloudDataClient(
    this._client, {
    this.timeout = const Duration(seconds: 15),
    Future<void> Function()? onSessionExpired,
  }) : _onSessionExpired = onSessionExpired;

  final SupabaseClient _client;

  /// Batas tunggu tiap request. Token refresh terjadi di dalam SDK dan ikut
  /// terhitung — tanpa batas ini spinner bisa menggantung menunggu socket.
  final Duration timeout;

  /// Aksi saat sesi terbukti mati (mis. signOut lokal + notifikasi UI).
  final Future<void> Function()? _onSessionExpired;

  @override
  String? get currentUserId => _client.auth.currentUser?.id;

  /// Sesi hilang atau token lewat masa berlaku.
  bool get _sessionExpired {
    final session = _client.auth.currentSession;
    return session == null || session.isExpired;
  }

  Future<T> _guard<T>(Future<T> Function() call) => guardCloudCall(
    call: call,
    sessionExpired: () => _sessionExpired,
    onSessionExpired: _handleSessionExpired,
    timeout: timeout,
  );

  Future<void> _handleSessionExpired() async {
    final handler = _onSessionExpired;
    if (handler != null) {
      await handler();
      return;
    }
    await _client.auth.signOut(scope: SignOutScope.local);
  }

  @override
  Future<List<Map<String, dynamic>>> selectRows(
    String table, {
    List<String>? columns,
    String? column,
    Object? value,
    List<String>? inValues,
    String? inColumn,
    String? orderBy,
    bool descending = true,
    int? limit,
    int? offset,
  }) => _guard(() async {
    var filter = _client
        .from(table)
        .select(columns == null ? '*' : columns.join(','));
    if (column != null && value != null) filter = filter.eq(column, value);
    if (inColumn != null && inValues != null && inValues.isNotEmpty) {
      filter = filter.inFilter(inColumn, inValues);
    }

    PostgrestTransformBuilder<PostgrestList> query = filter;
    if (orderBy != null) {
      query = query.order(orderBy, ascending: !descending);
    }
    if (offset != null) {
      final size = limit ?? 50;
      query = query.range(offset, offset + size - 1);
    } else if (limit != null) {
      query = query.limit(limit);
    }
    return await query;
  });

  @override
  Future<void> insertRow(String table, Map<String, Object?> values) =>
      _guard(() async {
        await _client.from(table).insert(values);
      });

  @override
  Future<void> updateRows(
    String table,
    Map<String, Object?> values, {
    required String column,
    required Object value,
  }) => _guard(() async {
    await _client.from(table).update(values).eq(column, value);
  });

  @override
  Future<void> deleteRows(
    String table, {
    required String column,
    required Object value,
  }) => _guard(() async {
    await _client.from(table).delete().eq(column, value);
  });

  @override
  Future<dynamic> callRpc(String name, Map<String, Object?> params) =>
      _guard(() => _client.rpc(name, params: params));
}

/// Klien cloud produksi. Di-override di test dengan fake.
final cloudDataClientProvider = Provider<CloudDataClient>((ref) {
  final service = ref.watch(supabaseServiceProvider);
  final client = service.client;
  if (client == null) {
    throw StateError(
      'Supabase belum terinisialisasi — data cloud tidak tersedia.',
    );
  }
  return SupabaseCloudDataClient(
    client,
    onSessionExpired: () async {
      // Beri tahu UI (notifikasi global) lalu bersihkan sesi lokal; auth gate
      // yang mengarahkan user ke halaman login.
      ref.read(sessionExpiredNoticeProvider.notifier).bump();
      await client.auth.signOut(scope: SignOutScope.local);
    },
  );
});
