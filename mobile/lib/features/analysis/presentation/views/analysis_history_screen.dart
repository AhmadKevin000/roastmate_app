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

  /// Jumlah kartu per halaman. Riwayat panjang dimuat bertahap, bukan
  /// sekaligus (dulu limit 200 tanpa offset → item ke-201 hilang diam-diam).
  static const int _pageSize = 30;

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _debounce;
  int _requestGeneration = 0;

  String _selectedFilter = 'Semua';
  String _query = '';

  /// Item yang tampil: halaman baseline yang sudah dimuat, atau hasil
  /// pencarian (tanpa pagination).
  List<AnalysisHistoryItem> _items = const [];

  /// Cache halaman baseline terakhir untuk filter tertentu supaya clear
  /// search bisa restore daftar tanpa reload full-page / spinner.
  List<AnalysisHistoryItem>? _baselineItems;
  bool _baselineHasMore = false;
  String _baselineFilter = 'Semua';

  bool _loading = false;
  bool _searchFailed = false;
  bool _loadingMore = false;
  bool _hasMore = false;

  /// Total & sebaran species dari `user_stats` — sumber angka header/chip.
  int _total = 0;
  Map<String, int> _speciesCounts = const <String, int>{};

  /// Gagal memuat riwayat awal dari cloud (bukan kosong, bukan mock).
  bool _loadFailed = false;

  /// Mode daftar lokal (test/mock): tanpa pagination & tanpa cloud.
  bool get _localMode => widget.items != null;

  @override
  void initState() {
    super.initState();
    if (widget.items != null) {
      _items = widget.items!;
      _total = _items.length;
      _speciesCounts = _countSpecies(_items);
      return;
    }
    _scrollController.addListener(_onScroll);
    _loadItems();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadItems({int? limit}) async {
    final generation = ++_requestGeneration;
    final size = limit ?? _pageSize;
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final page = await ref
          .read(analysisRepositoryProvider)
          .getHistory(species: _speciesFilter, limit: size);
      if (!mounted || generation != _requestGeneration) return;
      setState(() {
        _items = page;
        _hasMore = page.length == size;
        if (_query.isEmpty) {
          _baselineItems = page;
          _baselineHasMore = _hasMore;
          _baselineFilter = _selectedFilter;
        }
      });
      _refreshCounts();
    } catch (e, st) {
      if (!mounted || generation != _requestGeneration) return;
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
        setState(() {
          _items = mockAnalysisHistory;
          _total = _items.length;
          _speciesCounts = _countSpecies(_items);
          _hasMore = false;
          _baselineItems = mockAnalysisHistory;
          _baselineHasMore = false;
          _baselineFilter = _selectedFilter;
        });
        return;
      }
      // Kegagalan nyata (jaringan, RLS, dsb.) — jangan ganti dengan dummy.
      debugPrint('[History] gagal memuat riwayat: $e\n$st');
      setState(() {
        _items = const [];
        _hasMore = false;
        _loadFailed = true;
      });
    } finally {
      if (mounted && generation == _requestGeneration) {
        setState(() => _loading = false);
      }
    }
  }

  /// Angka header/chip dari RPC `user_stats`. Gagal di sini tidak boleh
  /// menggagalkan daftar — angka terakhir tetap dipakai.
  Future<void> _refreshCounts() async {
    try {
      final counts = await ref.read(analysisRepositoryProvider).getCounts();
      if (!mounted) return;
      setState(() {
        _total = counts.total;
        _speciesCounts = counts.speciesCounts;
      });
    } catch (_) {
      // biarkan angka sebelumnya
    }
  }

  /// Halaman berikutnya saat scroll mendekati akhir daftar.
  Future<void> _loadMore() async {
    if (_localMode || _loading || _loadingMore || !_hasMore) return;
    if (_query.isNotEmpty) return; // hasil pencarian tidak dipaginasi
    final generation = _requestGeneration;
    setState(() => _loadingMore = true);
    try {
      final page = await ref.read(analysisRepositoryProvider).getHistory(
            species: _speciesFilter,
            limit: _pageSize,
            offset: _items.length,
          );
      if (!mounted ||
          generation != _requestGeneration ||
          _query.isNotEmpty) {
        return;
      }
      setState(() {
        _items = <AnalysisHistoryItem>[..._items, ...page];
        _hasMore = page.length == _pageSize;
        if (_baselineFilter == _selectedFilter) {
          _baselineItems = _items;
          _baselineHasMore = _hasMore;
        }
      });
    } catch (_) {
      if (!mounted || generation != _requestGeneration) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal memuat riwayat lainnya')),
      );
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 400) _loadMore();
  }

  static Map<String, int> _countSpecies(List<AnalysisHistoryItem> items) {
    final counts = <String, int>{};
    for (final item in items) {
      counts[item.species] = (counts[item.species] ?? 0) + 1;
    }
    return counts;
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

  /// Kosongkan pencarian: batalkan hasil yang masih in-flight, lalu restore
  /// baseline dari cache (tanpa reload full-page). Bila cache filter belum
  /// ada, muat ulang baseline; header/search tetap mounted.
  void _clearSearch() {
    final hadQuery = _query.isNotEmpty;
    ++_requestGeneration;
    _searchFailed = false;
    if (!hadQuery) {
      // Tidak ada hasil search yang perlu dibersihkan. Bila list-load baseline
      // sedang berjalan dan tadi di-invalidate, mulai ulang supaya spinner
      // tidak menggantung.
      if (_loading) _loadItems();
      return;
    }
    _query = '';
    if (_localMode) {
      // Mode daftar lokal (test/mock) — data baseline tidak pernah diganti.
      setState(() {});
      return;
    }
    final baseline = _baselineItems;
    if (baseline != null && _baselineFilter == _selectedFilter) {
      setState(() {
        _items = baseline;
        _hasMore = _baselineHasMore;
        _loading = false;
        _loadFailed = false;
      });
      return;
    }
    _loadItems();
  }

  Future<void> _runSearch(String query) async {
    final generation = ++_requestGeneration;
    if (_loading) setState(() => _loading = false);
    try {
      final results = await ref
          .read(analysisRepositoryProvider)
          .search(query: query, species: _speciesFilter);
      if (!mounted || generation != _requestGeneration) return;
      setState(() {
        _query = query;
        _searchFailed = false;
        _items = results;
        _hasMore = false;
      });
    } catch (_) {
      if (!mounted || generation != _requestGeneration) return;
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
  List<AnalysisHistoryItem> get _visibleItems {
    if (!_localMode || _query.isNotEmpty) return _items;
    if (_selectedFilter == 'Semua') return _items;
    return _items.where((item) => item.species == _selectedFilter).toList();
  }

  Map<String, int> get _filterCounts => <String, int>{
    'Semua': _total,
    'Arabica': _speciesCounts['Arabica'] ?? 0,
    'Robusta': _speciesCounts['Robusta'] ?? 0,
    'Mixed': _speciesCounts['Mixed'] ?? 0,
  };

  /// Muat ulang halaman yang sudah tampil (bukan reset ke halaman 1) supaya
  /// posisi scroll tidak melompat setelah kembali dari detail.
  Future<void> _reloadVisible() async {
    final size = _items.length < _pageSize ? _pageSize : _items.length;
    await _loadItems(limit: size);
  }

  Future<void> _refreshAfterChange() async {
    if (_query.isNotEmpty) {
      await _runSearch(_query);
    } else {
      await _reloadVisible();
    }
    await _refreshCounts();
  }

  Future<void> _openDetail(AnalysisHistoryItem item) async {
    // Navigasi per uuid; item mock (tanpa id) → segmen `mock` + extra.
    final id = item.detail.analysisId;
    await context.push('/history/${id ?? 'mock'}', extra: item.detail);
    // Rating bisa berubah di Detail — muat ulang agar bintang ikut terbarui.
    if (mounted && !_localMode) await _refreshAfterChange();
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
      if (mounted) await _refreshAfterChange();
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
    final items = _visibleItems;

    return Scaffold(
      backgroundColor: RoastmateColors.background,
      appBar: RoastmateAppHeader(
        subtitle: 'Analisis',
        onSettings: () => context.push('/profile'),
      ),
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  HistoryHeader(
                    totalItems: _total,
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
                    onSelected: _onFilterSelected,
                  ),
                  const SizedBox(height: RoastmateSpacing.lg),
                ],
              ),
            ),
          ),
          if (_loading)
            _emptySliver(
              const Padding(
                padding: EdgeInsets.symmetric(vertical: RoastmateSpacing.xl),
                child: Center(child: CircularProgressIndicator()),
              ),
            )
          else if (_searchFailed && _query.isNotEmpty)
            _emptySliver(
              const HistoryEmptyState(variant: EmptyStateVariant.offline),
            )
          else if (_loadFailed)
            _emptySliver(
              HistoryEmptyState(
                variant: EmptyStateVariant.offline,
                onRetry: _loadItems,
              ),
            )
          else if (items.isEmpty)
            _emptySliver(
              HistoryEmptyState(
                variant: _query.isEmpty
                    ? EmptyStateVariant.noData
                    : EmptyStateVariant.noResults,
                query: _query,
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverList.builder(
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return Padding(
                    padding: const EdgeInsets.only(
                      bottom: RoastmateSpacing.md,
                    ),
                    child: HistoryCard(
                      item: item,
                      onTap: () => _openDetail(item),
                      onDelete: item.detail.analysisId == null
                          ? null
                          : () => _confirmDelete(item),
                    ),
                  );
                },
              ),
            ),
          if (_loadingMore && items.isNotEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: RoastmateSpacing.md),
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  const SizedBox(height: RoastmateSpacing.xl),
                  HistoryExportCard(onExport: _onExportCsv),
                  const SizedBox(height: RoastmateSpacing.xl),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Chip species mengganti sumber data (cloud ikut memfilter), jadi
  /// pagination direset. Mode daftar lokal tetap difilter di memori.
  void _onFilterSelected(String value) {
    if (value == _selectedFilter) return;
    setState(() => _selectedFilter = value);
    if (_localMode) return;
    if (_query.isNotEmpty) {
      _runSearch(_query);
    } else {
      _loadItems();
    }
  }

  Widget _emptySliver(Widget child) => SliverPadding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    sliver: SliverToBoxAdapter(child: child),
  );
}
