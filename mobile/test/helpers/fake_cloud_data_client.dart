import 'package:pbl_sem5/features/analysis/data/sources/cloud_data_client.dart';

/// In-memory pengganti [CloudDataClient] untuk test — tanpa Supabase, tanpa
/// jaringan. Meniru tiga tabel cloud + RPC yang dipakai F5–F7.
class FakeCloudDataClient implements CloudDataClient {
  FakeCloudDataClient({this.userId = 'user-test'});

  String? userId;

  @override
  String? get currentUserId => userId;

  final Map<String, List<Map<String, dynamic>>> tables =
      <String, List<Map<String, dynamic>>>{
    'analyses': <Map<String, dynamic>>[],
    'analysis_defects': <Map<String, dynamic>>[],
    'recommendations': <Map<String, dynamic>>[],
    'user_brew_recipes': <Map<String, dynamic>>[],
  };

  final List<Map<String, Object?>> rpcCalls = <Map<String, Object?>>[];
  final Map<String, Object?> rpcOverrides = <String, Object?>{};
  int _counter = 0;

  String nextUuid() => 'uuid-${++_counter}';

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
  }) async {
    var rows = List<Map<String, dynamic>>.from(tables[table] ?? const []);
    if (column != null && value != null) {
      rows = rows.where((r) => r[column] == value).toList();
    }
    if (inColumn != null && inValues != null) {
      rows = rows.where((r) => inValues.contains(r[inColumn])).toList();
    }
    if (orderBy != null) {
      rows.sort((a, b) {
        final av = a[orderBy]?.toString() ?? '';
        final bv = b[orderBy]?.toString() ?? '';
        return descending ? bv.compareTo(av) : av.compareTo(bv);
      });
    }
    if (offset != null && offset > 0) {
      rows = rows.skip(offset).toList();
    }
    if (limit != null && rows.length > limit) {
      rows = rows.sublist(0, limit);
    }
    if (columns == null) return rows;
    return rows
        .map((r) => <String, dynamic>{
              for (final key in columns) key: r[key],
            })
        .toList();
  }

  @override
  Future<void> insertRow(String table, Map<String, Object?> values) async {
    final row = Map<String, dynamic>.from(values);
    if (table == 'analyses' || table == 'user_brew_recipes') {
      row.putIfAbsent('uuid', nextUuid);
      row.putIfAbsent('user_id', () => userId);
    }
    (tables[table] ??= <Map<String, dynamic>>[]).add(row);
  }

  @override
  Future<void> updateRows(
    String table,
    Map<String, Object?> values, {
    required String column,
    required Object value,
  }) async {
    for (final row in tables[table] ?? const <Map<String, dynamic>>[]) {
      if (row[column] == value) row.addAll(values);
    }
  }

  @override
  Future<void> deleteRows(
    String table, {
    required String column,
    required Object value,
  }) async {
    (tables[table] ?? const <Map<String, dynamic>>[])
        .removeWhere((row) => row[column] == value);
  }

  @override
  Future<dynamic> callRpc(String name, Map<String, Object?> params) async {
    rpcCalls.add(<String, Object?>{'name': name, ...params});
    if (rpcOverrides.containsKey(name)) return rpcOverrides[name];

    switch (name) {
      case 'save_analysis':
        return _saveAnalysis(params);
      case 'user_stats':
        return _userStats();
      case 'search_analyses':
        return _search(params);
      default:
        return null;
    }
  }

  Object? _saveAnalysis(Map<String, Object?> p) {
    final row = <String, dynamic>{
      'uuid': p['p_uuid'],
      'user_id': userId,
      'created_at': p['p_created_at'],
      'name': p['p_name'],
      'batch_name': p['p_batch_name'],
      'batch_label': p['p_batch_label'],
      'model_version': p['p_model_version'],
      'species': p['p_species'],
      'roast': p['p_roast'],
      'roast_confidence': p['p_roast_conf'],
      'roast_distribution': p['p_roast_dist'],
      'species_distribution': p['p_species_dist'],
      'visible_beans': p['p_visible_beans'],
      'defect_rate': p['p_defect_rate'],
      'shape_uniformity': p['p_shape_uniform'],
      'size_uniformity': p['p_size_uniform'],
      'roast_uniformity': p['p_roast_uniform'],
      'quality_score': p['p_quality_score'],
      'quality_profile': p['p_quality_profile'],
      'image_path': p['p_image_path'],
      'detections': p['p_detections'],
    };
    tables['analyses']!.add(row);

    final defects = p['p_defects'];
    if (defects is List) {
      for (final entry in defects) {
        if (entry is! Map) continue;
        tables['analysis_defects']!.add(<String, dynamic>{
          'uuid': nextUuid(),
          'user_id': userId,
          'analysis_uuid': p['p_uuid'],
          'defect_class': entry['defect_class'],
          'count': entry['count'],
        });
      }
    }

    final rec = p['p_recommendation'];
    if (rec is Map) {
      tables['recommendations']!.add(<String, dynamic>{
        'uuid': nextUuid(),
        'user_id': userId,
        'analysis_uuid': p['p_uuid'],
        'primary_method_id': rec['primary_method_id'],
        'primary_recipe_id': rec['primary_recipe_id'],
        'alternative_method_id': rec['alternative_method_id'],
        'reason': rec['reason'],
      });
    }
    return p['p_uuid'];
  }

  Map<String, Object?> _userStats() {
    final rows = tables['analyses'] ?? const <Map<String, dynamic>>[];
    final scores = rows
        .map((r) => r['quality_score'])
        .whereType<num>()
        .map((n) => n.toDouble())
        .toList();
    final species = <String, int>{};
    for (final row in rows) {
      final key = row['species'] as String?;
      if (key == null) continue;
      species[key] = (species[key] ?? 0) + 1;
    }
    return <String, Object?>{
      'total_scans': rows.length,
      'total_recipes': (tables['user_brew_recipes'] ?? const []).length,
      'avg_score': scores.isEmpty
          ? 0
          : scores.reduce((a, b) => a + b) / scores.length,
      'species_counts': species,
      'last_scan_at': rows.isEmpty ? null : rows.first['created_at'],
    };
  }

  List<Map<String, dynamic>> _search(Map<String, Object?> params) {
    final q = (params['p_q'] as String?)?.toLowerCase();
    final species = params['p_species'] as String?;
    return (tables['analyses'] ?? const <Map<String, dynamic>>[])
        .where((row) {
      if (species != null && row['species'] != species) return false;
      if (q == null || q.isEmpty) return true;
      // Mimic SQL: created_at ilike ATAU tanggal terformat "DD Mon YYYY".
      final createdAt = row['created_at'] as String?;
      return <String>[
        (row['batch_name'] as String?) ?? '',
        (row['species'] as String?) ?? '',
        (row['roast'] as String?) ?? '',
        createdAt ?? '',
        _formattedDate(createdAt),
      ].any((value) => value.toLowerCase().contains(q));
    }).toList();
  }

  /// "2026-03-12T10:24:00" → "12 Mar 2026" (mimic ekspresi SQL F10).
  static String _formattedDate(String? iso) {
    final parsed = DateTime.tryParse(iso ?? '');
    if (parsed == null) return '';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${parsed.day.toString().padLeft(2, '0')} '
        '${months[parsed.month - 1]} ${parsed.year}';
  }
}
