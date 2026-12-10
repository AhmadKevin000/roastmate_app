import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/roastmate_colors.dart';
import '../../../../core/theme/roastmate_radius.dart';
import '../../../../core/theme/roastmate_spacing.dart';
import '../../../../core/theme/roastmate_text.dart';
import '../../../../core/widgets/roastmate_app_header.dart';
import '../viewmodels/brew_view_model.dart';
import '../widgets/brew_filter_bar.dart';
import '../widgets/brew_method_card.dart';
import '../widgets/brewing_tip_card.dart';
import '../widgets/user_recipe_card.dart';

/// Layar "Resep Seduh" — katalog metode seduh & resep kustom (FR-06).
class BrewCatalogScreen extends ConsumerStatefulWidget {
  const BrewCatalogScreen({super.key});

  @override
  ConsumerState<BrewCatalogScreen> createState() => _BrewCatalogScreenState();
}

class _BrewCatalogScreenState extends ConsumerState<BrewCatalogScreen> {
  late final TextEditingController _searchController;
  final FocusNode _searchFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(brewCatalogProvider).searchQuery,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    ref.read(brewCatalogProvider.notifier).setSearchQuery(value);
  }

  void _clearSearch() {
    _searchController.clear();
    ref.read(brewCatalogProvider.notifier).clearSearchQuery();
    _searchFocusNode.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(brewCatalogProvider);

    // Sinkronkan controller bila search di-reset dari luar widget.
    if (_searchController.text != state.searchQuery &&
        !_searchFocusNode.hasFocus) {
      _searchController.text = state.searchQuery;
    }

    final filteredMethods = state.filteredMethods;
    final filteredUserRecipes = state.filteredUserRecipes;

    return Scaffold(
      backgroundColor: RoastmateColors.background,
      appBar: RoastmateAppHeader(
        subtitle: 'Seduh',
        onSettings: () => context.push('/profile'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTitleRow(context, state),
            const SizedBox(height: RoastmateSpacing.md),
            _buildSearchBar(state),
            // Filter chip disembunyikan saat pencarian aktif agar tidak
            // mempersingkat area hasil (search dan filter saling eksklusif).
            if (!state.hasSearchQuery) ...[
              const SizedBox(height: RoastmateSpacing.md),
              BrewFilterBar(
                ownership: state.ownership,
                speciesFilter: state.speciesFilter,
                roastFilter: state.roastFilter,
                onOwnership: (value) =>
                    ref.read(brewCatalogProvider.notifier).setOwnership(value),
                onSpecies: (value) => ref
                    .read(brewCatalogProvider.notifier)
                    .setSpeciesFilter(value),
                onRoast: (value) => ref
                    .read(brewCatalogProvider.notifier)
                    .setRoastFilter(value),
              ),
              const SizedBox(height: RoastmateSpacing.lg),
            ],
            if (state.isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: RoastmateSpacing.xl),
                child: Center(
                  child: CircularProgressIndicator(
                    color: RoastmateColors.primary,
                  ),
                ),
              )
            else if (state.errorMessage != null)
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: RoastmateSpacing.xl,
                ),
                child: Center(
                  child: Column(
                    children: [
                      Text(
                        state.errorMessage!,
                        style: RoastmateText.bodyMd.copyWith(
                          color: RoastmateColors.error,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: RoastmateSpacing.md),
                      OutlinedButton(
                        onPressed: () =>
                            ref.read(brewCatalogProvider.notifier).load(),
                        child: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                ),
              )
            else if (state.isEmpty)
              _buildEmpty(context)
            else if (state.isFilterEmpty)
              state.hasSearchQuery
                  ? _buildSearchEmpty(context, state.searchQuery)
                  : state.hasActiveFilters
                  ? _buildFilterEmpty(context, ref)
                  : _buildEmpty(context)
            else ...[
              if (filteredMethods.isNotEmpty) ...[
                for (final method in filteredMethods)
                  Padding(
                    padding: const EdgeInsets.only(bottom: RoastmateSpacing.lg),
                    child: BrewMethodCard(
                      method: method,
                      recipe: state.displayedRecipeForMethod(method.methodId),
                      supportedSpecies: state.speciesForMethod(method.methodId),
                      highlightActiveSpecies: state.hasSearchQuery,
                      onStartSetup: () => _openDetail(context, method.methodId),
                    ),
                  ),
                const SizedBox(height: RoastmateSpacing.sm),
              ],
              if (state.ownership != 'mine') ...[
                _buildUserRecipesHeader(state, filteredUserRecipes.length),
                const SizedBox(height: RoastmateSpacing.sm),
                if (filteredUserRecipes.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: RoastmateSpacing.sm,
                    ),
                    child: Text(
                      state.hasSearchQuery
                          ? 'Tidak ada resep kustom yang cocok dengan '
                                '"${state.searchQuery.trim()}".'
                          : 'Belum ada resep buatanmu — ketuk tombol + di pojok '
                                'kanan bawah untuk menambah.',
                      style: RoastmateText.bodySm.copyWith(
                        color: RoastmateColors.textSecondary,
                      ),
                    ),
                  )
                else
                  for (final recipe in filteredUserRecipes)
                    Padding(
                      padding: const EdgeInsets.only(
                        bottom: RoastmateSpacing.sm,
                      ),
                      child: UserRecipeCard(
                        recipe: recipe,
                        method: recipe.methodId == null
                            ? null
                            : state.methodById(recipe.methodId!),
                        onTap: () =>
                            context.push('/brewing/user/${recipe.recipeId}'),
                      ),
                    ),
              ],
            ],
            const SizedBox(height: RoastmateSpacing.sm),
            const BrewingTipCard(),
            const SizedBox(height: RoastmateSpacing.xl),
          ],
        ),
      ),
    );
  }

  void _openDetail(BuildContext context, String methodId) {
    context.push('/brewing/$methodId');
  }

  Widget _buildSearchBar(BrewCatalogState state) {
    final hasText = _searchController.text.isNotEmpty || state.hasSearchQuery;
    return TextField(
      key: const ValueKey('brew_search_field'),
      controller: _searchController,
      focusNode: _searchFocusNode,
      onChanged: _onSearchChanged,
      textInputAction: TextInputAction.search,
      style: RoastmateText.bodyMd.copyWith(color: RoastmateColors.textPrimary),
      decoration: InputDecoration(
        hintText: 'Cari resep, metode, varietas (mis. Liberika)...',
        hintStyle: RoastmateText.bodyMd.copyWith(
          color: RoastmateColors.iconMuted,
        ),
        prefixIcon: const Icon(
          Icons.search,
          color: RoastmateColors.iconMuted,
          size: 20,
        ),
        suffixIcon: hasText
            ? IconButton(
                key: const ValueKey('brew_search_clear'),
                tooltip: 'Hapus kata kunci',
                onPressed: _clearSearch,
                icon: const Icon(
                  Icons.close,
                  color: RoastmateColors.iconDefault,
                  size: 18,
                ),
              )
            : null,
        filled: true,
        fillColor: RoastmateColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: RoastmateSpacing.md,
          vertical: RoastmateSpacing.md,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(RoastmateRadius.small),
          borderSide: const BorderSide(color: RoastmateColors.borderDefault),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(RoastmateRadius.small),
          borderSide: const BorderSide(
            color: RoastmateColors.primary,
            width: 1.8,
          ),
        ),
      ),
    );
  }

  Widget _buildUserRecipesHeader(BrewCatalogState state, int visibleCount) {
    final countText =
        state.hasSearchQuery && visibleCount != state.userRecipes.length
        ? '$visibleCount dari ${state.userRecipes.length}'
        : '$visibleCount';
    return Row(
      children: [
        Text(
          'Resep Kamu',
          style: RoastmateText.titleMd.copyWith(
            color: RoastmateColors.textPrimary,
          ),
        ),
        const SizedBox(width: RoastmateSpacing.xs),
        Text(
          countText,
          style: RoastmateText.bodySm.copyWith(
            color: RoastmateColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildTitleRow(BuildContext context, BrewCatalogState state) {
    final visibleMethodsCount = state.filteredMethods.length;
    final subtitleText = state.hasSearchQuery
        ? '$visibleMethodsCount dari ${state.methods.length} Metode Cocok'
        : '${state.methods.length} Metode Inti Tersedia';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Katalog Metode Seduh',
                style: RoastmateText.titleLg.copyWith(
                  color: RoastmateColors.textPrimary,
                ),
              ),
              const SizedBox(height: RoastmateSpacing.xs),
              Text(
                subtitleText,
                style: RoastmateText.bodySm.copyWith(
                  color: RoastmateColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: RoastmateSpacing.md),
        InkWell(
          borderRadius: BorderRadius.circular(RoastmateRadius.full),
          onTap: () => context.push('/brewing/new'),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: RoastmateSpacing.md,
              vertical: RoastmateSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: RoastmateColors.surfaceContainer,
              borderRadius: BorderRadius.circular(RoastmateRadius.full),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.tune,
                  size: 16,
                  color: RoastmateColors.textSecondary,
                ),
                const SizedBox(width: RoastmateSpacing.xs),
                Text(
                  'Kustomisasi',
                  style: RoastmateText.labelMd.copyWith(
                    color: RoastmateColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Empty state pencarian tanpa hasil (fitur Shabran / `bon`).
  Widget _buildSearchEmpty(BuildContext context, String query) {
    final trimmed = query.trim();
    return Container(
      key: const ValueKey('brew_search_empty'),
      width: double.infinity,
      padding: const EdgeInsets.all(RoastmateSpacing.xl),
      decoration: BoxDecoration(
        color: RoastmateColors.surface,
        borderRadius: BorderRadius.circular(RoastmateRadius.large),
        border: Border.all(color: RoastmateColors.borderDefault),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.search_off_rounded,
            size: 36,
            color: RoastmateColors.iconMuted,
          ),
          const SizedBox(height: RoastmateSpacing.md),
          Text(
            'Resep tidak ditemukan',
            style: RoastmateText.titleMd.copyWith(
              color: RoastmateColors.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: RoastmateSpacing.xs),
          Text(
            'Tidak ada resep bawaan maupun resep kustom yang cocok dengan '
            '"$trimmed". Coba kata kunci seperti V60, Liberika, Arabica, '
            'atau catatan seduh.',
            style: RoastmateText.bodySm.copyWith(
              color: RoastmateColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: RoastmateSpacing.lg),
          OutlinedButton.icon(
            onPressed: _clearSearch,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Hapus Pencarian'),
            style: OutlinedButton.styleFrom(
              foregroundColor: RoastmateColors.primary,
              side: const BorderSide(color: RoastmateColors.borderStrong),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(RoastmateRadius.small),
              ),
              minimumSize: const Size(0, 44),
            ),
          ),
        ],
      ),
    );
  }

  /// Empty state kombinasi filter tanpa hasil (F11) + tombol reset.
  Widget _buildFilterEmpty(BuildContext context, WidgetRef ref) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(RoastmateSpacing.xl),
      decoration: BoxDecoration(
        color: RoastmateColors.surface,
        borderRadius: BorderRadius.circular(RoastmateRadius.large),
        border: Border.all(color: RoastmateColors.borderDefault),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.filter_alt_off_outlined,
            size: 32,
            color: RoastmateColors.iconMuted,
          ),
          const SizedBox(height: RoastmateSpacing.md),
          Text(
            'Tidak ada resep dengan filter ini',
            style: RoastmateText.bodyLg.copyWith(
              color: RoastmateColors.textPrimary,
            ),
          ),
          const SizedBox(height: RoastmateSpacing.md),
          OutlinedButton(
            onPressed: () =>
                ref.read(brewCatalogProvider.notifier).resetFilters(),
            child: const Text('Reset filter'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(RoastmateSpacing.xl),
      decoration: BoxDecoration(
        color: RoastmateColors.surface,
        borderRadius: BorderRadius.circular(RoastmateRadius.large),
        border: Border.all(color: RoastmateColors.borderDefault),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.coffee_outlined,
            size: 32,
            color: RoastmateColors.iconMuted,
          ),
          const SizedBox(height: RoastmateSpacing.md),
          Text(
            'Belum ada metode seduh tersedia.',
            style: RoastmateText.bodyLg.copyWith(
              color: RoastmateColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
