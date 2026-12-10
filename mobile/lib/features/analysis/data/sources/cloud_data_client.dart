import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
  SupabaseCloudDataClient(this._client);

  final SupabaseClient _client;

  @override
  String? get currentUserId => _client.auth.currentUser?.id;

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
  }) async {
    var filter = _client
        .from(table)
        .select(columns == null ? '*' : columns.join(','));
    if (column != null && value != null) filter = filter.eq(column, value);
    if (inColumn != null && inValues != null && inValues.isNotEmpty) {
      filter = filter.inFilter(inColumn, inValues);
    }

    PostgrestTransformBuilder<PostgrestList> query = filter;
    if (orderBy != null) query = query.order(orderBy, ascending: !descending);
    if (limit != null) query = query.limit(limit);
    return await query;
  }

  @override
  Future<void> insertRow(String table, Map<String, Object?> values) async {
    await _client.from(table).insert(values);
  }

  @override
  Future<void> updateRows(
    String table,
    Map<String, Object?> values, {
    required String column,
    required Object value,
  }) async {
    await _client.from(table).update(values).eq(column, value);
  }

  @override
  Future<void> deleteRows(
    String table, {
    required String column,
    required Object value,
  }) async {
    await _client.from(table).delete().eq(column, value);
  }

  @override
  Future<dynamic> callRpc(String name, Map<String, Object?> params) =>
      _client.rpc(name, params: params);
}

/// Klien cloud produksi. Di-override di test dengan fake.
final cloudDataClientProvider = Provider<CloudDataClient>((ref) {
  final service = ref.watch(supabaseServiceProvider);
  final client = service.client;
  if (client == null) {
    throw StateError('Supabase belum terinisialisasi — data cloud tidak tersedia.');
  }
  return SupabaseCloudDataClient(client);
});
