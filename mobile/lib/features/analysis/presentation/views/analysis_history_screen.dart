import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/network/supabase_service.dart';
import '../../../../core/theme/roastmate_colors.dart';
import '../../../../core/theme/roastmate_spacing.dart';
import '../../../../core/widgets/roastmate_app_header.dart';
import '../../data/sources/mock_analysis_history.dart';
import '../../data/sources/analysis_repository.dart';
import '../widgets/history_filter_bar.dart';
import '../widgets/history_card.dart';
import '../widgets/history_empty_state.dart';
import '../widgets/history_export_card.dart';
import '../widgets/history_header.dart';

/// Layar Riwayat Analisis (tab Analisis) dengan pencarian (F10).
///
/// Sumber data: Supabase lewat [AnalysisRepository]. Bila [items] diberikan
/// (mis. dari test), nilainya dipakai apa adanya dan pencarian dilokalkan.
/// Data mock HANYA dipakai saat Supabase tidak terkonfigurasi (dev tanpa
/// kredensial). Kegagalan nyata (jaringan, RLS, dsb.) tampil sebagai state
/// error — bukan diam-diam diganti data dummy.
class AnalysisHistoryScreen extends ConsumerStatefulWidget {
  /// Daftar item riwayat. Bila null, muat dari cloud (mock hanya saat dev
  /// tanpa kredensial cloud).
  final List<AnalysisHistoryItem>? items;

  const AnalysisHistoryScreen({super.key, this.items});

  @override
  ConsumerState<AnalysisHistoryScreen> createState() =>
      _AnalysisHistoryScreenState();
}

class _AnalysisHistoryScreenState extends ConsumerState<AnalysisHistoryScreen> {
  static const List<String> _filterOptions = [
    'Semua',
    'Arabica',
    'Robusta',
    'Mixed',
  ];

  static const Duration _debounceDuration = Duration(milliseconds: 300);

  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  int _searchGeneration = 0;

  String _selectedFilter = 'Semua';
  String _query = '';

  List<AnalysisHistoryItem>? _loadedItems;
  bool _loading = false;
  bool _searchFailed = false;

  /// Gagal memuat riwayat awal dari cloud (bukan kosong, bukan mock).
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    if (widget.items == null) _loadItems();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadItems() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final history = await ref.read(analysisRepositoryProvider).getHistory();
      if (!mounted) return;
      setState(() => _loadedItems = history);
    } catch (e, st) {
      if (!mounted) return;
      // Provider Supabase bisa tidak ter-override (test/env tanpa init) —
      // perlakukan seperti cloud nonaktif.
      bool cloudReady;
      try {
        cloudReady = ref.read(supabaseServiceProvider).available;
      } catch (_) {
        cloudReady = false;
      }
      if (!cloudReady) {
        // Dev tanpa kredensial dart-define — mock agar UI tetap tampil.
        debugPrint('[History] cloud nonaktif — memakai data mock. error: $e');
        setState(() => _loadedItems = mockAnalysisHistory);
        return;
      }
      // Kegagalan nyata (jaringan, RLS, dsb.) — jangan ganti dengan dummy.
      debugPrint('[History] gagal memuat riwayat: $e\n$st');
      setState(() {
        _loadedItems = const [];
        _loadFailed = true;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Ketik → debounce 300 ms → query cloud. Hapus semua teks → daftar
  /// dikembalikan utuh lewat [_clearSearch]. Query lama dibatalkan lewat
  /// penomoran generasi.
  void _onSearchChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    if (value.isEmpty) {
      _clearSearch();
      return;
    }
    _debounce = Timer(_debounceDuration, () => _runSearch(value));
  }

  /// Kosongkan pencarian: batalkan hasil yang masih in-flight, lalu muat
  /// ulang baseline. Tanpa ini daftar tetap berisi hasil pencarian terakhir
  /// (terlihat seperti riwayat "hilang").
  void _clearSearch() {
    ++_searchGeneration;
    _searchFailed = false;
    if (_query.isEmpty) return;
    _query = '';
    if (widget.items != null) {
      // Mode daftar lokal (test/mock) — data baseline tidak pernah diganti.
      setState(() {});
      return;
    }
    _loadItems();
  }

  Future<void> _runSearch(String query) async {
    final generation = ++_searchGeneration;
    try {
      final results = await ref
          .read(analysisRepositoryProvider)
          .search(query: query, species: _speciesFilter);
      if (!mounted || generation != _searchGeneration) return;
      setState(() {
        _query = query;
        _searchFailed = false;
        _loadedItems = results;
      });
    } catch (_) {
      if (!mounted || generation != _searchGeneration) return;
      setState(() {
        _query = query;
        _searchFailed = true;
      });
    }
  }

  /// null = tanpa filter species (chip "Semua").
  String? get _speciesFilter =>
      _selectedFilter == 'Semua' ? null : _selectedFilter;

  /// Saat query aktif: hasil sudah terfilter species dari RPC — filter lokal
  /// hanya berlaku untuk mode tanpa query (item injected/mock).
  List<AnalysisHistoryItem> get _filteredItems {
    final items = _allItems;
    if (_query.isNotEmpty) return items;
    if (_selectedFilter == 'Semua') return items;
    return items.where((item) => item.species == _selectedFilter).toList();
  }

  List<AnalysisHistoryItem> get _allItems {
    if (widget.items != null) return widget.items!;
    final loaded = _loadedItems;
    if (loaded != null) return loaded;
    // Belum selesai memuat (atau gagal tanpa cloud) — mock hanya placeholder
    // dev; state gagal ditangani lewat [_loadFailed] di build.
    return mockAnalysisHistory;
  }

  Map<String, int> get _filterCounts {
    final items = _allItems;
    return {
      'Semua': items.length,
      'Arabica': items.where((item) => item.species == 'Arabica').length,
      'Robusta': items.where((item) => item.species == 'Robusta').length,
      'Mixed': items.where((item) => item.species == 'Mixed').length,
    };
  }

  Future<void> _openDetail(AnalysisHistoryItem item) async {
    // Navigasi per uuid; item mock (tanpa id) → segmen `mock` + extra.
    final id = item.detail.analysisId;
    await context.push('/history/${id ?? 'mock'}', extra: item.detail);
    // Rating bisa berubah di Detail — muat ulang agar bintang ikut terbarui.
    if (mounted && widget.items == null && _query.isEmpty) await _loadItems();
  }

  /// Hapus satu analisis + children (cascade) lalu muat ulang (v6).
  Future<void> _confirmDelete(AnalysisHistoryItem item) async {
    final id = item.detail.analysisId;
    if (id == null) return; // item mock — tidak ada baris cloud

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Analisis?'),
        content: Text(
          '"${item.batchName}" akan dihapus permanen dari riwayat. '
          'Tindakan ini tidak bisa dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Hapus',
              style: TextStyle(color: RoastmateColors.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref.read(analysisRepositoryProvider).deleteAnalysis(id);
      if (mounted && _query.isNotEmpty) {
        await _runSearch(_query); // segarkan hasil pencarian.
      } else {
        await _loadItems();
      }
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Analisis dihapus')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal menghapus analisis')),
        );
      }
    }
  }

  void _onExportCsv() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Ekspor CSV akan tersedia di versi berikutnya'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredItems;

    return Scaffold(
      backgroundColor: RoastmateColors.background,
      appBar: RoastmateAppHeader(
        subtitle: 'Analisis',
        onSettings: () => context.push('/profile'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  HistoryHeader(
                    totalItems: _allItems.length,
                    searchController: _searchController,
                    onSearchChanged: _onSearchChanged,
                    onClearSearch: () {
                      _searchController.clear();
                      _onSearchChanged('');
                    },
                    onExport: _onExportCsv,
                  ),
                  const SizedBox(height: RoastmateSpacing.md),
                  HistoryFilterBar(
                    options: _filterOptions,
                    selected: _selectedFilter,
                    counts: _filterCounts,
                    onSelected: (value) =>
                        setState(() => _selectedFilter = value),
                  ),
                  const SizedBox(height: RoastmateSpacing.lg),
                  if (_searchFailed && _query.isNotEmpty)
                    const HistoryEmptyState(variant: EmptyStateVariant.offline)
                  else if (_loadFailed)
                    HistoryEmptyState(
                      variant: EmptyStateVariant.offline,
                      onRetry: _loadItems,
                    )
                  else if (items.isEmpty)
                    HistoryEmptyState(
                      variant: _query.isEmpty
                          ? EmptyStateVariant.noData
                          : EmptyStateVariant.noResults,
                      query: _query,
                    )
                  else
                    for (int i = 0; i < items.length; i++) ...[
                      HistoryCard(
                        item: items[i],
                        onTap: () => _openDetail(items[i]),
                        onDelete: items[i].detail.analysisId == null
                            ? null
                            : () => _confirmDelete(items[i]),
                      ),
                      if (i < items.length - 1)
                        const SizedBox(height: RoastmateSpacing.md),
                    ],
                  const SizedBox(height: RoastmateSpacing.xl),
                  HistoryExportCard(onExport: _onExportCsv),
                  const SizedBox(height: RoastmateSpacing.xl),
                ],
              ),
            ),
    );
  }
}
